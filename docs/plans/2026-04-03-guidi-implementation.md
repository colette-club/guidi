# Guidi Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a multi-tenant Elixir/Phoenix GraphQL service that tracks in-app guide progress per user, scoped by API key.

**Architecture:** Single Phoenix app with one GraphQL API at `/api`. API key auth via plug, Ecto/PostgreSQL for storage, Absinthe for GraphQL. Follows fahrtenfinder_api conventions exactly (ExError, Schema macro, middleware chain, test patterns).

**Tech Stack:** Elixir 1.18.3, Phoenix 1.8, Ecto 3.13, Absinthe 1.9, PostgreSQL, Fly.io (colette org)

**Reference project:** `/Users/christian/Projekte/frohe_fahrt/fahrtenfinder_api`
**Design document:** `/Users/christian/Desktop/guidi/docs/plans/2026-04-03-guidi-design.md`

---

### Task 1: Bootstrap Phoenix project

**Files:**
- Create: `mix.exs`
- Create: `lib/guidi/application.ex`
- Create: `lib/guidi/repo.ex`
- Create: `lib/guidi/release.ex`
- Create: `lib/guidi_web.ex`
- Create: `lib/guidi_web/endpoint.ex`
- Create: `lib/guidi_web/router.ex`
- Create: `lib/guidi_web/telemetry.ex`
- Create: `config/config.exs`
- Create: `config/dev.exs`
- Create: `config/test.exs`
- Create: `config/prod.exs`
- Create: `config/runtime.exs`
- Create: `test/test_helper.exs`
- Create: `test/support/data_case.ex`
- Create: `test/support/conn_case.ex`
- Create: `.formatter.exs`
- Create: `.gitignore`
- Create: `.tool-versions`

**Step 1: Generate the Phoenix project**

Run:
```bash
cd /Users/christian/Desktop && mix phx.new guidi --no-html --no-assets --no-live --no-mailer --no-dashboard --database postgres
```

Note: This will try to create the `guidi` directory. Since it already exists (with the design doc), answer `Y` when prompted to proceed. The generator won't overwrite existing files.

Expected: Project scaffolded with Phoenix boilerplate.

**Step 2: Update mix.exs with correct dependencies**

Replace the `deps` function in `mix.exs` with:

```elixir
defp deps do
  [
    {:phoenix, "~> 1.8"},
    {:phoenix_ecto, "~> 4.7"},
    {:ecto_sql, "~> 3.13"},
    {:postgrex, ">= 0.0.0"},
    {:telemetry_metrics, "~> 1.1"},
    {:telemetry_poller, "~> 1.3"},
    {:dns_cluster, "~> 0.2"},
    {:bandit, "~> 1.10"},
    {:jason, "~> 1.2"},
    {:absinthe, "~> 1.9"},
    {:absinthe_plug, "~> 1.5"},
    {:corsica, "~> 2.1"},
    {:sentry, "~> 11.0"},
    {:finch, "~> 0.21"},
    {:ex_machina, "~> 2.8", only: [:test]},
    {:gql_case, "~> 0.6", only: [:test]},
    {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
    {:sobelow, "~> 0.14", only: [:dev, :test], runtime: false}
  ]
end
```

Also update the `project` function:
- Set `elixirc_options: [warnings_as_errors: true]`
- Set `elixir: "~> 1.18"`

And update `aliases`:
```elixir
defp aliases do
  [
    setup: ["deps.get", "ecto.setup"],
    "ecto.setup": ["ecto.create", "ecto.migrate"],
    "ecto.reset": ["ecto.drop", "ecto.setup"],
    test: ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
  ]
end
```

**Step 3: Update config/config.exs**

Replace with:
```elixir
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
```

**Step 4: Update config/dev.exs**

Replace with:
```elixir
import Config

config :guidi, Guidi.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "guidi_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

config :guidi, GuidiWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4000],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "dev_secret_key_base_that_is_at_least_64_bytes_long_for_guidi_application_dev"

config :logger, :console, level: :debug

config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime
```

**Step 5: Update config/test.exs**

Replace with:
```elixir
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
```

**Step 6: Update config/prod.exs**

Replace with:
```elixir
import Config

config :sentry,
  enable_source_code_context: true,
  root_source_code_paths: [File.cwd!()]

config :logger, level: :info
```

**Step 7: Update config/runtime.exs**

Replace with:
```elixir
import Config

if System.get_env("PHX_SERVER") do
  config :guidi, GuidiWeb.Endpoint, server: true
end

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise "environment variable DATABASE_URL is missing."

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :guidi, Guidi.Repo,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise "environment variable SECRET_KEY_BASE is missing."

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :guidi, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :guidi, GuidiWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [ip: {0, 0, 0, 0, 0, 0, 0, 0}, port: port],
    secret_key_base: secret_key_base

  sentry_dsn = System.get_env("SENTRY_DSN")

  if sentry_dsn do
    config :sentry,
      dsn: sentry_dsn,
      environment_name: System.get_env("SENTRY_ENV") || "prod"
  end
end
```

**Step 8: Update lib/guidi/application.ex**

Replace with:
```elixir
defmodule Guidi.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    add_logger_sentry_handler()

    children = [
      GuidiWeb.Telemetry,
      Guidi.Repo,
      {DNSCluster, query: Application.get_env(:guidi, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Guidi.PubSub},
      {Finch, name: Guidi.Finch},
      GuidiWeb.Endpoint
    ]

    opts = [strategy: :one_for_one, name: Guidi.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def config_change(changed, _new, removed) do
    GuidiWeb.Endpoint.config_change(changed, removed)
    :ok
  end

  defp add_logger_sentry_handler do
    :logger.add_handler(:sentry_handler, Sentry.LoggerHandler, %{
      config: %{metadata: [:file, :line]}
    })
  end
end
```

**Step 9: Update lib/guidi_web.ex**

Replace with:
```elixir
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
```

**Step 10: Update lib/guidi_web/endpoint.ex**

Replace with:
```elixir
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
```

**Step 11: Update lib/guidi_web/router.ex**

Replace with:
```elixir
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
```

**Step 12: Create lib/guidi_web/health_controller.ex**

```elixir
defmodule GuidiWeb.HealthController do
  use Phoenix.Controller, formats: [:json]

  def show(conn, _params) do
    json(conn, %{status: "ok"})
  end
end
```

**Step 13: Create lib/guidi_web/error_json.ex**

```elixir
defmodule GuidiWeb.ErrorJSON do
  def render(template, _assigns) do
    %{errors: %{detail: Phoenix.Controller.status_message_from_template(template)}}
  end
end
```

**Step 14: Update lib/guidi/repo.ex**

