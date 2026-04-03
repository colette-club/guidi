defmodule Mix.Tasks.Guidi.Gen.ApiKeyTest do
  use Guidi.DataCase, async: true

  alias Guidi.Apps
  alias Guidi.Apps.App

  test "creates an app with the given name" do
    Mix.Tasks.Guidi.Gen.ApiKey.run(["test_app"])

    assert [%App{name: "test_app"}] = Repo.all(App)
  end

  test "raises when no name is provided" do
    assert_raise Mix.Error, fn ->
      Mix.Tasks.Guidi.Gen.ApiKey.run([])
    end
  end

  test "creates app with hashed key that can be looked up" do
    # Capture the output to extract the raw key
    output =
      ExUnit.CaptureIO.capture_io(fn ->
        Mix.Tasks.Guidi.Gen.ApiKey.run(["lookup_test"])
      end)

    # Extract raw key from output
    [_, raw_key] = Regex.run(~r/Key: (.+)/, output)

    assert {:ok, %App{name: "lookup_test"}} = Apps.get_app_by_api_key(String.trim(raw_key))
  end
end
