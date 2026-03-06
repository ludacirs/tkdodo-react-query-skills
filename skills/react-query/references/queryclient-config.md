# QueryClient Configuration

> Based on TkDodo's blog posts: #1 Practical React Query, #15 staleTime vs gcTime

## Creating a QueryClient

The `QueryClient` is the central configuration object. Create it once and provide it to your app via `QueryClientProvider`:

```tsx
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,       // 1 minute
      gcTime: 10 * 60 * 1000,     // 10 minutes
      retry: 1,                    // retry once on failure
      refetchOnWindowFocus: true,  // default, keep enabled
    },
    mutations: {
      retry: 0,                    // don't retry mutations by default
    },
  },
})

function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <YourApp />
    </QueryClientProvider>
  )
}
```

**Important**: Create the `QueryClient` **outside** of the component (or in a `useRef`/`useState`). Creating it inside a component body means a new client on every render, destroying all cached data.

```ts
// ❌ Wrong — new client every render
function App() {
  const queryClient = new QueryClient()  // recreated each render!
  return <QueryClientProvider client={queryClient}>...</QueryClientProvider>
}

// ✅ Correct — stable reference
const queryClient = new QueryClient()
function App() {
  return <QueryClientProvider client={queryClient}>...</QueryClientProvider>
}

// ✅ Also correct — useState ensures single creation
function App() {
  const [queryClient] = useState(() => new QueryClient())
  return <QueryClientProvider client={queryClient}>...</QueryClientProvider>
}
```

## Default Options Explained

### Query Defaults

| Option | Default | Recommended | Description |
|--------|---------|-------------|-------------|
| `staleTime` | `0` | `60_000` (1 min) | How long data is fresh. `0` means immediately stale. |
| `gcTime` | `300_000` (5 min) | `600_000` (10 min) | How long unused cache persists after unmount. |
| `retry` | `3` | `1` | Number of retries on failure. |
| `retryDelay` | exponential backoff | — | Delay between retries. Default doubles each attempt. |
| `refetchOnMount` | `true` | `true` | Refetch stale queries when component mounts. |
| `refetchOnWindowFocus` | `true` | `true` | Refetch stale queries when window regains focus. |
| `refetchOnReconnect` | `true` | `true` | Refetch stale queries when network reconnects. |
| `refetchInterval` | `false` | `false` | Polling interval in ms. Set per-query, not globally. |
| `throwOnError` | `false` | per-query | Throw errors to Error Boundary instead of returning them. |

### Why Change staleTime from 0

The default `staleTime: 0` means every mount and window focus triggers a refetch. For most apps this is too aggressive:

```ts
// With staleTime: 0 (default):
// 1. User views todo list → fetch
// 2. User clicks a todo → navigates to detail → fetch list again on return
// 3. User switches to Slack and back → fetch again
// That's 3 fetches in seconds for data that hasn't changed.

// With staleTime: 60_000:
// 1. User views todo list → fetch
// 2. User clicks a todo → navigates back → data still fresh, no fetch
// 3. User switches to Slack and back within 1 min → no fetch
// Only refetches after 1 minute has passed.
```

### gcTime vs staleTime Interaction

These two options work together but control different lifecycle phases:

```
Component mounts → fetch → data cached
                          │
                          ├── staleTime active (data is "fresh")
                          │   No refetch on mount/focus/reconnect
                          │
                          ├── staleTime expires (data is "stale")
                          │   Refetch triggers now cause background refetch
                          │
Component unmounts ────────┤
                          │
                          ├── gcTime countdown starts
                          │   Cache still available if component remounts
                          │
                          ├── gcTime expires
                          │   Cache entry deleted entirely
                          │
                          └── (or component remounts before gcTime)
                              Cache hit! Show cached data, refetch if stale
```

**Key rule**: `staleTime` should always be less than `gcTime`. If `staleTime > gcTime`, cached data would be garbage collected before it's ever considered stale — defeating the purpose.

