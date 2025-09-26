defmodule VideoClipper.Repo.Migrations.CreateClipsTable do
  use Ecto.Migration

  def change do
    create table(:clips) do
      add :video_id, references(:videos, on_delete: :delete_all), null: false
      add :description, :text
      add :url, :string
      add :start_time, :float, null: false
      add :end_time, :float, null: false
      add :confidence_score, :float
      add :thumbnail_url, :string

      timestamps(type: :utc_datetime)
    end

    create index(:clips, [:video_id])
    create index(:clips, [:confidence_score])
  end
end
