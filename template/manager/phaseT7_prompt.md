# Phase T7: chaRt's interviewer states only confirmed values

Kevin's ruling, 2026-12-12: "Interviewer can write a confirmed value."

In the T5 live run, chaRt's interviewer wrote "order_id has 3000 distinct values". It
passed the number check because the count is in the facts R gives it. Kevin's
ruling: the interviewer may write a value the analyst has confirmed (a missing code
such as -99, for example), and no other figure about the data.

## What to build

1. In chaRt only, a check in R on every interviewer reply: each number in the reply
   must be one of the values of a confirmed field (`field_value()` of
   `missing_codes`, `as_numbers`, `row_unit`, and the file name). Decide with
   Kevin's wording, not wider: a number that is only in FACTS does not pass.
2. A reply that fails is handled the way the engine already handles a failed number
   check (read how `chat.R` does it and use that path; do not add a new one). If the
   engine has no such path for the interviewer, stop and mark it BLOCKING.
3. chaRt's own turn (charts, headlines) is untouched: its checks stay as they are.
4. If the check belongs in the shared engine as an optional per-tool setting, say so
   in the report, but build it in chaRt's own files in this phase.

## What must not change

No estimate, no prompt, no request; chaRt's `tests/reference.rds` reproduces; no
shared file changes; no new package or file outside `template/manager/`. No live
model call.

## Tests and report

Add checks to chaRt's smoke test: a reply stating a confirmed missing code passes;
"order_id has 3000 distinct values" does not. Run chaRt fast, then heavy. Write
`template/manager/phaseT7_report.md` and update `chaRt/STATUS.md`. Commit on
`template-engine` (now equal to `main`). Do not push, do not merge. Then stop.
