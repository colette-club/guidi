defmodule Guidi.Guides.GuideProgress do
  @moduledoc false

  use Guidi.Schema, :schema

  schema "guide_progresses" do
    field :user_id, :string
    field :guide_id, :string
    field :completed_steps, :integer
    field :total_steps, :integer
    field :skipped, :boolean, default: false
    field :not_applicable, :boolean, default: false
    field :completed_at, :utc_datetime

    belongs_to :app, Guidi.Apps.App

    timestamps()
  end

  def changeset(progress, attrs) do
    progress
    |> cast(attrs, [:app_id, :user_id, :guide_id, :completed_steps, :total_steps, :skipped, :not_applicable, :completed_at])
    |> validate_required([:app_id, :user_id, :guide_id, :completed_steps, :total_steps, :skipped, :not_applicable, :completed_at])
    |> foreign_key_constraint(:app_id)
    |> unique_constraint([:app_id, :user_id, :guide_id])
  end
end
