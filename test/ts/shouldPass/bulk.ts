// SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
//
// SPDX-License-Identifier: MIT

// A `bulk?` create takes an array of inputs, and a `bulk?` update or destroy
// an array of identities and one input. Each returns an array of records,
// with requested metadata merged into each record as a read's is.

import {
  createTasks,
  createTodos,
  destroyTasks,
  destroyTodos,
  updateTasks,
  updateTodos,
  updateUsersByIdentity,
  validateCreateTodos,
  validateUpdateTodos,
} from "../generated";

const userId = "123e4567-e89b-12d3-a456-426614174000";
const todoId = "223e4567-e89b-12d3-a456-426614174000";
const taskId = "323e4567-e89b-12d3-a456-426614174000";

export const created = await createTodos({
  input: [
    { title: "One", userId },
    { title: "Two", userId, priority: "high" },
  ],
  fields: ["id", "title", "priority"],
});

if (created.success) {
  const records: Array<{ id: string; title: string }> = created.data;
  const firstPriority: "high" | "low" | "medium" | "urgent" | null | undefined =
    created.data[0]?.priority;
  console.log(records.length, firstPriority);
}

export const createdBare = await createTodos({ input: [{ title: "Bare", userId }] });

if (createdBare.success) {
  const empty: Array<{}> = createdBare.data;
  console.log(empty.length);
}

export const createdWithMetadata = await createTasks({
  input: [{ title: "Task" }],
  fields: ["id", "title"],
  metadataFields: ["someString", "someNumber"],
});

if (createdWithMetadata.success) {
  const [task] = createdWithMetadata.data;
  if (task) {
    const someString: string = task.someString;
    const someNumber: number = task.someNumber;
    const title: string = task.title;
    console.log(someString, someNumber, title);
  }
}

export const validated = await validateCreateTodos({
  input: [{ title: "One", userId }],
});

export const updated = await updateTodos({
  identity: [todoId, userId],
  input: { priority: "high" },
  fields: ["id", "priority"],
});

if (updated.success) {
  const records: Array<{ id: string }> = updated.data;
  const firstPriority: "high" | "low" | "medium" | "urgent" | null | undefined =
    updated.data[0]?.priority;
  console.log(records.length, firstPriority);
}

export const updatedBare = await updateTodos({ identity: [todoId] });

if (updatedBare.success) {
  const empty: Array<{}> = updatedBare.data;
  console.log(empty.length);
}

export const updatedWithMetadata = await updateTasks({
  identity: [taskId],
  input: { title: "Retitled" },
  fields: ["title"],
  metadataFields: ["someString"],
});

if (updatedWithMetadata.success) {
  const [task] = updatedWithMetadata.data;
  if (task) {
    const someString: string = task.someString;
    const title: string = task.title;
    console.log(someString, title);
  }
}

export const byEitherIdentity = await updateUsersByIdentity({
  identity: [userId, { email: "second@example.com" }],
  input: { name: "Renamed" },
  fields: ["id"],
});

export const destroyed = await destroyTodos({ identity: [todoId, userId] });

if (destroyed.success) {
  const records: Array<{}> = destroyed.data;
  console.log(records.length);
}

export const destroyedWithMetadata = await destroyTasks({
  identity: [taskId],
  metadataFields: ["someString", "someNumber"],
});

if (destroyedWithMetadata.success) {
  const [task] = destroyedWithMetadata.data;
  if (task) {
    const someString: string = task.someString;
    const someNumber: number = task.someNumber;
    console.log(someString, someNumber);
  }
}

export const validatedUpdate = await validateUpdateTodos({
  identity: [todoId],
  input: { priority: "high" },
});
