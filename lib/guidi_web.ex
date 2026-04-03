defmodule GuidiWeb do
  @moduledoc false

  def static_paths, do: ~w(robots.txt)

  def router do
    quote do
      use Phoenix.Router, helpers: false
      import Plug.Conn
      import Phoenix.Controller
    end
  end

  def type do
    quote do
      use Absinthe.Schema.Notation
      import Absinthe.Resolution.Helpers
    end
  end

  def verified_routes do
    quote do
      use Phoenix.VerifiedRoutes,
        endpoint: GuidiWeb.Endpoint,
        router: GuidiWeb.Router,
        statics: GuidiWeb.static_paths()
    end
  end

  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
