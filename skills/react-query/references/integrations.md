# React Query v5 — Integrations

> Based on TkDodo's series: #5, #7, #14, #16

## Testing React Query (#5)

**Core principle**: test the behavior, not the implementation. Don't mock `useQuery`. Render the real component with a real `QueryClient` and mock the network (with MSW or similar).

```tsx
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { render } from '@testing-library/react'

function createTestQueryClient() {
  return new QueryClient({
    defaultOptions: {
      queries: {
        retry: false,     // don't retry in tests — fail fast
        gcTime: Infinity, // don't garbage collect during test
      },
    },
  })
}

function renderWithClient(ui: React.ReactElement) {
  const client = createTestQueryClient()
  return render(
    <QueryClientProvider client={client}>{ui}</QueryClientProvider>
  )
}
```

**Key test setup**:
- `retry: false` — prevents 3x retry delays making tests slow
- Fresh `QueryClient` per test — prevents cache leaking between tests
- Mock at the network layer (MSW) not at the hook layer

## WebSockets & Real-Time (#7)

Two strategies for WebSocket integration:

**Strategy 1: Invalidate on WebSocket event** — simplest, let React Query refetch
```ts
useEffect(() => {
  const ws = new WebSocket('wss://api.example.com/ws')
  ws.onmessage = (event) => {
    const { type, id } = JSON.parse(event.data)
    if (type === 'todo-updated') {
      queryClient.invalidateQueries({ queryKey: todoQueries.detail(id).queryKey })
    }
  }
  return () => ws.close()
}, [queryClient])
```

**Strategy 2: Push full data via setQueryData** — avoids extra round-trip
```ts
ws.onmessage = (event) => {
  const todo: Todo = JSON.parse(event.data)
  queryClient.setQueryData(todoQueries.detail(todo.id).queryKey, todo)
}
```

Use Strategy 1 when the WebSocket only sends notifications (not full data). Use Strategy 2 when the server pushes complete updated objects.

## Forms + React Query (#14)

The key principle: **don't put React Query data into `useState`**. This creates a stale local copy.

```tsx
// ❌ Stale local copy — won't update if background refetch changes data
const { data } = useQuery(userOptions(id))
const [name, setName] = useState(data?.name)

// ❌ Empty deps — effect runs once on mount when data is still undefined
const { data } = useQuery(userOptions(id))
const [name, setName] = useState('')
useEffect(() => {
  if (data?.name) setName(data.name)
}, []) // never re-runs after data arrives on cold cache

// ✅ Initialize once after data arrives
const { data } = useQuery(userOptions(id))
const [name, setName] = useState('')
const initialized = useRef(false)
useEffect(() => {
  if (data?.name && !initialized.current) {
    setName(data.name)
    initialized.current = true
  }
}, [data])
```

**Better: React Hook Form with `defaultValues` + `reset`**
```tsx
const { data } = useQuery(userOptions(id))

const form = useForm({ defaultValues: { name: '' } })

// Reset form once when server data first loads
const initialized = useRef(false)
useEffect(() => {
  if (data && !initialized.current) {
    form.reset({ name: data.name })
    initialized.current = true
  }
}, [data, form])

// ⚠️ Avoid the `values` option — it resyncs reactively on every background
// refetch and overwrites user edits in progress
```

For form submit → mutation → optimistic feedback:
```tsx
const mutation = useMutation({
  mutationFn: updateUser,
  onSuccess: () => queryClient.invalidateQueries({ queryKey: userOptions(id).queryKey }),
})

// RHF handles isPending state via mutation.isPending
```

## React Router Integration (#16)

Use React Router loaders to prefetch data before components render:

```ts
// router.ts
const router = createBrowserRouter([
  {
    path: '/todos/:id',
    loader: async ({ params }) => {
      // Prefetch — if already cached and fresh, this is a no-op
      await queryClient.ensureQueryData(todoQueries.detail(params.id!))
      return null  // React Query manages the actual data
    },
    element: <TodoDetail />,
  },
])
```

```tsx
// TodoDetail.tsx — use useSuspenseQuery for guaranteed data
function TodoDetail() {
  const { id } = useParams()
  // data is always defined with useSuspenseQuery (no undefined check needed)
  const { data } = useSuspenseQuery(todoQueries.detail(id!))
  return <div>{data.title}</div>
}
```

`ensureQueryData` = `prefetchQuery` but also returns data if available. The component uses `useSuspenseQuery` so `data` is guaranteed defined — the loader ensures the cache is warm so Suspense never triggers a fallback on first render.
