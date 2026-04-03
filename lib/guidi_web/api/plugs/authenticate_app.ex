defmodule GuidiWeb.Api.Plugs.AuthenticateApp do
  @moduledoc false

  @behaviour Plug

  import Plug.Conn

  alias Guidi.Apps

  def init(opts), do: opts

  def call(conn, _opts) do
    with ["Bearer " <> api_key] <- get_req_header(conn, "authorization"),
         {:ok, app} <- Apps.get_app_by_api_key(api_key) do
      context =
        conn.private
        |> Map.get(:absinthe, %{})
        |> Map.get(:context, %{})
        |> Map.put(:current_app, app)

      Absinthe.Plug.put_options(conn, context: context)
    else
      _ ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(401, Jason.encode!(%{error: "Unauthorized"}))
        |> halt()
    end
  end
end
