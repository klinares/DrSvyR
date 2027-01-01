# Building the tools: instructions for Claude Code

You are setting up the four DrSvyR tools on a new machine. Build the library first: follow
`store/BUILD.md` to its end (its step 4 gives the store to Surv_AI). Then follow the steps here in
order and stop at the first one that fails; do not work around a failed check.

## Rules

- Never open, print or log a key, a `.Renviron` or a `.env` file. Kevin pastes the key into the
  running app, or sets the environment variable a script names.
- Steps 1 to 3 call no model. Steps 4 and 5 do: make no paid call until Kevin has named the model
  and a cap.
- Eight files are the same bytes in every tool (`template/README.md` lists them). Change one in
  `template/` first, then copy it to `tools/QuestionR`, `tools/SurvAI`, `tools/svysegment` and
  `tools/svymeasurement`. Each tool's contract test fails when a copy differs.
- Do not change a skill, a role or a reflex file. They are what a model is sent, and the tests hold
  their checksums.
- Run every command with `--no-init-file`. R code follows: tidyverse, native pipe, no `for` or
  `while` loops (purrr), `=` inside function bodies and `<-` outside.
- Do not push. Commit only when Kevin asks.

## Step 1. Packages

Each tool stops at start-up and names any package it lacks. The lists are in each README:
`tools/QuestionR/README.md` ("Install and run"), `tools/SurvAI/README.md` ("How to run"),
`tools/svysegment/README.md` and `tools/svymeasurement/README.md` ("Run it"). `ellmer` 0.5.0 or
later, `btw` and `shinychat` need `S7` 1.0.1 or later.

## Step 2. Test each tool, with no model call

From inside each folder:

| Folder | Command | Expected |
|---|---|---|
| `template/` | `Rscript --no-init-file tests/smoke.R` | "All checks passed." |
| `tools/QuestionR/` | `tests/smoke.R`, `tests/test_skills.R`, `tests/test_review.R`, `tests/test_roles.R`, `tests/test_write.R`, each with `Rscript --no-init-file` | every one exits 0; the last four end "All 66", "All 42", "All 48" and "All 33 checks passed." |
| `tools/SurvAI/` | `Rscript --no-init-file tests/run_all.R` | "25 of 25 test files passed" |
| `tools/svysegment/` | `Rscript --no-init-file tests/smoke.R` | exits 0, in about six minutes |
| `tools/svymeasurement/` | `Rscript --no-init-file tests/smoke.R` | "All of tests/smoke.R passed", with "Known contract failures: rule 13." |

These use recorded or scripted replies only. A different count, or a failure, is something to
report, not to fix.

## Step 3. Point the tools at the office's endpoint

Ask Kevin for the address, the format (`anthropic` or `openai`) and the model ids. Then:

- **QuestionR, svysegment, svymeasurement.** The endpoint is `APP_LLM` in `R/llm.R`, a shared
  file: change it in `template/R/llm.R`, copy it to the four tools, and run step 2 again. QuestionR
  can give each role its own model in `APP_ROLE_MODELS` (`tools/QuestionR/app.R`); an endpoint that
  wants the older name for the reply limit takes `max_tokens_name = "max_tokens"` in `APP_CALLS`.
- **Surv_AI.** Fill in the `work` profile of `MODEL_PROFILES` in `tools/SurvAI/app.R`. With its
  address filled in, `work` is the profile used when `SURVAI_PROFILE` is unset. For search by
  meaning, the profile's `embed` role must name the endpoint's id for e5-large-v2
  (`store/BUILD.md`, step 4); with any other embedding model the app searches by words.
- Set `APP_LOGO` and `APP_OFFICE` in each tool's `app.R`.

No file may hold a key. A Claude model is never set with an OpenRouter address: the tools refuse it.

## Step 4. Start each tool and rehearse (paid calls, Kevin's cap)

From the repository root, one tool at a time:

```
Rscript --no-init-file -e "shiny::runApp('tools/QuestionR', port = 8781, launch.browser = FALSE)"
```

Kevin pastes the key on **Start here** and presses **Use this key and check it**; that check sends
no prompt. Then one short job per tool, as its README describes under "Setting up at work" or "To
check at work": in QuestionR, one review of two questions and one Write run of three items, each
pasted into Word, and the report downloaded. Each README has a table of what an error message
probably means and what to change.

Known from the home machine: the chat interviewer misses details given in passing on the cheapest
model (Haiku 5.5) and picks them up on Sonnet 5.6. If the office's model asks again for something
the analyst already said, report it with the two messages.

## Step 5. Measure QuestionR's reviewer (paid calls, Kevin's cap)

`tools/QuestionR/tests/GOLD_COMPARISON.md` is the plan: the reviewer with and without the
`response-scales` skill, two runs each, on the published test set and on
`tests/fresh_items.csv`. Kevin edits the fresh questions first. The figures on QuestionR's
Methodology page are from an earlier version and stay until this is run.

## Step 6. Publish to Posit Connect

From the repository root, one app folder at a time:

```r
rsconnect::deployApp("tools/QuestionR", appName = "QuestionR")
```

and the same for `tools/SurvAI`, `tools/svysegment` and `tools/svymeasurement`. Each folder's
`.rscignore` keeps its tests and README out. Surv_AI publishes with its copy of the store in
`tools/SurvAI/data/store` (78 MB). QuestionR writes its skills to a temporary folder when it
starts; that has been tried on a desktop only, so check on Connect that a review loads its skills.

## What to report

One screen: which steps passed, the counts from step 2, the model and endpoint each tool now names,
what was rehearsed and what it cost, and anything that stopped, quoted as printed. Say plainly what
was not run.

## Still open, for Kevin

- `response-scales` was changed on 1 January 2027 by two decisions of Kevin's (a "don't know"
  option only when needed; a scale with no middle raised as something to consider). They are noted
  at the top of `tools/QuestionR/www/skills/response-scales/SKILL.md` and have not been measured:
  step 5 is the first measurement.
- A sample size and allocation planner is designed and not built (`planning/PLANNER_DESIGN.md`).
  Kevin's answer on 1 January 2027 was no: applied sampling is handled elsewhere. New tools are to
  evaluate survey quality and design (`planning/TOOL_IDEAS.md`).
- Two skills planned and not started: sensitive questions by country, and a search of an item bank
  (`tools/QuestionR/www/skills/README.md`, "Planned").
