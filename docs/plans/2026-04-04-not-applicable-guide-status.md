# Not-Applicable Guide Status Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add a `not_applicable` boolean field to guide progress so backend can distinguish "user skipped a guide" from "guide was never relevant for this user."

**Architecture:** New DB column `not_applicable` (boolean, default false) on `guide_progresses` table. New GraphQL mutation `markGuideNotApplicable` that upserts a guide progress record with `not_applicable: true`. The field is exposed on the existing `guide_progress` GraphQL type and cleared by existing `resetGuide`/`resetAllGuides` mutations (which delete rows).

**Tech Stack:** Elixir/Phoenix, Ecto, Absinthe (GraphQL), PostgreSQL

**Note:** Local Elixir 1.18.4 has a compiler bug with `telemetry_metrics`. Tests must run via `mix test` — if the bug persists, downgrade to Elixir 1.18.3 (matching Dockerfile) or run tests in a Docker container.

---

### Task 1: Database Migration

**Files:**
- Create: `priv/repo/migrations/YYYYMMDDHHMMSS_add_not_applicable_to_guide_progresses.exs`

**Step 1: Generate the migration**

Run: `mix ecto.gen.migration add_not_applicable_to_guide_progresses`

**Step 2: Write the migration**

Edit the generated file:

```elixir
defmodule Guidi.Repo.Migrations.AddNotApplicableToGuideProgresses do
  use Ecto.Migration

  def change do
    alter table(:guide_progresses) do
      add :not_applicable, :boolean, null: false, default: false
    end
  end
end
```

**Step 3: Run the migration**

Run: `mix ecto.migrate`
Expected: migration succeeds, table has new column

**Step 4: Commit**

```bash
git add priv/repo/migrations/*_add_not_applicable_to_guide_progresses.exs
git commit -m "Add not_applicable column to guide_progresses"
```

---

### Task 2: Update Schema and Context

**Files:**
- Modify: `lib/guidi/guides/guide_progress.ex` (schema + changeset)
- Modify: `lib/guidi/guides/guides.ex` (upsert on_conflict list + new function)

**Step 1: Write the failing test**

Add to `test/guidi/guides_test.exs`, inside a new describe block:

```elixir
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
```

**Step 2: Run test to verify it fails**

Run: `mix test test/guidi/guides_test.exs`
Expected: FAIL — `mark_guide_not_applicable` not defined, `not_applicable` field unknown

**Step 3: Update the schema**

In `lib/guidi/guides/guide_progress.ex`:

Add `field :not_applicable, :boolean, default: false` after the `skipped` field in the schema block.

Update the changeset `cast` list to include `:not_applicable`.

Update the `validate_required` list to include `:not_applicable`.

The full updated file:

```elixir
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
```

**Step 4: Update the context**

In `lib/guidi/guides/guides.ex`:

Add `:not_applicable` to the `on_conflict: {:replace, [...]}` list in `upsert_guide_progress/1`.

Add new function `mark_guide_not_applicable/1`:

```elixir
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
```

**Step 5: Update factory**

In `test/support/factory.ex`, add `not_applicable: false` to `guide_progress_factory`:

```elixir
def guide_progress_factory do
  %Guidi.Guides.GuideProgress{
    app: build(:app),
    user_id: sequence(:user_id, &"user_#{&1}"),
    guide_id: sequence(:guide_id, &"guide_#{&1}"),
    completed_steps: 5,
    total_steps: 10,
    skipped: false,
    not_applicable: false,
    completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
  }
end
```

**Step 6: Run tests to verify they pass**

Run: `mix test test/guidi/guides_test.exs`
Expected: all tests PASS

**Step 7: Commit**

```bash
git add lib/guidi/guides/guide_progress.ex lib/guidi/guides/guides.ex test/guidi/guides_test.exs test/support/factory.ex
git commit -m "Add not_applicable field to GuideProgress schema and context"
```

---

### Task 3: GraphQL Type and Mutation

**Files:**
- Modify: `lib/guidi_web/api/schema/types/guides.ex` (add field)
- Modify: `lib/guidi_web/api/schema/mutations/guides.ex` (add mutation)
- Modify: `lib/guidi_web/api/resolvers/guides.ex` (add resolver)

**Step 1: Write the failing test**

Create `test/guidi_web/api/mutations/mark_guide_not_applicable_test.exs`:

