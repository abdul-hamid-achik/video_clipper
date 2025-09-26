defmodule VideoClipper.Repo.Migrations.CreateVideosTable do
  use Ecto.Migration

  def change do
    create table(:videos) do
      add :title, :string, null: false
      add :description_query, :text
      add :original_url, :string
      add :status, :string, default: "processing"
      add :duration, :float
      add :metadata, :map, default: %{}
      add :user_id, :string

      timestamps(type: :utc_datetime)
    end

    create index(:videos, [:status])
    create index(:videos, [:user_id])
  end
end