Replace with:
```elixir
defmodule Guidi.Repo do
  use Ecto.Repo,
    otp_app: :guidi,
    adapter: Ecto.Adapters.Postgres
end
```

**Step 15: Create lib/guidi/release.ex**

```elixir
defmodule Guidi.Release do
  @moduledoc """
  Used for executing DB release tasks when run in production without Mix installed.
  """
  @app :guidi

  def migrate do
    load_app()

    for repo <- repos() do
      {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :up, all: true))
    end
  end

  def rollback(repo, version) do
    load_app()
    {:ok, _, _} = Ecto.Migrator.with_repo(repo, &Ecto.Migrator.run(&1, :down, to: version))
  end

  defp repos do
    Application.fetch_env!(@app, :ecto_repos)
  end

  defp load_app do
    Application.load(@app)
  end
end
```

**Step 16: Update test/test_helper.exs**

Replace with:
```elixir
{:ok, _} = Application.ensure_all_started(:ex_machina)

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(Guidi.Repo, :manual)
```

**Step 17: Update test/support/data_case.ex**

Replace with:
```elixir
defmodule Guidi.DataCase do
  @moduledoc false

  use ExUnit.CaseTemplate

  alias Ecto.Adapters.SQL.Sandbox

  using do
    quote do
      import Guidi.DataCase
      import Guidi.Factory

      alias Ecto.UUID
      alias Guidi.Repo
    end
  end

  setup tags do
    Guidi.DataCase.setup_sandbox(tags)
    :ok
  end

  def setup_sandbox(tags) do
    pid = Sandbox.start_owner!(Guidi.Repo, shared: not tags[:async])
    on_exit(fn -> Sandbox.stop_owner(pid) end)
  end

  def errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
```

**Step 18: Update test/support/conn_case.ex**

Replace with:
```elixir
defmodule GuidiWeb.ConnCase do
  @moduledoc false

  use ExUnit.CaseTemplate

  using do
    quote do
      @endpoint GuidiWeb.Endpoint

      import Plug.Conn
      import Phoenix.ConnTest
      import GuidiWeb.ConnCase
      import Guidi.DataCase, only: [errors_on: 1]
      import Guidi.Factory

      alias Guidi.Repo
    end
  end

  setup tags do
    Guidi.DataCase.setup_sandbox(tags)
    {:ok, conn: Phoenix.ConnTest.build_conn()}
  end
end
```

**Step 19: Create test/support/factory.ex** (empty for now)

```elixir
defmodule Guidi.Factory do
  use ExMachina.Ecto, repo: Guidi.Repo
end
```

**Step 20: Create .tool-versions**

```
elixir 1.18.4-otp-27
erlang 27.3
```

**Step 21: Install deps and verify project compiles**

Run:
```bash
cd /Users/christian/Desktop/guidi && mix deps.get && mix compile
```
Expected: Compilation succeeds with no errors.

**Step 22: Create database and run tests**

Run:
```bash
cd /Users/christian/Desktop/guidi && mix ecto.create && mix test
```
Expected: Database created, tests pass (should be 0 tests at this point or just the default generated test).

**Step 23: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Bootstrap Phoenix project with deps and config"
```

---

### Task 2: Schema macro and ExError system

**Files:**
- Create: `lib/guidi/schema.ex`
- Create: `lib/guidi/ex_error.ex`
- Create: `lib/guidi/errors/unauthenticated_error.ex`
- Create: `lib/guidi/errors/not_found_error.ex`
- Create: `lib/guidi/errors/validation_error.ex`
- Create: `lib/guidi/errors/unhandled_error.ex`

**Step 1: Create lib/guidi/schema.ex**

```elixir
defmodule Guidi.Schema do
  @moduledoc false

  def schema do
    quote do
      use Ecto.Schema
      import Ecto.Changeset

      @primary_key {:id, :binary_id, autogenerate: true}
      @foreign_key_type :binary_id
      @timestamps_opts [type: :utc_datetime]
    end
  end

  defmacro __using__(which) when is_atom(which) do
    apply(__MODULE__, which, [])
  end
end
```

**Step 2: Create lib/guidi/ex_error.ex**

Copy the exact ExError module from fahrtenfinder, replacing `Fahrtenfinder` with `Guidi`:

```elixir
defmodule Guidi.ExError do
  @moduledoc """
  Defines macros to use ExError.
  """

  alias __MODULE__

  @type t :: %{
          required(:__struct__) => module,
          required(:__ex_error__) => true,
          optional(atom) => any
        }

  @callback new(term) :: t

  defmacro defexerror(fields, opts \\ []) do
    quote bind_quoted: [fields: fields, opts: opts] do
      Elixir.Kernel.@(behaviour(ExError))

      @ex_error_opts opts

      defstruct(
        [
          __ex_error__: true,
          error_code: __MODULE__ |> to_string() |> String.split(".") |> List.last()
        ] ++ fields
      )

      Elixir.Kernel.@(impl(true))

      def new(args \\ []) when Kernel.is_list(args) do
        struct = __struct__()
        {valid, invalid} = Enum.split_with(args, fn {k, _} -> Map.has_key?(struct, k) end)

        verify_invalid_provided_keys(invalid)
        verify_valid_provided_keys(valid)

        Kernel.struct!(struct, valid)
      end

      defp verify_invalid_provided_keys(provided_keys) do
        case provided_keys do
          [] ->
            :ok

          _ ->
            IO.warn(
              "the following fields are unknown when defining " <>
                "#{Kernel.inspect(__MODULE__)}: #{Kernel.inspect(provided_keys)}. " <>
                "Please make sure to only give known fields."
            )
        end
      end

      defp verify_valid_provided_keys(provided_keys) do
        required_keys = Keyword.get(@ex_error_opts, :required_fields, [])

        provided_required_keys =
          provided_keys
          |> Map.new()
          |> Map.take(required_keys)
          |> Map.keys()

        case required_keys -- provided_required_keys do
          [] ->
            :ok

          missing_keys ->
            raise ArgumentError,
                  "the following fields must also be given when building " <>
                    "struct #{inspect(__MODULE__)}: #{inspect(missing_keys)}"
        end
      end

      defoverridable new: 1

      def error_code, do: Map.get(__struct__(), :error_code)

      def spec,
        do: %{error_code: error_code(), fields: all_fields(), required_fields: required_fields()}

      defp all_fields,
        do: (__struct__() |> Map.keys()) -- [:__struct__, :__ex_error__]

      defp required_fields,
        do: Keyword.get(@ex_error_opts, :required_fields, [])
    end
  end

  defmacro is_ex_error(term) do
    case __CALLER__.context do
      nil ->
        ex_error_without_context?(term)

      :match ->
        invalid_match!(:is_ex_error)

      :guard ->
        ex_error_guard?(term)
    end
  end

  defmacro is_ex_error(term, name) do
    case __CALLER__.context do
      nil ->
        ex_error_without_context?(term, name)

      :match ->
        invalid_match!(:is_ex_error)

      :guard ->
        ex_error_guard?(term, name)
    end
  end

  defp ex_error_without_context?(term) do
    quote do
      case unquote(term) do
        %_{__ex_error__: true} -> true
        _ -> false
      end
    end
  end

  defp ex_error_without_context?(term, name) do
    quote do
      case unquote(name) do
        name when is_atom(name) ->
          case unquote(term) do
            %{__struct__: ^name, __ex_error__: true} -> true
            _ -> false
          end

        _ ->
          raise ArgumentError
      end
    end
  end

  defp ex_error_guard?(term) do
    quote do
      is_map(unquote(term)) and :erlang.is_map_key(:__struct__, unquote(term)) and
        is_atom(:erlang.map_get(:__struct__, unquote(term))) and
        :erlang.is_map_key(:__ex_error__, unquote(term)) and
        :erlang.map_get(:__ex_error__, unquote(term)) == true
    end
  end

  defp ex_error_guard?(term, name) do
    quote do
      is_map(unquote(term)) and
        (is_atom(unquote(name)) or :fail) and
        :erlang.is_map_key(:__struct__, unquote(term)) and
        :erlang.map_get(:__struct__, unquote(term)) == unquote(name) and
        :erlang.is_map_key(:__ex_error__, unquote(term)) and
        :erlang.map_get(:__ex_error__, unquote(term)) == true
    end
  end

  defp invalid_match!(exp) do
    raise ArgumentError,
          "invalid expression in match, #{exp} is not allowed in patterns " <>
            "such as function clauses, case clauses or on the left side of the = operator"
  end

  defmacro __using__(_opts) do
    quote do
      import ExError
    end
  end