```elixir
defmodule GuidiWeb.Api.Mutations.MarkGuideNotApplicableTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation MarkGuideNotApplicable($userId: String!, $guideId: String!) {
    markGuideNotApplicable(userId: $userId, guideId: $guideId) {
      guides {
        guideId
        completedSteps
        totalSteps
        skipped
        notApplicable
        completedAt
      }
    }
  }
  """

  setup do
    raw_key = "gd_sk_test_not_applicable"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "marks a guide as not applicable", %{api_key: api_key} do
    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "returning_user_v1"}
      )

    assert %{
             "data" => %{
               "markGuideNotApplicable" => %{
                 "guides" => [
                   %{
                     "guideId" => "returning_user_v1",
                     "completedSteps" => 0,
                     "totalSteps" => 0,
                     "skipped" => false,
                     "notApplicable" => true
                   }
                 ]
               }
             }
           } = result
  end

  test "upserts existing guide to not applicable", %{app: app, api_key: api_key} do
    insert(:guide_progress,
      app: app,
      user_id: "user_1",
      guide_id: "returning_user_v1",
      completed_steps: 3,
      total_steps: 5,
      skipped: true
    )

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "returning_user_v1"}
      )

    guides = get_in(result, ["data", "markGuideNotApplicable", "guides"])
    assert length(guides) == 1
    assert hd(guides)["notApplicable"] == true
    assert hd(guides)["skipped"] == false
  end

  test "returns 401 without api key" do
    result =
      query_gql(@mutation,
        variables: %{userId: "user_1", guideId: "returning_user_v1"}
      )

    assert %{"errors" => _} = result
  end
end
```

**Step 2: Run test to verify it fails**

Run: `mix test test/guidi_web/api/mutations/mark_guide_not_applicable_test.exs`
Expected: FAIL — unknown field `notApplicable`, unknown mutation `markGuideNotApplicable`

**Step 3: Add `notApplicable` to GraphQL type**

In `lib/guidi_web/api/schema/types/guides.ex`, add field inside `:guide_progress` object:

```elixir
object :guide_progress do
  field :guide_id, non_null(:string)
  field :completed_steps, non_null(:integer)
  field :total_steps, non_null(:integer)
  field :skipped, non_null(:boolean)
  field :not_applicable, non_null(:boolean)
  field :completed_at, non_null(:datetime)
end
```

(Absinthe auto-camelCases `not_applicable` → `notApplicable` in the API.)

**Step 4: Add mutation**

In `lib/guidi_web/api/schema/mutations/guides.ex`, add inside `:guide_mutations` object:

```elixir
field :mark_guide_not_applicable, non_null(:guide_state) do
  arg :user_id, non_null(:string)
  arg :guide_id, non_null(:string)
  resolve &Resolver.mark_guide_not_applicable/3
end
```

**Step 5: Add resolver**

In `lib/guidi_web/api/resolvers/guides.ex`, add:

```elixir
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
```

**Step 6: Run tests to verify they pass**

Run: `mix test test/guidi_web/api/mutations/mark_guide_not_applicable_test.exs`
Expected: all tests PASS

**Step 7: Run full test suite**

Run: `mix test`
Expected: all tests PASS (including existing tests that now receive `notApplicable` in responses)

**Step 8: Commit**

```bash
git add lib/guidi_web/api/schema/types/guides.ex lib/guidi_web/api/schema/mutations/guides.ex lib/guidi_web/api/resolvers/guides.ex test/guidi_web/api/mutations/mark_guide_not_applicable_test.exs
git commit -m "Add markGuideNotApplicable GraphQL mutation"
```

---

### Task 4: Update Existing Test to Include `notApplicable`

**Files:**
- Modify: `test/guidi_web/api/mutations/reset_all_guides_test.exs`

**Step 1: Add `notApplicable` to existing query fragments**

In `test/guidi_web/api/mutations/reset_all_guides_test.exs`, update the `@mutation` to include `notApplicable`:

```graphql
mutation ResetAllGuides($userId: String!) {
  resetAllGuides(userId: $userId) {
    guides {
      guideId
      completedSteps
      totalSteps
      skipped
      notApplicable
      completedAt
    }
  }
}
```

**Step 2: Run tests to verify they pass**

Run: `mix test test/guidi_web/api/mutations/reset_all_guides_test.exs`
Expected: PASS

**Step 3: Commit**

```bash
git add test/guidi_web/api/mutations/reset_all_guides_test.exs
git commit -m "Include notApplicable in reset_all_guides test query"
```
