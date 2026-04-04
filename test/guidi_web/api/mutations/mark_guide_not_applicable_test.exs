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
    conn =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api", Jason.encode!(%{query: @mutation, variables: %{userId: "user_1", guideId: "returning_user_v1"}}))

    assert json_response(conn, 401) == %{"error" => "Unauthorized"}
  end
end