end
```

Note: the `__using__` macro imports `ExError` (the alias set at the top of the module via `alias __MODULE__`). This is the same pattern as fahrtenfinder.

**Step 3: Create error modules**

`lib/guidi/errors/unauthenticated_error.ex`:
```elixir
defmodule Guidi.Errors.UnauthenticatedError do
  @moduledoc false

  use Guidi.ExError

  defexerror(message: "You must be authenticated")
end
```

`lib/guidi/errors/not_found_error.ex`:
```elixir
defmodule Guidi.Errors.NotFoundError do
  @moduledoc false

  use Guidi.ExError

  defexerror(
    [:fields, :type, message: "No records found with the given field values"],
    required_fields: [:fields, :type]
  )
end
```

`lib/guidi/errors/validation_error.ex`:
```elixir
defmodule Guidi.Errors.ValidationError do
  @moduledoc false

  use Guidi.ExError

  defexerror([:reasons, :field, message: "A validation failed"],
    required_fields: [:reasons, :field]
  )
end
```

`lib/guidi/errors/unhandled_error.ex`:
```elixir
defmodule Guidi.Errors.UnhandledError do
  @moduledoc false

  use Guidi.ExError

  defexerror([:error, message: "An unhandled error occurred"], required_fields: [:error])
end
```

**Step 4: Verify compilation**

Run: `cd /Users/christian/Desktop/guidi && mix compile`
Expected: Compiles with no errors.

**Step 5: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add Schema macro and ExError system with error types"
```

---

### Task 3: Apps context (schema, context, migration)

**Files:**
- Create: `lib/guidi/apps/app.ex`
- Create: `lib/guidi/apps/apps.ex`
- Create: `priv/repo/migrations/TIMESTAMP_create_apps.exs`
- Test: `test/guidi/apps_test.exs`

**Step 1: Write the failing test**

`test/guidi/apps_test.exs`:
```elixir
defmodule Guidi.AppsTest do
  use Guidi.DataCase, async: true

  alias Guidi.Apps

  describe "get_app_by_api_key/1" do
    test "returns app when key matches" do
      raw_key = "gd_sk_test123"
      app = insert(:app, api_key_raw: raw_key)

      assert {:ok, found} = Apps.get_app_by_api_key(raw_key)
      assert found.id == app.id
    end

    test "returns error when key does not match" do
      insert(:app, api_key_raw: "gd_sk_test123")

      assert {:error, :not_found} = Apps.get_app_by_api_key("gd_sk_wrong")
    end

    test "returns error when no apps exist" do
      assert {:error, :not_found} = Apps.get_app_by_api_key("gd_sk_nonexistent")
    end
  end

  describe "create_app/1" do
    test "creates an app with hashed api_key" do
      raw_key = "gd_sk_" <> Base.url_encode64(:crypto.strong_rand_bytes(24))
      hashed_key = :crypto.hash(:sha256, raw_key) |> Base.encode16(case: :lower)

      assert {:ok, app} = Apps.create_app(%{name: "test_app", api_key: hashed_key})
      assert app.name == "test_app"
      assert app.api_key == hashed_key
    end
  end
end
```

**Step 2: Create the migration**

Run: `cd /Users/christian/Desktop/guidi && mix ecto.gen.migration create_apps`

Then replace the generated file content with:
```elixir
defmodule Guidi.Repo.Migrations.CreateApps do
  use Ecto.Migration

  def change do
    create table(:apps) do
      add :name, :string, null: false
      add :api_key, :string, null: false

      timestamps()
    end

    create unique_index(:apps, [:api_key])
    create unique_index(:apps, [:name])
  end
end
```

**Step 3: Create the App schema**

`lib/guidi/apps/app.ex`:
```elixir
defmodule Guidi.Apps.App do
  @moduledoc false

  use Guidi.Schema, :schema

  schema "apps" do
    field :name, :string
    field :api_key, :string

    timestamps()
  end

  def changeset(app, attrs) do
    app
    |> cast(attrs, [:name, :api_key])
    |> validate_required([:name, :api_key])
    |> unique_constraint(:api_key)
    |> unique_constraint(:name)
  end
end
```

**Step 4: Create the Apps context**

`lib/guidi/apps/apps.ex`:
```elixir
defmodule Guidi.Apps do
  @moduledoc """
  The Apps context.
  """

  alias Guidi.Apps.App
  alias Guidi.Repo

  @doc """
  Finds an app by raw API key. Hashes the key and looks up the match.
  """
  def get_app_by_api_key(raw_key) when is_binary(raw_key) do
    hashed_key = hash_api_key(raw_key)

    case Repo.get_by(App, api_key: hashed_key) do
      nil -> {:error, :not_found}
      app -> {:ok, app}
    end
  end

  @doc """
  Creates an app with an already-hashed API key.
  """
  def create_app(attrs) do
    %App{}
    |> App.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Hashes a raw API key using SHA-256.
  """
  def hash_api_key(raw_key) do
    :crypto.hash(:sha256, raw_key) |> Base.encode16(case: :lower)
  end
end
```

