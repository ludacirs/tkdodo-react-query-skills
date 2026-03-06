# Structural Sharing in React Query

> Based on TkDodo's blog post #2 and #3, plus React Query internals

## What Is Structural Sharing?

Structural sharing is a technique where React Query compares freshly fetched data with the previously cached data and **reuses unchanged parts by reference**. Only the portions of the data tree that actually changed get new references — everything else keeps the same identity.

This means that after a background refetch, if only one item in a list of 100 changed, the array is new but the 99 unchanged items retain their original references. Components using `select` or referential checks on individual items avoid unnecessary re-renders.

```ts
// Conceptual illustration of what structural sharing does:
const oldData = [{ id: 1, title: 'A' }, { id: 2, title: 'B' }]
const newData = [{ id: 1, title: 'A' }, { id: 2, title: 'B-updated' }]

const result = structuralSharing(oldData, newData)
// result[0] === oldData[0]  → true  (same reference, unchanged)
// result[1] === oldData[1]  → false (new reference, title changed)
// result === oldData         → false (array is new because a child changed)
```

## How It Works Internally

React Query's `replaceEqualDeep` function walks both the old and new data trees recursively:

1. **Primitive values** — compared with `===`. If equal, the old value is returned.
2. **Arrays** — element-by-element deep comparison. If all elements are deeply equal, the original array reference is returned. If some elements changed, a new array is created but unchanged elements keep their old references.
3. **Plain objects** — key-by-key deep comparison. Same logic: unchanged nested objects retain their references, changed ones get new references.
4. **Top-level identity** — if the entire tree is deeply equal, the original root reference is returned, so `oldData === result` and React sees no state change at all.

```ts
// Simplified version of the algorithm
function replaceEqualDeep(oldData, newData) {
  if (oldData === newData) return oldData

  if (isPlainObject(oldData) && isPlainObject(newData)) {
    const result = {}
    let hasChanged = false
    for (const key of [...Object.keys(oldData), ...Object.keys(newData)]) {
      result[key] = replaceEqualDeep(oldData[key], newData[key])
      if (result[key] !== oldData[key]) hasChanged = true
    }
    return hasChanged ? result : oldData
  }

  if (Array.isArray(oldData) && Array.isArray(newData)) {
    const result = newData.map((item, i) => replaceEqualDeep(oldData[i], item))
    const same = result.length === oldData.length &&
                 result.every((item, i) => item === oldData[i])
    return same ? oldData : result
  }

  return newData
}
```

## The JSON-Compatible Constraint

Structural sharing relies on `JSON.parse(JSON.stringify(...))` style traversal — it only understands **JSON-compatible values**:

- **Supported:** strings, numbers, booleans, `null`, plain objects `{}`, arrays `[]`
- **Not supported:** `Date`, `Map`, `Set`, `RegExp`, class instances, `undefined` as object values, `BigInt`, `Symbol`, functions

If your `queryFn` returns non-JSON types, structural sharing cannot compare them meaningfully — they are always treated as changed, producing new references on every refetch even when the underlying data hasn't changed. This defeats the render optimization that structural sharing provides:

```ts
// ❌ Date instances — always treated as changed, new reference every refetch
queryFn: async () => {
  const data = await fetchEvents()
  return data.map(e => ({
    ...e,
    startDate: new Date(e.start), // Date instance — not JSON-comparable
  }))
}
// Structural sharing can't deeply compare Date objects,
// so startDate always gets a new reference

// ❌ Maps and Sets — not JSON-compatible, always treated as changed
queryFn: async () => ({
  items: new Map([['a', 1]]),  // not comparable by structural sharing
  tags: new Set(['x', 'y']),   // not comparable by structural sharing
})
```

## The `structuralSharing: false` Escape Hatch

When your data contains non-JSON types, disable structural sharing for that query:

```ts
const { data } = useQuery({
  queryKey: ['events'],
  queryFn: fetchEvents, // returns objects with Date instances
  structuralSharing: false,
})
```

With `structuralSharing: false`:
- Every successful fetch produces a **new reference** for the entire data tree
- Components will re-render on every refetch even if the data is deeply equal
- Non-JSON types like `Date`, `Map`, `Set` are preserved as-is

### When to Disable

| Scenario | Keep enabled | Disable |
|---|---|---|
| Plain JSON API responses | ✅ | |
| Data with `Date` instances | | ✅ |
| Data with `Map` / `Set` | | ✅ |
| Class instances from ORM | | ✅ |
| GraphQL normalized caches | Depends | Depends |
| Large lists of primitives | ✅ | |

## Custom Structural Sharing Function

Since React Query v5, you can supply a **custom** structural sharing function instead of a boolean:

```ts
import { replaceEqualDeep } from '@tanstack/react-query'

const { data } = useQuery({
  queryKey: ['events'],
  queryFn: fetchEvents,
  structuralSharing: (oldData, newData) => {
    // Apply default structural sharing first
    const shared = replaceEqualDeep(oldData, newData)
    // Then restore Date instances or do custom comparison
    return restoreDates(shared)
  },
})
```

This gives you the best of both worlds — reference stability for JSON-compatible parts and correct handling for special types.

## Structural Sharing and `select`

Structural sharing is applied **twice** when you use `select`:

1. **On the raw query data** — comparing the new fetch result with the cached data
2. **On the select result** — comparing the new transformed result with the previous one

This double application is why `select` is so effective for render optimization:

```ts
const { data: doneCount } = useQuery({
  ...todoOptions(),
  select: (todos) => todos.filter(t => t.done).length,
})
// Even if the raw todo list gets a new reference,
// if the count of done todos hasn't changed, the component won't re-render
```

## Performance Implications

- **Memory:** structural sharing reuses existing object references, reducing garbage collection pressure
- **CPU:** the deep comparison adds a small cost per fetch — negligible for typical API payloads but potentially noticeable for very large data trees (10,000+ nodes)
- **Renders:** the primary benefit — unchanged data means unchanged references means skipped re-renders

For extremely large datasets where the comparison cost outweighs the render savings, consider disabling structural sharing and using `select` to narrow the subscription instead.
