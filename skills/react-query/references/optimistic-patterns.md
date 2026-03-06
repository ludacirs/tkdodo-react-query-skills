# Optimistic Update Patterns in React Query v5

> Patterns for implementing optimistic updates safely, including handling concurrent mutations and rollback strategies.

## The Basic Optimistic Update Pattern

The standard pattern uses `onMutate` to optimistically update the cache before the server responds:

```ts
const updateTodo = useMutation({
  mutationFn: (updated: Todo) => api.updateTodo(updated),
  onMutate: async (updated) => {
    // 1. Cancel outgoing refetches so they don't overwrite our optimistic update
    await queryClient.cancelQueries({ queryKey: ['todos', updated.id] })

    // 2. Snapshot the previous value for rollback
    const snapshot = queryClient.getQueryData(['todos', updated.id])

    // 3. Optimistically update the cache
    queryClient.setQueryData(['todos', updated.id], updated)

    // 4. Return snapshot in context for rollback
    return { snapshot }
  },
  onError: (_err, updated, context) => {
    // 5. Rollback on error
    if (context?.snapshot) {
      queryClient.setQueryData(['todos', updated.id], context.snapshot)
    }
  },
  onSettled: (_data, _err, updated) => {
    // 6. Always refetch to ensure server state wins
    queryClient.invalidateQueries({ queryKey: ['todos', updated.id] })
  },
})
```

### Why Each Step Matters

- **`cancelQueries`** — Prevents in-flight refetches from overwriting the optimistic value
- **Snapshot** — Stores the pre-mutation state so we can rollback on error
- **`setQueryData`** — Immediately updates the cache for instant UI feedback
- **`onError` rollback** — Restores previous state if the mutation fails
- **`onSettled` invalidation** — Resyncs with the server regardless of outcome

## Concurrent Mutations Problem

When multiple mutations fire concurrently against the same data, naive optimistic updates can lose changes:

1. User toggles Todo A "done" → optimistic update applies
2. User toggles Todo B "done" → optimistic update applies, snapshot captured AFTER step 1
3. Mutation 1 fails → rollback restores snapshot from step 1, which LOSES the Todo B change

## Safe Concurrent Optimistic Updates

### Pattern: Operate on Lists

When updating items in a list, use functional updates to avoid overwriting concurrent changes:

```ts
const toggleTodo = useMutation({
  mutationFn: (todoId: string) => api.toggleTodo(todoId),
  onMutate: async (todoId) => {
    await queryClient.cancelQueries({ queryKey: ['todos'] })

    const previousTodos = queryClient.getQueryData<Todo[]>(['todos'])

    // Functional update — operates on current cache, not a stale snapshot
    queryClient.setQueryData<Todo[]>(['todos'], (old) =>
      old?.map((todo) =>
        todo.id === todoId ? { ...todo, done: !todo.done } : todo
      )
    )

    return { previousTodos }
  },
  onError: (_err, _todoId, context) => {
    queryClient.setQueryData(['todos'], context?.previousTodos)
  },
  onSettled: () => {
    queryClient.invalidateQueries({ queryKey: ['todos'] })
  },
})
```

### Pattern: Per-Item Detail Queries

For detail queries, each mutation operates on its own query key, so concurrency is naturally isolated:

```ts
const updateTodo = useMutation({
  mutationFn: (updated: Todo) => api.updateTodo(updated),
  onMutate: async (updated) => {
    const queryKey = ['todos', updated.id]
    await queryClient.cancelQueries({ queryKey })
    const snapshot = queryClient.getQueryData<Todo>(queryKey)
    queryClient.setQueryData(queryKey, updated)
    return { snapshot, queryKey }
  },
  onError: (_err, _updated, context) => {
    if (context) {
      queryClient.setQueryData(context.queryKey, context.snapshot)
    }
  },
  onSettled: (_data, _err, updated) => {
    queryClient.invalidateQueries({ queryKey: ['todos', updated.id] })
  },
})
```

## `onSettled` vs `onSuccess` for Invalidation

Always use `onSettled` for invalidation, not `onSuccess`:

```ts
// ❌ Bad — won't invalidate on error, leaving stale optimistic data
onSuccess: () => {
  queryClient.invalidateQueries({ queryKey: ['todos'] })
}

// ✅ Good — always resyncs with server
onSettled: () => {
  queryClient.invalidateQueries({ queryKey: ['todos'] })
}
```

`onSettled` fires after both success AND error. After an error + rollback, the invalidation ensures the cache is fully in sync with the server.

## Optimistic Updates on Create (Adding Items)

For creating new items, generate a temporary ID for the optimistic entry:

```ts
const createTodo = useMutation({
  mutationFn: (newTodo: NewTodo) => api.createTodo(newTodo),
  onMutate: async (newTodo) => {
    await queryClient.cancelQueries({ queryKey: ['todos'] })
    const previousTodos = queryClient.getQueryData<Todo[]>(['todos'])

    const optimisticTodo: Todo = {
      ...newTodo,
      id: `temp-${Date.now()}`,
      createdAt: new Date().toISOString(),
    }

    queryClient.setQueryData<Todo[]>(['todos'], (old) => [
      ...(old ?? []),
      optimisticTodo,
    ])

    return { previousTodos }
  },
  onError: (_err, _newTodo, context) => {
    queryClient.setQueryData(['todos'], context?.previousTodos)
  },
  onSettled: () => {
    queryClient.invalidateQueries({ queryKey: ['todos'] })
  },
})
```

The `onSettled` invalidation replaces the temporary entry with the real server-created item.

## Optimistic Updates on Delete

```ts
const deleteTodo = useMutation({
  mutationFn: (todoId: string) => api.deleteTodo(todoId),
  onMutate: async (todoId) => {
    await queryClient.cancelQueries({ queryKey: ['todos'] })
    const previousTodos = queryClient.getQueryData<Todo[]>(['todos'])

    queryClient.setQueryData<Todo[]>(['todos'], (old) =>
      old?.filter((todo) => todo.id !== todoId)
    )

    return { previousTodos }
  },
  onError: (_err, _todoId, context) => {
    queryClient.setQueryData(['todos'], context?.previousTodos)
  },
  onSettled: () => {
    queryClient.invalidateQueries({ queryKey: ['todos'] })
  },
})
```

## When to Use Optimistic Updates

Use optimistic updates when:
- The mutation is very likely to succeed (e.g. toggling a boolean, updating text)
- Instant UI feedback significantly improves UX
- The data shape is predictable (you know what the server will return)

Skip optimistic updates when:
- The mutation has complex server-side validation
- The server transforms the data in unpredictable ways
- The mutation rarely succeeds (e.g. payment processing)
- Simple loading states provide adequate UX

## Key Takeaways

- Always cancel outgoing queries in `onMutate` before setting optimistic data
- Always snapshot previous data for rollback in `onError`
- Always invalidate in `onSettled`, never just `onSuccess`
- For concurrent mutations on lists, use functional `setQueryData` updates
- For concurrent mutations on detail queries, per-item keys provide natural isolation
- Generate temporary IDs for optimistic creates; `onSettled` invalidation replaces them
