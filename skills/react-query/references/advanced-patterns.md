# React Query v5 — Advanced Patterns

> Based on TkDodo's series: #9, #13, #17, #26

## Placeholder Data vs Initial Data (#9)

Both show data synchronously before the fetch completes, but they behave differently:

| | `placeholderData` | `initialData` |
|---|---|---|
| Stored in cache? | ❌ No | ✅ Yes |
| Triggers background fetch? | ✅ Always | Only if stale |
| Affects `isPending`? | No (stays false) | No (stays false) |

**Use `placeholderData`** when you want to show something while fetching (e.g. skeleton from list data):
```ts
// Show detail from list cache while fetching full detail
const { data } = useQuery({
  ...todoQueries.detail(id),
  placeholderData: () =>
    queryClient.getQueryData<Todo[]>(todoQueries.list().queryKey)
      ?.find(t => t.id === id),
})
```

**Use `initialData`** when you already *have* the real data (e.g. from SSR or server props):
```ts
// Data from SSR is real — put it in cache with a timestamp
useQuery({
  ...todoQueries.list(),
  initialData: serverSideData,
  initialDataUpdatedAt: serverSideTimestamp, // prevents immediate refetch
})
```

**`keepPreviousData` → `placeholderData: keepPreviousData`** (v5):
```ts
import { keepPreviousData } from '@tanstack/react-query'

useQuery({
  queryKey: ['todos', page],
  queryFn: () => fetchPage(page),
  placeholderData: keepPreviousData,  // show old page while new one loads
})
```

## Seeding the Query Cache (#17)

Pre-populate detail queries from list query data to avoid loading spinners on navigation:

```ts
// ❌ WRONG: onSuccess callback was removed from useQuery in React Query v5
// useQuery({ onSuccess: (data) => { ... } })

// ✅ CORRECT: Use useEffect to seed detail caches from list data
const { data: todos } = useQuery(todoQueries.list())

useEffect(() => {
  if (todos) {
    todos.forEach(todo => {
      queryClient.setQueryData(
        todoQueries.detail(todo.id).queryKey,
        todo,
        { updatedAt: Date.now() }  // prevents immediate refetch
      )
    })
  }
}, [todos, queryClient])

// Or prefetch on hover
onMouseEnter={() => queryClient.prefetchQuery(todoQueries.detail(id))}
```

## Offline Support (#13)

React Query v5 has three `networkMode` options:

- `'online'` (default) — pauses queries when offline, resumes when reconnected
- `'always'` — always fetches, regardless of network state
- `'offlineFirst'` — tries the first fetch regardless, then pauses if it fails

For apps that need to work offline:
```ts
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      networkMode: 'offlineFirst',
      retry: false, // don't retry when offline
    },
  },
})
```

`fetchStatus` tells you what's happening:
- `fetching` — request is in flight
- `paused` — wants to fetch but is offline (waiting for network)
- `idle` — not fetching

## Infinite Queries (#26)

```ts
const {
  data,
  fetchNextPage,
  hasNextPage,
  isFetchingNextPage,
} = useInfiniteQuery({
  queryKey: ['posts', filters],
  queryFn: ({ pageParam }) => fetchPosts({ cursor: pageParam, limit: 20 }),
  initialPageParam: null as string | null,
  getNextPageParam: (lastPage) => lastPage.nextCursor ?? null,
  getPreviousPageParam: (firstPage) => firstPage.prevCursor ?? null,
})

// Flatten pages
const posts = data?.pages.flatMap(page => page.items) ?? []
```

**Important**: infinite query data structure is `{ pages: Page[], pageParams: unknown[] }` — always flatten before rendering.

**`maxPages`** — limits how many pages are kept in memory (useful for very long lists):
```ts
useInfiniteQuery({ ..., maxPages: 5 })  // keeps only last 5 pages
```
