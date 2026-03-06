#!/usr/bin/env ruby
# frozen_string_literal: true

require 'fileutils'
require 'json'
require 'open3'
require 'optparse'
require 'set'
require 'time'
require 'yaml'

ROOT_DIR = File.expand_path('..', __dir__)
DEFAULT_CASES = File.join(ROOT_DIR, 'evals/react-query-evals.yaml')
DEFAULT_RESULTS_DIR = File.join(ROOT_DIR, '.context/eval-results')
DEFAULT_TRACES_DIR = File.join(ROOT_DIR, '.context/eval-traces')
CHECKER_PATH = File.join(ROOT_DIR, 'scripts/check-evals.rb')

def fail_with(message)
  warn "FAIL: #{message}"
  exit 1
end

def load_cases(path)
  data = YAML.load_file(path)
  fail_with("#{path} must contain top-level `cases`") unless data.is_a?(Hash) && data['cases'].is_a?(Array)
  data
rescue StandardError => e
  fail_with("could not load cases from #{path}: #{e.message}")
end

def parse_event_lines(raw_jsonl, case_id)
  events = []

  raw_jsonl.each_line do |line|
    stripped = line.strip
    next if stripped.empty?

    events << JSON.parse(stripped)
  rescue JSON::ParserError => e
    fail_with("trace for `#{case_id}` contains invalid JSONL: #{e.message}")
  end

  events
end