**Step 5: Update the factory**

Add to `test/support/factory.ex`:
```elixir
defmodule Guidi.Factory do
  use ExMachina.Ecto, repo: Guidi.Repo

  alias Guidi.Apps

  def app_factory(attrs) do
    raw_key = Map.get(attrs, :api_key_raw, "gd_sk_" <> Base.url_encode64(:crypto.strong_rand_bytes(24)))
    hashed_key = Apps.hash_api_key(raw_key)

    %Guidi.Apps.App{
      name: sequence(:app_name, &"app-#{&1}"),
      api_key: hashed_key
    }
    |> merge_attributes(Map.drop(attrs, [:api_key_raw]))
    |> evaluate_lazy_attributes()
  end
end
```

**Step 6: Run migration and tests**

Run:
```bash
cd /Users/christian/Desktop/guidi && mix ecto.migrate && mix test test/guidi/apps_test.exs
```
Expected: All 3 tests pass.

**Step 7: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add Apps context with API key authentication"
```

---

### Task 4: GuideProgress context (schema, context, migration)

**Files:**
- Create: `lib/guidi/guides/guide_progress.ex`
- Create: `lib/guidi/guides/guides.ex`
- Create: `priv/repo/migrations/TIMESTAMP_create_guide_progresses.exs`
- Test: `test/guidi/guides_test.exs`

**Step 1: Write the failing test**

`test/guidi/guides_test.exs`:
```elixir
defmodule Guidi.GuidesTest do
  use Guidi.DataCase, async: true

  alias Guidi.Guides

  setup do
    app = insert(:app)
    %{app: app}
  end

  describe "list_guide_progresses/2" do
    test "returns empty list when no progresses exist", %{app: app} do
      assert [] = Guides.list_guide_progresses(app.id, "user_1")
    end

    test "returns progresses for the given app and user", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")
      insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

      progresses = Guides.list_guide_progresses(app.id, "user_1")
      assert length(progresses) == 2
      assert Enum.all?(progresses, &(&1.user_id == "user_1"))
    end

    test "does not return progresses from other apps", %{app: app} do
      other_app = insert(:app)
      insert(:guide_progress, app: other_app, user_id: "user_1", guide_id: "welcome_v1")

      assert [] = Guides.list_guide_progresses(app.id, "user_1")
    end
  end

  describe "upsert_guide_progress/2" do
    test "inserts a new guide progress", %{app: app} do
      attrs = %{
        app_id: app.id,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 5,
        total_steps: 10,
        skipped: false
      }

      assert {:ok, progress} = Guides.upsert_guide_progress(attrs)
      assert progress.guide_id == "welcome_v1"
      assert progress.completed_steps == 5
      assert progress.completed_at != nil
    end

    test "updates existing guide progress on conflict", %{app: app} do
      insert(:guide_progress,
        app: app,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 3,
        total_steps: 10,
        skipped: true
      )

      attrs = %{
        app_id: app.id,
        user_id: "user_1",
        guide_id: "welcome_v1",
        completed_steps: 10,
        total_steps: 10,
        skipped: false
      }

      assert {:ok, progress} = Guides.upsert_guide_progress(attrs)
      assert progress.completed_steps == 10
      assert progress.skipped == false

      assert length(Guides.list_guide_progresses(app.id, "user_1")) == 1
    end
  end

  describe "delete_guide_progress/3" do
    test "deletes a specific guide progress", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

      assert :ok = Guides.delete_guide_progress(app.id, "user_1", "welcome_v1")
      assert length(Guides.list_guide_progresses(app.id, "user_1")) == 1
    end

    test "returns ok even when nothing to delete", %{app: app} do
      assert :ok = Guides.delete_guide_progress(app.id, "user_1", "nonexistent")
    end
  end

  describe "delete_all_guide_progresses/2" do
    test "deletes all guide progresses for a user", %{app: app} do
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
      insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")
      insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

      assert :ok = Guides.delete_all_guide_progresses(app.id, "user_1")
      assert [] = Guides.list_guide_progresses(app.id, "user_1")
      assert length(Guides.list_guide_progresses(app.id, "user_2")) == 1
    end
  end
end
```

**Step 2: Create the migration**

Run: `cd /Users/christian/Desktop/guidi && mix ecto.gen.migration create_guide_progresses`

Replace content:
```elixir
defmodule Guidi.Repo.Migrations.CreateGuideProgresses do
  use Ecto.Migration

  def change do
    create table(:guide_progresses) do
      add :app_id, references(:apps, type: :uuid, on_delete: :delete_all), null: false
      add :user_id, :string, null: false
      add :guide_id, :string, null: false
      add :completed_steps, :integer, null: false
      add :total_steps, :integer, null: false
      add :skipped, :boolean, null: false, default: false
      add :completed_at, :utc_datetime, null: false

      timestamps()
    end

    create unique_index(:guide_progresses, [:app_id, :user_id, :guide_id])
    create index(:guide_progresses, [:app_id, :user_id])
  end
end
```

**Step 3: Create the GuideProgress schema**

`lib/guidi/guides/guide_progress.ex`:
```elixir
defmodule Guidi.Guides.GuideProgress do
  @moduledoc false

  use Guidi.Schema, :schema

  schema "guide_progresses" do
    field :user_id, :string
    field :guide_id, :string
    field :completed_steps, :integer
    field :total_steps, :integer
    field :skipped, :boolean, default: false
    field :completed_at, :utc_datetime

    belongs_to :app, Guidi.Apps.App

    timestamps()
  end

  def changeset(progress, attrs) do
    progress
    |> cast(attrs, [:app_id, :user_id, :guide_id, :completed_steps, :total_steps, :skipped, :completed_at])
    |> validate_required([:app_id, :user_id, :guide_id, :completed_steps, :total_steps, :skipped, :completed_at])
    |> foreign_key_constraint(:app_id)
    |> unique_constraint([:app_id, :user_id, :guide_id])
  end
