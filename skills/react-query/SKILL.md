---
name: react-query
description: >
  React Query v5 (TanStack Query) expert guidance — fundamentals, TypeScript, performance,
  mutations, architecture, advanced patterns, and integrations. Use when working with
  React Query in any capacity: setting up QueryClient, writing queries or mutations,
  optimizing renders, handling errors, designing query key structures, implementing
  optimistic updates, testing, or integrating with React Router, WebSockets, or forms.
  Covers TkDodo's blog posts #1-#31.
license: MIT
metadata:
  author: ludacirs
  version: "2.0"
  source: https://tkdodo.eu/blog/practical-react-query
  tags: [react-query, tanstack-query, v5, caching, mutations, typescript, performance, testing]
---

# React Query v5 — Complete Guide

Comprehensive TanStack Query v5 guidance distilled from [TkDodo's blog series](https://tkdodo.eu/blog/practical-react-query) (31 posts), organized into 7 topic areas. Each topic has a detailed reference file with code examples.

## When to Apply

Reference these guidelines when:

- Setting up React Query or configuring QueryClient
- Writing queries, mutations, or cache operations
- Optimizing re-renders or reducing unnecessary refetches
- Writing TypeScript with React Query
- Implementing optimistic updates, pagination, or infinite scroll
- Testing components that use React Query
- Integrating with React Router, WebSockets, or forms

## Topic Areas

| # | Topic | Reference | Key Concepts |
|---|-------|-----------|-------------|
| 1 | Fundamentals | `fundamentals.md` | Mental model, staleTime vs gcTime, state checks, query keys, refetch triggers |
| 2 | TypeScript | `typescript.md` | Type inference, queryOptions API, generics, global error types |
| 3 | Performance | `performance.md` | select, structural sharing, tracked queries, query key factories |
| 4 | Mutations & Cache | `mutations-and-cache.md` | useMutation, invalidation, optimistic updates, error boundaries |
| 5 | Architecture | `architecture.md` | Internals, Query Options API, React Context, API design lessons |
| 6 | Advanced Patterns | `advanced-patterns.md` | placeholder vs initial data, offline, cache seeding, infinite queries |
| 7 | Integrations | `integrations.md` | Testing, WebSockets, forms, React Router loaders |

## Quick Reference

### 1. Fundamentals (Posts #1, #4, #10, #15, #20, #21, #23)

- React Query is an **async state manager**, not a fetch library
- **staleTime** = how long data is fresh (default: `0`); **gcTime** = how long unused cache lives (default: 5 min)
- Check state in order: `isError` → `isPending` → render `data`
- Query keys are **dependency arrays** — include all `queryFn` params in the key
- Refetches happen on mount/focus/reconnect only when data is **stale**
- Don't use React Query when RSC or framework loaders handle data fetching

### 2. TypeScript (Posts #6, #19, #31)

- **Never** pass generics to `useQuery` manually — let `queryFn` return type drive inference
- Use `queryOptions()` for all abstractions — works with `useQuery`, `useSuspenseQuery`, `prefetchQuery`
- Don't create `useQuery` wrapper hooks — they break `useSuspenseQuery`, `useQueries`, and route loaders
- Register a global error type via `declare module '@tanstack/react-query'`

### 3. Performance (Posts #2, #3, #8, #8a, #30)

- Transform data in `select` (not `queryFn`) — runs only when data changes, supports partial subscriptions
- **Structural sharing** reuses unchanged references after refetch — only works with JSON-compatible data
- **Tracked queries** (default): only accessed properties trigger re-renders — don't spread `...query`
- Use **Query Key Factory** pattern with `queryOptions` for hierarchical invalidation

### 4. Mutations & Cache (Posts #11, #12, #25, #29)

- Use `mutate` (fire-and-forget) by default; `mutateAsync` only when you need the Promise
- Set up **global mutation cache listener** for automatic invalidation via `meta.invalidates`
- Optimistic updates: cancel queries → snapshot → setQueryData → rollback on error → **invalidate in onSettled**
- Error handling: inline, Error Boundaries (`throwOnError`), or global `QueryCache.onError`

### 5. Architecture (Posts #18, #22, #24, #27, #28)

- Two layers: **QueryCore** (framework-agnostic) + **React adapter** (useSyncExternalStore)
- `queryOptions()` is the single best architectural abstraction
- Use React Context to make "data is loaded" assumption explicit for child components
- Known limitations: sequential `useQuery` creates waterfalls; use `useQueries` or prefetch in loaders

### 6. Advanced Patterns (Posts #9, #13, #17, #26)

- **placeholderData**: not cached, always refetches — use for showing approximations
- **initialData**: cached with timestamp — use for SSR data
- `keepPreviousData` → `placeholderData: keepPreviousData` (v5 API)
- **networkMode**: `'online'` (default), `'always'`, `'offlineFirst'`
- `useInfiniteQuery` data is `{ pages, pageParams }` — always flatten before rendering

### 7. Integrations (Posts #5, #7, #14, #16)

- **Testing**: fresh `QueryClient` per test, `retry: false`, mock at network layer (MSW)
- **WebSockets**: invalidate on event (simple) or push full data via `setQueryData` (efficient)
- **Forms**: don't put query data into `useState` — use `useRef` flag for one-time init
- **React Router**: `ensureQueryData` in loaders + `useSuspenseQuery` in components

## v5 Migration Cheat Sheet

| v4 (removed) | v5 (use this) |
|--------------|---------------|
| `isLoading` | `isPending` (`isLoading` = `isPending && isFetching`) |
| `cacheTime` | `gcTime` |
| `onSuccess`/`onError`/`onSettled` on useQuery | Removed (use `useEffect` or `QueryCache`) |
| `keepPreviousData: true` | `placeholderData: keepPreviousData` |
| `useQuery(key, fn, opts)` | `useQuery({ queryKey, queryFn, ...opts })` |
| `useErrorBoundary` | `throwOnError` |

## Detailed References

Read individual reference files for full explanations and code examples:

- [Fundamentals](references/fundamentals.md) — mental model, staleTime, gcTime, state checks
- [TypeScript](references/typescript.md) — inference, queryOptions, generics
- [Performance](references/performance.md) — select, structural sharing, query key factories
- [Mutations & Cache](references/mutations-and-cache.md) — mutations, invalidation, optimistic updates
- [Architecture](references/architecture.md) — internals, Context, API design
- [Advanced Patterns](references/advanced-patterns.md) — placeholder/initial data, offline, infinite queries
- [Integrations](references/integrations.md) — testing, WebSockets, forms, React Router

### Additional Deep Dives

- [Why React Query](references/why-react-query.md) — when to use (and not use) React Query
- [QueryClient Configuration](references/queryclient-config.md) — defaults, overrides, starter config
- [Generics Deep Dive](references/generics.md) — useQuery type parameters explained
- [Structural Sharing](references/structural-sharing.md) — how reference reuse works internally
- [Error Boundaries](references/error-boundaries.md) — throwOnError + QueryErrorResetBoundary
- [Optimistic Update Patterns](references/optimistic-patterns.md) — concurrent-safe patterns
