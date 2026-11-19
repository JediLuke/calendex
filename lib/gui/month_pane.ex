defmodule Calendex.GUI.MonthPane do
  @moduledoc """
  A month grid a host adds to its own graph. **Pure `draw/2`, no process.**

  The two hard lessons from TodoMe (2026-08-30) are baked in rather than
  documented and hoped for:

  * **No child components.** Scenic keys a child by name, and
    `add_to_graph/3` invents a *random* name per call, so parent rebuilds
    stop and restart every unnamed child — an init-race crash generator.
    Forty-two day cells as processes would be forty-two chances per render.
    Every cell here is a rectangle with an id; the host's scene owns clicks.

  * **Ids are the protocol.** Each day cell carries `{<prefix>_day, date}`
    and requests `:cursor_button`, so a host matches

        def handle_input({:cursor_button, {:btn_left, 1, _, _}}, {:cal_day, date}, scene)

    and never learns the cell geometry. Month navigation is
    `{<prefix>_prev, month}` / `{<prefix>_next, month}` the same way.

  The palette is passed in (`:colors`) so the pane inherits its host's theme
  rather than shipping one; every key has a legible default.
  """

  import Scenic.Primitives

  alias Calendex.Core.Grid

  @cell 34
  @gap 2
  @header_h 28
  @weekday_h 18

  @default_colors %{
    text: {235, 236, 242},
    text_muted: {150, 152, 165},
    text_faint: {96, 99, 115},
    surface: {48, 51, 62},
    cell: {55, 58, 70},
    cell_out: {42, 44, 53},
    today: {70, 130, 100},
    mark: {214, 166, 106},
    border: {66, 69, 84}
  }

  @doc "The chrome above the cells and the slack below them, in pixels."
  def fixed_height, do: @header_h + @weekday_h + 8

  @doc "Total drawn size for a width and cell height: `{width, height}`."
  def size(width, cell_height \\ @cell),
    do: {width, fixed_height() + 6 * (cell_height + @gap)}

  @doc """
  The `:cell_height` that makes the grid exactly `height` tall — how a host
  fills the room it has instead of drawing a fixed thumbnail in the corner.
  Never below the default, so a cramped frame overflows rather than
  collapsing the cells into something unreadable.
  """
  def cell_height_for(height) do
    max(@cell, (height - fixed_height()) / 6 - @gap)
  end

  @doc """
  Draws the grid.

  Required: `:grid` (a `Calendex.Core.Grid`), `:at`, `:width`, `:id_prefix`.
  Optional: `:marks` (`%{Date => [entry]}`), `:selected` (a `Date`),
  `:colors` (partial override of the palette), `:font`, `:font_size` and
  `:cell_height` (default #{@cell}; see `cell_height_for/1`).
  """
  def draw(graph, opts) do
    grid = Keyword.fetch!(opts, :grid)
    {x, y} = Keyword.fetch!(opts, :at)
    width = Keyword.fetch!(opts, :width)
    prefix = Keyword.fetch!(opts, :id_prefix)
    marks = Keyword.get(opts, :marks, %{})
    selected = Keyword.get(opts, :selected)
    colors = Map.merge(@default_colors, Keyword.get(opts, :colors, %{}))
    font = Keyword.get(opts, :font, :roboto)
    font_size = Keyword.get(opts, :font_size, 14)
    cell_h = Keyword.get(opts, :cell_height, @cell)

    cell_w = (width - 6 * @gap) / 7

    graph
    |> header(grid, x, y, width, prefix, colors, font, font_size)
    |> weekday_row(x, y + @header_h, cell_w, colors, font)
    |> cells(
      grid,
      marks,
      selected,
      x,
      y + @header_h + @weekday_h,
      {cell_w, cell_h},
      prefix,
      colors,
      font
    )
  end

  @doc """
  The day under `coords`, or `nil` — the inverse of `draw/2`'s layout, kept
  beside it so the two cannot drift. Hosts only need this for hover; clicks
  already arrive with the date in the id.
  """
  def day_at(opts, {cx, cy}) do
    grid = Keyword.fetch!(opts, :grid)
    {x, y} = Keyword.fetch!(opts, :at)
    width = Keyword.fetch!(opts, :width)
    cell_h = Keyword.get(opts, :cell_height, @cell)
    cell_w = (width - 6 * @gap) / 7

    col = floor((cx - x) / (cell_w + @gap))
    row = floor((cy - y - @header_h - @weekday_h) / (cell_h + @gap))

    case Grid.at(grid, {row, col}) do
      %{date: date} -> date
      nil -> nil
    end
  end

  # ── drawing ────────────────────────────────────────────────────────────────

  defp header(graph, grid, x, y, width, prefix, colors, font, font_size) do
    graph
    |> rect({20, 20},
      id: {:"#{prefix}_prev", grid.month},
      fill: colors.cell,
      input: [:cursor_button],
      translate: {x, y}
    )
    |> text("<",
      font: font,
      font_size: font_size,
      fill: colors.text_muted,
      translate: {x + 6, y + 15}
    )
    |> text(Grid.title(grid),
      font: font,
      font_size: font_size,
      fill: colors.text,
      text_align: :center,
      translate: {x + width / 2, y + 15}
    )
    |> rect({20, 20},
      id: {:"#{prefix}_next", grid.month},
      fill: colors.cell,
      input: [:cursor_button],
      translate: {x + width - 20, y}
    )
    |> text(">",
      font: font,
      font_size: font_size,
      fill: colors.text_muted,
      translate: {x + width - 14, y + 15}
    )
  end

  defp weekday_row(graph, x, y, cell_w, colors, font) do
    ~w(Su Mo Tu We Th Fr Sa)
    |> Enum.with_index()
    |> Enum.reduce(graph, fn {name, index}, acc ->
      text(acc, name,
        font: font,
        font_size: 11,
        fill: colors.text_faint,
        text_align: :center,
        translate: {x + index * (cell_w + @gap) + cell_w / 2, y + 12}
      )
    end)
  end

  defp cells(graph, grid, marks, selected, x, y, {cell_w, cell_h}, prefix, colors, font) do
    # The day number grows with the cell, within reason: 12px in a thumbnail
    # grid, up to 18px when the host gives the month the whole window.
    day_font = (cell_h / 5) |> trunc() |> max(12) |> min(18)

    grid.weeks
    |> List.flatten()
    |> Enum.with_index()
    |> Enum.reduce(graph, fn {day, index}, acc ->
      row = div(index, 7)
      col = rem(index, 7)
      cx = x + col * (cell_w + @gap)
      cy = y + row * (cell_h + @gap)

      fill =
        cond do
          day.today? -> colors.today
          not day.in_month? -> colors.cell_out
          true -> colors.cell
        end

      acc
      |> rect({cell_w, cell_h},
        id: {:"#{prefix}_day", day.date},
        fill: fill,
        stroke: if(day.date == selected, do: {2, colors.mark}, else: {0, :clear}),
        input: [:cursor_button],
        translate: {cx, cy}
      )
      |> text(Integer.to_string(day.date.day),
        font: font,
        font_size: day_font,
        fill: if(day.in_month?, do: colors.text, else: colors.text_faint),
        translate: {cx + 5, cy + day_font + 2}
      )
      |> mark_dot(Map.get(marks, day.date, []), cx, cy, {cell_w, cell_h}, colors)
    end)
  end

  # One dot says "something lives here"; the count says how much. A month
  # view is a map, not a list — the day panel is where detail belongs.
  defp mark_dot(graph, [], _cx, _cy, _cell, _colors), do: graph

  defp mark_dot(graph, entries, cx, cy, {cell_w, cell_h}, colors) do
    graph
    |> circle(3, fill: colors.mark, translate: {cx + cell_w - 9, cy + cell_h - 9})
    |> then(fn g ->
      case length(entries) do
        1 ->
          g

        count ->
          text(g, Integer.to_string(count),
            font_size: 10,
            fill: colors.text_muted,
            text_align: :right,
            translate: {cx + cell_w - 14, cy + cell_h - 5}
          )
      end
    end)
  end
end