def extract_skill_paths(command)
  return [] if command.to_s.empty?

  command.scan(%r{/[^\s"'`]+}).select { |path| path.include?('/skills/') }.uniq
end

def summarize_trace(case_id, prompt, events, status, stdout_path, stderr_path)
  agent_messages = []
  command_strings = []
  skill_reads = []
  reference_reads = []
  thread_id = nil

  events.each do |event|
    thread_id = event['thread_id'] if event['type'] == 'thread.started'

    item = event['item']
    next unless item.is_a?(Hash)

    if item['type'] == 'agent_message' && item['text'].is_a?(String)
      agent_messages << item['text']
    elsif item['type'] == 'command_execution' && item['command'].is_a?(String)
      command_strings << item['command']
      extracted_paths = extract_skill_paths(item['command'])
      skill_reads.concat(extracted_paths)
      reference_reads.concat(extracted_paths.select { |path| path.include?('/references/') })
    end
  end

  skill_reads.uniq!
  reference_reads.uniq!
  activated_skills = skill_reads.map do |path|
    match = path.match(%r{/skills/([^/]+)/})
    match && match[1]
  end.compact.uniq
  activated_topics = reference_reads.map do |path|
    match = path.match(%r{/references/([^/]+)\.md$})
    match && match[1]
  end.compact.uniq

  {
    id: case_id,
    prompt: prompt,
    thread_id: thread_id,
    output: agent_messages.last.to_s,
    agent_messages: agent_messages,
    activated_skills: activated_skills,
    skill_reads: skill_reads,
    reference_reads: reference_reads,
    activated_topics: activated_topics,
    command_count: command_strings.size,
    command_strings: command_strings,
    exit_code: status.exitstatus,
    success: status.success?,
    trace_file: stdout_path,
    stderr_file: File.exist?(stderr_path) ? stderr_path : nil,
  }
end

def target_skill_seen?(result, skill_name)
  activated = Array(result[:activated_skills]).map(&:downcase)
  return true if activated.include?(skill_name.downcase)

  Array(result[:skill_reads]).any? do |path|
    normalized = path.to_s.downcase
    normalized.include?("/skills/#{skill_name.downcase}/")
  end
end

def run_case(root_dir, prompt)
  cmd = [
    'codex', 'exec',
    '--json',
    '--sandbox', 'read-only',
    '-C', root_dir,
    '-'
  ]

  Open3.capture3(*cmd, stdin_data: prompt, chdir: root_dir)
end

timestamp = Time.now.utc.strftime('%Y%m%dT%H%M%SZ')
options = {
  cases: DEFAULT_CASES,
  ids: [],
  kinds: [],
  limit: nil,
  output: File.join(DEFAULT_RESULTS_DIR, "results-#{timestamp}.json"),
  trace_dir: File.join(DEFAULT_TRACES_DIR, timestamp),
  skip_check: false,
}

OptionParser.new do |opts|
  opts.banner = 'Usage: scripts/run-evals.rb [options]'

  opts.on('--cases PATH', 'Path to the eval case YAML file') do |value|
    options[:cases] = File.expand_path(value, ROOT_DIR)
  end

  opts.on('--id CASE_ID', 'Run only the specified case id (repeatable)') do |value|
    options[:ids] << value
  end

  opts.on('--kind KIND', 'Run only cases of a given kind: positive, boundary, negative') do |value|
    options[:kinds] << value
  end

  opts.on('--limit N', Integer, 'Run at most N selected cases') do |value|
    options[:limit] = value
  end

  opts.on('--output PATH', 'Write summarized results JSON to PATH') do |value|
    options[:output] = File.expand_path(value, ROOT_DIR)
  end

  opts.on('--trace-dir PATH', 'Write raw JSONL traces to PATH') do |value|
    options[:trace_dir] = File.expand_path(value, ROOT_DIR)
  end

  opts.on('--skip-check', 'Do not invoke scripts/check-evals.rb after collecting results') do
    options[:skip_check] = true
  end
end.parse!

case_data = load_cases(options[:cases])
cases = case_data['cases']

unless options[:ids].empty?
  wanted = options[:ids].to_set
  cases = cases.select { |test_case| wanted.include?(test_case['id']) }
end

unless options[:kinds].empty?
  wanted = options[:kinds].to_set
  cases = cases.select { |test_case| wanted.include?(test_case['kind']) }
end

cases = cases.first(options[:limit]) if options[:limit]

fail_with('no eval cases matched the provided filters') if cases.empty?

FileUtils.mkdir_p(File.dirname(options[:output]))
FileUtils.mkdir_p(options[:trace_dir])

results = []

cases.each_with_index do |test_case, index|
  case_id = test_case['id']
  prompt = test_case['prompt'].to_s

  puts "[#{index + 1}/#{cases.size}] running #{case_id}"
  stdout, stderr, status = run_case(ROOT_DIR, prompt)

  trace_path = File.join(options[:trace_dir], "#{case_id}.jsonl")
  stderr_path = File.join(options[:trace_dir], "#{case_id}.stderr.txt")
  File.write(trace_path, stdout)
  File.write(stderr_path, stderr) unless stderr.to_s.empty?

  events = parse_event_lines(stdout, case_id)
  result = summarize_trace(case_id, prompt, events, status, trace_path, stderr_path)
  result[:stderr] = stderr unless stderr.to_s.empty?
  result[:target_skill] = case_data['skill']
  result[:target_skill_seen] = target_skill_seen?(result, case_data['skill'])
  results << result

  status_label = result[:success] ? 'exec=ok' : "exec=exit=#{result[:exit_code]}"
  activated = result[:activated_skills].empty? ? 'none' : result[:activated_skills].join(', ')
  topics = result[:activated_topics].empty? ? 'none' : result[:activated_topics].join(', ')
  target_status = result[:target_skill_seen] ? 'seen' : 'missing'
  expected_status = test_case['should_activate'] ? 'should_activate' : 'should_not_activate'
  puts "  -> #{status_label}, target_skill=#{target_status} (#{expected_status}), activated_skills=#{activated}, topics=#{topics}"
end

File.write(options[:output], JSON.pretty_generate(results))
puts
puts "Wrote #{results.size} result(s) to #{options[:output]}"
puts "Raw traces saved under #{options[:trace_dir]}"

exit 0 if options[:skip_check]

check_cmd = [CHECKER_PATH, '--cases', options[:cases], '--results', options[:output]]
check_cmd << '--allow-partial' if results.size < case_data['cases'].size

puts
puts "Running #{File.basename(CHECKER_PATH)}..."
system(*check_cmd)
exit($?.exitstatus || 1) unless $?.success?
