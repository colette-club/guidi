defmodule Guidi.Guides do
  @moduledoc """
  The Guides context.
  """

  import Ecto.Query

  alias Guidi.Guides.GuideProgress
  alias Guidi.Repo

  def list_guide_progresses(app_id, user_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id)
    |> Repo.all()
  end

  def upsert_guide_progress(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    attrs = Map.put(attrs, :completed_at, now)

    %GuideProgress{}
    |> GuideProgress.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:completed_steps, :total_steps, :skipped, :not_applicable, :completed_at, :updated_at]},
      conflict_target: [:app_id, :user_id, :guide_id],
      returning: true
    )
  end

  def mark_guide_not_applicable(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    full_attrs =
      Map.merge(attrs, %{
        completed_steps: 0,
        total_steps: 0,
        skipped: false,
        not_applicable: true,
        completed_at: now
      })

    %GuideProgress{}
    |> GuideProgress.changeset(full_attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:not_applicable, :completed_steps, :total_steps, :skipped, :completed_at, :updated_at]},
      conflict_target: [:app_id, :user_id, :guide_id],
      returning: true
    )
  end

  def delete_guide_progress(app_id, user_id, guide_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id and gp.guide_id == ^guide_id)
    |> Repo.delete_all()

    :ok
  end

  def delete_all_guide_progresses(app_id, user_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id)
    |> Repo.delete_all()

    :ok
  end
end
