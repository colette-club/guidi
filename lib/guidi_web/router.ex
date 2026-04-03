defmodule GuidiWeb.Router do
  use GuidiWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  pipeline :authenticated_api do
    plug GuidiWeb.Api.Plugs.AuthenticateApp
  end

  scope "/api" do
    pipe_through :api

    get "/health", GuidiWeb.HealthController, :show

    pipe_through :authenticated_api

    forward "/", Absinthe.Plug, schema: GuidiWeb.Api.Schema
  end
end
