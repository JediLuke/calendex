defmodule Calendex.Core.GridTest do
  use ExUnit.Case, async: true

  alias Calendex.Core.Grid

  @today ~D[2026-08-30]

  test "a grid is always six Sunday-first weeks" do
    grid = Grid.for_month(~D[2026-08-15], @today)

    assert length(grid.weeks) == 6
    assert Enum.all?(grid.weeks, &(length(&1) == 7))

    [[first | _] | _] = grid.weeks
    # Sunday-first: the first drawn day is a Sunday.
    assert Date.day_of_week(first.date) == 7
  end

  test "the anchor is the month, never the day it was asked with" do
    # The DatePicker bug this library replaces: anchoring on Aug 30 drew a
    # grid starting Aug 23 under an "August 2026" header.
    for day <- [1, 15, 30, 31] do
      grid = Grid.for_month(Date.new!(2026, 8, day), @today)
      assert grid.month == ~D[2026-08-01]
      assert Grid.title(grid) == "August 2026"
    end
  end

  test "august 2026 lays out as the wall calendar says" do
    grid = Grid.for_month(~D[2026-08-01], @today)

    [[first | _] | _] = grid.weeks
    # Aug 1 2026 is a Saturday, so the grid starts on Sunday July 26.
    assert first.date == ~D[2026-07-26]
    refute first.in_month?

    assert Grid.position_of(grid, ~D[2026-08-01]) == {0, 6}
    assert Grid.position_of(grid, ~D[2026-08-30]) == {5, 0}
    assert Grid.at(grid, {5, 0}).today?
  end

  test "prev from march reaches february — the Date.add(-30) bug" do
    march = Grid.for_month(~D[2026-03-01], @today)

    assert Grid.prev_month(march, @today).month == ~D[2026-02-01]
  end

  test "next from january in a leap year reaches february, and prev returns" do
    jan = Grid.for_month(~D[2028-01-31], @today)
    feb = Grid.next_month(jan, @today)

    assert feb.month == ~D[2028-02-01]
    assert Grid.position_of(feb, ~D[2028-02-29]) != nil
    assert Grid.prev_month(feb, @today).month == ~D[2028-01-01]
  end

  test "a whole year of prev/next round-trips without drifting" do
    start = Grid.for_month(~D[2026-01-01], @today)

    forward = Enum.reduce(1..12, start, fn _n, grid -> Grid.next_month(grid, @today) end)
    assert forward.month == ~D[2027-01-01]

    back = Enum.reduce(1..12, forward, fn _n, grid -> Grid.prev_month(grid, @today) end)
    assert back.month == ~D[2026-01-01]
  end

  test "position_of is the exact inverse of at" do
    grid = Grid.for_month(~D[2026-08-01], @today)

    for row <- 0..5, col <- 0..6 do
      day = Grid.at(grid, {row, col})
      assert Grid.position_of(grid, day.date) == {row, col}
    end
  end

  test "dates outside the six weeks position as nil" do
    grid = Grid.for_month(~D[2026-08-01], @today)

    assert Grid.position_of(grid, ~D[2026-07-25]) == nil
    assert Grid.position_of(grid, ~D[2026-09-07]) == nil
    assert Grid.at(grid, {6, 0}) == nil
    assert Grid.at(grid, {0, 7}) == nil
  end
end
