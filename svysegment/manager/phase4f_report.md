# svysegment Phase 4f report: the Methodology page

2026-12-10, Claude Code. Done from `methodology_review.md`, section 4 and its rules. Text only, in
`method_page()` in `R/ui_help.R`. No estimate changes, no model calls, `method_ui()`'s heading and
the template untouched, `R/engine.R` untouched. Branch `phone-workspace`, not pushed.

## Before starting

- **Phase 4e** (QUEUE item 6) had already been done: commits `80138f7` and `a4e7dbd`, report
  `phase4e_report.md`. Nothing was redone.
- **Other work in this session:** Kevin asked for QuestionR, chaRt and SurvAI_Expert to use only
  Claude Sonnet 5.5. That change is in those three folders only and is committed on its own,
  after Phase 4f, as `30ccf21`; no svysegment file is in it.

## What changed

Section 4's text, as written:

- **What this tool is:** "with every interval computed from how the sample was collected" is now
  "with every interval computed from the design the file records".
- **The source of error it addresses:** the first paragraph is kept, ending "addresses these:"
  (it said "addresses two sources:"). Three bullets in place of two: **Sampling error**,
  **Variation between interviewers** (phone surveys) and **Uncertain placement**, in the review's
  words. The interviewer wording is used exactly as written.
- **Small print:** replaced by the review's paragraph (weights fixed; intervals take the number of
  segments and the fitted model as given, narrower for comparisons; each question assumed to mean
  the same in every group; tests not adjusted across variables; quota or opt-in samples get
  model-based intervals, which hold only if the weights account for selection).
- **How it was tested:** "run against a real model, twice, with every reply read" is now "run
  against a real model, with every reply read". The small print gains: "No test compares the
  intervals with a known answer, so the tests show the results are unchanged, not that the
  intervals cover the truth as often as stated."

## Under a quota

The page cannot use `estimator_words()` or `design_words()`: `method_page()` takes no argument and
is built once, in `ui`, before any file is read, so there is no design to word it for. It does not
need to: the page names both cases in one sentence ("A quota or opt-in sample gets model-based
intervals ..."), and every place that shows a run's numbers is already worded through
`estimator_words()`.

## Lines

`app.R` and `R/*.R`: up 4 (limit 8). The new text is on longer lines than the old to stay inside
the limit.

## Tests

`tests/smoke.R`: passes (exit 0; full search 152.3 s). No test was added: none reads the Methodology text.

## For the manager

1. **Start here says the same thing.** `help_ui()` in `R/ui_help.R` still says "Every interval is
   computed from how the survey was collected." That is the same claim section 2.1 corrects, but
   it is outside `method_page()`, so it was left. Suggested: "Every interval is computed from the
   design the file records."
2. Open questions 2 (how phone cases are assigned to interviewers) and 3 (the card's heading in
   the template) are not answered, and nothing here depends on them.

## Commit

1. `svysegment phase 4f: the Methodology page says what the tool does and does not address`
2. `svysegment phase 4f: report`

Added after acceptance: Start here (`help_ui()`) now says "Every interval is computed from the design the file records.", as suggested in item 1 above.
Nothing else changed; the smoke test passes. Not pushed.
