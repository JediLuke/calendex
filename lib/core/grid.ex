defmodule Calendex.Core.Grid do
  @moduledoc """
  The month grid, computed once, correctly.

  This exact arithmetic existed three times in the constellation before this
  module — merlinex's Scenic `MyCalendar`, merlinex's browser calendar, and
  `ScenicWidgets.DatePicker` — and the copies had already drifted apart: the
  DatePicker's month-prev used `Date.add(-30)`, which lands in January when
  invoked from March 1st and so skipped February entirely, and it anchored
  its grid on the *selected day* rather than the month, drawing a grid that
  disagreed with its own header and its own click arithmetic (both found and
  patched in TodoMe's deps on 2026-08-30, both needing upstreaming). One
  implementation, pure, tested at the boundaries, is the cure.

  A grid is always **six Sunday-first weeks — 42 days** — so a host's layout
  never reflows between months. Days outside the anchor month are included
  and flagged, exactly as every ancestor drew them.
  """

  @enforce_keys [:month, :weeks]
  defstruct [:month, :weeks]

  @type day :: %{date: Date.t(), in_month?: boolean(), today?: boolean()}
  @type t :: %__MODULE__{month: Date.t(), weeks: [[day()]]}

  @doc """
  The grid for the month containing `date`.

  `today` is injected rather than read from the clock so a host (or a test)
  fully determines the output — the calendar has no hidden clock.
  """
  @spec for_month(Date.t(), Date.t()) :: t()
  def for_month(%Date{} = date, %Date{} = today) do
    first = Date.beginning_of_month(date)

    # Date.day_of_week: Monday = 1 .. Sunday = 7; the grid is Sunday-first.
    days_before = rem(Date.day_of_week(first), 7)
    start = Date.add(first, -days_before)

    weeks =
      for week <- 0..5 do
        for weekday <- 0..6 do
          day = Date.add(start, week * 7 + weekday)

          %{
            date: day,
            in_month?: day.month == first.month and day.year == first.year,
            today?: day == today
          }
        end
      end

    %__MODULE__{month: first, weeks: weeks}
  end

  @doc "The month before the grid's — exact, never a `Date.add(-30)`."
  @spec prev_month(t(), Date.t()) :: t()
  def prev_month(%__MODULE__{month: month}, today) do
    month |> Date.add(-1) |> for_month(today)
  end

  @doc "The month after the grid's."
  @spec next_month(t(), Date.t()) :: t()
  def next_month(%__MODULE__{month: month}, today) do
    month |> Date.end_of_month() |> Date.add(1) |> for_month(today)
  end

  @doc ~s(The grid's header, e.g. "August 2026".)
  @spec title(t()) :: String.t()
  def title(%__MODULE__{month: month}), do: Calendar.strftime(month, "%B %Y")

  @doc """
  The `{row, column}` of `date` in the grid, or `nil` when it is not drawn.

  This is the inverse of the layout: a host that knows its cell size can turn
  a click into a date, or a date into a highlight, without re-deriving any
  week arithmetic of its own.
  """
  @spec position_of(t(), Date.t()) :: {non_neg_integer(), non_neg_integer()} | nil
  def position_of(%__MODULE__{weeks: weeks}, %Date{} = date) do
    [[%{date: start} | _] | _] = weeks
    offset = Date.diff(date, start)

    if offset >= 0 and offset < 42, do: {div(offset, 7), rem(offset, 7)}
  end

  @doc "The day at `{row, column}`, or `nil` outside the six weeks."
  @spec at(t(), {integer(), integer()}) :: day() | nil
  def at(%__MODULE__{weeks: weeks}, {row, col})
      when row in 0..5 and col in 0..6 do
    weeks |> Enum.at(row) |> Enum.at(col)
  end

  def at(%__MODULE__{}, _out_of_range), do: nil
end
