defmodule Calendex.MixProject do
  use Mix.Project

  @moduledoc false

  def project do
    [
      app: :calendex,
      version: "0.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  # The same pinned constellation revisions TodoMe builds against, so calendex
  # compiles standalone and under a host without version negotiation — a host
  # that brings its own fork wins via `override: true` on its side, exactly as
  # quillex's embedding works.
  defp deps do
    [
      {:scenic,
       git: "https://github.com/Jediluke/scenic.git",
       ref: "731293499f98ae4364db796468fb8a4ecbd714a2",
       override: true},
      {:scenic_widget_contrib,
       git: "https://github.com/JediLuke/scenic-widget-contrib.git",
       ref: "af27f6f316ae82f40c9aa9c1bb58483cbd3c37e2"}
    ]
  end
end
