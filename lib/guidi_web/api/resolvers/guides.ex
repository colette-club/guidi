defmodule GuidiWeb.Api.Resolvers.Guides do
  @moduledoc false

  alias Guidi.Guides

  def guide_state(_parent, %{user_id: user_id}, %{context: %{current_app: app}}) do
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end

  def mark_guide_seen(_parent, args, %{context: %{current_app: app}}) do
    attrs = Map.put(args, :app_id, app.id)

    case Guides.upsert_guide_progress(attrs) do
      {:ok, _progress} ->
        guides = Guides.list_guide_progresses(app.id, args.user_id)
        {:ok, %{guides: guides}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def reset_guide(_parent, %{user_id: user_id, guide_id: guide_id}, %{context: %{current_app: app}}) do
    :ok = Guides.delete_guide_progress(app.id, user_id, guide_id)
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end

  def reset_all_guides(_parent, %{user_id: user_id}, %{context: %{current_app: app}}) do
    :ok = Guides.delete_all_guide_progresses(app.id, user_id)
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end

  def mark_guide_not_applicable(_parent, %{user_id: user_id, guide_id: guide_id}, %{context: %{current_app: app}}) do
    attrs = %{app_id: app.id, user_id: user_id, guide_id: guide_id}

    case Guides.mark_guide_not_applicable(attrs) do
      {:ok, _progress} ->
        guides = Guides.list_guide_progresses(app.id, user_id)
        {:ok, %{guides: guides}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end
end
