# SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshTypescript.Rpc.BulkTest do
  @moduledoc """
  `bulk?` rpc_actions over the wire through `AshTypescript.RpcProfile`, and
  what codegen and the JSON manifest say about it. ash_rpc's own suite tests
  the runtime behaviour itself.
  """

  use ExUnit.Case, async: false
  alias AshTypescript.Test.{CodegenTestHelper, TestHelpers}

  @moduletag :ash_typescript

  defp run(params),
    do: AshRpc.run_action(AshTypescript.RpcProfile, TestHelpers.build_rpc_conn(), params)

  defp user_id(email \\ "bulk@example.com") do
    %{"success" => true, "data" => %{"id" => id}} =
      run(%{
        "action" => "create_user",
        "input" => %{"name" => "Bulk", "email" => email},
        "fields" => ["id"]
      })

    id
  end

  defp todo_ids(titles) do
    user_id = user_id()

    %{"success" => true, "data" => data} =
      run(%{
        "action" => "create_todos",
        "input" => Enum.map(titles, &%{"title" => &1, "userId" => user_id}),
        "fields" => ["id"]
      })

    Enum.map(data, & &1["id"])
  end

  defp task_ids(titles) do
    %{"success" => true, "data" => data} =
      run(%{
        "action" => "create_tasks",
        "input" => Enum.map(titles, &%{"title" => &1}),
        "fields" => ["id"]
      })

    Enum.map(data, & &1["id"])
  end

  test "creates a todo per input and returns them in input order" do
    user_id = user_id()

    assert %{"success" => true, "data" => data} =
             run(%{
               "action" => "create_todos",
               "input" => [
                 %{"title" => "One", "userId" => user_id},
                 %{"title" => "Two", "userId" => user_id, "priority" => "high"}
               ],
               "fields" => ["title", "priority"]
             })

    assert data == [
             %{"title" => "One", "priority" => "medium"},
             %{"title" => "Two", "priority" => "high"}
           ]
  end

  test "an invalid input's error path starts with its index" do
    user_id = user_id()

    assert %{"success" => false, "errors" => [error]} =
             run(%{
               "action" => "create_todos",
               "input" => [%{"title" => "One", "userId" => user_id}, %{"userId" => user_id}],
               "fields" => ["id"]
             })

    assert error["type"] == "required"
    assert error["fields"] == ["title"]
    assert error["path"] == [1]
  end

  test "requested metadata is merged into each record" do
    assert %{"success" => true, "data" => data} =
             run(%{
               "action" => "create_tasks",
               "input" => [%{"title" => "A"}, %{"title" => "B"}],
               "fields" => ["title"],
               "metadataFields" => ["someString"]
             })

    assert data == [
             %{"title" => "A", "someString" => "created"},
             %{"title" => "B", "someString" => "created"}
           ]
  end

  test "updates each identity's todo with the one input, in identity order" do
    [one, two] = todo_ids(["One", "Two"])

    assert %{"success" => true, "data" => data} =
             run(%{
               "action" => "update_todos",
               "identity" => [two, one],
               "input" => %{"priority" => "high"},
               "fields" => ["title", "priority"]
             })

    assert data == [
             %{"title" => "Two", "priority" => "high"},
             %{"title" => "One", "priority" => "high"}
           ]
  end

  test "looks users up by any of the action's identities" do
    first = user_id("first@example.com")
    user_id("second@example.com")

    assert %{"success" => true, "data" => data} =
             run(%{
               "action" => "update_users_by_identity",
               "identity" => [first, %{"email" => "second@example.com"}],
               "input" => %{"name" => "Renamed"},
               "fields" => ["email", "name"]
             })

    assert data == [
             %{"email" => "first@example.com", "name" => "Renamed"},
             %{"email" => "second@example.com", "name" => "Renamed"}
           ]
  end

  test "an identity with no record is not_found at its index" do
    [one] = todo_ids(["One"])

    assert %{"success" => false, "errors" => [error]} =
             run(%{
               "action" => "update_todos",
               "identity" => [one, Ash.UUID.generate()],
               "input" => %{"priority" => "high"}
             })

    assert error["type"] == "not_found"
    assert error["path"] == [1]
  end

  test "destroys each identity's todo" do
    ids = todo_ids(["One", "Two"])

    assert %{"success" => true, "data" => [%{}, %{}]} =
             run(%{"action" => "destroy_todos", "identity" => ids})

    assert %{"success" => true, "data" => []} =
             run(%{
               "action" => "list_todos",
               "filter" => %{"id" => %{"in" => ids}},
               "fields" => ["id"]
             })
  end

  test "an update's and a destroy's requested metadata are merged into each record" do
    ids = task_ids(["A", "B"])

    assert %{"success" => true, "data" => updated} =
             run(%{
               "action" => "update_tasks",
               "identity" => ids,
               "input" => %{"title" => "C"},
               "fields" => ["title"],
               "metadataFields" => ["someString"]
             })

    assert updated == [
             %{"title" => "C", "someString" => "updated"},
             %{"title" => "C", "someString" => "updated"}
           ]

    assert %{"success" => true, "data" => destroyed} =
             run(%{
               "action" => "destroy_tasks",
               "identity" => ids,
               "metadataFields" => ["someString"]
             })

    assert destroyed == [%{"someString" => "destroyed"}, %{"someString" => "destroyed"}]
  end

  describe "codegen" do
    setup do
      {:ok, typescript} = CodegenTestHelper.generate_all_content()
      %{typescript: typescript}
    end

    test "the function takes an array of inputs and returns an array of records", %{
      typescript: typescript
    } do
      assert typescript =~ "input: CreateTodosInput[];"

      assert typescript =~ """
             export type InferCreateTodosResult<
               Fields extends CreateTodosFields | undefined,
             > = Array<InferResult<TodoResourceSchema, Fields>>;
             """
    end

    test "an update or destroy takes an array of identities and one input", %{
      typescript: typescript
    } do
      assert typescript =~ """
             export async function updateTodos<Fields extends UpdateTodosFields | undefined = undefined>(
               config: {
               tenant?: string;
               identity: Array<UUID>;
               input?: UpdateTodosInput;
             """

      assert typescript =~ "identity: Array<UUID | { email: string }>;"

      assert typescript =~ """
             export type InferUpdateTodosResult<
               Fields extends UpdateTodosFields | undefined,
             > = Array<InferResult<TodoResourceSchema, Fields>>;
             """

      assert typescript =~ "{ success: true; data: Array<{}>; }"

      assert typescript =~
               "> = Array<Pick<DestroyTasksMetadata, MetadataFields[number]>>;"

      assert typescript =~
               "{ success: true; data: InferDestroyTasksResult<MetadataFields>; }"
    end

    test "metadata is merged into each record, with none at the top level", %{
      typescript: typescript
    } do
      assert typescript =~
               "> = Array<InferResult<TaskResourceSchema, Fields> & " <>
                 "Pick<CreateTasksMetadata, MetadataFields[number]>>;"

      assert typescript =~
               "{ success: true; data: InferCreateTasksResult<Fields, MetadataFields>; }"
    end
  end

  test "the JSON manifest marks bulk actions, a bulk create's input required" do
    actions = Map.new(CodegenTestHelper.json_manifest()["actions"], &{&1["functionName"], &1})

    assert %{"bulk" => true, "input" => "required"} = actions["createTodos"]
    assert %{"bulk" => false} = actions["createTodo"]
    assert %{"bulk" => true, "input" => "optional"} = actions["updateTodos"]
    assert %{"bulk" => true} = actions["destroyTodos"]
  end
end
