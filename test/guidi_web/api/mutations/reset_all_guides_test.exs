defmodule GuidiWeb.Api.Mutations.ResetAllGuidesTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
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
  """

  setup do
    raw_key = "gd_sk_test_reset_all"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "resets all guides for a user", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1"}
      )

    assert %{"data" => %{"resetAllGuides" => %{"guides" => []}}} = result
  end

  test "does not affect other users", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

    query_gql(@mutation,
      api_key: api_key,
      variables: %{userId: "user_1"}
    )

    # Verify user_2 still has their guide
    result =
      query_gql(
        """
        query GuideState($userId: String!) {
          guideState(userId: $userId) { guides { guideId } }
        }
        """,
        api_key: api_key,
        variables: %{userId: "user_2"}
      )

    assert %{"data" => %{"guideState" => %{"guides" => [_]}}} = result
  end
end
