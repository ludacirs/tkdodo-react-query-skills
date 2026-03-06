# CLAUDE.md — Repository Context for Claude Code

## Repository Purpose

This repository contains **1 Agent Skill** for AI coding agents, distilled from [TkDodo's React Query blog series](https://tkdodo.eu/blog/practical-react-query) (31 posts). The skill follows the [agentskills.io](https://agentskills.io) open standard and provides expert-level TanStack Query v5 guidance across 7 topic areas.

**Author:** ludacirs
**Content Attribution:** All guidance is derived from Dominik Dorfmeister (TkDodo)'s blog series on React Query / TanStack Query.

## Repository Structure

```
skills/
└── react-query/               # Complete React Query v5 guidance
    ├── SKILL.md               # Overview with quick reference for all topics
    └── references/
        ├── fundamentals.md        # Mental model, staleTime vs gcTime, state checks
        ├── typescript.md          # Type inference, generics, queryOptions API
        ├── performance.md         # select, structural sharing, query key factories
        ├── mutations-and-cache.md # Mutations, invalidation, optimistic updates
        ├── architecture.md        # Internals, Context, API design lessons
        ├── advanced-patterns.md   # Placeholder/initial data, offline, infinite queries
        ├── integrations.md        # Testing, WebSockets, forms, React Router
        ├── why-react-query.md     # When to use (and not use) React Query
        ├── queryclient-config.md  # QueryClient defaults and configuration
        ├── generics.md            # useQuery type parameters deep dive
        ├── structural-sharing.md  # How reference reuse works internally
        ├── error-boundaries.md    # throwOnError + QueryErrorResetBoundary
        └── optimistic-patterns.md # Concurrent-safe optimistic update patterns
```

## agentskills.io Format

The skill lives in `skills/react-query/SKILL.md` with YAML frontmatter:
- **`name`**: Must exactly match the parent directory name
- **`description`**: Activation trigger — AI agents use this to decide when to load the skill
- **`metadata`**: Author, version, source URL, tags
- **Body**: Overview with quick reference (≤500 lines). Detailed content in `references/*.md` files

Install: `npx skills add ludacirs/tkdodo-react-query-skills`

## When to Load the Skill

Load `react-query` when working with React Query in any capacity:

| Topic | Activation Keywords |
|-------|-------------------|
| Fundamentals | `useQuery`, `staleTime`, `gcTime`, `QueryClient`, `refetch`, `isPending`, React Query setup |
| TypeScript | TypeScript, `useQuery` types, generics, type inference, `TData`, `TError` |
| Performance | re-render, performance, `select`, `notifyOnChangeProps`, structural sharing, `placeholderData` |
| Mutations & Cache | `useMutation`, `invalidateQueries`, `setQueryData`, optimistic update, cache, error boundary |
| Architecture | query key factory, custom hook, `queryOptions`, co-location, query key structure |
| Advanced Patterns | `prefetchQuery`, dependent query, `useInfiniteQuery`, SSR, `initialData`, `placeholderData`, seeding |
| Integrations | React Router, loader, Suspense, `useSuspenseQuery`, testing, `renderHook`, `QueryClientProvider` |

## TanStack Query v5 API Changes (Critical)

All code in this repository uses **TanStack Query v5**. Key changes from v4:

| v4 (removed) | v5 (use this) | Notes |
|--------------|---------------|-------|
| `isLoading` | `isPending` | `isLoading` still exists but means `isPending && isFetching` |
| `cacheTime` | `gcTime` | Renamed for clarity (garbage collection time) |
| `onSuccess` / `onError` / `onSettled` on `useQuery` | Removed | Use `useEffect` or handle in `queryFn`. Still available on `useMutation` |
| `keepPreviousData: true` | `placeholderData: keepPreviousData` | Import `keepPreviousData` from `@tanstack/react-query` |
| `useQuery(key, fn, options)` | `useQuery({ queryKey, queryFn, ...options })` | Single object argument only |

### Quick Reference

```ts
// ✅ v5 — correct
import { useQuery, keepPreviousData } from '@tanstack/react-query'

const { data, isPending } = useQuery({
  queryKey: ['todos'],
  queryFn: fetchTodos,
  staleTime: 5 * 60 * 1000,
  gcTime: 10 * 60 * 1000,
  placeholderData: keepPreviousData,
})

// ❌ v4 — do NOT use in this repo
const { data, isLoading } = useQuery(['todos'], fetchTodos, {
  cacheTime: 10 * 60 * 1000,
  onSuccess: (data) => { /* removed in v5 */ },
})
```

## Content Attribution

All skill content is based on **TkDodo's Practical React Query** blog series:
https://tkdodo.eu/blog/practical-react-query

Posts covered: #1–#4, #6–#12, #14–#15, #17–#18, #20–#21, #23, #25 across 7 topic areas. TkDodo (Dominik Dorfmeister) is a core maintainer of TanStack Query.