end
```

**Step 4: Create the Guides context**

`lib/guidi/guides/guides.ex`:
```elixir
defmodule Guidi.Guides do
  @moduledoc """
  The Guides context.
  """

  import Ecto.Query

  alias Guidi.Guides.GuideProgress
  alias Guidi.Repo

  def list_guide_progresses(app_id, user_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id)
    |> Repo.all()
  end

  def upsert_guide_progress(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    attrs = Map.put(attrs, :completed_at, now)

    %GuideProgress{}
    |> GuideProgress.changeset(attrs)
    |> Repo.insert(
      on_conflict: {:replace, [:completed_steps, :total_steps, :skipped, :completed_at, :updated_at]},
      conflict_target: [:app_id, :user_id, :guide_id],
      returning: true
    )
  end

  def delete_guide_progress(app_id, user_id, guide_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id and gp.guide_id == ^guide_id)
    |> Repo.delete_all()

    :ok
  end

  def delete_all_guide_progresses(app_id, user_id) do
    GuideProgress
    |> where([gp], gp.app_id == ^app_id and gp.user_id == ^user_id)
    |> Repo.delete_all()

    :ok
  end
end
```

**Step 5: Update the factory**

Add to `test/support/factory.ex` inside the module:
```elixir
def guide_progress_factory do
  %Guidi.Guides.GuideProgress{
    app: build(:app),
    user_id: sequence(:user_id, &"user_#{&1}"),
    guide_id: sequence(:guide_id, &"guide_#{&1}"),
    completed_steps: 5,
    total_steps: 10,
    skipped: false,
    completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
  }
end
```

**Step 6: Run migration and tests**

Run:
```bash
cd /Users/christian/Desktop/guidi && mix ecto.migrate && mix test test/guidi/guides_test.exs
```
Expected: All tests pass.

**Step 7: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add Guides context with GuideProgress schema and CRUD"
```

---

### Task 5: GraphQL middlewares

**Files:**
- Create: `lib/guidi_web/api/middlewares/error_handler.ex`
- Create: `lib/guidi_web/api/middlewares/safe_resolution.ex`

**Step 1: Create lib/guidi_web/api/middlewares/safe_resolution.ex**

```elixir
defmodule GuidiWeb.Api.Middlewares.SafeResolution do
  @moduledoc false

  require Logger

  alias Absinthe.Resolution
  alias Guidi.Errors

  @behaviour Absinthe.Middleware

  @spec apply(list()) :: list()
  def apply(middlewares) when is_list(middlewares) do
    Enum.map(middlewares, fn
      {{Resolution, :call}, resolver} -> {__MODULE__, resolver}
      other -> other
    end)
  end

  @impl true
  def call(resolution, resolver) do
    Resolution.call(resolution, resolver)
  rescue
    exception ->
      Sentry.capture_exception(exception, stacktrace: __STACKTRACE__)
      error = Exception.format(:error, exception, __STACKTRACE__)
      Logger.error(error)

      Resolution.put_result(
        resolution,
        {:error, Errors.UnhandledError.new(error: error)}
      )
  end
end
```

**Step 2: Create lib/guidi_web/api/middlewares/error_handler.ex**

```elixir
defmodule GuidiWeb.Api.Middlewares.ErrorHandler do
  @moduledoc false

  @behaviour Absinthe.Middleware

  use Guidi.ExError

  alias Ecto.Changeset
  alias Guidi.Errors

  @impl true
  def call(resolution, _config) do
    errors =
      resolution.errors
      |> Enum.map(&normalize/1)
      |> List.flatten()
      |> Enum.map(&to_absinthe_format/1)

    %{resolution | errors: errors}
  end

  defp normalize({:error, error}) when is_ex_error(error), do: handle(error)

  defp normalize({:error, _operation, %Changeset{} = changeset, _changes}),
    do: handle(changeset)

  defp normalize({:error, %Changeset{} = changeset}),
    do: handle(changeset)

  defp normalize(other), do: handle(other)

  defp handle(error) when is_ex_error(error), do: error

  defp handle(errors) when is_list(errors), do: Enum.map(errors, &handle/1)

  defp handle(%Changeset{} = changeset) do
    changeset
    |> traverse_changeset()
    |> build_validation_error()
  end

  defp handle(other), do: Errors.UnhandledError.new(error: inspect(other))

  defp traverse_changeset(%Changeset{} = changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end

  defp build_validation_error(%{} = traversed_changeset) do
    Enum.map(traversed_changeset, fn
      {k, v} when is_list(v) ->
        Errors.ValidationError.new(reasons: v, field: k)

      {_k, %{} = map} ->
        build_validation_error(map)
    end)
  end

  defp to_absinthe_format(error) when is_ex_error(error) do
    error = Map.from_struct(error)

    extensions_content =
      error
      |> Map.drop([:message, :path, :__ex_error__])
      |> Map.new(fn {key, value} ->
        formatted_key =
          key
          |> Atom.to_string()
          |> Macro.camelize()
          |> downcase_first_character()

        {formatted_key, value}
      end)

    Map.put(error, :extensions, extensions_content)
  end

  defp to_absinthe_format(error), do: error

  defp downcase_first_character(string) when is_binary(string) do
    with <<c::utf8, rest::binary>> <- string,
         do: String.downcase(<<c>>) <> rest
  end
end
```

**Step 3: Verify compilation**

Run: `cd /Users/christian/Desktop/guidi && mix compile`
Expected: Compiles with no errors.

**Step 4: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add GraphQL middlewares (SafeResolution, ErrorHandler)"
```

---

### Task 6: Authentication plug

**Files:**
- Create: `lib/guidi_web/api/plugs/authenticate_app.ex`
- Test: `test/guidi_web/api/plugs/authenticate_app_test.exs`

**Step 1: Write the failing test**

`test/guidi_web/api/plugs/authenticate_app_test.exs`:
```elixir
defmodule GuidiWeb.Api.Plugs.AuthenticateAppTest do
  use GuidiWeb.ConnCase, async: true

  alias GuidiWeb.Api.Plugs.AuthenticateApp

  describe "call/2" do
    test "sets current_app in absinthe context when valid key", %{conn: conn} do
      raw_key = "gd_sk_test_valid_key"
      app = insert(:app, api_key_raw: raw_key)

      conn =
        conn
        |> put_req_header("authorization", "Bearer #{raw_key}")
        |> AuthenticateApp.call([])

      assert conn.private[:absinthe][:context][:current_app].id == app.id
      refute conn.halted
    end

    test "returns 401 when key is invalid", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer gd_sk_invalid")
        |> AuthenticateApp.call([])

      assert conn.halted
      assert conn.status == 401
    end

    test "returns 401 when no authorization header", %{conn: conn} do
      conn = AuthenticateApp.call(conn, [])

      assert conn.halted
      assert conn.status == 401
    end
  end
end
```

**Step 2: Create the plug**

`lib/guidi_web/api/plugs/authenticate_app.ex`:
```elixir
defmodule GuidiWeb.Api.Plugs.AuthenticateApp do
  @moduledoc false

  @behaviour Plug

  import Plug.Conn

  alias Guidi.Apps

  def init(opts), do: opts

  def call(conn, _opts) do
    with ["Bearer " <> api_key] <- get_req_header(conn, "authorization"),
         {:ok, app} <- Apps.get_app_by_api_key(api_key) do
      context =
        conn.private
        |> Map.get(:absinthe, %{})
        |> Map.get(:context, %{})
        |> Map.put(:current_app, app)

      Absinthe.Plug.put_options(conn, context: context)
    else
      _ ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(401, Jason.encode!(%{error: "Unauthorized"}))
        |> halt()
    end
  end
end
```

**Step 3: Run tests**

Run: `cd /Users/christian/Desktop/guidi && mix test test/guidi_web/api/plugs/authenticate_app_test.exs`
Expected: All 3 tests pass.

**Step 4: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add AuthenticateApp plug for API key authentication"
```

---

### Task 7: GraphQL schema, types, queries, mutations, resolvers

**Files:**
- Create: `lib/guidi_web/api/schema.ex`
- Create: `lib/guidi_web/api/schema/types/guides.ex`
- Create: `lib/guidi_web/api/schema/queries/guides.ex`
- Create: `lib/guidi_web/api/schema/mutations/guides.ex`
- Create: `lib/guidi_web/api/resolvers/guides.ex`
- Modify: `lib/guidi_web/router.ex`

**Step 1: Create the types**

`lib/guidi_web/api/schema/types/guides.ex`:
```elixir
defmodule GuidiWeb.Api.Schema.Types.Guides do
  @moduledoc false
  use GuidiWeb, :type

  object :guide_progress do
    field :guide_id, non_null(:string)
    field :completed_steps, non_null(:integer)
    field :total_steps, non_null(:integer)
    field :skipped, non_null(:boolean)
    field :completed_at, non_null(:datetime)
  end

  object :guide_state do
    field :guides, non_null(list_of(non_null(:guide_progress)))
  end
end
```

**Step 2: Create the queries**

`lib/guidi_web/api/schema/queries/guides.ex`:
```elixir
defmodule GuidiWeb.Api.Schema.Queries.Guides do
  @moduledoc false
  use GuidiWeb, :type

  alias GuidiWeb.Api.Resolvers.Guides, as: Resolver

  object :guide_queries do
    field :guide_state, non_null(:guide_state) do
      arg :user_id, non_null(:string)
      resolve &Resolver.guide_state/3
    end
  end
end
```

**Step 3: Create the mutations**

`lib/guidi_web/api/schema/mutations/guides.ex`:
```elixir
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
  end
end
```

**Step 4: Create the resolvers**

`lib/guidi_web/api/resolvers/guides.ex`:
```elixir
defmodule GuidiWeb.Api.Resolvers.Guides do
  @moduledoc false

  alias Guidi.Guides

  def guide_state(_parent, %{user_id: user_id}, %{context: %{current_app: app}}) do
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end

  def mark_guide_seen(_parent, args, %{context: %{current_app: app}}) do
    attrs = Map.put(args, :app_id, app.id)

    case Guides.upsert_guide_progress(attrs) do
      {:ok, _progress} ->
        guides = Guides.list_guide_progresses(app.id, args.user_id)
        {:ok, %{guides: guides}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  def reset_guide(_parent, %{user_id: user_id, guide_id: guide_id}, %{context: %{current_app: app}}) do
    :ok = Guides.delete_guide_progress(app.id, user_id, guide_id)
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end

  def reset_all_guides(_parent, %{user_id: user_id}, %{context: %{current_app: app}}) do
    :ok = Guides.delete_all_guide_progresses(app.id, user_id)
    guides = Guides.list_guide_progresses(app.id, user_id)
    {:ok, %{guides: guides}}
  end
end
```

**Step 5: Create the main schema**

`lib/guidi_web/api/schema.ex`:
```elixir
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
```

**Step 6: Update the router**

Replace `lib/guidi_web/router.ex` with:
```elixir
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
```

**Step 7: Verify compilation**

Run: `cd /Users/christian/Desktop/guidi && mix compile`
Expected: Compiles with no errors.

**Step 8: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add GraphQL schema with guide queries and mutations"
```

---

### Task 8: GraphQL integration tests

**Files:**
- Create: `test/support/gql_case.ex`
- Create: `test/guidi_web/api/queries/guide_state_test.exs`
- Create: `test/guidi_web/api/mutations/mark_guide_seen_test.exs`
- Create: `test/guidi_web/api/mutations/reset_guide_test.exs`
- Create: `test/guidi_web/api/mutations/reset_all_guides_test.exs`

**Step 1: Create the GQL test helper**

Since we use API key auth (not JWT), we need a simpler test helper than fahrtenfinder's `GqlCase`. Create `test/support/gql_case.ex`:

```elixir
defmodule GuidiWeb.GqlCase do
  @moduledoc """
  Helper for GraphQL integration tests.
  """

  defmacro __using__(_opts) do
    quote do
      import GuidiWeb.GqlCase
    end
  end

  @doc """
  Executes a GraphQL query/mutation against the API.

  Options:
  - `:variables` - map of variables
  - `:api_key` - raw API key for authentication
  """
  defmacro query_gql(query, opts \\ []) do
    quote do
      import Phoenix.ConnTest, only: [build_conn: 0, post: 3, json_response: 2]

      payload = %{
        query: unquote(query),
        variables: Keyword.get(unquote(opts), :variables, %{})
      }

      conn = build_conn()

      conn =
        case Keyword.get(unquote(opts), :api_key) do
          nil -> conn
          key -> Plug.Conn.put_req_header(conn, "authorization", "Bearer #{key}")
        end

      conn
      |> Plug.Conn.put_req_header("content-type", "application/json")
      |> post("/api", Jason.encode!(payload))
      |> json_response(200)
    end
  end
end
```

**Step 2: Create guide_state query test**

`test/guidi_web/api/queries/guide_state_test.exs`:
```elixir
defmodule GuidiWeb.Api.Queries.GuideStateTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @query """
  query GuideState($userId: String!) {
    guideState(userId: $userId) {
      guides {
        guideId
        completedSteps
        totalSteps
        skipped
        completedAt
      }
    }
  }
  """

  setup do
    raw_key = "gd_sk_test_guide_state"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "returns empty guides for new user", %{api_key: api_key} do
    result = query_gql(@query, api_key: api_key, variables: %{userId: "new_user"})

    assert %{"data" => %{"guideState" => %{"guides" => []}}} = result
  end

  test "returns guides for existing user", %{app: app, api_key: api_key} do
    insert(:guide_progress,
      app: app,
      user_id: "user_1",
      guide_id: "welcome_v1",
      completed_steps: 5,
      total_steps: 10,
      skipped: false
    )

    result = query_gql(@query, api_key: api_key, variables: %{userId: "user_1"})

    assert %{"data" => %{"guideState" => %{"guides" => [guide]}}} = result
    assert guide["guideId"] == "welcome_v1"
    assert guide["completedSteps"] == 5
    assert guide["totalSteps"] == 10
    assert guide["skipped"] == false
    assert guide["completedAt"] != nil
  end

  test "returns 401 without api key" do
    conn =
      build_conn()
      |> put_req_header("content-type", "application/json")
      |> post("/api", Jason.encode!(%{query: @query, variables: %{userId: "user_1"}}))

    assert json_response(conn, 401) == %{"error" => "Unauthorized"}
  end
end
```

**Step 3: Create mark_guide_seen mutation test**

`test/guidi_web/api/mutations/mark_guide_seen_test.exs`:
```elixir
defmodule GuidiWeb.Api.Mutations.MarkGuideSeenTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation MarkGuideSeen($userId: String!, $guideId: String!, $completedSteps: Int!, $totalSteps: Int!, $skipped: Boolean!) {
    markGuideSeen(userId: $userId, guideId: $guideId, completedSteps: $completedSteps, totalSteps: $totalSteps, skipped: $skipped) {
      guides {
        guideId
        completedSteps
        totalSteps
        skipped
        completedAt
      }
    }
  }
  """

  setup do
    raw_key = "gd_sk_test_mark_seen"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "marks a guide as seen", %{api_key: api_key} do
    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "welcome_v1",
          completedSteps: 11,
          totalSteps: 11,
          skipped: false
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => [guide]}}} = result
    assert guide["guideId"] == "welcome_v1"
    assert guide["completedSteps"] == 11
    assert guide["totalSteps"] == 11
    assert guide["skipped"] == false
  end

  test "is idempotent - updates existing record", %{app: app, api_key: api_key} do
    insert(:guide_progress,
      app: app,
      user_id: "user_1",
      guide_id: "welcome_v1",
      completed_steps: 3,
      total_steps: 11,
      skipped: true
    )

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "welcome_v1",
          completedSteps: 11,
          totalSteps: 11,
          skipped: false
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => guides}}} = result
    assert length(guides) == 1
    assert hd(guides)["completedSteps"] == 11
    assert hd(guides)["skipped"] == false
  end

  test "records a skipped guide", %{api_key: api_key} do
    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{
          userId: "user_1",
          guideId: "filters_v1",
          completedSteps: 3,
          totalSteps: 11,
          skipped: true
        }
      )

    assert %{"data" => %{"markGuideSeen" => %{"guides" => [guide]}}} = result
    assert guide["completedSteps"] == 3
    assert guide["skipped"] == true
  end
end
```

**Step 4: Create reset_guide mutation test**

`test/guidi_web/api/mutations/reset_guide_test.exs`:
```elixir
defmodule GuidiWeb.Api.Mutations.ResetGuideTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation ResetGuide($userId: String!, $guideId: String!) {
    resetGuide(userId: $userId, guideId: $guideId) {
      guides {
        guideId
        completedSteps
        totalSteps
        skipped
        completedAt
      }
    }
  }
  """

  setup do
    raw_key = "gd_sk_test_reset_guide"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "resets a specific guide", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "welcome_v1"}
      )

    assert %{"data" => %{"resetGuide" => %{"guides" => guides}}} = result
    assert length(guides) == 1
    assert hd(guides)["guideId"] == "filters_v1"
  end

  test "returns empty guides when resetting the only guide", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1", guideId: "welcome_v1"}
      )

    assert %{"data" => %{"resetGuide" => %{"guides" => []}}} = result
  end
