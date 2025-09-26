defmodule VideoClipper.Media.VideoProcessor do
  @moduledoc """
  Module for processing videos using FFmpeg.
  """

  require Logger

  @ffmpeg_path Application.compile_env(:video_clipper, :ffmpeg)[:path] || "ffmpeg"
  # Extract frame every 3 seconds
  @frame_interval 3

  @doc """
  Extracts frames from a video at regular intervals.
  Returns a list of frame file paths.
  """
  def extract_frames(video_path, output_dir) do
    File.mkdir_p!(output_dir)

    # Get video duration first
    duration = get_video_duration(video_path)
    frame_count = ceil(duration / @frame_interval)

    frames =
      Enum.map(0..(frame_count - 1), fn index ->
        timestamp = index * @frame_interval
        output_path = Path.join(output_dir, "frame_#{String.pad_leading("#{index}", 5, "0")}.jpg")

        cmd = [
          "-ss",
          "#{timestamp}",
          "-i",
          video_path,
          "-vframes",
          "1",
          "-q:v",
          "2",
          "-y",
          output_path
        ]

        case System.cmd(@ffmpeg_path, cmd, stderr_to_stdout: true) do
          {_, 0} ->
            Logger.info("Extracted frame at #{timestamp}s: #{output_path}")
            {:ok, %{path: output_path, timestamp: timestamp}}

          {error, _} ->
            Logger.error("Failed to extract frame at #{timestamp}s: #{error}")
            {:error, error}
        end
      end)

    successful_frames =
      frames
      |> Enum.filter(fn
        {:ok, _} -> true
        _ -> false
      end)
      |> Enum.map(fn {:ok, frame} -> frame end)

    {:ok, successful_frames}
  end

  @doc """
  Extracts a video segment between start and end timestamps.
  """
  def extract_segment(video_path, start_time, end_time, output_path) do
    duration = end_time - start_time

    cmd = [
      "-i",
      video_path,
      "-ss",
      "#{start_time}",
      "-t",
      "#{duration}",
      "-c",
      "copy",
      "-avoid_negative_ts",
      "make_zero",
      "-y",
      output_path
    ]

    case System.cmd(@ffmpeg_path, cmd, stderr_to_stdout: true) do
      {_, 0} ->
        Logger.info("Extracted segment: #{start_time}s to #{end_time}s")
        {:ok, output_path}

      {error, _} ->
        Logger.error("Failed to extract segment: #{error}")
        {:error, error}
    end
  end

  @doc """
  Generates a thumbnail for a video clip.
  """
  def generate_thumbnail(video_path, output_path, timestamp \\ 0) do
    cmd = [
      "-i",
      video_path,
      "-ss",
      "#{timestamp}",
      "-vframes",
      "1",
      "-vf",
      "scale=320:-1",
      "-q:v",
      "2",
      "-y",
      output_path
    ]

    case System.cmd(@ffmpeg_path, cmd, stderr_to_stdout: true) do
      {_, 0} ->
        Logger.info("Generated thumbnail: #{output_path}")
        {:ok, output_path}

      {error, _} ->
        Logger.error("Failed to generate thumbnail: #{error}")
        {:error, error}
    end
  end

  @doc """
  Merges adjacent video clips that are close in time.
  """
  def merge_clips(clips, video_path, output_dir) when length(clips) > 1 do
    # Group clips that are within 5 seconds of each other
    merged_groups = group_adjacent_clips(clips, 5.0)

    Enum.map(merged_groups, fn group ->
      if length(group) > 1 do
        # Calculate merged clip boundaries
        start_time = group |> Enum.map(& &1.start_time) |> Enum.min()
        end_time = group |> Enum.map(& &1.end_time) |> Enum.max()

        output_path = Path.join(output_dir, "merged_#{:erlang.unique_integer([:positive])}.mp4")

        case extract_segment(video_path, start_time, end_time, output_path) do
          {:ok, path} ->
            %{
              start_time: start_time,
              end_time: end_time,
              path: path,
              merged_from: length(group)
            }

          {:error, _} ->
            nil
        end
      else
        hd(group)
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  def merge_clips(clips, _video_path, _output_dir), do: clips

  @doc """
  Gets the duration of a video in seconds.
  """
  def get_video_duration(video_path) do
    cmd = [
      "-i",
      video_path,
      "-show_entries",
      "format=duration",
      "-v",
      "quiet",
      "-of",
      "csv=p=0"
    ]

    case System.cmd("ffprobe", cmd, stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.trim()
        |> Float.parse()
        |> case do
          {duration, _} -> duration
          _ -> 0.0
        end

      _ ->
        0.0
    end
  end

  # Helper function to group clips that are adjacent in time
  defp group_adjacent_clips(clips, threshold) do
    sorted_clips = Enum.sort_by(clips, & &1.start_time)

    Enum.reduce(sorted_clips, [], fn clip, groups ->
      case groups do
        [] ->
          [[clip]]

        [current_group | rest] ->
          last_clip = List.last(current_group)

          if clip.start_time - last_clip.end_time <= threshold do
            # Add to current group
            [[current_group ++ [clip]] | rest]
          else
            # Start new group
            [[clip] | groups]
          end
      end
    end)
    |> Enum.reverse()
  end

  @doc """
  Validates if a file is a supported video format.
  """
  def valid_video?(file_path) do
    cmd = [
      "-i",
      file_path,
      "-v",
      "error",
      "-select_streams",
      "v:0",
      "-show_entries",
      "stream=codec_type",
      "-of",
      "csv=p=0"
    ]

    case System.cmd("ffprobe", cmd, stderr_to_stdout: true) do
      {"video" <> _, 0} -> true
      _ -> false
    end
  end

  @doc """
  Gets video metadata including resolution, fps, codec, etc.
  """
  def get_video_metadata(video_path) do
    cmd = [
      "-i",
      video_path,
      "-v",
      "quiet",
      "-print_format",
      "json",
      "-show_format",
      "-show_streams"
    ]

    case System.cmd("ffprobe", cmd, stderr_to_stdout: true) do
      {output, 0} ->
        case Jason.decode(output) do
          {:ok, data} ->
            video_stream =
              data["streams"]
              |> Enum.find(fn s -> s["codec_type"] == "video" end)

            format = data["format"]

            {:ok,
             %{
               duration: String.to_float(format["duration"] || "0"),
               width: video_stream["width"],
               height: video_stream["height"],
               fps: parse_fps(video_stream["r_frame_rate"]),
               codec: video_stream["codec_name"],
               bitrate: String.to_integer(format["bit_rate"] || "0"),
               size: String.to_integer(format["size"] || "0")
             }}

          _ ->
            {:error, "Failed to parse video metadata"}
        end

      {error, _} ->
        {:error, error}
    end
  end

  defp parse_fps(nil), do: 0

  defp parse_fps(fps_string) do
    case String.split(fps_string, "/") do
      [num, den] ->
        String.to_integer(num) / String.to_integer(den)

      _ ->
        0
    end
  end
end
