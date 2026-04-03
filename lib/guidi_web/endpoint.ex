defmodule GuidiWeb.Endpoint do
  use Sentry.PlugCapture
  use Phoenix.Endpoint, otp_app: :guidi

  if code_reloading? do
    plug Phoenix.CodeReloader
    plug Phoenix.Ecto.CheckRepoStatus, otp_app: :guidi
  end

  plug Plug.RequestId
  plug Plug.Telemetry, event_prefix: [:phoenix, :endpoint]

  plug Plug.Parsers,
    parsers: [:urlencoded, :multipart, :json],
    pass: ["*/*"],
    json_decoder: Phoenix.json_library()

  plug Sentry.PlugContext
  plug Plug.MethodOverride
  plug Plug.Head

  plug Corsica,
    allow_headers: ["content-type", "authorization"],
    allow_methods: ["GET", "POST", "OPTIONS"],
    origins: Application.compile_env!(:guidi, :cors_origins)

  plug GuidiWeb.Router
end
