# Manager's answers to the T2 Part B report

2026-12-10. **Part B and the shinychat change are accepted. Do the items below with Part C,
then stop.**

Checked by the manager: the report and all 14 live replies; `engine.R` unchanged against
`4736489` (git); `chat.R` and `fields.R` are the template's bytes in svysegment (`cmp`); one
append call in `chat.R`; `apply_keep()`. Tests were not rerun by the manager.

The run showed what it had to: the design held until Confirm, the hypothesis in the analyst's
exact words, and R refusing a recode on rule 6 and sending it back.

## A fault the live run shows: the chat filled in the quota box

Calls 2, 3 and 11: the analyst did not mention quota selection and the chat entered "no",
saying so. That is a guess, on the part of the design that decides whether intervals are
called design-based or model-based. Saying so in the text is not enough: people confirm what
is put in front of them.

- New reflex in `svysegment.md`, exact wording:

  ```
  ### every_part_is_stated
  - **When:** Setting a field that has several parts: the design, the battery, a recode.
  - **Say:** Set it only when the analyst has stated every part. If a part is missing, ask for that part, in one question, and set nothing yet. For the design, quota or opt-in selection is a part: ask whether respondents were chosen by quota or volunteered.
  - **Never:** Do not fill a part the analyst did not state with a default, even if you say that you did.
  - **Source:** Phase T2 Part B live run, calls two, three and eleven
  ```

- R backs it: when the chat sets `design`, the value is refused unless the analyst has typed
  something about quota this session (the word "quota", "opt-in", "volunteer" or
  "probability", any case). Reason sent back: "The analyst has not said whether respondents
  were chosen by quota. Ask them." A crude check; say so in a comment. By hand it does not
  apply.
- The evidence beside Confirm on the design card states the quota part in its own line, in
  words: "Quota or opt-in selection: no. Intervals will be called design-based."

## Rulings

1. **Prose stays drafts, not fields.** It changes no estimate.
2. **Chat-only reflexes go in a second file**, `www/reflexes/svysegment_chat.md`, which the
   writing calls do not read. The writing prompts then differ from Phase 4g only by the
   version line and "ninety-five percent"; confirm that in the report.
3. **Setting a value identical to the applied one does nothing.** `field_set()` returns a
   note, "That is already applied.", writes nothing, withdraws nothing, and logs nothing. A
   shared change, in `template/` first. Call 11 would then have cleared nothing.
4. **A refit's battery is logged as what it is.** `apply_keep()` sets and confirms `battery`
   with `by = "analyst"`; the analyst confirmed the items kept, not a battery. Let `field_set()`
   and `field_confirm()` take `by = "R"` with a `why`, logged as "set by R: the items kept
   changed on card 2". The card's who-line says the same.
5. **An R error in the chat's handler must not lock the box.** Wrap the handler's work so that
   any error ends in one message: "Something went wrong in R, so nothing was changed: " and
   the error's first line, escaped. A stubbed test for it.
6. **`drop_reason` as a field: accepted.** `k`'s lighter check with no configuration:
   accepted, since rule 6 drives the full one.
7. **`.ws-msg` rules:** remove them from the shared stylesheet now.
8. **Raw JSON for browser calls:** not needed.

## Part C, as in `phaseT2_prompt.md`, plus

- No live calls unless one is needed to show `every_part_is_stated` working: 1 call is left
  of the 15, and the manager allows 3 more for this only. Every reply in the report.
- `SurvAI_Expert/` has uncommitted changes in this checkout (`R/llm.R`, `R/retrieve.R`,
  `R/ui.R`, `README.md`) that are not part of T2. If they are not yours, do not touch, stage or
  commit them, and say in the report whose you believe they are.
- Report in `template/manager/phaseT2c_report.md`.
