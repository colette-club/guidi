defmodule GuidiWeb.Api.Schema do
  @moduledoc false

  use Absinthe.Schema

  alias GuidiWeb.Api.Middlewares.{ErrorHandler, SafeResolution}
  alias GuidiWeb.Api.Schema.{Mutations, Queries, Types}

  import_types(Absinthe.Type.Custom)
  import_types(Types.Guides)
  import_types(Queries.Guides)
  import_types(Mutations.Guides)

  query do
    import_fields(:guide_queries)
  end

  mutation do
    import_fields(:guide_mutations)
  end

  def middleware(middleware, _field, _object),
    do: SafeResolution.apply(middleware) ++ [ErrorHandler]
end
