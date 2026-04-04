defmodule GuidiWeb.Api.Mutations.MarkGuideSeenTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation MarkGuideSeen($userId: String!, $guideId: String!, $completedSteps: Int!, $totalSteps: Int!, $skipped: Boolean!) {
    markGuideSeen(userId: $userId, guideId: $guideId, completedSteps: $completedSteps, totalSteps: $totalSteps, skipped: $skipped) {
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
    raw_key = "gd_sk_test_mark_seen"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "marks a guide as seen", %{api_key: api_key} do
    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "welcome_v1",
          completedSteps: 11,
          totalSteps: 11,
          skipped: false
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => [guide]}}} = result
    assert guide["guideId"] == "welcome_v1"
    assert guide["completedSteps"] == 11
    assert guide["totalSteps"] == 11
    assert guide["skipped"] == false
  end

  test "is idempotent - updates existing record", %{app: app, api_key: api_key} do
    insert(:guide_progress,
      app: app,
      user_id: "user_1",
      guide_id: "welcome_v1",
      completed_steps: 3,
      total_steps: 11,
      skipped: true
    )

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "welcome_v1",
          completedSteps: 11,
          totalSteps: 11,
          skipped: false
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => guides}}} = result
    assert length(guides) == 1
    assert hd(guides)["completedSteps"] == 11
    assert hd(guides)["skipped"] == false
  end

  test "records a skipped guide", %{api_key: api_key} do
    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "filters_v1",
          completedSteps: 3,
          totalSteps: 11,
          skipped: true
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => [guide]}}} = result
    assert guide["completedSteps"] == 3
    assert guide["skipped"] == true
  end
end
