defmodule Guidi.ExError do
  @moduledoc """
  Defines macros to use ExError.
  """

  alias __MODULE__

  @type t :: %{
          required(:__struct__) => module,
          required(:__ex_error__) => true,
          optional(atom) => any
        }

  @callback new(term) :: t

  defmacro defexerror(fields, opts \\ []) do
    quote bind_quoted: [fields: fields, opts: opts] do
      Elixir.Kernel.@(behaviour(ExError))

      @ex_error_opts opts

      defstruct(
        [
          __ex_error__: true,
          error_code: __MODULE__ |> to_string() |> String.split(".") |> List.last()
        ] ++ fields
      )

      Elixir.Kernel.@(impl(true))

      def new(args \\ []) when Kernel.is_list(args) do
        struct = __struct__()
        {valid, invalid} = Enum.split_with(args, fn {k, _} -> Map.has_key?(struct, k) end)

        verify_invalid_provided_keys(invalid)
        verify_valid_provided_keys(valid)

        Kernel.struct!(struct, valid)
      end

      defp verify_invalid_provided_keys(provided_keys) do
        case provided_keys do
          [] ->
            :ok

          _ ->
            IO.warn(
              "the following fields are unknown when defining " <>
                "#{Kernel.inspect(__MODULE__)}: #{Kernel.inspect(provided_keys)}. " <>
                "Please make sure to only give known fields."
            )
        end
      end

      defp verify_valid_provided_keys(provided_keys) do
        required_keys = Keyword.get(@ex_error_opts, :required_fields, [])

        provided_required_keys =
          provided_keys
          |> Map.new()
          |> Map.take(required_keys)
          |> Map.keys()

        case required_keys -- provided_required_keys do
          [] ->
            :ok

          missing_keys ->
            raise ArgumentError,
                  "the following fields must also be given when building " <>
                    "struct #{inspect(__MODULE__)}: #{inspect(missing_keys)}"
        end
      end

      defoverridable new: 1

      def error_code, do: Map.get(__struct__(), :error_code)

      def spec,
        do: %{error_code: error_code(), fields: all_fields(), required_fields: required_fields()}

      defp all_fields,
        do: (__struct__() |> Map.keys()) -- [:__struct__, :__ex_error__]

      defp required_fields,
        do: Keyword.get(@ex_error_opts, :required_fields, [])
    end
  end

  defmacro is_ex_error(term) do
    case __CALLER__.context do
      nil ->
        ex_error_without_context?(term)

      :match ->
        invalid_match!(:is_ex_error)

      :guard ->
        ex_error_guard?(term)
    end
  end

  defmacro is_ex_error(term, name) do
    case __CALLER__.context do
      nil ->
        ex_error_without_context?(term, name)

      :match ->
        invalid_match!(:is_ex_error)

      :guard ->
        ex_error_guard?(term, name)
    end
  end

  defp ex_error_without_context?(term) do
    quote do
      case unquote(term) do
        %_{__ex_error__: true} -> true
        _ -> false
      end
    end
  end

  defp ex_error_without_context?(term, name) do
    quote do
      case unquote(name) do
        name when is_atom(name) ->
          case unquote(term) do
            %{__struct__: ^name, __ex_error__: true} -> true
            _ -> false
          end

        _ ->
          raise ArgumentError
      end
    end
  end

  defp ex_error_guard?(term) do
    quote do
      is_map(unquote(term)) and :erlang.is_map_key(:__struct__, unquote(term)) and
        is_atom(:erlang.map_get(:__struct__, unquote(term))) and
        :erlang.is_map_key(:__ex_error__, unquote(term)) and
        :erlang.map_get(:__ex_error__, unquote(term)) == true
    end
  end

  defp ex_error_guard?(term, name) do
    quote do
      is_map(unquote(term)) and
        (is_atom(unquote(name)) or :fail) and
        :erlang.is_map_key(:__struct__, unquote(term)) and
        :erlang.map_get(:__struct__, unquote(term)) == unquote(name) and
        :erlang.is_map_key(:__ex_error__, unquote(term)) and
        :erlang.map_get(:__ex_error__, unquote(term)) == true
    end
  end

  defp invalid_match!(exp) do
    raise ArgumentError,
          "invalid expression in match, #{exp} is not allowed in patterns " <>
            "such as function clauses, case clauses or on the left side of the = operator"
  end

  defmacro __using__(_opts) do
    quote do
      import ExError
    end
  end
end