end
```

**Step 5: Create reset_all_guides mutation test**

`test/guidi_web/api/mutations/reset_all_guides_test.exs`:
```elixir
defmodule GuidiWeb.Api.Mutations.ResetAllGuidesTest do
  use GuidiWeb.ConnCase, async: true
  use GuidiWeb.GqlCase

  @mutation """
  mutation ResetAllGuides($userId: String!) {
    resetAllGuides(userId: $userId) {
      guides {
        guideId
        completedSteps
        totalSteps
        skipped
        completedAt
      }
    }
  }
  """

  setup do
    raw_key = "gd_sk_test_reset_all"
    app = insert(:app, api_key_raw: raw_key)
    %{app: app, api_key: raw_key}
  end

  test "resets all guides for a user", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "filters_v1")

    result =
      query_gql(@mutation,
        api_key: api_key,
        variables: %{userId: "user_1"}
      )

    assert %{"data" => %{"resetAllGuides" => %{"guides" => []}}} = result
  end

  test "does not affect other users", %{app: app, api_key: api_key} do
    insert(:guide_progress, app: app, user_id: "user_1", guide_id: "welcome_v1")
    insert(:guide_progress, app: app, user_id: "user_2", guide_id: "welcome_v1")

    query_gql(@mutation,
      api_key: api_key,
      variables: %{userId: "user_1"}
    )

    # Verify user_2 still has their guide
    result =
      query_gql(
        """
        query GuideState($userId: String!) {
          guideState(userId: $userId) { guides { guideId } }
        }
        """,
        api_key: api_key,
        variables: %{userId: "user_2"}
      )

    assert %{"data" => %{"guideState" => %{"guides" => [_]}}} = result
  end
