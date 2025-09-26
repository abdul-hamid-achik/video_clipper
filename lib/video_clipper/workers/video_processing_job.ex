defmodule VideoClipper.Workers.VideoProcessingJob do
  use Oban.Worker,
    queue: :video_processing,
    max_attempts: 3

  alias VideoClipper.Media
  alias VideoClipper.Media.VideoProcessor
  alias VideoClipper.AI.OpenAIAnalyzer
  alias VideoClipper.Storage.StorageService

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{
        args: %{
          "video_id" => video_id,
          "job_id" => job_id,
          "file_path" => file_path,
          "description_query" => description_query
        }
      }) do
    Logger.info("Starting video processing job for video_id: #{video_id}")

    try do
      # Update job status to processing
      update_job_status(job_id, "processing", 0)

      # Step 1: Get video metadata and update video record (10%)
      {:ok, metadata} = VideoProcessor.get_video_metadata(file_path)
      video = Media.get_video!(video_id)
      Media.update_video(video, %{duration: metadata.duration, metadata: metadata})
      update_job_status(job_id, "processing", 10)
      broadcast_progress(video_id, 10, "Analyzing video metadata...")

      # Step 2: Upload original video to S3 (20%)
      case StorageService.upload_video(file_path, video_id) do
        {:ok, video_url} ->
          Media.update_video(video, %{original_url: video_url})
          update_job_status(job_id, "processing", 20)
          broadcast_progress(video_id, 20, "Uploaded video to storage...")

        {:error, reason} ->
          raise "Failed to upload video: #{inspect(reason)}"
      end

      # Step 3: Extract frames (40%)
      frames_dir = Path.join(System.tmp_dir!(), "frames_#{video_id}")
      {:ok, frames} = VideoProcessor.extract_frames(file_path, frames_dir)
      update_job_status(job_id, "processing", 40)
      broadcast_progress(video_id, 40, "Extracted #{length(frames)} frames for analysis...")

      # Step 4: Analyze frames with OpenAI (70%)
      Logger.info("Analyzing #{length(frames)} frames for video #{video_id}")
      analysis_results = OpenAIAnalyzer.batch_analyze_frames(frames, description_query)
      update_job_status(job_id, "processing", 70)
      broadcast_progress(video_id, 70, "Completed AI analysis...")

      # Step 5: Identify relevant segments (75%)
      {:ok, segments} = OpenAIAnalyzer.calculate_relevance_score(analysis_results, 0.7)
      Logger.info("Identified #{length(segments)} matching segments for video #{video_id}")
      update_job_status(job_id, "processing", 75)
      broadcast_progress(video_id, 75, "Found #{length(segments)} matching clips...")

      # Step 6: Extract clips and upload to S3 (95%)
      clips_dir = Path.join(System.tmp_dir!(), "clips_#{video_id}")
      File.mkdir_p!(clips_dir)

      Enum.with_index(segments, fn segment, index ->
        # Extract clip
        clip_filename = "clip_#{video_id}_#{index}.mp4"
        clip_path = Path.join(clips_dir, clip_filename)

        case VideoProcessor.extract_segment(
               file_path,
               segment.start_time,
               segment.end_time,
               clip_path
             ) do
          {:ok, _} ->
            # Generate thumbnail
            thumb_filename = "thumb_#{video_id}_#{index}.jpg"
            thumb_path = Path.join(clips_dir, thumb_filename)
            VideoProcessor.generate_thumbnail(clip_path, thumb_path, 0)

            # Upload clip and thumbnail
            {:ok, clip_url} = StorageService.upload_clip(clip_path, video_id, index)
            {:ok, thumb_url} = StorageService.upload_thumbnail(thumb_path, video_id, index)

            # Create clip record
            Media.create_clip(%{
              video_id: video_id,
              start_time: segment.start_time,
              end_time: segment.end_time,
              url: clip_url,
              thumbnail_url: thumb_url,
              confidence_score: segment.confidence,
              description: description_query
            })

            Logger.info("Created clip #{index + 1} for video #{video_id}")

          {:error, reason} ->
            Logger.error("Failed to extract clip #{index}: #{inspect(reason)}")
        end
      end)

      update_job_status(job_id, "processing", 95)
      broadcast_progress(video_id, 95, "Uploaded clips to storage...")

      # Step 7: Update video status to completed (100%)
      Media.update_video(video, %{status: "completed"})
      update_job_status(job_id, "completed", 100)
      broadcast_progress(video_id, 100, "Processing completed!")

      # Cleanup temporary files
      cleanup_temp_files([file_path, frames_dir, clips_dir])

      Logger.info("Successfully completed video processing for video_id: #{video_id}")
      :ok
    rescue
      error ->
        Logger.error("Video processing failed for video_id #{video_id}: #{inspect(error)}")
        Logger.error(Exception.format(:error, error, __STACKTRACE__))

        # Mark job as failed
        Media.mark_job_failed(job_id, Exception.message(error))

        # Update video status
        video = Media.get_video!(video_id)
        Media.update_video(video, %{status: "failed"})

        broadcast_progress(video_id, 0, "Processing failed: #{Exception.message(error)}")

        # Cleanup
        cleanup_temp_files([file_path])

        {:error, error}
    end
  end

  defp update_job_status(job_id, _status, progress) do
    case Media.update_job_progress(job_id, progress) do
      {:ok, _} ->
        :ok

      {:error, reason} ->
        Logger.error("Failed to update job status: #{inspect(reason)}")
    end
  end

  defp broadcast_progress(video_id, progress, message) do
    Phoenix.PubSub.broadcast(
      VideoClipper.PubSub,
      "video:#{video_id}",
      {:processing_update, %{progress: progress, message: message}}
    )
  end

  defp cleanup_temp_files(paths) do
    Enum.each(paths, fn path ->
      if File.exists?(path) do
        if File.dir?(path) do
          File.rm_rf(path)
        else
          File.rm(path)
        end
      end
    end)
  end
end
