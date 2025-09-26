defmodule VideoClipperWeb.PageController do
  use VideoClipperWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
