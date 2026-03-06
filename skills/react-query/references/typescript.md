# React Query v5 — TypeScript

> Based on TkDodo's series: #6, #19, #31

## Let Inference Do the Work

The key insight: **never manually annotate generics on `useQuery`**. Let TypeScript infer from `queryFn`.

```ts
// ✅ Return type of queryFn drives everything — data: User | undefined
const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: (): Promise<User> => fetchUser(id),
})

// ❌ Manual generic — causes problems with select, placeholderData, etc.
const { data } = useQuery<User>({
  queryKey: ['user', id],
  queryFn: () => fetchUser(id),
})
```

## The queryOptions API — Best Abstraction (#31)

Never create `useQuery` wrapper hooks. They break `useSuspenseQuery`, `useQueries`, prefetching, and route loaders. Instead use `queryOptions`:

```ts
import { queryOptions } from '@tanstack/react-query'

// Define once
function invoiceOptions(id: number) {
  return queryOptions({
    queryKey: ['invoice', id],
    queryFn: () => fetchInvoice(id),
  })
}

// Use anywhere — same type inference, works with all hooks
const { data } = useQuery(invoiceOptions(1))
const { data } = useSuspenseQuery(invoiceOptions(2))
await queryClient.prefetchQuery(invoiceOptions(3))

// Compose at call site — no need to make options configurable
const { data } = useQuery({
  ...invoiceOptions(1),
  select: (inv) => inv.createdAt,  // ✅ still fully typed
  staleTime: Infinity,
})
```

`queryOptions` is literally a passthrough at runtime (`function queryOptions(o) { return o }`), but it tags the `queryKey` with type information so `queryClient.getQueryData` is also type-safe.

## Why Custom Hook Abstractions Break Down (#31)

```ts
// ❌ Custom hook — 3 problems:
function useInvoice(id: number, options?: Partial<UseQueryOptions<Invoice>>) {
  return useQuery({ queryKey: ['invoice', id], queryFn: ..., ...options })
}
// Problem 1: Can't use in route loaders, event handlers, server
// Problem 2: select option loses type inference (data becomes unknown)
// Problem 3: Can't use with useSuspenseQuery or useQueries
```

## Type-Safe Query Keys with dataTagSymbol (#19)

`queryOptions` tags the query key so `getQueryData` knows the return type:

```ts
const userOpts = queryOptions({
  queryKey: ['user', id] as const,
  queryFn: () => fetchUser(id),
})

// data is User | undefined — no cast needed
const data = queryClient.getQueryData(userOpts.queryKey)
```

Without `queryOptions`, `getQueryData` returns `unknown`.

## Handling Errors — Register a Global Error Type

By default, `error` in `useQuery` is `Error | null`. In v5, you can register a global error type:

```ts
// In a .d.ts file or types/react-query.d.ts
import '@tanstack/react-query'

declare module '@tanstack/react-query' {
  interface Register {
    defaultError: ApiError  // your custom error type
  }
}
```

Now `error` everywhere in your app is `ApiError | null`.

## Additional References

- [Generics Deep Dive](generics.md)
