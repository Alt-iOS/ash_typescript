<!--
SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>

SPDX-License-Identifier: MIT
-->

# Can Checks

`canActions` asks, in one request, whether the actor may run each of several
rpc actions, and runs none of them. It answers from the actions' policies, as
`Ash.can_do_all/3` does, so a page can decide which buttons to show without a
calculation per gate and without a request per action.

```typescript
import { canActions } from "./ash_rpc";

const result = await canActions({
  checks: {
    create: { action: "createTodo" },
    edit: { action: "updateTodo", identity: todoId },
    editAny: { action: "updateTodo" },
    complete: { action: "updateTodo", identity: todoId, input: { completed: true } },
    archive: { action: "destroyTodos", identity: selectedIds }
  }
});

if (result.success) {
  result.data; // { create: boolean; edit: boolean; editAny: boolean; ... }
}
```

Each check is named by the caller and names its rpc action by function name.
It takes the same `identity` the action's function takes, and a partial
`input`: only what the action's policies read matters. A `bulk?` create takes
an array of partial inputs, and a `bulk?` update or destroy an array of
identities; the check is true only when the actor may run the action on every
one.

## What an answer means

An answer is a hint for the interface. The action checks its policies again
when it runs.

- An update or destroy check with no `identity` asks about the action itself:
  a policy that needs the record, like `expr(owner_id == ^actor(:id))`,
  answers true, as some record could pass it.
- With an `identity`, the record is read and the policies checked against it,
  running the queries they need, so the answer is the action's. A record that
  doesn't exist, or that the actor can't read, answers false.
- Without a record, a policy the server can't decide without running a
  query, like a read's filter, answers true.
- The actor, tenant and context are the request's, as for `run_endpoint`.

A check whose action doesn't exist, or whose identity or input doesn't parse,
fails the whole request, with the check's name at the head of the error's
`path`:

```typescript
// { type: "action_not_found", path: ["unknown"], ... }
```

## The endpoint

`canActions` posts to `can_endpoint` (default `"/rpc/can"`), like
`run_endpoint`. The installer mounts the route and the controller action:

```elixir
def can(conn, _params), do: AshRpc.Plug.can(conn, AshTypescript.RpcProfile)
```

```elixir
post "/rpc/can", AshTypescriptRpcController, :can
```

`canActions` takes `headers`, `fetchOptions` and `customFetch` like the other
functions, and `tenant` for checks on multitenant resources. From Elixir, call
`AshRpc.can_actions(AshTypescript.RpcProfile, conn, params)`.
