# React Query v5 — Fundamentals

> Based on TkDodo's series: #1, #4, #10, #15, #20, #21, #23

## Mental Model — Async State Manager, Not a Fetch Library (#21)

React Query does **not** fetch data. It manages async state. You provide a `queryFn` that returns a promise — React Query handles caching, deduplication, refetching, garbage collection, and state synchronization.

Think of it as a global async state manager where each piece of state is identified by a unique query key.

```ts
// React Query manages the state — fetch is just the mechanism
const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: () => fetch(`/api/users/${id}`).then(r => r.json()),
})
```

The `queryFn` can be anything that returns a promise: `fetch`, `axios`, GraphQL clients, even `Promise.resolve(localData)`.

## staleTime vs gcTime (#15)

These are the two most important configuration options. They control completely different things:

**staleTime** — How long data is considered fresh. While fresh, no refetch happens on mount/focus/reconnect.

- Default: `0` (data is immediately stale)
- Set higher to reduce unnecessary refetches
- `Infinity` means data never becomes stale (manual invalidation only)

**gcTime** (garbage collection time) — How long inactive cache entries are kept in memory after all observers unmount.

- Default: `5 * 60 * 1000` (5 minutes)
- Only starts counting when the last component using this query unmounts
- When the timer expires, the cache entry is deleted entirely

```ts
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,      // 1 min — data fresh for 1 minute
      gcTime: 10 * 60 * 1000,    // 10 min — keep unused cache for 10 min
    },
  },
})
```

```ts
// ❌ v4 API — do NOT use
cacheTime: 5 * 60 * 1000   // renamed to gcTime in v5

// ✅ v5 API — correct
gcTime: 5 * 60 * 1000
```

### The Lifecycle

1. Component mounts → query fetches → data cached, observers subscribe
2. Data becomes stale after `staleTime` elapses
3. While stale, refetch triggers (mount, focus, reconnect) cause a background refetch
4. Component unmounts → observer removed → if no observers remain, `gcTime` countdown starts
5. If `gcTime` expires before any component re-subscribes → cache entry deleted
6. If a component re-subscribes before `gcTime` expires → cached data shown instantly, refetch if stale

**Key insight**: `staleTime` only matters while a query has active observers. `gcTime` only matters after all observers are gone.

## State Check Order — Show Data First (#4)

React Query queries have three primary states: `pending`, `error`, and `success`. The critical mistake is checking loading state before data:

```ts
// ❌ Wrong order — on refetch error, hides existing data behind error screen
function Todos() {
  const { data, isPending, isFetching, isError, error } = useQuery({
    queryKey: ['todos'],
    queryFn: fetchTodos,
  })

  if (isPending) return <Spinner />       // no data yet (first load only)
  if (isError) return <Error msg={error.message} />

  return <TodoList todos={data} />
}

// ✅ Correct order — data first, then status
function Todos() {
  const { data, isPending, isFetching, isError, error } = useQuery({
    queryKey: ['todos'],
    queryFn: fetchTodos,
  })

  if (isError) return <Error msg={error.message} />

  if (isPending) return <Spinner />

  // data is guaranteed defined here (TypeScript narrows correctly)
  return (
    <div>
      {isFetching && <SmallSpinner />}
      <TodoList todos={data} />
    </div>
  )
}
```

**v5 naming**: `isPending` replaces `isLoading`. Use `isPending` for "no data yet", `isFetching` for "request in flight".

```ts
// ⚠️ isLoading still exists in v5 but means isPending && isFetching
// Prefer isPending for the "no cached data" check
const { isLoading } = useQuery(...)

// ✅ v5 preferred — checks "no data yet" regardless of fetch status
const { isPending } = useQuery(...)

// isPending = no cached data, query is loading for the first time
// isFetching = any request in flight (including background refetches)
```

## Query Keys as Dependency Arrays (#10)

Query keys serve two purposes:
1. **Cache identity** — uniquely identify cached data
2. **Dependency array** — when the key changes, a new query is created (like `useEffect` deps)

```ts
// Key changes when filters change → automatic refetch
function Todos({ status, page }: { status: string; page: number }) {
  const { data } = useQuery({
    queryKey: ['todos', { status, page }],
    queryFn: () => fetchTodos({ status, page }),
  })
}
```

React Query uses **deep equality** for key comparison — objects with the same content match regardless of reference identity.

```ts
// These two keys are treated as identical (deep equality):
['todos', { status: 'done', page: 1 }]
['todos', { page: 1, status: 'done' }]  // property order doesn't matter

// But these are different:
['todos', 'done']
['todos', { status: 'done' }]
```

### Keep queryFn params in the key

