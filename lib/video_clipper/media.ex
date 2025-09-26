defmodule VideoClipper.Media do
  @moduledoc """
  The Media context for managing videos, clips, and processing jobs.
  """

  import Ecto.Query, warn: false
  alias VideoClipper.Repo
  alias VideoClipper.Media.{Video, Clip, ProcessingJob}

  # Videos

  def list_videos do
    Repo.all(Video)
  end

  def get_video!(id), do: Repo.get!(Video, id)

  def get_video_with_clips(id) do
    Video
    |> Repo.get(id)
    |> Repo.preload(:clips)
  end

  def create_video(attrs \\ %{}) do
    %Video{}
    |> Video.changeset(attrs)
    |> Repo.insert()
  end

  def update_video(%Video{} = video, attrs) do
    video
    |> Video.changeset(attrs)
    |> Repo.update()
  end

  def delete_video(%Video{} = video) do
    Repo.delete(video)
  end

  # Clips

  def list_clips do
    Repo.all(Clip)
  end

  def list_video_clips(video_id) do
    Clip
    |> where([c], c.video_id == ^video_id)
    |> order_by([c], asc: c.start_time)
    |> Repo.all()
  end

  def get_clip!(id), do: Repo.get!(Clip, id)

  def create_clip(attrs \\ %{}) do
    %Clip{}
    |> Clip.changeset(attrs)
    |> Repo.insert()
  end

  def update_clip(%Clip{} = clip, attrs) do
    clip
    |> Clip.changeset(attrs)
    |> Repo.update()
  end

  def delete_clip(%Clip{} = clip) do
    Repo.delete(clip)
  end

  # Processing Jobs

  def list_processing_jobs do
    Repo.all(ProcessingJob)
  end

  def get_processing_job!(id), do: Repo.get!(ProcessingJob, id)

  def get_video_processing_job(video_id) do
    ProcessingJob
    |> where([j], j.video_id == ^video_id)
    |> order_by([j], desc: j.inserted_at)
    |> limit(1)
    |> Repo.one()
  end

  def create_processing_job(attrs \\ %{}) do
    %ProcessingJob{}
    |> ProcessingJob.changeset(attrs)
    |> Repo.insert()
  end

  def update_processing_job(%ProcessingJob{} = job, attrs) do
    job
    |> ProcessingJob.changeset(attrs)
    |> Repo.update()
  end

  def update_job_progress(job_id, progress) do
    job = get_processing_job!(job_id)

    attrs = %{
      progress: progress,
      status: if(progress == 100, do: "completed", else: "processing"),
      started_at: job.started_at || DateTime.utc_now(),
      completed_at: if(progress == 100, do: DateTime.utc_now(), else: nil)
    }

    update_processing_job(job, attrs)
  end

  def mark_job_failed(job_id, error_message) do
    job = get_processing_job!(job_id)

    update_processing_job(job, %{
      status: "failed",
      error_message: error_message,
      completed_at: DateTime.utc_now()
    })
  end
end
