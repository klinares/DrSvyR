# Answers on T3 Part A

2026-12-11, from the manager. **Part A is accepted. Start Part B** as written in
`phaseT3_prompt.md`.

## What I checked myself

- The eight reviewer files and their README in `www/reviewer/` are the same git blobs as
  before T3. No `REFLEX_SHA` line changed.
- `c184e82` holds only the reference file and the prompt, before any edit.
- All eight shared files are identical in template, svysegment and QuestionR.
- Nothing in `SurvAI_Expert/`, `chaRt/`, `svysegment/R/engine.R` or the root `CLAUDE.md`
  changed.
- I read the diffs of `R/reflexes.R` and `R/review.R`: the three parts taken out of
  `clean_form()` say what the old lines said; the rest is renaming and the drafter.
- I read `www/reflexes/questionr.md`.

The test counts are your report; I did not run them.

## Rulings on what you did differently

1. `applies`: accepted. It is now DESIGN section 13, item 4.
2. `message` needing only the job and the research question, with R's observer proposing it
   again on any brief change: accepted. In Part B add one smoke check, if there is none, that
   between a brief field changing and the new Confirm, `field_value(state, "message")` is NULL
   and Run sends nothing.
3. `www/reviewer/`: accepted.
4. Restoring the last run's text when the brief is the same again: accepted. It is logged as
   set by R with its reason, and still needs Confirm. Say in the report that it does.
5. Re-running a failed part from that review's own form and text: accepted, it is right.
6. One Word copy and one run log per result: accepted for Part A. Part B folds the log into
   the report as the prompt says: one report, holding whichever results are on the page, each
   with the brief and message it was run from and whether it is stale.
7. The reflex Source lines cite "DrSvyR DESIGN, T3 rulings". I have added those rulings to
   DESIGN as section 13 so the citation is true; it is uncommitted in the checkout. Change the
   Source lines to "DrSvyR DESIGN, section thirteen, ruling ..." keeping no digits, and commit
   DESIGN.md with Part B.

## Not yours to change

- `www/methodology.md`, "a second, stronger model": leave it. I have asked Kevin.
- The root `CLAUDE.md` rows: proposed text in the Part B report only.
- The shared chat on a `max_tokens`-only endpoint: leave it. I have asked Kevin.

## One more thing for the Part B report

The shared connection check lists the endpoint's models and sends no prompt; QuestionR's old
check made one small call. Say what the analyst sees when an endpoint has no model list.
