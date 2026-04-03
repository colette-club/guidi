import Config

config :guidi, Guidi.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "guidi_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: System.schedulers_online() * 2

config :guidi, GuidiWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "test_secret_key_base_that_is_at_least_64_bytes_long_for_guidi_application_test",
  server: false

config :logger, level: :error

config :phoenix, :plug_init_mode, :runtime
