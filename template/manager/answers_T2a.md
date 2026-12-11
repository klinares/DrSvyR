# Manager's answers to the T2 Part A report

2026-12-10. **Part A is accepted. Start Part B** as `phaseT2_prompt.md` describes it, then stop.

The manager read the report, the shared-file diff, the design field, and the one observer in
`R/ui_data.R` that carries applied values into the computing code. That observer reads only
`field_value()`, so a proposed design or battery cannot reach an estimate. `engine.R` is
unchanged against `4736489` (checked with git). The tests were not rerun by the manager.

## Rulings on your numbered points

1. **A proposal withdraws the confirmed value at once: keep it.** No interval is shown under
   a design the analyst has put in question. `field_value()` is not changed. Add one sentence
   on the design and battery cards, shown only when a confirmed value exists: "Proposing a new
   one clears the intervals until you confirm." The chat says the same in its `set` text when
   it proposes over a confirmed design or battery (a reflex in `svysegment.md`).
2. **Review gone: accepted.** Keep `assert_design_ok()` where it is.
3. **Battery needs the file only: accepted.**
4. **Five context fields: accepted.**
7. **Best practices on Methodology: accepted.**
8. **Fold `WISE_LLM` into `APP_LLM` in Part B.** One settings block.
10. **Fix `survey_context_text()`** so that empty boxes give `""`. It changes a prompt, not an
    estimate. Say in the Part B report which prompts differ because of it. The battery going
    stale on a new file is right; leave it.
11. **No `svysegment.css`: fine.**

## Added to Part B

- The computing code may keep reading today's state slots, on one condition: every slot is
  written in exactly one place, from `field_value()`. Part B's fields (`k`, `keep_items`,
  `names`, `recode`) follow the same pattern. List the one writer of each slot in the report.
- The interview now asks three context questions before the design. If the analyst answers
  several in one message, the chat may set them in turn without asking again; it still sends
  one `set` per reply. Check this in the live run if a call is spare; do not spend extra calls
  on it.
- Live run: 15 calls at most, as the prompt says.
