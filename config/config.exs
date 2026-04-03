import Config

config :guidi,
  env: config_env(),
  ecto_repos: [Guidi.Repo],
  generators: [timestamp_type: :utc_datetime]

config :guidi, Guidi.Repo,
  migration_primary_key: [type: :uuid],
  migration_foreign_key: [type: :uuid],
  migration_timestamps: [type: :utc_datetime]

config :guidi, GuidiWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [formats: [json: GuidiWeb.ErrorJSON], layout: false],
  pubsub_server: Guidi.PubSub,
  live_view: [signing_salt: "guidi_salt"]

config :guidi,
  cors_origins: "*"

config :sentry,
  client: Sentry.FinchHTTPClient

config :logger, :console,
  format: "$time [$level] $message $metadata\n",
  metadata: [:request_id]

config :phoenix, :json_library, Jason

import_config "#{config_env()}.exs"
