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
