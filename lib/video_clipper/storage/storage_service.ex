defmodule VideoClipper.Storage.StorageService do
  @moduledoc """
  Service for managing file uploads to AWS S3.
  """

  require Logger

  @doc """
  Uploads a video file to S3 and returns the public URL.
  """
  def upload_video(file_path, video_id) do
    key = "videos/#{video_id}/original.mp4"
    upload_to_s3(file_path, key)
  end

  @doc """
  Uploads a clip file to S3 and returns the public URL.
  """
  def upload_clip(file_path, video_id, clip_index) do
    key = "videos/#{video_id}/clips/clip_#{clip_index}.mp4"
    upload_to_s3(file_path, key)
  end

  @doc """
  Uploads a thumbnail to S3 and returns the public URL.
  """
  def upload_thumbnail(file_path, video_id, clip_index) do
    key = "videos/#{video_id}/thumbnails/thumb_#{clip_index}.jpg"
    upload_to_s3(file_path, key)
  end

  @doc """
  Deletes all files associated with a video from S3.
  """
  def delete_video_files(video_id) do
    prefix = "videos/#{video_id}/"

    case list_objects(prefix) do
      {:ok, objects} ->
        Enum.each(objects, fn obj ->
          delete_from_s3(obj.key)
        end)

        {:ok, length(objects)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Generates a presigned URL for uploading directly to S3.
  """
  def generate_presigned_upload_url(video_id, filename) do
    key = "videos/#{video_id}/uploads/#{filename}"

    config = ExAws.Config.new(:s3)
    bucket = get_bucket()

    {:ok, url} =
      ExAws.S3.presigned_url(
        config,
        :put,
        bucket,
        key,
        expires_in: 3600
      )

    {:ok, %{url: url, key: key}}
  rescue
    error ->
      Logger.error("Failed to generate presigned URL: #{inspect(error)}")
      {:error, "Failed to generate presigned URL"}
  end

  @doc """
  Downloads a file from S3 to a local path.
  """
  def download_from_s3(key, local_path) do
    bucket = get_bucket()

    case ExAws.S3.get_object(bucket, key) |> ExAws.request() do
      {:ok, %{body: body}} ->
        File.write(local_path, body)
        {:ok, local_path}

      {:error, reason} ->
        Logger.error("Failed to download from S3: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Private functions

  defp upload_to_s3(file_path, key) do
    bucket = get_bucket()

    if bucket do
      case File.read(file_path) do
        {:ok, file_content} ->
          # Determine content type
          content_type = MIME.from_path(file_path)

          # Upload to S3
          file_content
          |> ExAws.S3.put_object(bucket, key, acl: :public_read, content_type: content_type)
          |> ExAws.request(s3_config())
          |> case do
            {:ok, _} ->
              url = build_public_url(bucket, key)
              Logger.info("Uploaded file to S3: #{url}")
              {:ok, url}

            {:error, reason} ->
              Logger.error("S3 upload failed: #{inspect(reason)}")
              {:error, reason}
          end

        {:error, reason} ->
          Logger.error("Failed to read file: #{inspect(reason)}")
          {:error, reason}
      end
    else
      # S3 not configured, use local storage fallback
      Logger.warning("S3 not configured, using local storage fallback")
      use_local_storage(file_path, key)
    end
  end

  defp delete_from_s3(key) do
    bucket = get_bucket()

    bucket
    |> ExAws.S3.delete_object(key)
    |> ExAws.request(s3_config())
    |> case do
      {:ok, _} ->
        Logger.info("Deleted file from S3: #{key}")
        :ok

      {:error, reason} ->
        Logger.error("S3 delete failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp list_objects(prefix) do
    bucket = get_bucket()

    bucket
    |> ExAws.S3.list_objects(prefix: prefix)
    |> ExAws.request(s3_config())
    |> case do
      {:ok, %{body: %{contents: contents}}} ->
        {:ok, contents}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp s3_config do
    endpoint = System.get_env("AWS_ENDPOINT")

    if endpoint do
      ExAws.Config.new(:s3,
        scheme: "http://",
        host: String.replace(endpoint, ~r{^https?://}, ""),
        port: 9000
      )
    else
      ExAws.Config.new(:s3)
    end
  end

  defp build_public_url(bucket, key) do
    endpoint = System.get_env("AWS_ENDPOINT")

    if endpoint do
      # MinIO or custom S3 endpoint
      "#{endpoint}/#{bucket}/#{key}"
    else
      # AWS S3
      "https://#{bucket}.s3.amazonaws.com/#{key}"
    end
  end

  defp use_local_storage(file_path, key) do
    # Fallback to local storage when S3 is not configured
    local_storage_path =
      Path.join([
        File.cwd!(),
        "priv",
        "static",
        "uploads",
        key
      ])

    local_dir = Path.dirname(local_storage_path)
    File.mkdir_p!(local_dir)

    case File.cp(file_path, local_storage_path) do
      :ok ->
        # Generate local URL
        url = "/uploads/#{key}"
        Logger.info("Saved file locally: #{url}")
        {:ok, url}

      {:error, reason} ->
        Logger.error("Local storage failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp get_bucket do
    Application.get_env(:video_clipper, :s3)[:bucket]
  end
end
