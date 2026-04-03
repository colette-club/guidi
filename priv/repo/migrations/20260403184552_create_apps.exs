defmodule Guidi.Repo.Migrations.CreateApps do
  use Ecto.Migration

  def change do
    create table(:apps, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :api_key, :string, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:apps, [:api_key])
    create unique_index(:apps, [:name])
  end
end
