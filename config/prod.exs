import Config

config :sentry,
  enable_source_code_context: true,
  root_source_code_paths: [File.cwd!()]

config :logger, level: :info
