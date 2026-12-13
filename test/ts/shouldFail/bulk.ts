// SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
//
// SPDX-License-Identifier: MIT

// A `bulk?` create takes an array of inputs, each one checked against the
// action's input type; a `bulk?` update or destroy an array of identities,
// each checked against the action's identities, and one input. Each merges
// metadata into each record.

import {
  createTasks,
  createTodos,
  destroyTasks,
  updateTodos,
  updateUsersByIdentity,
} from "../generated";

const userId = "123e4567-e89b-12d3-a456-426614174000";
const todoId = "223e4567-e89b-12d3-a456-426614174000";
const taskId = "323e4567-e89b-12d3-a456-426614174000";

export const singleInput = await createTodos({
  // @ts-expect-error - input is an array of inputs
  input: { title: "One", userId },
});

export const missingTitle = await createTodos({
  // @ts-expect-error - every entry needs the action's required inputs
  input: [{ title: "One", userId }, { userId }],
});

export const unknownKey = await createTodos({
  // @ts-expect-error - an entry takes only the action's inputs
  input: [{ title: "One", userId, titel: "typo" }],
});

export const withMetadata = await createTasks({
  input: [{ title: "Task" }],
  fields: ["id"],
  metadataFields: ["someString"],
});

if (withMetadata.success) {
  // @ts-expect-error - a bulk create has no top-level metadata
  console.log(withMetadata.metadata);
  // @ts-expect-error - only the requested metadata fields are merged
  console.log(withMetadata.data[0]?.someNumber);
}

export const singleIdentity = await updateTodos({
  // @ts-expect-error - identity is an array of identities
  identity: todoId,
  input: { priority: "high" },
});

export const inputArray = await updateTodos({
  identity: [todoId],
  // @ts-expect-error - a bulk update takes one input for every record
  input: [{ priority: "high" }],
});

export const undeclaredIdentity = await updateUsersByIdentity({
  // @ts-expect-error - each identity is the primary key or a declared identity
  identity: [userId, { name: "Bulk" }],
  input: { name: "Renamed" },
});

export const destroyedWithMetadata = await destroyTasks({
  identity: [taskId],
  metadataFields: ["someString"],
});

if (destroyedWithMetadata.success) {
  // @ts-expect-error - a bulk destroy has no top-level metadata
  console.log(destroyedWithMetadata.metadata);
  // @ts-expect-error - only the requested metadata fields are merged
  console.log(destroyedWithMetadata.data[0]?.someNumber);
}
