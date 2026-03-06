# Why React Query

> Based on TkDodo's blog posts: #20 You Might Not Need React Query, #21 Thinking in React Query, #23 Why You Want React Query

## The Problem React Query Solves

Client-side applications need to synchronize server state with what the user sees. This sounds simple but involves:

- **Caching** — avoid refetching data you already have
- **Deduplication** — multiple components requesting the same data should trigger one request
- **Background updates** — keep data fresh without blocking the UI
- **Stale data handling** — show old data while fetching new data
- **Error recovery** — retry failed requests, show errors gracefully
- **Garbage collection** — free memory for data no longer displayed
- **Optimistic updates** — show expected results before server confirms

Building all of this manually with `useEffect` + `useState` leads to incomplete, buggy implementations.

## What You Get Without React Query

A typical hand-rolled data fetching hook:

```ts
// ❌ Naive approach — missing many edge cases
function useTodos() {
  const [data, setData] = useState<Todo[] | undefined>()
  const [error, setError] = useState<Error | null>(null)
  const [isLoading, setIsLoading] = useState(true)

  useEffect(() => {
    let cancelled = false
    setIsLoading(true)

    fetchTodos()
      .then((result) => {
        if (!cancelled) {
          setData(result)
          setIsLoading(false)
        }
      })
      .catch((err) => {
        if (!cancelled) {
          setError(err)
          setIsLoading(false)
        }
      })

    return () => { cancelled = true }
  }, [])

  return { data, error, isLoading }
}
```

**What this is missing:**
- No caching — every mount fetches again
- No deduplication — 3 components = 3 identical requests
- No background refetch — data goes stale silently
- No retry logic — one failure and you're stuck
- No window focus refetch — tab-switching shows stale data
- No shared state — each component has its own copy
- Race conditions are only partially handled

## What React Query Gives You

```ts
// ✅ React Query — all of the above handled automatically
function useTodos() {
  return useQuery({
    queryKey: ['todos'],
    queryFn: fetchTodos,
    staleTime: 60 * 1000,
  })
}
```

This single hook provides:
- **Caching**: Data stored by query key, reused across components
- **Deduplication**: Multiple calls with the same key = one request
- **Background refetch**: Stale data triggers refetch on mount/focus/reconnect
- **Retry**: Failed requests retry automatically (default: 3 times)
- **Garbage collection**: Unused cache entries cleaned up after `gcTime`
- **Shared state**: All components using `['todos']` share the same data
- **DevTools**: Built-in query inspector for debugging

## The Async State Manager Mental Model

React Query is **not** a data fetching library. It's an async state manager. The distinction matters:

- **Fetch library**: "I fetch data from URLs"
- **Async state manager**: "I manage the lifecycle of async operations — caching, syncing, updating, and garbage collecting their results"

You provide the `queryFn` (any function returning a promise). React Query manages everything else.

```ts
// React Query doesn't care how you fetch
const fromFetch = useQuery({
  queryKey: ['data'],
  queryFn: () => fetch('/api/data').then(r => r.json()),
})

const fromAxios = useQuery({
  queryKey: ['data'],
  queryFn: () => axios.get('/api/data').then(r => r.data),
})

const fromGraphQL = useQuery({
  queryKey: ['data'],
  queryFn: () => graphqlClient.request(MY_QUERY),
})

// Even non-HTTP async operations work
const fromIndexedDB = useQuery({
  queryKey: ['local-data'],
  queryFn: () => readFromIndexedDB('my-store'),
})
```

## When React Query Is NOT the Answer

React Query solves **client-side server state synchronization**. It's unnecessary when:

### React Server Components (RSC)

In RSC, data fetching happens on the server. There's no client cache to manage:

```tsx
// app/page.tsx — Server Component
// No React Query needed — data fetched at request time on the server
async function TodosPage() {
  const todos = await db.todos.findMany()
  return <TodoList todos={todos} />
}
```

### Framework Data Loaders

Remix loaders and Next.js `getServerSideProps` already handle the fetch-cache-sync cycle:

```ts
// Remix loader — framework handles caching and revalidation
export async function loader({ request }: LoaderFunctionArgs) {
  const todos = await getTodos()
  return json({ todos })
}

export default function Todos() {
  const { todos } = useLoaderData<typeof loader>()
  return <TodoList todos={todos} />
}
```

### Static or Rarely-Changing Data

If data is loaded once at startup and never changes, React Query's refetch machinery adds no value:

```ts
// If you truly only need data once and it never changes,
// a simple fetch-on-mount may suffice
// But consider: what about error handling? Retries? Loading states?
// React Query still simplifies even this case.
```

### No Client-Side Fetching

If your app is fully server-rendered with no client-side data fetching, you don't need React Query.

## When React Query IS the Answer

Use React Query when your client needs to:

1. **Share server data across components** — multiple components reading the same API data
2. **Keep data fresh automatically** — background refetch on focus, reconnect, intervals
3. **Handle pagination / infinite scroll** — `useInfiniteQuery` manages pages of data
4. **Perform optimistic updates** — show expected results before server confirms
5. **Work offline** — cached data available without network
6. **Manage complex dependent queries** — query B depends on query A's result

```ts
// ✅ Classic React Query use case — SPA with client-side data fetching
function Dashboard() {
  const user = useQuery({ queryKey: ['user'], queryFn: fetchUser })
  const todos = useQuery({ queryKey: ['todos'], queryFn: fetchTodos })
  const notifications = useQuery({
    queryKey: ['notifications'],
    queryFn: fetchNotifications,
    refetchInterval: 30_000, // poll every 30s
  })

  // Multiple queries, shared across the app, automatically kept fresh
}
```

## The Bottom Line

React Query eliminates an entire category of bugs and boilerplate related to server state management. The question isn't "why use React Query?" — it's "why would you rebuild all of this yourself?"

If your app fetches data on the client and displays it in React components, React Query almost certainly makes your code simpler, more correct, and more resilient.
