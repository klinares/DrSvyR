# Phase T6: a confirmed value stays applied while a proposal waits

Kevin's ruling, 2026-12-11: "Yes, keep it applied." It applies to every tool.
It closes question 1 of `answers_T5b.md`.

## The rule

On a gated field, a new value written over a confirmed one is a proposal and
nothing more. Until the analyst presses Confirm, the tool goes on using the
value that was confirmed. Confirm replaces it. A proposal on a field with no
confirmed value behaves as now: nothing is applied.

## What to build, in `template/R/fields.R` first

1. The slot keeps the applied value beside the proposal. `field_value()`
   returns the applied value when the slot's status is "proposed" and an applied
   value is held, under the same basis test as now. The applied value's own
   basis is the one tested, not the proposal's.
2. `field_confirm()` makes the proposal the applied value and drops the old one.
   A refused Confirm leaves the applied value applied.
3. `field_clear()` empties both.
4. `field_basis()` and `field_stale()` read the applied value of each need, not
   the raw slot value. A proposal waiting on a need must not make the fields
   that depend on it stale; its Confirm does.
5. `field_set()` with a value identical to the applied one, while a different
   proposal waits: the proposal is withdrawn, the applied value stays, and it is
   logged as withdrawn. No other way to withdraw is added in this phase.
6. `field_ui()`: a card with a proposal over an applied value shows both, in
   plain words: the value in use and the value waiting for Confirm. No new
   colour and no new CSS class unless the card cannot say it otherwise; if you
   add one, it goes in `www/drsvyr.css` and is listed in the report.
7. `field_next()`, the fields summary the interviewer is given, and the report:
   a field with an applied value and a pending proposal counts as applied. The
   interviewer's FACTS name the applied value and say a proposal waits.
8. The decision log gains nothing new except the withdrawal in 5.

Check the installed help before using any function or argument you have not
used in this file.

## Contract

Add one rule to `tests/contract.R` (rule 13): on a gated field, a proposal over
a confirmed value leaves `field_value()` returning the confirmed value until
Confirm, and a refused Confirm leaves it too. Add checks in the template's smoke
test for items 2 to 5.

## Then the tools

Copy the shared files to svysegment, QuestionR, SurvAI_Expert and chaRt, byte
for byte. In each tool, find every place that worked around the old behaviour or
read a slot's raw value or status to decide what applies, and list each one in
the report with what you did. In chaRt, remove the gap stated in `STATUS.md`:
Read again, a new sheet, and a new upload during a pending proposal on
`missing_codes`, `as_numbers` or `row_unit` use the confirmed value. The rule
from T5 Part C stands: codes confirmed for one file are not applied to another
file until "Apply them to this file".

## What must not change

- No estimate, no prompt of any tool's own model call, no request. Every saved
  reference reproduces exactly: svysegment's two, QuestionR's prompts,
  SurvAI_Expert's requests on both profiles, chaRt's `tests/reference.rds`.
- `svysegment/R/engine.R` is not edited.
- No new package, no new file outside `template/manager/`.
- A stale applied value is still not used.

One thing does change and is intended: what a tool shows and uses between a
proposal and its Confirm. In the report, list for each tool every output a user
could see differently in that interval. If any of those is an estimate that
would now be computed where before nothing was, or computed from a different
value, name it. If you find a case where keeping the old value applied would
give a number the analyst could mistake for one computed from the proposal,
stop and mark it BLOCKING.

## Tests and report

Template smoke test, then each tool's smoke test after the copy. chaRt: fast run
and heavy run, one after the other, never together. No live model call is needed
for this phase; do not make one.

End with `template/manager/phaseT6_report.md`: what changed in `fields.R`, the
list of places in each tool, the list of outputs that differ in the interval,
check counts per tool, line counts before and after, and questions. Update each
tool's `STATUS.md` and `template/manager/DESIGN.md` (a short section 16). Commit
on `template-engine`. Do not push. Then stop.
