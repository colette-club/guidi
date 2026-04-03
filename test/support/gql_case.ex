defmodule GuidiWeb.GqlCase do
  @moduledoc """
  Helper for GraphQL integration tests.
  """

  defmacro __using__(_opts) do
    quote do
      import GuidiWeb.GqlCase
    end
  end

  @doc """
  Executes a GraphQL query/mutation against the API.

  Options:
  - `:variables` - map of variables
  - `:api_key` - raw API key for authentication
  """
  defmacro query_gql(query, opts \\ []) do
    quote do
      import Phoenix.ConnTest, only: [build_conn: 0, post: 3, json_response: 2]

      payload = %{
        query: unquote(query),
        variables: Keyword.get(unquote(opts), :variables, %{})
      }

      conn = build_conn()

      conn =
        case Keyword.get(unquote(opts), :api_key) do
          nil -> conn
          key -> Plug.Conn.put_req_header(conn, "authorization", "Bearer #{key}")
        end

      conn
      |> Plug.Conn.put_req_header("content-type", "application/json")
      |> post("/api", Jason.encode!(payload))
      |> json_response(200)
    end
  end
end
