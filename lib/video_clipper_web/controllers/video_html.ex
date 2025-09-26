defmodule VideoClipperWeb.VideoHTML do
  use VideoClipperWeb, :html

  embed_templates "video_html/*"

  def format_time(seconds) when is_number(seconds) do
    hours = div(trunc(seconds), 3600)
    minutes = div(rem(trunc(seconds), 3600), 60)
    secs = rem(trunc(seconds), 60)

    if hours > 0 do
      "#{hours}:#{String.pad_leading("#{minutes}", 2, "0")}:#{String.pad_leading("#{secs}", 2, "0")}"
    else
      "#{minutes}:#{String.pad_leading("#{secs}", 2, "0")}"
    end
  end

  def format_time(_), do: "0:00"
end
