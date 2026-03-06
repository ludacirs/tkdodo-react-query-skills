#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="$ROOT_DIR/skills"

failures=0

pass() {
  printf 'PASS: %s\n' "$1"
}

fail() {
  printf 'FAIL: %s\n' "$1"
  failures=$((failures + 1))
}

check_frontmatter_block() {
  local skill_file="$1"

  awk '
    NR == 1 && $0 == "---" { in_frontmatter = 1; next }
    in_frontmatter && $0 == "---" { found_end = 1; exit 0 }
    END { exit found_end ? 0 : 1 }
  ' "$skill_file"
}

extract_frontmatter_value() {
  local key="$1"
  local skill_file="$2"

  ruby - "$skill_file" "$key" <<'RUBY'
require 'yaml'

path, key = ARGV
content = File.read(path)
match = content.match(/\A---\s*\n(.*?)\n---\s*\n/m)
exit 1 unless match

data = YAML.safe_load(match[1], permitted_classes: [], aliases: false)
value = data[key]

case value
when String
  puts value
when NilClass
  exit 1
else
  puts value.to_s
end
RUBY
}

has_frontmatter_mapping() {
  local key="$1"
  local skill_file="$2"

  ruby - "$skill_file" "$key" <<'RUBY'
require 'yaml'

path, key = ARGV
content = File.read(path)
match = content.match(/\A---\s*\n(.*?)\n---\s*\n/m)
exit 1 unless match

data = YAML.safe_load(match[1], permitted_classes: [], aliases: false)
exit(data[key].is_a?(Hash) ? 0 : 1)
RUBY
}

has_valid_frontmatter_yaml() {
  local skill_file="$1"

  ruby - "$skill_file" <<'RUBY'
require 'yaml'

path = ARGV[0]
content = File.read(path)
match = content.match(/\A---\s*\n(.*?)\n---\s*\n/m)
exit 1 unless match

data = YAML.safe_load(match[1], permitted_classes: [], aliases: false)
exit(data.is_a?(Hash) ? 0 : 1)
RUBY
}

if [[ ! -d "$SKILLS_DIR" ]]; then
  fail "skills directory is missing: $SKILLS_DIR"
  exit 1
fi

skill_files=()
while IFS= read -r skill_file; do
  skill_files+=("$skill_file")
done < <(find "$SKILLS_DIR" -mindepth 2 -maxdepth 2 -name "SKILL.md" | sort)

if [[ ${#skill_files[@]} -eq 0 ]]; then
  fail "no SKILL.md files found under $SKILLS_DIR"
  exit 1
fi

pass "found ${#skill_files[@]} skill definitions"

for skill_file in "${skill_files[@]}"; do
  skill_dir="$(basename "$(dirname "$skill_file")")"

  if check_frontmatter_block "$skill_file"; then
    pass "$skill_dir has a valid frontmatter block"
  else
    fail "$skill_dir is missing a complete frontmatter block"
    continue
  fi

  if has_valid_frontmatter_yaml "$skill_file"; then
    pass "$skill_dir frontmatter is valid YAML"
  else
    fail "$skill_dir frontmatter is not valid YAML"
    continue
  fi

  skill_name="$(extract_frontmatter_value "name" "$skill_file")"
  if [[ -z "$skill_name" ]]; then
    fail "$skill_dir is missing frontmatter name"
  elif [[ "$skill_name" != "$skill_dir" ]]; then
    fail "$skill_dir frontmatter name '$skill_name' does not match directory name"
  else
    pass "$skill_dir frontmatter name matches directory name"
  fi

  description_value="$(extract_frontmatter_value "description" "$skill_file")"
  if [[ -z "$description_value" ]]; then
    fail "$skill_dir is missing frontmatter description"
  else
    pass "$skill_dir has a frontmatter description"
  fi

  if has_frontmatter_mapping "metadata" "$skill_file"; then
    pass "$skill_dir includes metadata mapping"
  else
    fail "$skill_dir is missing metadata mapping"
  fi
done

if [[ $failures -gt 0 ]]; then
  printf '\n%d check(s) failed.\n' "$failures"
  exit 1
fi

printf '\nAll skill checks passed.\n'
