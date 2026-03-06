# React Query v5 — Mutations & Cache

> Based on TkDodo's series: #11, #12, #25, #29

## Error Handling — Three Approaches (#11)

**1. Inline in component** — simplest, component-level
```tsx
const { data, error } = useQuery(todoOptions())
if (error) return <ErrorMessage error={error} />
```

**2. Error Boundaries** — catches render errors AND query errors when `throwOnError: true`
```tsx
// Enable per query or globally
useQuery({ ...todoOptions(), throwOnError: true })

// In component tree
<ErrorBoundary fallback={<Error />}>
  <TodoList />
</ErrorBoundary>
```

**3. Global `onError` on QueryCache** — for toast notifications etc.
```ts
const queryClient = new QueryClient({
  queryCache: new QueryCache({
    onError: (error, query) => {
      if (query.state.data !== undefined) {
        // Only show toast for background refetch errors (not first load)
        toast.error(`Background update failed: ${error.message}`)
      }
    },
  }),
})
```

> Note: `onError` on `useQuery` itself was removed in v5. Use QueryCache callback or `useEffect`.

## Mutations — mutate vs mutateAsync (#12)

```tsx
const mutation = useMutation({
  mutationFn: (newTodo: NewTodo) => createTodo(newTodo),
  onSuccess: () => queryClient.invalidateQueries({ queryKey: todoQueries.lists() }),
})

// mutate — fire and forget, errors handled internally
mutation.mutate(newTodo)

// mutateAsync — returns Promise, YOU handle errors
try {
  await mutation.mutateAsync(newTodo)
  navigate('/todos')
} catch (e) {
  // must catch or you get unhandled rejection
}
```

Use `mutate` by default. Use `mutateAsync` only when you need the Promise (e.g. concurrent mutations, dependent mutations).

## Automatic Invalidation after Mutations (#25)

Instead of manually calling `invalidateQueries` in every `onSuccess`, set up a global mutation cache listener:

```ts
const queryClient = new QueryClient()

queryClient.getMutationCache().subscribe(({ mutation }) => {
  if (mutation?.state.status === 'success') {
    // Invalidate based on mutation's meta
    if (mutation.options.meta?.invalidates) {
      mutation.options.meta.invalidates.forEach((queryKey) => {
        queryClient.invalidateQueries({ queryKey })
      })
    }
  }
})
```

Then declare what to invalidate in mutation meta:
```ts
useMutation({
  mutationFn: createTodo,
  meta: { invalidates: [todoQueries.lists()] },
})
```

## Concurrent Optimistic Updates (#29)

Standard optimistic update can clobber concurrent mutations. Safe pattern:

```ts
const updateTodo = useMutation({
  mutationFn: updateTodoApi,
  onMutate: async (updated) => {
    await queryClient.cancelQueries({ queryKey: todoQueries.detail(updated.id).queryKey })
    const snapshot = queryClient.getQueryData(todoQueries.detail(updated.id).queryKey)
    queryClient.setQueryData(todoQueries.detail(updated.id).queryKey, updated)
    return { snapshot }
  },
  onError: (_err, updated, ctx) => {
    queryClient.setQueryData(todoQueries.detail(updated.id).queryKey, ctx?.snapshot)
  },
  onSettled: (_data, _err, updated) => {
    // Always resync — this handles concurrent mutation race conditions
    queryClient.invalidateQueries({ queryKey: todoQueries.detail(updated.id).queryKey })
  },
})
```

Key: **always call `invalidateQueries` in `onSettled`**, not just in `onSuccess`. `onSettled` fires regardless of success/error and ensures the server state wins after all concurrent mutations resolve.

## Additional References

- [Error Boundaries with React Query](error-boundaries.md)
- [Optimistic Update Patterns](optimistic-patterns.md)
