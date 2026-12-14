// SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
//
// SPDX-License-Identifier: MIT

// `canActions` asks, in one request, whether the actor may run each named
// check's action: by function name, with the action's identity and a partial
// input. `data` has a boolean for each name.

import { canActions } from "../generated";

const todoId = "123e4567-e89b-12d3-a456-426614174000";

export const answers = await canActions({
  checks: {
    list: { action: "listTodos" },
    edit: { action: "updateTodo", identity: todoId },
    editAny: { action: "updateTodo" },
    create: { action: "createTodo", input: { title: "One" } },
    editMany: { action: "updateTodos", identity: [todoId] },
    createMany: { action: "createTodos", input: [{ title: "One" }, {}] },
    byEmail: {
      action: "updateUserByIdentity",
      identity: { email: "someone@example.com" },
      input: { name: "Renamed" },
    },
  },
  headers: { "X-CSRF-Token": "token" },
  customFetch: fetch,
});

if (answers.success) {
  const edit: boolean = answers.data.edit;
  const list: boolean = answers.data.list;
  const byEmail: boolean = answers.data.byEmail;
  console.log(edit, list, byEmail);
} else {
  console.log(answers.errors.map((error) => error.message));
}
