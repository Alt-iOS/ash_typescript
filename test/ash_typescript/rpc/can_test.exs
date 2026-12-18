# SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshTypescript.Rpc.CanTest do
  @moduledoc """
  `canActions` over the wire through `AshTypescript.RpcProfile`, and the
  `CanCheck` union, `canActions` and `executeCanRpcRequest` codegen emits.
  ash_rpc's own suite tests the policy answers themselves.
  """

  use ExUnit.Case, async: false

  alias AshTypescript.Test.{CodegenTestHelper, TestHelpers}

  @moduletag :ash_typescript

  defp run(params),
    do: AshRpc.run_action(AshTypescript.RpcProfile, TestHelpers.build_rpc_conn(), params)

  defp can(params),
    do: AshRpc.can_actions(AshTypescript.RpcProfile, TestHelpers.build_rpc_conn(), params)

  defp todo_id do
    %{"success" => true, "data" => %{"id" => user_id}} =
      run(%{
        "action" => "create_user",
        "input" => %{"name" => "Can", "email" => "can@example.com"},
        "fields" => ["id"]
      })

    %{"success" => true, "data" => %{"id" => id}} =
      run(%{
        "action" => "create_todo",
        "input" => %{"title" => "One", "userId" => user_id},
        "fields" => ["id"]
      })

    id
  end

  test "answers each named check, with or without a record" do
    id = todo_id()

    assert can(%{
             "checks" => %{
               "list" => %{"action" => "list_todos"},
               "edit" => %{"action" => "update_todo", "identity" => id},
               "editAny" => %{"action" => "update_todo"},
               "create" => %{"action" => "create_todo", "input" => %{"title" => "Two"}},
               "editMany" => %{"action" => "update_todos", "identity" => [id]}
             }
           }) == %{
             "success" => true,
             "data" => %{
               "list" => true,
               "edit" => true,
               "editAny" => true,
               "create" => true,
               "editMany" => true
             }
           }
  end

  test "a record that doesn't exist answers false" do
    assert %{"success" => true, "data" => %{"edit" => false}} =
             can(%{
               "checks" => %{
                 "edit" => %{"action" => "update_todo", "identity" => Ash.UUID.generate()}
               }
             })
  end

  test "an unknown action is an error at its check's name" do
    assert %{"success" => false, "errors" => [%{"type" => "action_not_found"} = error]} =
             can(%{"checks" => %{"unknown" => %{"action" => "no_such_action"}}})

    assert error["path"] == ["unknown"]
  end

  test "checks that aren't a map are an error" do
    assert %{"success" => false, "errors" => [%{"type" => "invalid_checks"}]} =
             can(%{"checks" => [%{"action" => "list_todos"}]})
  end

  describe "codegen" do
    setup do
      {:ok, typescript} = CodegenTestHelper.generate_all_content()
      %{typescript: typescript}
    end

    test "a check takes its action's identity and a partial input", %{typescript: typescript} do
      assert typescript =~ "export type CanCheck =\n"

      assert typescript =~
               ~s(  | { action: "updateTodo"; identity?: UUID; input?: Partial<UpdateTodoInput> }\n)

      assert typescript =~
               ~s(  | { action: "createTodo"; identity?: never; input?: Partial<CreateTodoInput> }\n)

      assert typescript =~
               ~s(  | { action: "updateTodos"; identity?: Array<UUID>; input?: Partial<UpdateTodosInput> }\n)

      assert typescript =~
               ~s(  | { action: "createTodos"; identity?: never; input?: Array<Partial<CreateTodosInput>> }\n)

      assert typescript =~
               ~s(  | { action: "updateUserByIdentity"; identity?: UUID | { email: string }; input?: Partial<UpdateUserByIdentityInput> }\n)
    end

    test "an action with no input types the input never", %{typescript: typescript} do
      assert typescript =~ ~r/  \| \{ action: "\w+"; identity\?: never; input\?: never \}\n/
    end

    test "canActions sends each check's wire name, and answers a boolean per name", %{
      typescript: typescript
    } do
      assert typescript =~ ~s(  updateTodo: "update_todo",\n)

      assert typescript =~
               "| { success: true; data: { [K in keyof Checks]: boolean } }"

      assert typescript =~
               "export async function canActions<Checks extends Record<string, CanCheck>>(config: CanConfig & {"

      assert typescript =~
               "return executeCanRpcRequest<CanActionsResult<Checks>>(payload, config);"
    end
  end

  describe "endpoint" do
    test "defaults to /rpc/can" do
      {:ok, generated} =
        CodegenTestHelper.generate_all_content(:ash_typescript, can_endpoint: nil)

      assert generated =~ ~r/function executeCanRpcRequest.*?fetch.*?"\/rpc\/can"/s
    end

    test "is the can_endpoint option, else its config key" do
      {:ok, generated} =
        CodegenTestHelper.generate_all_content(:ash_typescript, can_endpoint: "/api/rpc/can")

      assert generated =~ ~r/function executeCanRpcRequest.*?fetch.*?"\/api\/rpc\/can"/s

      TestHelpers.restore_application_env_on_exit([:can_endpoint])
      Application.put_env(:ash_typescript, :can_endpoint, {:runtime_expr, "canEndpoint()"})
      {:ok, generated} = CodegenTestHelper.generate_all_content(:ash_typescript)

      assert generated =~ ~r/function executeCanRpcRequest.*?fetch.*?canEndpoint\(\)/s
    end

    test "runs configured RPC action hooks in executeCanRpcRequest" do
      {:ok, generated} =
        CodegenTestHelper.generate_all_content(:ash_typescript,
          rpc_action_before_request_hook: "RpcHooks.beforeActionRequest"
        )

      assert generated =~
               ~r/function executeCanRpcRequest.*?RpcHooks\.beforeActionRequest\("can", config\)/s
    end
  end
end
