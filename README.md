# React Query Skills

An [Agent Skill](https://agentskills.io/) for **TanStack Query (React Query) v5**, distilled from [TkDodo's blog series](https://tkdodo.eu/blog/practical-react-query) — the most comprehensive React Query resource available.

31 blog posts → 1 comprehensive skill with 7 topic areas and 13 reference files.

## Skill

| Skill | Topics Covered | Activate When |
|---|---|---|
| [`react-query`](./skills/react-query/) | Fundamentals, TypeScript, Performance, Mutations & Cache, Architecture, Advanced Patterns, Integrations | Working with React Query in any capacity |

### Topic Areas

| Topic | Posts | Key Concepts |
|---|---|---|
| Fundamentals | #1 #4 #10 #15 #20 #21 #23 | Mental model, staleTime/gcTime, state checks, query keys |
| TypeScript | #6 #19 #31 | Type inference, queryOptions API, generics |
| Performance | #2 #3 #8 #8a #30 | select, structural sharing, tracked queries, query key factories |
| Mutations & Cache | #11 #12 #25 #29 | useMutation, invalidation, optimistic updates, error boundaries |
| Architecture | #18 #22 #24 #27 #28 | Internals, Query Options API, React Context, API design |
| Advanced Patterns | #9 #13 #17 #26 | placeholder/initial data, offline, cache seeding, infinite queries |
| Integrations | #5 #7 #14 #16 | Testing, WebSockets, forms, React Router |

### Post → Topic Mapping

| # | Post | Topic |
|---|---|---|
| 1 | Practical React Query | Fundamentals |
| 2 | React Query Data Transformations | Performance |
| 3 | React Query Render Optimizations | Performance |
| 4 | Status Checks in React Query | Fundamentals |
| 5 | Testing React Query | Integrations |
| 6 | React Query and TypeScript | TypeScript |
| 7 | Using WebSockets with React Query | Integrations |
| 8 | Effective React Query Keys | Performance |
| 8a | Leveraging the Query Function Context | Performance |
| 9 | Placeholder and Initial Data | Advanced Patterns |
| 10 | React Query as a State Manager | Fundamentals |
| 11 | React Query Error Handling | Mutations & Cache |
| 12 | Mastering Mutations in React Query | Mutations & Cache |
| 13 | Offline React Query | Advanced Patterns |
| 14 | React Query and Forms | Integrations |
| 15 | React Query FAQs | Fundamentals |
| 16 | React Query meets React Router | Integrations |
| 17 | Seeding the Query Cache | Advanced Patterns |
| 18 | Inside React Query | Architecture |
| 19 | Type-safe React Query | TypeScript |
| 20 | You Might Not Need React Query | Fundamentals |
| 21 | Thinking in React Query | Fundamentals |
| 22 | React Query and React Context | Architecture |
| 23 | Why You Want React Query | Fundamentals |
| 24 | The Query Options API | Architecture |
| 25 | Automatic Query Invalidation after Mutations | Mutations & Cache |
| 26 | How Infinite Queries work | Advanced Patterns |
| 27 | React Query API Design - Lessons Learned | Architecture |
| 28 | React Query - The Bad Parts | Architecture |
| 29 | Concurrent Optimistic Updates | Mutations & Cache |
| 30 | React Query Selectors, Supercharged | Performance |
| 31 | Creating Query Abstractions | TypeScript |

---

## Installation

```bash
# Install the skill (interactive)
npx skills add ludacirs/tkdodo-react-query-skills

# Install to specific agents
npx skills add ludacirs/tkdodo-react-query-skills -a claude-code -a cursor
```

### Manual
```bash
# Cross-client convention
cp -r skills/react-query ~/.agents/skills/

# Claude Code also supports:
cp -r skills/react-query ~/.claude/skills/
```

---

## Compatibility

Works with Claude Code, Cursor, GitHub Copilot, Windsurf, Codex CLI, OpenCode, and any [Agent Skills](https://agentskills.io/)-compatible tool.

## Validation

```bash
# Validate the skill metadata and structure
./scripts/check-skills.sh

# Validate the eval case file
./scripts/check-evals.rb

# Validate a runtime result file with activation traces
./scripts/check-evals.rb --results evals/example-results.partial.json --allow-partial

# Execute a real prompt, capture Codex JSONL traces, and validate the result
./scripts/run-evals.rb --id fundamentals-staletime-vs-gctime
```

---

## Credit

All content is distilled from [TkDodo's React Query blog series](https://tkdodo.eu/blog/practical-react-query).
Original posts by [Dominik Dorfmeister](https://tkdodo.eu).

## License

MIT
