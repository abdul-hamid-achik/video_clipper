defmodule VideoClipper.Media.Video do
  use Ecto.Schema
  import Ecto.Changeset

  schema "videos" do
    field :title, :string
    field :description_query, :string
    field :original_url, :string
    field :status, :string, default: "processing"
    field :duration, :float
    field :metadata, :map, default: %{}
    field :user_id, :string

    has_many :clips, VideoClipper.Media.Clip
    has_many :processing_jobs, VideoClipper.Media.ProcessingJob

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(video, attrs) do
    video
    |> cast(attrs, [
      :title,
      :description_query,
      :original_url,
      :status,
      :duration,
      :metadata,
      :user_id
    ])
    |> validate_required([:title])
    |> validate_inclusion(:status, ["processing", "completed", "failed"])
  end
end
