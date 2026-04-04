defmodule GuidiWeb.Api.Mutations.ResetGuideTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation ResetGuide($userId: String!, $guideId: String!) {
    resetGuide(userId: $userId, guideId: $guideId) {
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
    raw_key = "gd_sk_test_reset_guide"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "resets a specific guide", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "welcome_v1"}
      )

    assert %{"data" => %{"resetGuide" => %{"guides" => guides}}} = result
    assert length(guides) == 1
    assert hd(guides)["guideId"] == "filters_v1"
  end

  test "returns empty guides when resetting the only guide", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "welcome_v1"}
      )

    assert %{"data" => %{"resetGuide" => %{"guides" => []}}} = result
  end
end
