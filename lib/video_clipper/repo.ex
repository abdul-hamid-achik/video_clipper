defmodule VideoClipper.Repo do
  use Ecto.Repo,
    otp_app: :video_clipper,
    adapter: Ecto.Adapters.Postgres
end
