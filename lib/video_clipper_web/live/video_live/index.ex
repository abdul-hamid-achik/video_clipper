defmodule VideoClipperWeb.VideoLive.Index do
  use VideoClipperWeb, :live_view

  alias VideoClipper.Media
  alias VideoClipper.Workers.VideoProcessingJob

  @impl true
  def mount(_params, _session, socket) do
    upload_config = Application.get_env(:video_clipper, :upload, [])
    max_file_size = Keyword.get(upload_config, :max_file_size, 500_000_000)

    {:ok,
     socket
     |> assign(:uploaded_files, [])
     |> assign(:processing, false)
     |> assign(:description_query, "")
     |> assign(:title, "")
     |> allow_upload(:video,
       accept: ~w(video/*),
       max_file_size: max_file_size,
       max_entries: 1,
       auto_upload: false,
       progress: &handle_progress/3
     )}
  end

  @impl true
  def handle_event("validate", %{"video" => video_params}, socket) do
    {:noreply,
     socket
     |> assign(:title, video_params["title"] || "")
     |> assign(:description_query, video_params["description_query"] || "")}
  end

  def handle_event("cancel-upload", %{"ref" => ref}, socket) do
    {:noreply, cancel_upload(socket, :video, ref)}
  end

  def handle_event("save", %{"video" => video_params}, socket) do
    uploaded_files =
      consume_uploaded_entries(socket, :video, fn %{path: path}, entry ->
        # Create a temporary file path for processing
        dest = Path.join(System.tmp_dir!(), "upload-#{entry.uuid}-#{entry.client_name}")
        File.cp!(path, dest)
        {:ok, %{path: dest, filename: entry.client_name, content_type: entry.client_type}}
      end)

    case uploaded_files do
      [file | _] ->
        # Create video record
        case Media.create_video(%{
               title: video_params["title"],
               description_query: video_params["description_query"],
               status: "processing"
             }) do
          {:ok, video} ->
            # Create processing job record
            {:ok, job} =
              Media.create_processing_job(%{
                video_id: video.id,
                status: "pending",
                progress: 0
              })

            # Enqueue background job
            %{
              video_id: video.id,
              job_id: job.id,
              file_path: file.path,
              description_query: video_params["description_query"]
            }
            |> VideoProcessingJob.new()
            |> Oban.insert()

            # Subscribe to updates for this video
            Phoenix.PubSub.subscribe(VideoClipper.PubSub, "video:#{video.id}")

            {:noreply,
             socket
             |> put_flash(:info, "Video uploaded successfully! Processing will begin shortly.")
             |> push_navigate(to: ~p"/videos/#{video.id}")}

          {:error, %Ecto.Changeset{} = changeset} ->
            {:noreply,
             socket
             |> put_flash(:error, "Error creating video: #{inspect(changeset.errors)}")}
        end

      [] ->
        {:noreply,
         socket
         |> put_flash(:error, "No file uploaded")}
    end
  end

  def handle_event("remove-file", _params, socket) do
    {:noreply, assign(socket, :uploaded_files, [])}
  end

  defp handle_progress(:video, entry, socket) do
    if entry.done? do
      {:noreply,
       socket
       |> put_flash(:info, "File uploaded successfully")
       |> assign(:uploaded_files, socket.assigns.uploaded_files ++ [entry])}
    else
      {:noreply, socket}
    end
  end

  defp error_to_string(:too_large), do: "File too large (max 500MB)"
  defp error_to_string(:not_accepted), do: "Invalid file type. Please upload a video file."
  defp error_to_string(error), do: "Error: #{inspect(error)}"
end
