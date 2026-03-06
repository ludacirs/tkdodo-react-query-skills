#!/usr/bin/env ruby
# frozen_string_literal: true

require 'json'
require 'optparse'
require 'yaml'

VALID_KINDS = %w[positive boundary negative].freeze
STOPWORDS = %w[
  a an and are as at be both but by do does for from how i if in into is it
  its of on only or should that the their them then there these they this to
  use using what when where which while with without
].freeze

def fail_with(message)
  warn "FAIL: #{message}"
  exit 1
end

def normalize_strings(values)
  Array(values).flatten.compact.map(&:to_s)
end

def load_yaml(path)
  YAML.load_file(path)
rescue StandardError => e
  fail_with("could not read YAML file #{path}: #{e.message}")
end

def load_json(path)
  JSON.parse(File.read(path))
rescue StandardError => e
  fail_with("could not read JSON file #{path}: #{e.message}")
end

def lint_cases!(data, path)
  fail_with("#{path} must contain a top-level mapping") unless data.is_a?(Hash)

  skill = data['skill']
  fail_with("#{path} is missing top-level `skill`") if skill.to_s.empty?

  cases = data['cases']
  fail_with("#{path} is missing top-level `cases`") unless cases.is_a?(Array) && !cases.empty?

  seen_ids = {}

  cases.each_with_index do |test_case, index|
    unless test_case.is_a?(Hash)
      fail_with("case ##{index + 1} in #{path} must be a mapping")
    end

    id = test_case['id'].to_s
    fail_with("case ##{index + 1} in #{path} is missing `id`") if id.empty?
    fail_with("duplicate case id `#{id}` in #{path}") if seen_ids[id]
    seen_ids[id] = true

    kind = test_case['kind'].to_s
    fail_with("case `#{id}` has invalid kind `#{kind}`") unless VALID_KINDS.include?(kind)

    unless [true, false].include?(test_case['should_activate'])
      fail_with("case `#{id}` must define boolean `should_activate`")
    end

    %w[expected_topics required_signals forbidden_signals].each do |field|
      values = test_case[field]
      unless values.is_a?(Array)
        fail_with("case `#{id}` field `#{field}` must be an array")
      end
    end
  end

  {
    'skill' => skill,
    'cases' => cases,
  }
end

def extract_activated_skills(result)
  normalize_strings(
    result['activated_skills'] ||
    result['activatedSkills'] ||
    result['skills']
  )
end

def extract_skill_reads(result)
  normalize_strings(
    result['skill_reads'] ||
    result['skillReads'] ||
    result['trace_paths'] ||
    result['tracePaths'] ||
    result['reads']
  )
end

def extract_reference_reads(result)
  normalize_strings(
    result['reference_reads'] ||
    result['referenceReads']
  )
end

def extract_activated_topics(result)
  direct_topics = normalize_strings(
    result['activated_topics'] ||
    result['activatedTopics']
  )
  return direct_topics unless direct_topics.empty?

  extract_reference_reads(result).map do |path|
    match = path.match(%r{/references/([^/]+)\.md$})
    match && match[1]
  end.compact.uniq
end

def extract_output(result)
  [
    result['output'],
    result['answer'],
    result['response'],
    result['final_output'],
    result['finalOutput'],
  ].compact.first.to_s
end

def activated_for_skill?(result, skill_name)
  activated_skills = extract_activated_skills(result).map(&:downcase)
  return true if activated_skills.include?(skill_name.downcase)

  reads = extract_skill_reads(result)
  reads.any? do |value|
    normalized = value.downcase
    normalized.include?("/skills/#{skill_name.downcase}/skill.md") ||
      normalized.include?("skills/#{skill_name.downcase}/skill.md")
  end
end

def missing_expected_topics(result, expected_topics)
  activated_topics = extract_activated_topics(result).map(&:downcase)
  expected_topics.reject { |topic| activated_topics.include?(topic.downcase) }
end

def tokenize(text)
  text.to_s.downcase.scan(/[a-z0-9]+/)
end

