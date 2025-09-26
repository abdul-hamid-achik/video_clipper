defmodule VideoClipper.Repo.Migrations.CreateProcessingJobsTable do
  use Ecto.Migration

  def change do
    create table(:processing_jobs) do
      add :video_id, references(:videos, on_delete: :delete_all), null: false
      add :status, :string, default: "pending"
      add :progress, :integer, default: 0
      add :error_message, :text
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create index(:processing_jobs, [:video_id])
    create index(:processing_jobs, [:status])
  end
end
