defmodule VideoClipper.AI.OpenAIAnalyzer do
  @moduledoc """
  Module for analyzing video frames using OpenAI's GPT-4 Vision API.
  """

  require Logger

  @api_url "https://api.openai.com/v1/chat/completions"
  @model "gpt-4-vision-preview"
  @max_retries 3
  @retry_delay 1000

  def client do
    api_key = Application.get_env(:video_clipper, :openai)[:api_key]

    if is_nil(api_key) or api_key == "" do
      raise "OpenAI API key not configured. Please set OPENAI_API_KEY environment variable."
    end

    middleware = [
      {Tesla.Middleware.BaseUrl, @api_url},
      {Tesla.Middleware.Headers,
       [
         {"Authorization", "Bearer #{api_key}"},
         {"Content-Type", "application/json"}
       ]},
      {Tesla.Middleware.JSON, engine: Jason},
      {Tesla.Middleware.Retry,
       delay: @retry_delay,
       max_retries: @max_retries,
       max_delay: 10_000,
       should_retry: fn
         {:ok, %{status: status}} when status in [429, 500, 502, 503] -> true
         {:error, _} -> true
         _ -> false
       end}
    ]

    Tesla.client(middleware, Tesla.Adapter.Hackney)
  end

  @doc """
  Analyzes a single frame against a description query.
  Returns a confidence score and explanation.
  """
  def analyze_frame(frame_path, description) do
    with {:ok, base64_image} <- encode_image(frame_path),
         {:ok, response} <- call_openai_api(base64_image, description) do
      parse_response(response)
    else
      {:error, reason} ->
        Logger.error("Failed to analyze frame #{frame_path}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Batch analyzes multiple frames efficiently.
  """
  def batch_analyze_frames(frames, description) do
    # Process frames in parallel with controlled concurrency
    max_concurrency = 5

    frames
    |> Task.async_stream(
      fn frame ->
        result = analyze_frame(frame.path, description)
        {frame, result}
      end,
      max_concurrency: max_concurrency,
      timeout: 30_000
    )
    |> Enum.map(fn
      {:ok, {frame, {:ok, analysis}}} ->
        %{
          timestamp: frame.timestamp,
          confidence: analysis.confidence,
          explanation: analysis.explanation,
          path: frame.path
        }

      {:ok, {frame, {:error, _reason}}} ->
        %{
          timestamp: frame.timestamp,
          confidence: 0.0,
          explanation: "Analysis failed",
          path: frame.path
        }

      {:exit, _reason} ->
        nil
    end)
    |> Enum.reject(&is_nil/1)
  end

  @doc """
  Calculates relevance score between frame and description.
  """
  def calculate_relevance_score(analysis_results, threshold \\ 0.7) do
    relevant_frames =
      analysis_results
      |> Enum.filter(fn result -> result.confidence >= threshold end)
      |> identify_segments()

    {:ok, relevant_frames}
  end

  # Private functions

  defp encode_image(image_path) do
    case File.read(image_path) do
      {:ok, image_data} ->
        {:ok, Base.encode64(image_data)}

      {:error, reason} ->
        {:error, "Failed to read image: #{reason}"}
    end
  end

  defp call_openai_api(base64_image, description) do
    prompt = """
    Analyze this video frame and determine if it matches the following description: "#{description}"

    Respond in JSON format with:
    {
      "confidence": <float between 0 and 1>,
      "explanation": "<brief explanation of why it matches or doesn't match>",
      "key_elements": ["<list>", "<of>", "<identified>", "<elements>"]
    }

    Be objective and precise in your analysis.
    """

    body = %{
      model: @model,
      messages: [
        %{
          role: "user",
          content: [
            %{
              type: "text",
              text: prompt
            },
            %{
              type: "image_url",
              image_url: %{
                url: "data:image/jpeg;base64,#{base64_image}",
                detail: "low"
              }
            }
          ]
        }
      ],
      max_tokens: 300,
      temperature: 0.3
    }

    case Tesla.post(client(), "", body) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        Logger.error("OpenAI API error (#{status}): #{inspect(body)}")
        {:error, "API error: #{status}"}

      {:error, reason} ->
        Logger.error("HTTP request failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp parse_response(response) do
    with %{"choices" => [%{"message" => %{"content" => content}} | _]} <- response,
         {:ok, parsed} <- Jason.decode(clean_json_response(content)) do
      {:ok,
       %{
         confidence: parse_confidence(parsed["confidence"]),
         explanation: parsed["explanation"] || "No explanation provided",
         key_elements: parsed["key_elements"] || []
       }}
    else
      _ ->
        Logger.error("Failed to parse OpenAI response: #{inspect(response)}")
        {:error, "Failed to parse response"}
    end
  end

  defp clean_json_response(content) do
    # Remove potential markdown code blocks
    content
    |> String.replace(~r/^```json\n?/, "")
    |> String.replace(~r/\n?```$/, "")
    |> String.trim()
  end

  defp parse_confidence(nil), do: 0.0
  defp parse_confidence(confidence) when is_number(confidence), do: confidence

  defp parse_confidence(confidence) when is_binary(confidence) do
    case Float.parse(confidence) do
      {value, _} -> value
      _ -> 0.0
    end
  end

  defp identify_segments(frames) do
    # Group consecutive frames into segments
    frames
    |> Enum.sort_by(& &1.timestamp)
    |> Enum.reduce([], fn frame, segments ->
      case segments do
        [] ->
          [%{start_time: frame.timestamp, end_time: frame.timestamp + 3, frames: [frame]}]

        [current | rest] ->
          if frame.timestamp - current.end_time <= 3 do
            # Extend current segment
            updated = %{
              current
              | end_time: frame.timestamp + 3,
                frames: current.frames ++ [frame]
            }

            [updated | rest]
          else
            # Start new segment
            new_segment = %{
              start_time: frame.timestamp,
              end_time: frame.timestamp + 3,
              frames: [frame]
            }

            [new_segment | segments]
          end
      end
    end)
    |> Enum.reverse()
    |> Enum.map(fn segment ->
      # Calculate average confidence for the segment
      avg_confidence =
        segment.frames
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(segment.frames))

      %{
        start_time: segment.start_time,
        end_time: segment.end_time,
        confidence: avg_confidence,
        frame_count: length(segment.frames)
      }
    end)
  end
end
