# SPDX-FileCopyrightText: 2025 ash_typescript contributors <https://github.com/ash-project/ash_typescript/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshTypescript.Rpc.Codegen.FunctionGenerators.CanFunction do
  @moduledoc false
  # `canActions`: one request answering, for checks the caller names, whether
  # the actor may run each rpc action, running none (ash_rpc's
  # `AshRpc.can_actions/4`). A check names its action by function name, and
  # takes that action's identity type and a partial input: only what the
  # action's policies read matters. The identity is optional: an update or
  # destroy given none asks about the action itself. Like the other helpers,
  # its name is fixed, whatever the output formatter. An action that takes no
  # identity or no input types it `never`, so a check can't pass one.

  import AshTypescript.Helpers

  alias AshTypescript.Rpc.Codegen.ActionExports
  alias AshTypescript.Rpc.Codegen.Helpers.{ConfigBuilder, EntrypointOptions}

  @doc """
  The `CanCheck` union, the function-to-wire name map, the result type and
  the `canActions` function, or `""` when there are no rpc actions.
  """
  @spec generate([{module(), map(), map()}]) :: String.t()
  def generate([]), do: ""

  def generate(resources_and_actions) do
    resource_lookup = AshTypescript.resource_lookup()
    checks = Enum.map(resources_and_actions, &check(&1, resource_lookup))
    function = "canActions"
    action = formatted_action_field()
    success = format_output_field(:success)
    errors = format_output_field(:errors)
    data = formatted_data_field()

    """
    /**
     * One check of `#{function}`: the rpc action, by function name, with its
     * identity and a partial input. Only what the action's policies read
     * matters; an update or destroy given no identity asks about the action
     * itself.
     */
    export type CanCheck =
    #{Enum.map_join(checks, "\n", fn {_function, _wire, type} -> "  | #{type}" end)};

    const canActionNames: Record<CanCheck["#{action}"], string> = {
    #{Enum.map_join(checks, ",\n", fn {function, wire, _type} -> "  #{function}: \"#{wire}\"" end)}
    };

    export type CanActionsResult<Checks extends Record<string, CanCheck>> =
      | { #{success}: true; #{data}: { [K in keyof Checks]: boolean } }
      | { #{success}: false; #{errors}: AshRpcError[]; };

    /**
     * Whether the actor may run each check's action, running none: one
     * request for every check, answered from the actions' policies. A check
     * on a record answers as the action would; on any other, a policy the
     * server can't decide without a query answers true, as the action checks
     * again when it runs.
     */
    export async function #{function}<Checks extends Record<string, CanCheck>>(config: {
      #{formatted_checks_field()}: Checks;
      #{formatted_tenant_field()}?: string;
      #{formatted_headers_field()}?: Record<string, string>;
      #{formatted_fetch_options_field()}?: RequestInit;
      #{formatted_custom_fetch_field()}?: (input: RequestInfo | URL, init?: RequestInit) => Promise<Response>;
    }): Promise<CanActionsResult<Checks>> {
      const checks: Record<string, Record<string, unknown>> = {};
      for (const [name, { #{action}, ...check }] of Object.entries(config.#{formatted_checks_field()})) {
        checks[name] = { #{action}: canActionNames[#{action}], ...check };
      }

      const payload = {
        #{formatted_checks_field()}: checks,
        ...(config.#{formatted_tenant_field()} !== undefined && { #{formatted_tenant_field()}: config.#{formatted_tenant_field()} })
      };

      return executeCanRpcRequest<CanActionsResult<Checks>>(payload, config);
    }
    """
  end

  defp check({resource, action, rpc_action}, resource_lookup) do
    exports = ActionExports.build(resource, action, rpc_action)
    action = rpc_action |> EntrypointOptions.entrypoint!() |> EntrypointOptions.mark_get(action)
    context = ConfigBuilder.get_action_context(resource, action, rpc_action)

    identity =
      if context.identities != [],
        do: [
          "#{formatted_identity_field()}?: " <>
            ConfigBuilder.identity_type(
              resource,
              context.identities,
              [bulk?: context.bulk?],
              resource_lookup
            )
        ],
        else: ["#{formatted_identity_field()}?: never"]

    input =
      cond do
        exports.input == nil ->
          ["#{formatted_input_field()}?: never"]

        context.bulk? and action.type == :create ->
          ["#{formatted_input_field()}?: Array<Partial<#{exports.input}>>"]

        true ->
          ["#{formatted_input_field()}?: Partial<#{exports.input}>"]
      end

    fields = ["#{formatted_action_field()}: \"#{exports.function}\"" | identity ++ input]

    {exports.function, to_string(rpc_action.name), "{ #{Enum.join(fields, "; ")} }"}
  end
end
