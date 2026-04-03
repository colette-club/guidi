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
