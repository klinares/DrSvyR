# svysegment Phase 4b report: the answers to Phase 3

2026-12-09, Claude Code. Done after Phase 4, as `QUEUE.md` and `answers_phase3.md` ask. There is
no `answers_phase4.md`. No model calls. `R/engine.R` was not edited. Nothing has been pushed.

## What was done

- **Item 2: the survey context and the research question are in DECISIONS**, on every card,
  as "Survey context: …" and "Research question: …". They are analyst-typed text and go
  inside the block as data; `chat_prompt()` already strips the delimiters from everything in
  a block.
  - **A side effect:** as part of DECISIONS they count as evidence for the number check, so
    a year or count the analyst typed there passes it.
- **Item 3: "Intervals are 95 percent intervals."** is the first line of `chat_decisions()`,
  on every card, so "95%" passes the number check and the rule stays "FACTS or DECISIONS".
  DECISIONS is therefore never empty, so the "None yet." fallback was removed.
- **Items 1 and 4 needed no change.** The two hand-over additions were made in Phase 4 and
  are in `HANDOVER.md`.

## Lines

| | Lines |
|---|---:|
| End of Phase 4 | 8,111 |
| `R/ui_workspace.R`, 1,166 to 1,170 | +4 |
| **Now** | **8,115** |

Within the limit of 10.

## Test

New check P4b in `tests/smoke.R`:

- a state with a context and a question gets both lines, with the 95 percent line;
- "A 95% interval." passes the number check against card 3's facts plus DECISIONS;
- an empty state's DECISIONS is that one line alone.

The full run passed (exit 0), both references reproduced; the full search took 125 s.

## Commits

1. `svysegment phase 4b: context, research question and the 95 percent line in DECISIONS`
   (`R/ui_workspace.R`, `tests/smoke.R`)
2. `svysegment phase 4b: report` (this file and `answers_phase3.md`)

Stopping here, as the queue says.