```ts
// ✅ Correct relationship
{
  staleTime: 60 * 1000,       // 1 min fresh
  gcTime: 10 * 60 * 1000,     // 10 min in cache
}

// ❌ Nonsensical — data deleted before it goes stale
{
  staleTime: 10 * 60 * 1000,  // 10 min fresh
  gcTime: 60 * 1000,          // 1 min in cache — deleted before staleTime matters
}
```

## Per-Query Overrides

Global defaults apply to all queries. Override per-query when needed:

```ts
// Uses global defaults
const todos = useQuery({
  queryKey: ['todos'],
  queryFn: fetchTodos,
})

// Overrides staleTime for this specific query
const config = useQuery({
  queryKey: ['app-config'],
  queryFn: fetchConfig,
  staleTime: Infinity,         // never stale — only refetch on manual invalidation
  gcTime: Infinity,            // never garbage collect
})

// Polling for real-time data
const notifications = useQuery({
  queryKey: ['notifications'],
  queryFn: fetchNotifications,
  refetchInterval: 30_000,     // poll every 30 seconds
  staleTime: 0,                // always stale so interval always refetches
})
```

## Retry Configuration

React Query retries failed queries with exponential backoff by default:

```ts
// Default retry behavior: 3 retries with exponential backoff
// Attempt 1: immediate
// Attempt 2: ~1000ms delay
// Attempt 3: ~2000ms delay
// Attempt 4: ~4000ms delay (if retry were 4)

// Recommended: reduce retries for faster failure feedback
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: 1,  // one retry, then show error
    },
  },
})

// Per-query: disable retries for user-facing instant feedback
const search = useQuery({
  queryKey: ['search', query],
  queryFn: () => searchAPI(query),
  retry: false,  // fail immediately — user will adjust search term
})

// Custom retry logic
const critical = useQuery({
  queryKey: ['payment-status', id],
  queryFn: () => checkPayment(id),
  retry: (failureCount, error) => {
    if (error.status === 404) return false  // don't retry 404s
    return failureCount < 5                 // retry up to 5 times for other errors
  },
})
```

## Error Handling with throwOnError

By default, errors are returned as state (`isError`, `error`). Use `throwOnError` to propagate errors to the nearest Error Boundary:

```tsx
// Per-query: throw to Error Boundary
const todos = useQuery({
  queryKey: ['todos'],
  queryFn: fetchTodos,
  throwOnError: true,
})

// Conditional: only throw on certain errors
const data = useQuery({
  queryKey: ['data'],
  queryFn: fetchData,
  throwOnError: (error) => error.status >= 500,  // only throw on server errors
})
```

## v4 to v5 Migration Notes

Key configuration changes in v5:

```ts
// ❌ v4 API — do NOT use
const client = new QueryClient({
  defaultOptions: {
    queries: {
      cacheTime: 5 * 60 * 1000,    // renamed
      useErrorBoundary: true,        // renamed
    },
  },
})

// ✅ v5 API — correct
const client = new QueryClient({
  defaultOptions: {
    queries: {
      gcTime: 5 * 60 * 1000,        // was cacheTime
      throwOnError: true,            // was useErrorBoundary
    },
  },
})
```

## Recommended Starter Configuration

A production-ready starting point:

```ts
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,          // 1 min — reduces refetch noise
      gcTime: 10 * 60 * 1000,        // 10 min — generous cache retention
      retry: 1,                       // fail faster than default (3)
      refetchOnWindowFocus: true,     // keep — good UX default
      refetchOnReconnect: true,       // keep — good UX default
      refetchOnMount: true,           // keep — ensures fresh data on navigate
    },
    mutations: {
      retry: 0,                       // mutations should not auto-retry
    },
  },
})
```

Adjust `staleTime` based on your data's update frequency:
- **Real-time data** (chat, stock prices): `staleTime: 0` + `refetchInterval`
- **User-driven data** (todos, profiles): `staleTime: 60_000` (1 min)
- **Semi-static data** (app config, feature flags): `staleTime: 300_000` (5 min)
- **Static data** (countries list, translations): `staleTime: Infinity`