Every variable your `queryFn` depends on should be part of the query key. This guarantees the cache is correct and refetches happen when dependencies change:

```ts
// ✅ All dependencies in the key
const { data } = useQuery({
  queryKey: ['todos', status, page, sortBy],
  queryFn: () => fetchTodos({ status, page, sortBy }),
})

// ❌ Missing dependency — stale cache served for different sortBy values
const { data } = useQuery({
  queryKey: ['todos', status, page],
  queryFn: () => fetchTodos({ status, page, sortBy }),  // sortBy not in key!
})
```

## Refetch Triggers (#1)

React Query refetches stale queries automatically on these events:

1. **Component mount** (`refetchOnMount: true`) — when a new component subscribes
2. **Window focus** (`refetchOnWindowFocus: true`) — when the user returns to the tab
3. **Network reconnect** (`refetchOnReconnect: true`) — when internet comes back
4. **Interval** (`refetchInterval: ms`) — polling at a set interval
5. **Manual invalidation** (`queryClient.invalidateQueries(...)`) — after mutations

All are enabled by default except `refetchInterval`. The key insight: **none of these trigger if data is fresh** (within `staleTime`).

```ts
// Setting staleTime controls how aggressively refetches happen
const { data } = useQuery({
  queryKey: ['todos'],
  queryFn: fetchTodos,
  staleTime: 5 * 60 * 1000,  // no refetch within 5 minutes
})
```

To disable automatic refetches entirely (manual invalidation only):

```ts
const { data } = useQuery({
  queryKey: ['config'],
  queryFn: fetchConfig,
  staleTime: Infinity,  // never stale → never auto-refetches
})
```

## Render Resilience — Handle All States (#4)

Components must handle every possible state combination gracefully. React Query exposes multiple boolean flags that can combine:

| State | `isPending` | `isFetching` | `isError` | `data` |
|-------|-------------|--------------|-----------|--------|
| Initial load | `true` | `true` | `false` | `undefined` |
| Success | `false` | `false` | `false` | defined |
| Background refetch | `false` | `true` | `false` | defined (previous) |
| Error (no prior data) | `false` | `false` | `true` | `undefined` |
| Error (has prior data) | `false` | `false` | `true` | defined (stale) |

**Best practice**: Always render data when available, even during error or refetch states.

```ts
// ✅ Resilient component — shows data whenever available
function UserProfile({ userId }: { userId: string }) {
  const { data, isPending, isError, error, isFetching } = useQuery({
    queryKey: ['user', userId],
    queryFn: () => fetchUser(userId),
  })

  if (isPending) return <ProfileSkeleton />

  return (
    <div>
      {isError && <Banner variant="warning">{error.message}</Banner>}
      {isFetching && <RefetchIndicator />}
      {data && <ProfileCard user={data} />}
    </div>
  )
}
```

## When NOT to Use React Query (#20, #23)

React Query is for **client-side async state management**. It's not always the right tool:

**Don't use React Query when:**
- You use **React Server Components** (RSC) — data fetches happen on the server, no client cache needed
- Your framework handles data loading — Remix loaders, Next.js `getServerSideProps` already manage the fetch-cache-sync cycle
- You have no client-side data fetching — if all data comes from the server render, you don't need it
- You only fetch once on mount and never refetch — `useEffect` + `useState` might suffice (but you lose error handling, deduplication, and caching)

**Do use React Query when:**
- You need to **synchronize server state** with client state (the core use case)
- Multiple components read the same server data (deduplication)
- You want automatic background refetching on focus/reconnect
- You need optimistic updates with rollback
- You need offline support or pagination/infinite scroll
- You're in a **SPA** or hybrid app with client-side data fetching

```ts
// ✅ Good use case — client-side data that multiple components share
const { data: user } = useQuery({
  queryKey: ['user', 'me'],
  queryFn: fetchCurrentUser,
  staleTime: 5 * 60 * 1000,
})

// ❌ Unnecessary — if you're in RSC, just fetch directly
// app/page.tsx (Server Component)
async function Page() {
  const user = await fetchCurrentUser()  // no React Query needed
  return <Profile user={user} />
}
```

## Practical Defaults (#1)

Good starting defaults for most apps:

```ts
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,        // 1 minute — reduces refetch noise
      gcTime: 10 * 60 * 1000,      // 10 minutes — keep cache longer
      retry: 1,                     // retry once, not 3 times (default)
      refetchOnWindowFocus: true,   // keep (good default)
    },
  },
})
```

The default `staleTime: 0` is often too aggressive — it means every mount and focus triggers a refetch. Setting it to 1+ minutes is a good starting point.

## Additional References

- [Why React Query](why-react-query.md)
- [QueryClient Configuration](queryclient-config.md)
