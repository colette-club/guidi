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