end
```

**Step 6: Run all tests**

Run: `cd /Users/christian/Desktop/guidi && mix test`
Expected: All tests pass.

**Step 7: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add GraphQL integration tests for all queries and mutations"
```

---

### Task 9: Mix task for API key generation

**Files:**
- Create: `lib/mix/tasks/guidi.gen.api_key.ex`
- Test: `test/mix/tasks/guidi.gen.api_key_test.exs`

**Step 1: Write the failing test**

`test/mix/tasks/guidi.gen.api_key_test.exs`:
```elixir
defmodule Mix.Tasks.Guidi.Gen.ApiKeyTest do
  use Guidi.DataCase, async: true

  alias Guidi.Apps
  alias Guidi.Apps.App

  test "creates an app with the given name" do
    Mix.Tasks.Guidi.Gen.ApiKey.run(["test_app"])

    assert [%App{name: "test_app"}] = Repo.all(App)
  end

  test "raises when no name is provided" do
    assert_raise Mix.Error, fn ->
      Mix.Tasks.Guidi.Gen.ApiKey.run([])
    end
  end

  test "creates app with hashed key that can be looked up" do
    # Capture the output to extract the raw key
    output =
      ExUnit.CaptureIO.capture_io(fn ->
        Mix.Tasks.Guidi.Gen.ApiKey.run(["lookup_test"])
      end)

    # Extract raw key from output
    [_, raw_key] = Regex.run(~r/Key: (.+)/, output)

    assert {:ok, %App{name: "lookup_test"}} = Apps.get_app_by_api_key(String.trim(raw_key))
  end
end
```

**Step 2: Create the mix task**

