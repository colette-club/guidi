defmodule Mix.Tasks.Guidi.Gen.ApiKey do
  @moduledoc """
  Generates a new API key for an app.

  ## Usage

      mix guidi.gen.api_key "app_name"
  """
  use Mix.Task

  alias Guidi.Apps

  @shortdoc "Generates a new API key for an app"

  @impl Mix.Task
  def run([name]) do
    Mix.Task.run("app.start")

    raw_key = "gd_sk_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
    hashed_key = Apps.hash_api_key(raw_key)

    case Apps.create_app(%{name: name, api_key: hashed_key}) do
      {:ok, _app} ->
        Mix.shell().info("""

        API key created for app "#{name}"
        Key: #{raw_key}

        Save this key — it cannot be retrieved again.
        """)

      {:error, changeset} ->
        Mix.raise("Failed to create app: #{inspect(changeset.errors)}")
    end
  end

  def run(_) do
    Mix.raise("Usage: mix guidi.gen.api_key \"app_name\"")
  end
end
