defmodule Guidi.Repo.Migrations.CreateGuideProgresses do
  use Ecto.Migration

  def change do
    create table(:guide_progresses, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :app_id, references(:apps, type: :uuid, on_delete: :delete_all), null: false
      add :user_id, :string, null: false
      add :guide_id, :string, null: false
      add :completed_steps, :integer, null: false
      add :total_steps, :integer, null: false
      add :skipped, :boolean, null: false, default: false
      add :completed_at, :utc_datetime, null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:guide_progresses, [:app_id, :user_id, :guide_id])
    create index(:guide_progresses, [:app_id, :user_id])
  end
end
