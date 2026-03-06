# React Query v5 — Performance

> Based on TkDodo's series: #2, #3, #8, #8a, #30

## Data Transformations — Where to Transform (#2)

Three places to transform data, each with tradeoffs:

**1. In queryFn (backend layer)** — transforms run on every fetch
```ts
queryFn: async () => {
  const data = await fetchTodos()
  return data.map(todo => ({ ...todo, title: todo.title.toUpperCase() }))
}
// ✅ co-located with fetch  ❌ runs on every refetch  ❌ can't access original shape
```

**2. In select (recommended)** — transforms run only when data changes, supports partial subscriptions
```ts
const { data: upperTodos } = useQuery({
  ...todoOptions(),
  select: (todos) => todos.map(t => ({ ...t, title: t.title.toUpperCase() })),
})
// ✅ component only re-renders when select result changes
// ✅ cache still holds original data
// ✅ structural sharing applied to result
```

**3. In custom hook with useMemo** — use only when select isn't available
```ts
const query = useQuery(todoOptions())
const upperTodos = useMemo(
  () => query.data?.map(t => ({ ...t, title: t.title.toUpperCase() })),
  [query.data]  // ← narrow dependency, not query itself
)
```

## Render Optimizations (#3)

React Query uses **structural sharing** — if refetched data is deeply equal to cached data, the reference is reused and no re-render happens.

**Tracked queries** (on by default in v4+): React Query tracks which top-level properties of the query result (`data`, `error`, `isPending`, `isFetching`, etc.) your component accesses. If you only destructure `{ data }`, changes to `isFetching` alone won't trigger a re-render. For finer-grained subscriptions within `data`, use `select`. Avoid spreading `...query` as it accesses all properties and defeats this optimization.

```ts
// ❌ Spreads all fields — subscribes to everything
const { data, isPending, isFetching, ...rest } = useQuery(...)
return <div {...rest} />

// ✅ Only access what you need
const { data } = useQuery(...)
```

## Selectors Supercharged — Fine-grained Subscriptions (#30)

`select` is how you create fine-grained subscriptions inside a single query:

```ts
// Component only re-renders when the count changes — not when other todos change
const { data: count } = useQuery({
  ...todoOptions(),
  select: (todos) => todos.filter(t => t.done).length,
})
```

**Stable select functions** — React Query tracks referential identity of `select`. Inline arrow functions are new every render and bypass the optimization:

```ts
// ❌ new function every render — optimization skipped
select: (todos) => todos.filter(t => t.status === status)

// ✅ stable with useCallback when closing over changing props
const select = useCallback(
  (todos) => todos.filter(t => t.status === status),
  [status]
)

// ✅ or stable when no external deps
const selectDone = (todos) => todos.filter(t => t.done)
useQuery({ ...todoOptions(), select: selectDone })
```

For expensive transformations, wrap with `useMemo` — but structural sharing on the select result usually makes this unnecessary.

## Effective Query Keys — Structure for Invalidation (#8)

Query Key Factory pattern ensures consistent keys and enables hierarchical invalidation. Combine with `queryOptions` for leaf queries that correspond to actual data:

```ts
import { queryOptions } from '@tanstack/react-query'

export const todoQueries = {
  // Prefix keys — return arrays for hierarchical invalidation
  all: () => ['todos'] as const,
  lists: () => [...todoQueries.all(), 'list'] as const,
  details: () => [...todoQueries.all(), 'detail'] as const,
  // Leaf keys — return queryOptions for type-safe use with useQuery, prefetchQuery, etc.
  list: (filters: Filters) => queryOptions({
    queryKey: [...todoQueries.lists(), { filters }] as const,
    queryFn: () => fetchTodos(filters),
  }),
  detail: (id: string) => queryOptions({
    queryKey: [...todoQueries.details(), id] as const,
    queryFn: () => fetchTodo(id),
  }),
}

// Hierarchical invalidation via prefix matching (prefix keys return arrays)
queryClient.invalidateQueries({ queryKey: todoQueries.all() })     // everything
queryClient.invalidateQueries({ queryKey: todoQueries.lists() })   // only lists
// Leaf keys return queryOptions — use .queryKey for cache operations
queryClient.invalidateQueries({ queryKey: todoQueries.detail(id).queryKey }) // one item
```

Prefix keys (`all`, `lists`, `details`) return arrays for fuzzy invalidation. Leaf keys (`list`, `detail`) return `queryOptions` — use `.queryKey` when passing to `getQueryData`, `setQueryData`, `cancelQueries`, etc.

Put variable parameters as the *last* element in the array, and use objects for filter bags — React Query does deep equality on keys.

## Query Function Context (#8a)

The `queryFn` receives a `QueryFunctionContext` with the `queryKey` — use it to avoid closure issues:

```ts
export const todoQueries = {
  detail: (id: string) => queryOptions({
    queryKey: ['todos', 'detail', id] as const,
    queryFn: ({ queryKey }) => fetchTodo(queryKey[2]),  // reads id from key
  }),
}
```

This is especially useful with object query keys where params are in the key itself.

## Additional References

- [Structural Sharing Explained](structural-sharing.md)
