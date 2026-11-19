defmodule Calendex.Core.Entry do
  @moduledoc """
  One thing on the calendar: an id, a label, a date, and where the date came
  from.

  ## The loose-coupling rule

  The memex constellation stores dates several ways at once, on purpose. A
  TidBit may carry `meta["due_date"]` / `meta["planned_date"]` (TodoMe's
  spelling — as a `%Date{}` in a live snapshot, an ISO string after a round
  trip through SQLite), or an ISO-8601 **tag** (`"2026-08-30"`, the
  convention `Memelex.My.Calendar`'s API reads), or both. No single spelling
  is canonical and none is required to be: **every producer applies as many
  spellings as it can, and every consumer reads all of them.** This module is
  the consumer side of that bargain — `extract/2` takes anything shaped like
  a TidBit and best-efforts every known spelling, deduplicating when a record
  carries more than one.
  """

  @enforce_keys [:id, :label, :date, :kind]
  defstruct [:id, :label, :date, :kind, source: nil]

  @type kind :: :due | :planned | :tagged | :day
  @type t :: %__MODULE__{
          id: String.t(),
          label: String.t(),
          date: Date.t(),
          kind: kind(),
          source: any()
        }

  @doc """
  Every dated entry a TidBit-shaped map yields, across all known spellings.

  Accepts anything with `uuid`/`title` and optionally `meta` (a map or a
  one-map list, both occur in the wild) and `tags`. Malformed dates behave as
  missing — one bad record in a real memex must cost that record its dot on
  the calendar, never the whole view.
  """
  @spec extract(map()) :: [t()]
  def extract(record) do
    id = field(record, :uuid) || field(record, :id)
    label = field(record, :title) || "Untitled"

    if id do
      meta = record |> field(:meta) |> normalize_meta()
      tags = field(record, :tags) || []

      from_meta(meta, id, label, record) ++ from_tags(tags, id, label, record)
    else
      []
    end
    |> Enum.uniq_by(&{&1.id, &1.date, &1.kind})
  end

  @doc """
  Entries grouped by date — the shape a month view consumes — with one
  entry per record per day.

  A record spelt both ways (TodoMe writes the meta date AND the ISO tag)
  extracts to two entries on the same day, and a month view that counted
  them showed "2" on a day with one TODO (hand-QA, 2026-09-28). The most
  specific spelling wins: a due date over a planned one over a bare tag.
  """
  @spec by_date([t()]) :: %{Date.t() => [t()]}
  def by_date(entries) do
    entries
    |> Enum.group_by(& &1.date)
    |> Map.new(fn {date, same_day} -> {date, one_per_record(same_day)} end)
  end

  @kind_rank %{due: 0, planned: 1, tagged: 2, day: 3}

  defp one_per_record(entries) do
    entries
    |> Enum.group_by(& &1.id)
    |> Enum.map(fn {_id, spellings} ->
      Enum.min_by(spellings, &Map.get(@kind_rank, &1.kind, 9))
    end)
    # Keep the caller's order between records, so a sorted list stays sorted.
    |> Enum.sort_by(fn entry -> Enum.find_index(entries, &(&1.id == entry.id)) end)
  end

  # ── the spellings ──────────────────────────────────────────────────────────

  defp from_meta(meta, id, label, record) do
    [{"due_date", :due}, {"planned_date", :planned}]
    |> Enum.flat_map(fn {key, kind} ->
      case meta |> Map.get(key) |> to_date() do
        nil -> []
        date -> [%__MODULE__{id: id, label: label, date: date, kind: kind, source: record}]
      end
    end)
  end

  defp from_tags(tags, id, label, record) do
    tags
    |> Enum.flat_map(fn tag ->
      case to_date(tag) do
        nil -> []
        date -> [%__MODULE__{id: id, label: label, date: date, kind: :tagged, source: record}]
      end
    end)
  end

  # ── defensive parsing, one bad value = one missing dot ─────────────────────

  defp to_date(%Date{} = date), do: date

  defp to_date(value) when is_binary(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      _not_a_date -> nil
    end
  end

  defp to_date(_other), do: nil

  # TidBit meta is a map in some eras and a one-map list in others.
  defp normalize_meta([meta | _rest]) when is_map(meta), do: meta
  defp normalize_meta(meta) when is_map(meta), do: meta
  defp normalize_meta(_other), do: %{}

  defp field(record, key) when is_map(record) do
    Map.get(record, key) || Map.get(record, to_string(key))
  end

  defp field(_record, _key), do: nil
end
