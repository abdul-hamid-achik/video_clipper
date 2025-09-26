defmodule VideoClipper.Media.Clip do
  use Ecto.Schema
  import Ecto.Changeset

  schema "clips" do
    field :description, :string
    field :url, :string
    field :start_time, :float
    field :end_time, :float
    field :confidence_score, :float
    field :thumbnail_url, :string

    belongs_to :video, VideoClipper.Media.Video

    timestamps(type: :utc_datetime)
  end

  @doc false
  def changeset(clip, attrs) do
    clip
    |> cast(attrs, [
      :video_id,
      :description,
      :url,
      :start_time,
      :end_time,
      :confidence_score,
      :thumbnail_url
    ])
    |> validate_required([:video_id, :start_time, :end_time])
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_number(:start_time, greater_than_or_equal_to: 0)
    |> validate_number(:end_time, greater_than: 0)
    |> foreign_key_constraint(:video_id)
  end
end
