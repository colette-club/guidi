defmodule Guidi.AppsTest do
  use Guidi.DataCase, async: true

  alias Guidi.Apps

  describe "get_app_by_api_key/1" do
    test "returns app when key matches" do
      raw_key = "gd_sk_test123"
      app = insert(:app, api_key_raw: raw_key)

      assert {:ok, found} = Apps.get_app_by_api_key(raw_key)
      assert found.id == app.id
    end

    test "returns error when key does not match" do
      insert(:app, api_key_raw: "gd_sk_test123")

      assert {:error, :not_found} = Apps.get_app_by_api_key("gd_sk_wrong")
    end

    test "returns error when no apps exist" do
      assert {:error, :not_found} = Apps.get_app_by_api_key("gd_sk_nonexistent")
    end
  end

  describe "create_app/1" do
    test "creates an app with hashed api_key" do
      raw_key = "gd_sk_" <> Base.url_encode64(:crypto.strong_rand_bytes(24))
      hashed_key = :crypto.hash(:sha256, raw_key) |> Base.encode16(case: :lower)

      assert {:ok, app} = Apps.create_app(%{name: "test_app", api_key: hashed_key})
      assert app.name == "test_app"
      assert app.api_key == hashed_key
    end
  end
end
