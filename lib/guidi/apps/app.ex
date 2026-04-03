defmodule Guidi.Apps.App do
  @moduledoc false

  use Guidi.Schema, :schema

  schema "apps" do
    field :name, :string
    field :api_key, :string

    timestamps()
  end

  def changeset(app, attrs) do
    app
    |> cast(attrs, [:name, :api_key])
    |> validate_required([:name, :api_key])
    |> unique_constraint(:api_key)
    |> unique_constraint(:name)
  end
end
