defmodule VideoClipperWeb.Layouts do
  @moduledoc """
  This module holds layouts and related functionality
  used by your application.
  """
  use VideoClipperWeb, :html

  # Embed all files in layouts/* within this module.
  # The default root.html.heex file contains the HTML
  # skeleton of your application, namely HTML headers
  # and other static content.
  embed_templates "layouts/*"

  @doc """
  Renders your app layout.

  This function is typically invoked from every template,
  and it often contains your application menu, sidebar,
  or similar.

  ## Examples

      <Layouts.app flash={@flash}>
        <h1>Content</h1>
      </Layouts.app>

  """
  attr :flash, :map, required: true, doc: "the map of flash messages"

  attr :current_scope, :map,
    default: nil,
    doc: "the current [scope](https://hexdocs.pm/phoenix/scopes.html)"

  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <header class="sticky top-0 z-40 border-b border-base-content/10 bg-base-100/80 px-4 backdrop-blur sm:px-6 lg:px-10">
      <nav class="mx-auto flex h-20 max-w-6xl items-center justify-between">
        <a href="/" class="group flex items-center gap-3">
          <div class="flex h-12 w-12 items-center justify-center rounded-2xl bg-gradient-to-br from-[#1f5135] to-[#3bb27a] text-base-100 shadow-lg shadow-[#1f5135]/40 transition-transform duration-300 group-hover:-rotate-3 group-hover:scale-105">
            <.icon name="hero-play-solid" class="size-6" />
          </div>
          <div class="flex flex-col text-left">
            <span class="text-sm font-medium uppercase tracking-[0.3em] text-base-content/60">
              VideoClipper
            </span>
            <span class="text-lg font-semibold text-base-content">
              v{Application.spec(:phoenix, :vsn)}
            </span>
          </div>
        </a>

        <div class="flex items-center gap-3">
          <ul class="hidden items-center gap-2 text-sm font-medium md:flex">
            <li>
              <a
                href="https://phoenixframework.org/"
                class="rounded-full px-4 py-2 text-base-content/80 transition hover:bg-base-content/10 hover:text-base-content"
              >
                Website
              </a>
            </li>
            <li>
              <a
                href="https://github.com/phoenixframework/phoenix"
                class="rounded-full px-4 py-2 text-base-content/80 transition hover:bg-base-content/10 hover:text-base-content"
              >
                GitHub
              </a>
            </li>
            <li>
              <a
                href="https://hexdocs.pm/phoenix/overview.html"
                class="rounded-full px-4 py-2 text-base-content/80 transition hover:bg-base-content/10 hover:text-base-content"
              >
                Docs
              </a>
            </li>
          </ul>
          <.theme_toggle />
          <a
            href="https://hexdocs.pm/phoenix/overview.html"
            class="inline-flex items-center gap-2 rounded-full bg-gradient-to-r from-[#f3c969] to-[#f6b84d] px-5 py-2.5 text-sm font-semibold text-[#1c1405] shadow-lg shadow-[#f3c969]/40 transition hover:-translate-y-0.5 hover:shadow-xl"
          >
            Explore Phoenix <.icon name="hero-arrow-up-right-solid" class="size-4" />
          </a>
        </div>
      </nav>
    </header>

    <main class="relative isolate overflow-hidden">
      <div class="pointer-events-none absolute inset-0 -z-10 bg-[radial-gradient(circle_at_top_left,_rgba(31,81,53,0.35),_transparent_45%),radial-gradient(circle_at_bottom_right,_rgba(243,201,105,0.3),_transparent_40%)]" />

      <div class="mx-auto flex min-h-[calc(100vh-5rem)] w-full max-w-6xl flex-col gap-12 px-4 py-16 sm:px-6 lg:px-10">
        {render_slot(@inner_block)}
      </div>
    </main>

    <.flash_group flash={@flash} />
    """
  end

  @doc """
  Shows the flash group with standard titles and content.

  ## Examples

      <.flash_group flash={@flash} />
  """
  attr :flash, :map, required: true, doc: "the map of flash messages"
  attr :id, :string, default: "flash-group", doc: "the optional id of flash container"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />

      <.flash
        id="client-error"
        kind={:error}
        title={gettext("We can't find the internet")}
        phx-disconnected={show(".phx-client-error #client-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>

      <.flash
        id="server-error"
        kind={:error}
        title={gettext("Something went wrong!")}
        phx-disconnected={show(".phx-server-error #server-error") |> JS.remove_attribute("hidden")}
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        {gettext("Attempting to reconnect")}
        <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
      </.flash>
    </div>
    """
  end

  @doc """
  Provides dark vs light theme toggle based on themes defined in app.css.

  See <head> in root.html.heex which applies the theme before page load.
  """
  def theme_toggle(assigns) do
    ~H"""
    <div class="card relative flex flex-row items-center border-2 border-base-300 bg-base-300 rounded-full">
      <div class="absolute w-1/3 h-full rounded-full border-1 border-base-200 bg-base-100 brightness-200 left-0 [[data-theme=light]_&]:left-1/3 [[data-theme=dark]_&]:left-2/3 transition-[left]" />

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="system"
      >
        <.icon name="hero-computer-desktop-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="light"
      >
        <.icon name="hero-sun-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>

      <button
        class="flex p-2 cursor-pointer w-1/3"
        phx-click={JS.dispatch("phx:set-theme")}
        data-phx-theme="dark"
      >
        <.icon name="hero-moon-micro" class="size-4 opacity-75 hover:opacity-100" />
      </button>
    </div>
    """
  end
end
