defmodule Calendex.Core.EntryTest do
  use ExUnit.Case, async: true

  alias Calendex.Core.Entry

  test "reads TodoMe's meta spelling, as Date and as ISO string" do
    live = %{uuid: "a", title: "live", meta: [%{"due_date" => ~D[2026-09-01]}], tags: []}
    reloaded = %{uuid: "b", title: "reloaded", meta: [%{"due_date" => "2026-09-02"}], tags: []}

    assert [%Entry{date: ~D[2026-09-01], kind: :due}] = Entry.extract(live)
    assert [%Entry{date: ~D[2026-09-02], kind: :due}] = Entry.extract(reloaded)
  end

  test "reads planned dates as their own kind" do
    record = %{uuid: "a", title: "t", meta: [%{"planned_date" => "2026-09-03"}], tags: []}

    assert [%Entry{kind: :planned, date: ~D[2026-09-03]}] = Entry.extract(record)
  end

  test "reads the ISO-tag spelling memelex's calendar API uses" do
    record = %{uuid: "a", title: "tagged", meta: [], tags: ["#TODO", "2026-09-04"]}

    assert [%Entry{kind: :tagged, date: ~D[2026-09-04]}] = Entry.extract(record)
  end

  test "a record carrying every spelling yields each date once per kind" do
    record = %{
      uuid: "a",
      title: "belt and braces",
      meta: [%{"due_date" => "2026-09-05", "planned_date" => "2026-09-06"}],
      tags: ["2026-09-05", "#TODO"]
    }

    entries = Entry.extract(record)

    assert length(entries) == 3
    assert Enum.count(entries, &(&1.date == ~D[2026-09-05])) == 2
  end

  test "meta as a bare map and string keys both work — eras differ" do
    record = %{"uuid" => "a", "title" => "old era", "meta" => %{"due_date" => "2026-09-07"}}

    assert [%Entry{date: ~D[2026-09-07]}] = Entry.extract(record)
  end

  test "malformed dates cost one dot, never the view" do
    record = %{
      uuid: "a",
      title: "messy",
      meta: [%{"due_date" => "not-a-date", "planned_date" => "2026-09-08"}],
      tags: ["also-not-a-date", 42, nil]
    }

    assert [%Entry{date: ~D[2026-09-08], kind: :planned}] = Entry.extract(record)
  end

  test "a record with no id yields nothing rather than raising" do
    assert Entry.extract(%{title: "who am I"}) == []
    assert Entry.extract(%{}) == []
  end

  test "by_date groups for the month view" do
    records = [
      %{uuid: "a", title: "one", meta: [%{"due_date" => "2026-09-09"}], tags: []},
      %{uuid: "b", title: "two", meta: [%{"due_date" => "2026-09-09"}], tags: []},
      %{uuid: "c", title: "three", meta: [%{"due_date" => "2026-09-10"}], tags: []}
    ]

    grouped = records |> Enum.flat_map(&Entry.extract/1) |> Entry.by_date()

    assert grouped |> Map.get(~D[2026-09-09]) |> length() == 2
    assert grouped |> Map.get(~D[2026-09-10]) |> length() == 1
  end

  test "by_date counts a record spelt both ways once, as its most specific spelling" do
    both = %{
      uuid: "a",
      title: "twice spelt",
      meta: [%{"due_date" => "2026-09-29"}],
      tags: ["#TODO", "2026-09-29"]
    }

    tagged_only = %{uuid: "b", title: "tag only", tags: ["2026-09-29"]}

    grouped = [both, tagged_only] |> Enum.flat_map(&Entry.extract/1) |> Entry.by_date()
    day = Map.get(grouped, ~D[2026-09-29])

    assert length(day) == 2
    assert Enum.find(day, &(&1.id == "a")).kind == :due
    assert Enum.find(day, &(&1.id == "b")).kind == :tagged
  end
end
