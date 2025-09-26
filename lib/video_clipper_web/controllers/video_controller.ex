defmodule VideoClipperWeb.VideoController do
  use VideoClipperWeb, :controller

  alias VideoClipper.Media

  def index(conn, _params) do
    videos = Media.list_videos()
    render(conn, :index, videos: videos)
  end

  def show(conn, %{"id" => id}) do
    video = Media.get_video_with_clips(id)

    if video do
      processing_job = Media.get_video_processing_job(id)
      clips = Media.list_video_clips(id)

      render(conn, :show,
        video: video,
        processing_job: processing_job,
        clips: clips
      )
    else
      conn
      |> put_flash(:error, "Video not found")
      |> redirect(to: ~p"/")
    end
  end

  def clips(conn, %{"id" => id}) do
    clips = Media.list_video_clips(id)
    json(conn, %{clips: clips})
  end

  def download_clip(conn, %{"id" => clip_id}) do
    clip = Media.get_clip!(clip_id)

    if clip && clip.url do
      redirect(conn, external: clip.url)
    else
      conn
      |> put_status(:not_found)
      |> json(%{error: "Clip not found or not available"})
    end
  end

  def delete(conn, %{"id" => id}) do
    video = Media.get_video!(id)
    {:ok, _video} = Media.delete_video(video)

    conn
    |> put_flash(:info, "Video deleted successfully.")
    |> redirect(to: ~p"/")
  end
end
