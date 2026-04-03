defmodule Guidi.Errors.UnauthenticatedError do
  @moduledoc false

  use Guidi.ExError

  defexerror(message: "You must be authenticated")
end
