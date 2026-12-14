// SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
//
// SPDX-License-Identifier: MIT

// A `canActions` check names an rpc action by function name and takes only
// that action's identity and inputs; `data` has only the names asked.

import { canActions } from "../generated";

const todoId = "123e4567-e89b-12d3-a456-426614174000";

export const unknownAction = await canActions({
  // @ts-expect-error - the action is an rpc function name
  checks: { x: { action: "noSuchAction" } },
});

export const unknownInput = await canActions({
  // @ts-expect-error - the input takes only the action's inputs
  checks: { x: { action: "createTodo", input: { titel: "typo" } } },
});

export const identityOnCreate = await canActions({
  // @ts-expect-error - a create takes no identity
  checks: { x: { action: "createTodo", identity: todoId } },
});

export const undeclaredIdentity = await canActions({
  // @ts-expect-error - an identity is the primary key or a declared identity
  checks: { x: { action: "updateUserByIdentity", identity: { name: "Someone" } } },
});

export const answers = await canActions({ checks: { list: { action: "listTodos" } } });

if (answers.success) {
  // @ts-expect-error - data has only the names asked
  console.log(answers.data.other);
}
