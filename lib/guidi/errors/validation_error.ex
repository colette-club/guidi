defmodule Guidi.Errors.ValidationError do
  @moduledoc false

  use Guidi.ExError

  defexerror([:reasons, :field, message: "A validation failed"],
    required_fields: [:reasons, :field]
  )
end
