# React Query v5 — Architecture

> Based on TkDodo's series: #18, #22, #24, #27, #28

## How React Query Works Internally (#18)

React Query has two layers:

**QueryCore** (framework-agnostic): `QueryClient`, `QueryCache`, `Query`, `QueryObserver`. No React dependency. Can be used in Vue, Svelte, etc.

**Framework adapter**: subscribes React components to QueryObservers via `useSyncExternalStore`.

```
QueryClient
  └─ QueryCache
       └─ Query (state: data, status, fetchStatus...)
            └─ QueryObserver ──── useQuery() in your component
```

When `invalidateQueries` is called → `Query` marks itself stale → notifies all `QueryObserver`s → triggers re-render in subscribed components.

**Structural sharing**: before notifying observers, React Query deep-compares old and new data. If equal, the old reference is reused → no re-render.

## The Query Options API — The Right Abstraction (#24)

`queryOptions()` is the single best architectural decision for a React Query codebase:

```ts
// Define options as a function — co-locate key, fn, and defaults
export const invoiceOptions = (id: number) => queryOptions({
  queryKey: ['invoices', id] as const,
  queryFn: () => api.getInvoice(id),
  staleTime: 60_000,
})

// Works everywhere — no hook restrictions
useQuery(invoiceOptions(id))
useSuspenseQuery(invoiceOptions(id))
await queryClient.prefetchQuery(invoiceOptions(id))
queryClient.getQueryData(invoiceOptions(id).queryKey) // typed!
```

Organize these in a `queries/` directory, one file per domain entity.

## React Context + React Query — When to Use (#22)

React Query data is globally accessible — any component can call the same `useQuery` and get cache-deduplicated data. Usually you don't need Context at all.

**When Context IS useful**: when you have a component that needs query data but cannot handle `undefined` (it only renders after the parent has verified the query succeeded):

```tsx
// Parent verifies query succeeded
function UserPage() {
  const { data: user } = useQuery(userOptions(userId))
  if (!user) return <Spinner />
  return (
    <CurrentUserContext.Provider value={user}>
      <UserProfile />
    </CurrentUserContext.Provider>
  )
}

// Child reads from context — no undefined check needed
function UserProfile() {
  const user = useContext(CurrentUserContext) // User, not User | undefined
  return <h1>{user.name}</h1>
}
```

Use Context to make an implicit assumption (data is loaded) *explicit*. Without it, child components calling `useQuery` directly will have `data: User | undefined`, requiring `!` assertions or redundant null checks.

## API Design Lessons — What Not to Do (#27)

Key lessons from React Query's own API design mistakes (useful when designing your own abstractions):

- **Avoid boolean flags** — `enabled: false` vs `enabled: true` is clear. `skipFetching` is not. Use explicit options.
- **Callback hell** — `onSuccess` / `onError` on `useQuery` were removed because they created unexpected behavior in StrictMode and duplicate calls. Side effects belong in `useEffect`.
- **Too many generics** — v3 had 4 generics. This is already complex. Don't make your own abstractions add more.
- **Default values that surprise** — `staleTime: 0` is correct but surprises newcomers. Document your team's defaults.

## The Bad Parts — Known Limitations (#28)

Things to be aware of when using React Query:

- **Waterfalls** — sequential `useQuery` calls in a component create network waterfalls. Use `useQueries` for parallel, or `queryClient.prefetchQuery` in route loaders.
- **Suspense + Error Boundaries required** together — `useSuspenseQuery` throws errors, requiring an Error Boundary around it.
- **No built-in pagination** — you manage page state yourself. React Query only caches per-key.
- **Bundle size** — `@tanstack/react-query` is ~13kb gzipped. Non-trivial but justified for most apps.
- **DevTools in production** — easy to accidentally ship. Always gate with `process.env.NODE_ENV !== 'production'`.
