defmodule Guidi.Repo.Migrations.AddNotApplicableToGuideProgresses do
  use Ecto.Migration

  def change do
    alter table(:guide_progresses) do
      add :not_applicable, :boolean, null: false, default: false
    end
  end
end
