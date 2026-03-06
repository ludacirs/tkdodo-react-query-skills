# AGENTS.md — Agent Context

This repository contains **1 Agent Skill** for TanStack Query v5, distilled from [TkDodo's blog series](https://tkdodo.eu/blog/practical-react-query). The skill follows the [agentskills.io](https://agentskills.io) open standard.

Install: `npx skills add ludacirs/tkdodo-react-query-skills`

## Skill

| Skill | Purpose | Activation Keywords |
|-------|---------|-------------------|
| `react-query` | Complete React Query v5 guidance — fundamentals, TypeScript, performance, mutations, architecture, advanced patterns, integrations | `useQuery`, `useMutation`, `staleTime`, `gcTime`, `QueryClient`, `isPending`, `invalidateQueries`, `queryOptions`, TypeScript, `select`, `useInfiniteQuery`, testing, React Router |

## Structure

The skill lives in `skills/react-query/SKILL.md` with YAML frontmatter (`name`, `description`, `metadata`) and `references/*.md` files for detailed topic content:

- `references/fundamentals.md` — mental model, staleTime, gcTime, state checks, query keys
- `references/typescript.md` — type inference, queryOptions, generics
- `references/performance.md` — select, structural sharing, query key factories
- `references/mutations-and-cache.md` — mutations, invalidation, optimistic updates
- `references/architecture.md` — internals, React Context, API design
- `references/advanced-patterns.md` — placeholder/initial data, offline, infinite queries
- `references/integrations.md` — testing, WebSockets, forms, React Router

## Critical: TanStack Query v5

All code uses **v5**. Key differences from v4:

- `isLoading` → `isPending` (for no-data state)
- `cacheTime` → `gcTime`
- `onSuccess`/`onError`/`onSettled` removed from `useQuery` (still on `useMutation`)
- `keepPreviousData: true` → `placeholderData: keepPreviousData`
- Single object argument: `useQuery({ queryKey, queryFn, ...options })`

## Attribution

Content derived from TkDodo (Dominik Dorfmeister), core maintainer of TanStack Query.