`lib/mix/tasks/guidi.gen.api_key.ex`:
```elixir
defmodule Mix.Tasks.Guidi.Gen.ApiKey do
  @moduledoc """
  Generates a new API key for an app.

  ## Usage

      mix guidi.gen.api_key "app_name"
  """
  use Mix.Task

  alias Guidi.Apps

  @shortdoc "Generates a new API key for an app"

  @impl Mix.Task
  def run([name]) do
    Mix.Task.run("app.start")

    raw_key = "gd_sk_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)
    hashed_key = Apps.hash_api_key(raw_key)

    case Apps.create_app(%{name: name, api_key: hashed_key}) do
      {:ok, _app} ->
        Mix.shell().info("""

        API key created for app "#{name}"
        Key: #{raw_key}

        Save this key — it cannot be retrieved again.
        """)

      {:error, changeset} ->
        Mix.raise("Failed to create app: #{inspect(changeset.errors)}")
    end
  end

  def run(_) do
    Mix.raise("Usage: mix guidi.gen.api_key \"app_name\"")
  end
end
```

**Step 3: Run tests**

Run: `cd /Users/christian/Desktop/guidi && mix test test/mix/tasks/guidi.gen.api_key_test.exs`
Expected: All 3 tests pass.

**Step 4: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add mix task for API key generation"
```

---

### Task 10: Deployment configuration

**Files:**
- Create: `Dockerfile`
- Create: `fly.production.toml`
- Create: `fly.staging.toml`
- Create: `rel/env.sh.eex`
- Create: `rel/overlays/bin/server`
- Create: `rel/overlays/bin/migrate`

**Step 1: Create Dockerfile**

```dockerfile
ARG ELIXIR_VERSION=1.18.3
ARG OTP_VERSION=27.3
ARG DEBIAN_VERSION=bullseye-20250317-slim

ARG BUILDER_IMAGE="hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="debian:${DEBIAN_VERSION}"

FROM ${BUILDER_IMAGE} as builder

RUN apt-get update -y && apt-get install -y build-essential git \
  && apt-get clean && rm -f /var/lib/apt/lists/*_*

WORKDIR /app

RUN mix local.hex --force && \
  mix local.rebar --force

ENV MIX_ENV="prod"

COPY mix.exs mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config

COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

COPY priv priv
COPY lib lib

RUN mix compile

COPY config/runtime.exs config/

COPY rel rel

RUN mix sentry.package_source_code
RUN mix release

FROM ${RUNNER_IMAGE}

RUN apt-get update -y && \
  apt-get install -y libstdc++6 openssl libncurses5 locales ca-certificates \
  && apt-get clean && rm -f /var/lib/apt/lists/*_*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

ENV LANG en_US.UTF-8
ENV LANGUAGE en_US:en
ENV LC_ALL en_US.UTF-8

WORKDIR "/app"
RUN chown nobody /app

ENV MIX_ENV="prod"

COPY --from=builder --chown=nobody:root /app/_build/${MIX_ENV}/rel/guidi ./

USER nobody

CMD ["/app/bin/server"]
```

**Step 2: Create fly.production.toml**

```toml
app = "guidi-api-prod"
primary_region = "cdg"
kill_signal = "SIGTERM"
kill_timeout = "5s"

[deploy]
  release_command = "/app/bin/migrate"
  strategy = "rolling"

[env]
  PHX_HOST = "guidi-api-prod.fly.dev"
  PORT = "8080"

[http_service]
  internal_port = 8080
  force_https = true
  auto_stop_machines = true
  auto_start_machines = true
  min_machines_running = 1
  processes = ["app"]
  [http_service.concurrency]
    type = "requests"
    hard_limit = 80
    soft_limit = 60
  [[http_service.checks]]
    grace_period = "60s"
    interval = "30s"
    method = "GET"
    timeout = "3s"
    path = "/api/health"

[[vm]]
  memory = '1gb'
  cpu_kind = 'shared'
  cpus = 1
```

**Step 3: Create fly.staging.toml**

```toml
app = 'guidi-api-staging'
primary_region = 'cdg'
kill_signal = 'SIGTERM'

[deploy]
  release_command = '/app/bin/migrate'

[env]
  PHX_HOST = 'guidi-api-staging.fly.dev'
  PORT = '8080'

[http_service]
  internal_port = 8080
  force_https = true
  auto_stop_machines = 'stop'
  auto_start_machines = true
  min_machines_running = 0
  processes = ['app']

[http_service.concurrency]
  type = 'connections'
  hard_limit = 1000
  soft_limit = 1000

[[vm]]
  memory = '1gb'
  cpu_kind = 'shared'
  cpus = 1
```

**Step 4: Create rel/env.sh.eex**

```bash
#!/bin/sh

# configure node for distributed erlang with IPV6 support
export ERL_AFLAGS="-proto_dist inet6_tcp"
export ECTO_IPV6="true"
export DNS_CLUSTER_QUERY="${FLY_APP_NAME}.internal"
export RELEASE_DISTRIBUTION="name"
export RELEASE_NODE="${FLY_APP_NAME}-${FLY_IMAGE_REF##*-}@${FLY_PRIVATE_IP}"
```

**Step 5: Create rel/overlays/bin/server**

```bash
#!/bin/sh
set -eu

cd -P -- "$(dirname -- "$0")"
PHX_SERVER=true exec ./guidi start
```

**Step 6: Create rel/overlays/bin/migrate**

```bash
#!/bin/sh
set -eu

cd -P -- "$(dirname -- "$0")"
exec ./guidi eval Guidi.Release.migrate
```

**Step 7: Make scripts executable**

Run:
```bash
chmod +x /Users/christian/Desktop/guidi/rel/overlays/bin/server /Users/christian/Desktop/guidi/rel/overlays/bin/migrate
```

**Step 8: Verify full test suite passes**

Run: `cd /Users/christian/Desktop/guidi && mix test`
Expected: All tests pass.

**Step 9: Commit**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Add deployment configuration (Dockerfile, Fly.io, release scripts)"
```

---

### Task 11: Final verification

**Step 1: Run full test suite**

Run: `cd /Users/christian/Desktop/guidi && mix test`
Expected: All tests pass.

**Step 2: Run credo**

Run: `cd /Users/christian/Desktop/guidi && mix credo --strict`
Expected: No issues (or only minor/informational).

**Step 3: Run sobelow**

Run: `cd /Users/christian/Desktop/guidi && mix sobelow`
Expected: No critical issues.

**Step 4: Verify the project compiles in prod**

Run: `cd /Users/christian/Desktop/guidi && MIX_ENV=prod mix compile`
Expected: Compiles with no errors.

**Step 5: Fix any issues found in steps 1-4**

Address any warnings, credo issues, or compilation problems.

**Step 6: Final commit if needed**

```bash
cd /Users/christian/Desktop/guidi
git add -A
git commit -m "Fix lint and compilation issues"
```
