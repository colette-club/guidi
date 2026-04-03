defmodule GuidiWeb.Api.Schema.Queries.Guides do
  @moduledoc false
  use GuidiWeb, :type

  alias GuidiWeb.Api.Resolvers.Guides, as: Resolver

  object :guide_queries do
    field :guide_state, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      resolve &Resolver.guide_state/3
    end
  end
end
