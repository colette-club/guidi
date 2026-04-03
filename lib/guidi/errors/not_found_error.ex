defmodule Guidi.Errors.NotFoundError do
  @moduledoc false

  use Guidi.ExError

  defexerror(
    [:fields, :type, message: "No records found with the given field values"],
    required_fields: [:fields, :type]
  )
end
