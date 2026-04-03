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
