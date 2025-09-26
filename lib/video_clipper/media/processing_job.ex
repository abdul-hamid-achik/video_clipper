defmodule VideoClipper.Media.ProcessingJob do
  use Ecto.Schema
  import Ecto.Changeset

  schema "processing_jobs" do
    field :status, :string, default: "pending"
    field :progress, :integer, default: 0
    field :error_message, :string
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    belongs_to :video, VideoClipper.Media.Video

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(job, attrs) do
    job
    |> cast(attrs, [:video_id, :status, :progress, :error_message, :started_at, :completed_at])
    |> validate_required([:video_id])
    |> validate_inclusion(:status, ["pending", "processing", "completed", "failed"])
    |> validate_number(:progress, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> foreign_key_constraint(:video_id)
  end
end
