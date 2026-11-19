defmodule Calendex do
  @moduledoc """
  An embeddable calendar for the memex constellation.

  Calendex is a library, not an application: it owns no processes and no
  storage. A host — TodoMe, merlinex, anything with dated records — hands it
  records, and it hands back grids, entries and a drawable month pane. The
  embedding shape follows quillex: a pure core (`Calendex.Core.*`), a thin
  Scenic layer (`Calendex.GUI.*` — pure `draw/2`, no processes), and events
  that surface as plain ids for the host's own `handle_input/3`.

  ## The loose-coupling bargain

  Dates in the memex are deliberately fuzzy: `meta["due_date"]` /
  `meta["planned_date"]` and ISO-8601 date *tags* coexist, and neither is
  canonical. Producers apply every spelling they can; consumers read all of
  them. `Calendex.Core.Entry.extract/1` implements the consumer side, so any
  host that stores dates in either convention shows up here unchanged.

  ## Minimal host

      grid = Calendex.grid(Date.utc_today())
      entries = Calendex.entries(my_records)

      graph
      |> Calendex.GUI.MonthPane.draw(
        grid: grid,
        marks: Calendex.Core.Entry.by_date(entries),
        at: {x, y},
        width: w,
        id_prefix: :cal
      )

  Clicks arrive on the host's `handle_input/3` as `{:cal_day, date}`,
  `{:cal_prev, month}` and `{:cal_next, month}` — the host owns which month
  is displayed and what selecting a day means, the way it owns everything
  else about its own state.
  """

  alias Calendex.Core.{Entry, Grid}

  @doc "The six-week grid for the month containing `date`."
  def grid(date, today \\ Date.utc_today()), do: Grid.for_month(date, today)

  @doc "Every dated entry the given records yield, across all date spellings."
  def entries(records) when is_list(records), do: Enum.flat_map(records, &Entry.extract/1)
end
