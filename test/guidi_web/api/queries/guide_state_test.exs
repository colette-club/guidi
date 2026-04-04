defmodule GuidiWeb.Api.Queries.GuideStateTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @query """
  query GuideState($userId: String!) {
    guideState(userId: $userId) {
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
    raw_key = "gd_sk_test_guide_state"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "returns empty guides for new user", %{api_key: api_key} do
    result = query_gql(@query, api_key: api_key, variables: %{userId: "new_user"})

    assert %{"data" => %{"guideState" => %{"guides" => []}}} = result
  end

  test "returns guides for existing user", %{app: app, api_key: api_key} do
    insert(:guide_progress,
      app: app,
      user_id: "user_1",
      guide_id: "welcome_v1",
      completed_steps: 5,
      total_steps: 10,
      skipped: false
    )

    result = query_gql(@query, api_key: api_key, variables: %{userId: "user_1"})

    assert %{"data" => %{"guideState" => %{"guides" => [guide]}}} = result
    assert guide["guideId"] == "welcome_v1"
    assert guide["completedSteps"] == 5
    assert guide["totalSteps"] == 10
    assert guide["skipped"] == false
    assert guide["completedAt"] != nil
  end

  test "returns 401 without api key" do
    conn =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api", Jason.encode!(%{query: @query, variables: %{userId: "user_1"}}))

    assert json_response(conn, 401) == %{"error" => "Unauthorized"}
  end
end
