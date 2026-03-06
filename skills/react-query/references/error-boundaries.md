# Error Boundaries with React Query v5

> Deep dive into integrating React Error Boundaries with React Query for declarative error handling.

## Why Error Boundaries for Query Errors?

Error Boundaries let you handle query errors the same way React handles render errors — declaratively in the component tree. Instead of checking `error` state in every component, you wrap sections of UI and let errors bubble up.

## Enabling `throwOnError`

By default, React Query catches errors internally. To propagate them to Error Boundaries, enable `throwOnError`:

```tsx
// Per-query
const { data } = useQuery({
  queryKey: ['todo', id],
  queryFn: () => fetchTodo(id),
  throwOnError: true,
})

// Globally via defaults
const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      throwOnError: true,
    },
  },
})
```

### Conditional `throwOnError`

You can pass a function to selectively throw based on the error:

```tsx
useQuery({
  queryKey: ['todo', id],
  queryFn: () => fetchTodo(id),
  throwOnError: (error) => error.status >= 500,
})
```

This lets you handle 4xx errors inline (e.g. "not found" messages) while sending 5xx errors to the boundary.

## Basic Error Boundary Setup

```tsx
import { ErrorBoundary } from 'react-error-boundary'

function App() {
  return (
    <ErrorBoundary fallback={<div>Something went wrong</div>}>
      <TodoList />
    </ErrorBoundary>
  )
}
```

## QueryErrorResetBoundary

When a query error is caught by an Error Boundary, the query stays in an error state. If the user clicks "Retry", the boundary resets but the query won't refetch automatically. `QueryErrorResetBoundary` solves this by resetting the query error state when the boundary resets.

```tsx
import { QueryErrorResetBoundary } from '@tanstack/react-query'
import { ErrorBoundary } from 'react-error-boundary'

function TodoSection() {
  return (
    <QueryErrorResetBoundary>
      {({ reset }) => (
        <ErrorBoundary
          onReset={reset}
          fallbackRender={({ resetErrorBoundary }) => (
            <div>
              <p>Something went wrong.</p>
              <button onClick={resetErrorBoundary}>Try again</button>
            </div>
          )}
        >
          <TodoList />
        </ErrorBoundary>
      )}
    </QueryErrorResetBoundary>
  )
}
```

### How It Works

1. Query fails → `throwOnError` throws the error → Error Boundary catches it
2. User clicks "Try again" → `resetErrorBoundary` is called
3. `onReset` calls `reset` from `QueryErrorResetBoundary`
4. This resets the query's internal error state
5. Error Boundary re-renders children → query refetches

## Nested Boundaries for Granular Recovery

Place boundaries around independent sections so one failure doesn't take down the whole page:

```tsx
function Dashboard() {
  return (
    <div>
      <QueryErrorResetBoundary>
        {({ reset }) => (
          <ErrorBoundary onReset={reset} fallbackRender={RetryFallback}>
            <UserProfile />
          </ErrorBoundary>
        )}
      </QueryErrorResetBoundary>

      <QueryErrorResetBoundary>
        {({ reset }) => (
          <ErrorBoundary onReset={reset} fallbackRender={RetryFallback}>
            <RecentActivity />
          </ErrorBoundary>
        )}
      </QueryErrorResetBoundary>
    </div>
  )
}

function RetryFallback({ resetErrorBoundary }: { resetErrorBoundary: () => void }) {
  return (
    <div>
      <p>Failed to load this section.</p>
      <button onClick={resetErrorBoundary}>Retry</button>
    </div>
  )
}
```

## Combining with Suspense

`throwOnError` works alongside `suspense` (via `useSuspenseQuery`). A common pattern:

```tsx
<QueryErrorResetBoundary>
  {({ reset }) => (
    <ErrorBoundary onReset={reset} fallbackRender={RetryFallback}>
      <Suspense fallback={<Spinner />}>
        <TodoList />
      </Suspense>
    </ErrorBoundary>
  )}
</QueryErrorResetBoundary>
```

With `useSuspenseQuery`, you get:
- Loading → Suspense fallback
- Error → Error Boundary fallback with retry
- Success → rendered data (no `undefined` checks needed)

## Mutations and Error Boundaries

For mutations, `throwOnError` works the same way:

```tsx
const mutation = useMutation({
  mutationFn: createTodo,
  throwOnError: true,
})
```

However, mutations are typically handled inline since the user triggered the action and expects feedback at the call site. Reserve Error Boundaries for unexpected or unrecoverable mutation errors.

## Key Takeaways

- Use `throwOnError: true` to propagate query errors to Error Boundaries
- Always pair with `QueryErrorResetBoundary` for retry functionality
- Use conditional `throwOnError` to selectively escalate (e.g. only 5xx errors)
- Nest boundaries for granular failure isolation
- Combine with `useSuspenseQuery` for the cleanest data-fetching pattern
