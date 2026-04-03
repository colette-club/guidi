defmodule GuidiWeb.Router do
  use GuidiWeb, :router

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/api" do
    pipe_through :api

    get "/health", GuidiWeb.HealthController, :show
  end
end
