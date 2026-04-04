defmodule GuidiWeb.Api.Schema.Mutations.Guides do
  @moduledoc false
  use GuidiWeb, :type

  alias GuidiWeb.Api.Resolvers.Guides, as: Resolver

  object :guide_mutations do
    field :mark_guide_seen, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      arg :guide_id, non_null(:string)
      arg :completed_steps, non_null(:integer)
      arg :total_steps, non_null(:integer)
      arg :skipped, non_null(:boolean)
      resolve &Resolver.mark_guide_seen/3
    end

    field :reset_guide, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      arg :guide_id, non_null(:string)
      resolve &Resolver.reset_guide/3
    end

    field :reset_all_guides, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      resolve &Resolver.reset_all_guides/3
    end

    field :mark_guide_not_applicable, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      arg :guide_id, non_null(:string)
      resolve &Resolver.mark_guide_not_applicable/3
    end
  end
end