def signal_matches?(output, signal)
  normalized_output = output.to_s.downcase
  normalized_signal = signal.to_s.downcase
  return true if normalized_output.include?(normalized_signal)

  output_tokens = tokenize(output)
  signal_tokens = tokenize(signal).reject { |token| STOPWORDS.include?(token) }
  signal_tokens = tokenize(signal) if signal_tokens.empty?
  return false if signal_tokens.empty?

  overlap = signal_tokens.count { |token| output_tokens.include?(token) }
  minimum = if signal_tokens.length <= 2
              signal_tokens.length
            else
              (signal_tokens.length * 0.6).ceil
            end

  overlap >= minimum
end

def missing_required_signals(output, expected)
  expected.reject { |signal| signal_matches?(output, signal) }
end

def present_forbidden_signals(output, forbidden)
  normalized_output = output.downcase
  forbidden.select { |signal| normalized_output.include?(signal.downcase) }
end

def summarize_counts(cases)
  counts = Hash.new(0)
  cases.each { |test_case| counts[test_case['kind']] += 1 }
  counts
end

options = {
  cases: 'evals/react-query-evals.yaml',
  allow_partial: false,
}

OptionParser.new do |opts|
  opts.banner = "Usage: scripts/check-evals.rb [--cases PATH] [--results PATH] [--allow-partial]"

  opts.on('--cases PATH', 'Path to the eval case YAML file') do |value|
    options[:cases] = value
  end

  opts.on('--results PATH', 'Path to the JSON file with runtime outputs and activation traces') do |value|
    options[:results] = value
  end

  opts.on('--allow-partial', 'Allow result files that cover only a subset of case ids') do
    options[:allow_partial] = true
  end
end.parse!

case_data = lint_cases!(load_yaml(options[:cases]), options[:cases])
counts = summarize_counts(case_data['cases'])

puts "PASS: loaded #{case_data['cases'].size} eval case(s) for skill `#{case_data['skill']}`"
puts "PASS: case mix positive=#{counts['positive']} boundary=#{counts['boundary']} negative=#{counts['negative']}"

exit 0 unless options[:results]

results = load_json(options[:results])
fail_with("#{options[:results]} must contain a JSON array") unless results.is_a?(Array)

results_by_id = {}
results.each do |result|
  fail_with("each result entry must be an object") unless result.is_a?(Hash)

  id = result['id'].to_s
  fail_with("result entry is missing `id`") if id.empty?
  fail_with("duplicate result id `#{id}` in #{options[:results]}") if results_by_id[id]

  results_by_id[id] = result
end

if !options[:allow_partial]
  missing_ids = case_data['cases'].map { |test_case| test_case['id'] } - results_by_id.keys
  fail_with("missing result entries for case ids: #{missing_ids.join(', ')}") unless missing_ids.empty?
end

failures = 0

case_data['cases'].each do |test_case|
  result = results_by_id[test_case['id']]
  next unless result

  activated = activated_for_skill?(result, case_data['skill'])
  output = extract_output(result)
  missing_topics = missing_expected_topics(result, test_case['expected_topics'])
  missing_required = missing_required_signals(output, test_case['required_signals'])
  present_forbidden = present_forbidden_signals(output, test_case['forbidden_signals'])

  case_failures = []
  if activated != test_case['should_activate']
    expectation = test_case['should_activate'] ? 'activate' : 'stay inactive'
    case_failures << "activation mismatch: expected skill to #{expectation}"
  end

  unless missing_topics.empty?
    case_failures << "missing expected topics: #{missing_topics.join(' | ')}"
  end

  unless missing_required.empty?
    case_failures << "missing required signals: #{missing_required.join(' | ')}"
  end

  unless present_forbidden.empty?
    case_failures << "forbidden signals present: #{present_forbidden.join(' | ')}"
  end

  if case_failures.empty?
    puts "PASS: #{test_case['id']}"
  else
    failures += 1
    puts "FAIL: #{test_case['id']}"
    case_failures.each { |message| puts "  - #{message}" }
  end
end

if failures.positive?
  puts
  puts "#{failures} eval case(s) failed."
  exit 1
end

puts
puts 'All eval checks passed.'
