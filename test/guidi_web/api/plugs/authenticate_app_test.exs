defmodule GuidiWeb.Api.Plugs.AuthenticateAppTest do
  use GuidiWeb.ConnCase, async: true

  alias GuidiWeb.Api.Plugs.AuthenticateApp

  describe "call/2" do
    test "sets current_app in absinthe context when valid key", %{conn: conn} do
      raw_key = "gd_sk_test_valid_key"
      app = insert(:app, api_key_raw: raw_key)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> AuthenticateApp.call([])

      assert conn.private[:absinthe][:context][:current_app].id == app.id
      refute conn.halted
    end

    test "returns 401 when key is invalid", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer gd_sk_invalid")
        |> AuthenticateApp.call([])

      assert conn.halted
      assert conn.status == 401
    end

    test "returns 401 when no authorization header", %{conn: conn} do
      conn = AuthenticateApp.call(conn, [])

      assert conn.halted
      assert conn.status == 401
    end
  end
end
