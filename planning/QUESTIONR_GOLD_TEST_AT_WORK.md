# QuestionR: the 20-question test, to run at work

This note covers one run of the test. To compare the reviewer with and without the
`response-scales` skill, follow `tools/QuestionR/tests/GOLD_COMPARISON.md`, which builds on it.

For Claude Code on the work machine. Kevin has asked for this test and its calls are approved.
It measures how well QuestionR's review team (a postdoc reviews, a faculty reviewer checks) finds
faults planted in survey questions. The team has never been measured; the figures in the README
belong to the older one-assistant version.

## Where things are

Everything is in the `tools/QuestionR/` folder of the DrSvyR repository.

| What | Where |
|---|---|
| The test script, with its own instructions at the top | `tools/QuestionR/tests/gold_test.R` |
| The 27 test questions and 48 planted faults | `tools/QuestionR/tests/gold_items.csv` |
| The last run, for comparison (older version, Sonnet 5.5) | `tools/QuestionR/tests/gold_runs/2026-11-14-121355_claude-sonnet-5-5/` |
| Models, key and call counts | `tools/QuestionR/README.md`, "The models and the key" and "To check at work" |
| The endpoint and its model (`APP_LLM`) | `tools/QuestionR/R/llm.R`, a shared file |
| Per-role models (`APP_ROLE_MODELS`) and `APP_CALLS` | `tools/QuestionR/app.R`, section 1 |

Read the top of `gold_test.R` and those two README sections before starting.

## Rules

- Never open, print or log a key, `.Renviron` or `.env`. The script reads the key from the
  environment variable `QUESTIONR_KEY`, or asks for it at the console. Kevin sets or types it.
- Do not edit `R/llm.R` inside `tools/QuestionR/`. It is shared: a change is made in `template/` first
  and copied to every tool. If the endpoint needs a change, stop and tell Kevin.
- Do not change the test questions, the reviewer rules or the script's logic.
- Do not push. Commit only if Kevin asks.
- The budget is 300 calls every 4 hours. One run is about 130 to 180 calls, so run one model per
  4-hour window, and nothing else that makes calls in that window.

## Steps

1. **Scripted tests first, no calls.** From inside `tools/QuestionR/`, with no key set:
   `Rscript --no-init-file tests/smoke.R`, then `tests/test_roles.R`, `tests/test_skills.R`,
   `tests/test_write.R`, `tests/test_review.R`. All must exit 0. If one fails, stop and report.
2. **Confirm the model.** Report to Kevin which model id and endpoint the roles will use
   (`APP_LLM` and `APP_ROLE_MODELS`). The environment variable `QUESTIONR_MODEL` sets all three
   roles to one model for a run; it must be unset for the default (Sonnet 5.5), or set to the
   work endpoint's id for Opus 5 for the second run. Kevin gives the exact id.
3. **Keep the current summary.** Copy `www/gold_summary.md` to
   `www/gold_summary_before_<today's date>.md`. The test overwrites it.
4. **Run the test**, from inside `tools/QuestionR/`, in the foreground:
   `Rscript --no-init-file tests/gold_test.R`
   It writes `reviews.json` after every question, so a run that stops keeps what it paid for.
   If the service refuses calls for coming too fast during matching, lower `AT_ONCE` (line near
   the top of the script) and run again with `RUN_REVIEWS <- FALSE`; set it back afterwards.
5. **Do not correct the matching.** `matches.csv` has a `checked_by` column for a person.
   Kevin checks it by hand; the script's header says how the summaries are then rebuilt with no
   calls.
6. **Second model, if Kevin wants both.** Wait for the next 4-hour window, set `QUESTIONR_MODEL`,
   and repeat steps 3 and 4. Each run gets its own folder.

## What to save

Each run makes a new folder, `tests/gold_runs/<date-time>_<model id>/`. Keep all of it:

- `flow.txt`: which team and models reviewed
- `reviews.json`: every review as returned
- `flags.csv`: every flag raised
- `matches.csv`: each planted fault and the flag matched to it
- `calls.csv`: the calls made
- `summary.md`: the counts

Also keep the new `www/gold_summary.md` (the paragraph shown on the Methodology page), the copy
made in step 3, and the console output of the run saved as `console.txt` in the run folder.
Check that no key appears in any saved file before reporting.

## What to report to Kevin

- The model id and endpoint used, start and end time, and total calls from `calls.csv`.
- From `summary.md`: faults found exactly and approximately out of 48, fix flags per flawed
  question, and fix flags and points to consider per control question.
- The same figures from the 14 November run beside them. Say plainly that the earlier run was
  the one-assistant version, so the two differ in more than the model.
- How many reviews needed the faculty reviewer's revision, and any question that failed or was
  refused, with the error text.
- Anything the endpoint did not accept: tool calls, the reply-limit name (`max_tokens_name`),
  the request for its list of models.
- What was not done.
