defmodule Guidi.GuidesTest do
  use Guidi.DataCase, async: true

  alias Guidi.Guides

  setup do
    app = insert(:app)
    %{app: app}
  end

  describe "list_guide_progresses/2" do
    test "returns empty list when no progresses exist", %{app: app} do
      assert [] = Guides.list_guide_progresses(app.id, "user_1")
    end

    test "returns progresses for the given app and user", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")
      insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

      progresses = Guides.list_guide_progresses(app.id, "user_1")
      assert length(progresses) == 2
      assert Enum.all?(progresses, &(&1.user_id == "user_1"))
    end

    test "does not return progresses from other apps", %{app: app} do
      other_app = insert(:app)
      insert(:guide_progress, app: other_app, user_id: "user_1", guide_id: "welcome_v1")

      assert [] = Guides.list_guide_progresses(app.id, "user_1")
    end
  end

  describe "upsert_guide_progress/2" do
    test "inserts a new guide progress", %{app: app} do
      attrs = %{
        app_id: app.id,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 5,
        total_steps: 10,
        skipped: false
      }

      assert {:ok, progress} = Guides.upsert_guide_progress(attrs)
      assert progress.guide_id == "welcome_v1"
      assert progress.completed_steps == 5
      assert progress.completed_at != nil
    end

    test "updates existing guide progress on conflict", %{app: app} do
      insert(:guide_progress,
        app: app,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 3,
        total_steps: 10,
        skipped: true
      )

      attrs = %{
        app_id: app.id,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 10,
        total_steps: 10,
        skipped: false
      }

      assert {:ok, progress} = Guides.upsert_guide_progress(attrs)
      assert progress.completed_steps == 10
      assert progress.skipped == false

      assert length(Guides.list_guide_progresses(app.id, "user_1")) == 1
    end
  end

  describe "mark_guide_not_applicable/1" do
    test "inserts a not_applicable guide progress", %{app: app} do
      attrs = %{app_id: app.id, user_id: "user_1", guide_id: "returning_user_v1"}

      assert {:ok, progress} = Guides.mark_guide_not_applicable(attrs)
      assert progress.not_applicable == true
      assert progress.skipped == false
      assert progress.completed_steps == 0
      assert progress.total_steps == 0
      assert progress.completed_at != nil
    end

    test "upserts existing guide progress to not_applicable", %{app: app} do
      insert(:guide_progress,
        app: app,
        user_id: "user_1",
        guide_id: "returning_user_v1",
        completed_steps: 3,
        total_steps: 5,
        skipped: false
      )

      attrs = %{app_id: app.id, user_id: "user_1", guide_id: "returning_user_v1"}

      assert {:ok, progress} = Guides.mark_guide_not_applicable(attrs)
      assert progress.not_applicable == true
      assert length(Guides.list_guide_progresses(app.id, "user_1")) == 1
    end
  end

  describe "delete_guide_progress/3" do
    test "deletes a specific guide progress", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

      assert :ok = Guides.delete_guide_progress(app.id, "user_1", "welcome_v1")
      assert length(Guides.list_guide_progresses(app.id, "user_1")) == 1
    end

    test "returns ok even when nothing to delete", %{app: app} do
      assert :ok = Guides.delete_guide_progress(app.id, "user_1", "nonexistent")
    end
  end

  describe "delete_all_guide_progresses/2" do
    test "deletes all guide progresses for a user", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")
      insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

      assert :ok = Guides.delete_all_guide_progresses(app.id, "user_1")
      assert [] = Guides.list_guide_progresses(app.id, "user_1")
      assert length(Guides.list_guide_progresses(app.id, "user_2")) == 1
    end
  end
end
