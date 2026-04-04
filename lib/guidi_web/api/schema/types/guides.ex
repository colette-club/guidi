defmodule GuidiWeb.Api.Schema.Types.Guides do
  @moduledoc false
  use GuidiWeb, :type

  object :guide_progress do
    field :guide_id, non_null(:string)
    field :completed_steps, non_null(:integer)
    field :total_steps, non_null(:integer)
    field :skipped, non_null(:boolean)
    field :not_applicable, non_null(:boolean)
    field :completed_at, non_null(:datetime)
  end

  object :guide_state do
    field :guides, non_null(list_of(non_null(:guide_progress)))
  end
end
