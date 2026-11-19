# Calendex

An embeddable calendar for the memex constellation, on the quillex pattern:
a pure core, a thin Scenic layer, and a host that owns all the state.

TodoMe is the first host (`c` opens the month view). merlinex is the intended
second. See `CALENDAR_PROPOSAL.md` in the TodoMe repo for the design and the
prior-art survey that led here — the same month grid existed three times in
the constellation and the copies had drifted (one skipped February).

## Shape

- `Calendex.Core.Grid` — the six-week Sunday-first month grid, pure,
  boundary-tested. The one correct copy of the arithmetic.
- `Calendex.Core.Entry` — dated entries extracted from TidBit-shaped records,
  reading **every** date spelling: `meta["due_date"]` / `meta["planned_date"]`
  (as `%Date{}` or ISO string) *and* ISO-8601 date tags. The constellation's
  date system is deliberately loose — producers apply every spelling they
  can, consumers read them all. This is the consumer half; TodoMe's
  `set_due_date`/`set_planned_date` are the producer half.
- `Calendex.GUI.MonthPane` — pure `draw/2`, no processes. Day cells are
  rectangles carrying `{<prefix>_day, date}` ids; the host's scene matches
  the clicks. No child components, ever — Scenic names children randomly per
  `add_to_graph` call and restarts unnamed children on every parent rebuild.

## Embedding

    graph
    |> Calendex.GUI.MonthPane.draw(
      grid: Calendex.grid(Date.utc_today()),
      marks: my_records |> Calendex.entries() |> Calendex.Core.Entry.by_date(),
      at: {x, y}, width: 380, id_prefix: :cal
    )

Clicks arrive as `{:cal_day, date}` / `{:cal_prev, month}` /
`{:cal_next, month}` on the host's `handle_input/3`. The host owns the
displayed month, the selected day, and what selecting means —
`TodoMe.GUI.Components.CalendarPane` is the reference host.

## Test

    mix test    # pure core only; no window needed
