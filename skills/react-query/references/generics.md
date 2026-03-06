# useQuery Generics Deep Dive

`useQuery` has four generic type parameters:

```ts
useQuery<TQueryFnData, TError, TData, TQueryKey>
```

| Generic | Default | Purpose |
|---------|---------|---------|
| `TQueryFnData` | `unknown` | Return type of `queryFn` |
| `TError` | `DefaultError` | Error type thrown by `queryFn` |
| `TData` | `TQueryFnData` | Type of `data` returned to the component |
| `TQueryKey` | `QueryKey` | Type of the `queryKey` tuple |

## Why You Should Almost Never Pass Them Manually

When you annotate `queryFn`'s return type, TypeScript infers all four generics automatically:

```ts
// ✅ TQueryFnData = User, TError = DefaultError, TData = User, TQueryKey inferred
const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: (): Promise<User> => fetchUser(id),
})
// data: User | undefined  ✅
```

Manually supplying generics is fragile — if you pass fewer than all four, the remaining ones fall back to defaults rather than being inferred:

```ts
// ❌ Only TQueryFnData supplied — TData defaults to User, NOT inferred from select
const { data } = useQuery<User>({
  queryKey: ['user', id],
  queryFn: () => fetchUser(id),
  select: (user) => user.name,  // data is still User, not string!
})
```

## How TData Differs from TQueryFnData

`TData` exists because of `select`. Without `select`, `TData = TQueryFnData`. With `select`, `TData` is the return type of the selector:

```ts
const { data } = useQuery({
  queryKey: ['users'],
  queryFn: (): Promise<User[]> => fetchUsers(),
  select: (users) => users.map((u) => u.name),
})
// TQueryFnData = User[], TData = string[]
// data: string[] | undefined  ✅
```

This only works when inference drives the generics. Manually passing `<User[]>` breaks `TData` inference.

## When Inference Fails

### 1. Untyped fetch wrappers

If your `queryFn` returns `Promise<any>` or `Promise<unknown>`, inference has nothing to work with:

```ts
// ❌ axios.get without a generic returns AxiosResponse<any>
const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: () => axios.get(`/users/${id}`),
})
// data: AxiosResponse<any> | undefined — not useful

// ✅ Fix: type the fetch layer, not useQuery
const fetchUser = (id: number): Promise<User> =>
  axios.get<User>(`/users/${id}`).then((res) => res.data)

const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: () => fetchUser(id),
})
// data: User | undefined  ✅
```

### 2. Inline arrow without explicit return type

When the return type can't be inferred (e.g., complex transformations), annotate the function — not the generic:

```ts
// ✅ Annotate the queryFn return, not useQuery generics
const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: async (): Promise<User> => {
    const res = await fetch(`/users/${id}`)
    return res.json()  // json() returns Promise<any>
  },
})
```

### 3. Conditional queryFn with `enabled`

```ts
// ✅ Use skipToken instead of enabled — gives correct types
import { skipToken } from '@tanstack/react-query'

const { data } = useQuery({
  queryKey: ['user', id],
  queryFn: id ? () => fetchUser(id) : skipToken,
})
```

## TQueryKey — Narrowing the Key Type

`TQueryKey` constrains the `queryKey` to a specific tuple. This is mostly useful inside `queryOptions`:

```ts
import { queryOptions } from '@tanstack/react-query'

function userOptions(id: number) {
  return queryOptions({
    queryKey: ['user', id] as const,  // TQueryKey = readonly ['user', number]
    queryFn: () => fetchUser(id),
  })
}

// queryClient.getQueryData knows the return type
const user = queryClient.getQueryData(userOptions(1).queryKey)
// user: User | undefined  ✅
```

Without `as const`, the key type widens to `(string | number)[]` and loses the tag.

## TError — Custom Error Narrowing

Rather than passing `TError` per-query, register a global default:

```ts
// types/react-query.d.ts
import '@tanstack/react-query'

declare module '@tanstack/react-query' {
  interface Register {
    defaultError: ApiError
  }
}
```

For a one-off override, type the `queryFn` throw:

```ts
const { error } = useQuery({
  queryKey: ['user', id],
  queryFn: async (): Promise<User> => {
    const res = await fetch(`/users/${id}`)
    if (!res.ok) throw new ApiError(res.status)  // TS narrows error to ApiError
    return res.json()
  },
})
// error: ApiError | null  ✅ (if global default is registered)
```

## Summary of Best Practices

1. **Never pass generics manually** — type your `queryFn` return instead
2. **Use `queryOptions`** — it infers all four generics and tags the key
3. **Type the fetch layer** — ensure API functions return `Promise<T>`, not `Promise<any>`
4. **Use `as const`** on query keys for narrow tuple types
5. **Register a global error type** instead of per-query `TError`
6. **Use `skipToken`** instead of `enabled` for conditional queries with correct types
