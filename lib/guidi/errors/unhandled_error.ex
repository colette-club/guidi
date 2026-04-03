defmodule Guidi.Errors.UnhandledError do
  @moduledoc false

  use Guidi.ExError

  defexerror([:error, message: "An unhandled error occurred"], required_fields: [:error])
end
