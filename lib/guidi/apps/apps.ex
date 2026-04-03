defmodule Guidi.Apps do
  @moduledoc """
  The Apps context.
  """

  alias Guidi.Apps.App
  alias Guidi.Repo

  @doc """
  Finds an app by raw API key. Hashes the key and looks up the match.
  """
  def get_app_by_api_key(raw_key) when is_binary(raw_key) do
    hashed_key = hash_api_key(raw_key)

    case Repo.get_by(App, api_key: hashed_key) do
      nil -> {:error, :not_found}
      app -> {:ok, app}
    end
  end

  @doc """
  Creates an app with an already-hashed API key.
  """
  def create_app(attrs) do
    %App{}
    |> App.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Hashes a raw API key using SHA-256.
  """
  def hash_api_key(raw_key) do
    :crypto.hash(:sha256, raw_key) |> Base.encode16(case: :lower)
  end
end
