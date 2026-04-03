defmodule Guidi.Repo do
  use Ecto.Repo,
    otp_app: :guidi,
    adapter: Ecto.Adapters.Postgres
end
