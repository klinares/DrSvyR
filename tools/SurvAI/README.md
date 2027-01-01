# Surv_ExpeRt

<img src="../../images/SurvAI.png" alt="Surv_ExpeRt: a chat that answers a methodology question and returns an estimate with its margin of error" width="100%">

One tool for survey work, in one chat. The analyst opens it, pastes one key, and can ask a survey
methodology question or get design-based estimates with a reviewed report. Either works on its own.

| Use | What it does |
|---|---|
| **A question** | Answered from a library, with formulas and R code; advice on a survey the analyst describes; a summary of an uploaded technical report on request |
| **An estimate** | Means and proportions from a survey file, with a margin of error that respects the sample design |

The pages are Start here, Surv_ExpeRt (the two upload boxes, the cards and the results) and
Methodology. The chat is docked on the right of every page. The folder is `SurvAI/`; `survai` is the
id that names `www/survai.css`.

## How to run

```r
shiny::runApp("tools/SurvAI")
```

Headless, from the repository root:
`Rscript --no-init-file -e "shiny::runApp('tools/SurvAI', port = 8765, launch.browser = FALSE)"`

**Side library.** btw and shinychat need S7 1.0.1. While the main library on the home machine
still has S7 0.2.2, start R with the side library first, for example by setting
`R_LIBS=C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix` (or `.libPaths()` in the console).
The tests add it themselves when the folder exists. `app.R` does not.

## The store

Both uses read one copy of the library, `data/store`, which travels with a published app and is
not in git. Make it, and remake it after `store/` is rebuilt, with one command from inside this
folder:

```
Rscript --no-init-file build/copy_store.R
```

It copies `../../store/export_e5/full` (the checked library with short ids, and its vectors) and
`../../store/catalog/vocabulary.csv`, writes `files.csv` (each
file's size and md5) and checks the copies against the originals. At start the app checks the file
names, the sizes and the version, and stops with one sentence when one is wrong. The version it
accepts is `STORE_VERSION` in `app.R`; after a rebuild the copy script prints the line to put
there. `tests/test_store_copy.R` checks the md5s. `EST_STORE_DIR`, when set, names another folder,
held to the same check. The tests read `data/store` too, so run the command once before them.

`R/retrieve.R`, `memory.R`, `embed.R`, `library_search.R`, `design_facts.R`, `support.R`,
`search_log.R` and `www/design_facts.csv` are byte-identical copies from `store/`; change them there
and copy.

## Profiles

`MODEL_PROFILES` in `app.R` says which model answers each role; `SURVAI_PROFILE` picks one.

| Profile | What it is | Key |
|---|---|---|
| `home` | Claude Haiku 5.5 on the Claude API for every role | an Anthropic key |
| `home_sonnet` | Sonnet 5.6 for every role, for when Haiku is not enough | an Anthropic key |
| `work` | The office's own endpoint; fill in the angle brackets first | the office key |

Unset, the profile is `work` once work's address is filled in, else `home`. One key pasted on Start
here serves both uses. A question finds passages by meaning as well as by words only when the
embedding key is set (`SURVAI_EMBED_API_KEY` at home; at work the pasted key); without it, by words.

## Questions

With no data file, a message in the chat is a question. With a file, one call to the worker decides
whether it is a question, something to estimate, or a value for the fields (`www/pipeline/route.md`);
when that call fails, the message is read as it was before there was a plan. A question is planned,
searched and answered (`R/pipeline.R`). The assistant is told the file's column names, labels, design
columns and what was found about the design, never a value or a count of cases.

What is typed passes the gate (`R/gate.R`) before a model sees it, which takes out long runs of
digits and, with a file chosen, names and codes found in it. A question is not counted among the
analyst's words about the survey. **Start over** clears what the assistant remembers of the
conversation. **Download the answers** writes the questions and answers to one HTML file.

There is one report box. An upload makes no model call; the chat then offers **Summarize the
technical report**. A report's pages are sent as they are, so that totals survive. A question that
names the report before there is a summary is given the passages of it that match. Respondent
records must not be pasted or uploaded.

## Estimates

A first slice: Taylor linearisation only (strata, one or more stages of clusters, weights, an
optional finite population correction). Replicate weights are refused.

The data box takes SPSS (`.sav`) and Stata (`.dta`) files. The report box takes PDF and Word
(`.docx`). The chat fills the fields.

1. Choose the data file, and the technical report if there is one. Say in the chat, in your own
   words, what you want to estimate. With a key, the columns are picked from your words and the
   postdoc starts: you are asked only what the file and the library cannot settle.
2. R looks for the weight, stratum and cluster columns by their names, labels and structure, checks
   the combinations, and never chooses by a standard error. The page names the step in progress.
   **Stop** acts between steps: the step in progress finishes first.
3. R shows one summary: the columns and what is computed for each (the share of each answer for
   categories, a mean for numbers), the design and why, what was counted in the file, and what to
   look at twice. With no technical report the design is **assumed from the file**, and the summary
   and the report say so. Counts read from the file are never treated as documented counts.
4. Press **Approve**, once. No estimate is computed before it. A value you change gives a new design
   id, and the design is reviewed again before there can be a report.
5. Read the margin of error first. The report can be downloaded only when the faculty reviewer
   has approved both the design and the results of what is on the page.

Published figures from the same file are optional and can be given at any time; R then compares
them with its own, and the estimates wait if one is not reproduced.

Below 30 degrees of freedom (sampled clusters minus strata) R adds a caution, on the page, in the
reviewer's table and in the report, that the margin of error is likely too small. No number is
changed. The threshold (`FEW_CLUSTERS_DF` in `R/report_rules.R`) is provisional.

With no key, fill the columns and the design in by hand and press Approve. R's steps run at once, the result is marked
**Not reviewed**, and there is no report. A changed request voids the results review but not the
design review. A changed data file or report starts the run again.

Within one browser session, **Propose the design** again keeps the run, with its answers, verdicts
and failed comparisons, while the data file and report are the same. **Start over**, another report
or another data file starts a new run, which is given every failed comparison and every verdict
that refused. A new session starts clean.

## Folders

| Path | What it holds |
|---|---|
| `app.R` | settings, packages, sources `R/`, state, page, server |
| `build/` | `copy_store.R`, which makes `data/store`; not published |
| `R/` | functions and constants only. `shell.R`, `fields.R`, `chat.R`, `llm.R`, `report.R` are the template's, byte for byte. `tool_survai.R` is the name, Start here and Methodology, `tool_expert.R` the questions in the chat, `tool_estimator.R` the page's boxes and cards; `pipeline.R`, `agent.R`, `render.R`, `report_reader.R` answer the questions; `tool_run.R`, `run_estimator.R`, `roles.R` take a chat message and run the estimates |
| `www/` | `survai.css`, `methodology.md`, `pipeline/` (what the expert's models are told), `reflexes/` (the interviewer's), `roles/`, `skills/`, two figures |
| `tests/` | the tests, their scripted chat, `cases/` (planted right and wrong designs), `fixtures/` |

## Tests

All from inside `SurvAI/`. None calls a model.

```
Rscript --no-init-file tests/run_all.R          # every file below, eight at a time; one line each
Rscript --no-init-file tests/smoke.R            # the contract, the estimates' fields and whole path
Rscript --no-init-file tests/test_expert_page.R # the page, its one chat, the upload boxes, names
Rscript --no-init-file tests/test_chat_turn.R   # a message in the chat: question, estimate or value; reports
Rscript --no-init-file tests/test_app_fields.R
Rscript --no-init-file tests/test_design.R
Rscript --no-init-file tests/test_estimate.R
Rscript --no-init-file tests/test_expert.R
Rscript --no-init-file tests/test_expert_reference.R
Rscript --no-init-file tests/test_expert_search.R   # needs ../../store beside this folder
Rscript --no-init-file tests/test_faults.R
Rscript --no-init-file tests/test_gate.R
Rscript --no-init-file tests/test_match.R
Rscript --no-init-file tests/test_measures.R
Rscript --no-init-file tests/test_profiles.R
Rscript --no-init-file tests/test_read.R
Rscript --no-init-file tests/test_report.R
Rscript --no-init-file tests/test_roles.R
Rscript --no-init-file tests/test_run.R
Rscript --no-init-file tests/test_score.R
Rscript --no-init-file tests/test_skills.R
Rscript --no-init-file tests/test_store.R
Rscript --no-init-file tests/test_store_copy.R
Rscript --no-init-file tests/test_voice.R
Rscript --no-init-file tests/run_cases.R        # every case, three times, reviewer on and off, scored by R
Rscript --no-init-file tests/run_faults.R       # planted wrong designs, scored by R
Rscript --no-init-file tests/coverage.R         # interval coverage, long; writes tests/coverage.csv
```

`run_cases.R` prints two tables with separate totals: what R computed, and what the scripted
replies set. It writes `results.csv` and `trace.jsonl` to `--out <folder>` (default: a temporary
folder, removed when R ends) and exits 1 when a check of the first table fails. `--replies live`
makes paid calls and also needs `EST_LIVE=yes`, `--out` and a key.

The NHANES parts read a file outside the repository (or `EST_NHANES`). Without it they print
SKIPPED; they do not pass.

**Checked by R, with no model.** Estimates against `survey`; R's design checks; the comparison with
published figures; the gate that keeps respondent values from a model; the report rules and the
report; the estimates' fields, approvals and hand route; the questions' requests and search scores by
words; the page, the chat's routing with scripted replies and what each upload box takes.

**Exercised only with scripted replies.** The plan and what it says a message wants, re-ranking,
answer, search loop and report summary; the interviewer, postdoc, faculty and plain-words text. The
replies are written by the tests, so they show that the code handles such a reply, not that a model
gives one.

## Never run live

- No model has answered through this tool, for either use, on any profile. Tool choice, prompt
  following and structured output on real models are untested; so is the `work` profile's endpoint.
  Whether a real model sends a message with a file the right way is untested.
- The answer scores on the Methodology page are for an earlier version and have not been repeated.
  Search by words followed by re-ranking has never been scored.
- No browser session has looked at this page: formulas, tables and code in the narrow chat, narrow
  screens and the page's look are untested.
- Uploads of large files, two sessions at the same moment, and Posit Connect.

## Limits

- R is one process: while a question or a step waits for a model, everyone else on the same process
  waits too.
- With a file chosen and columns picked, most messages make one extra small-model call, and a word of
  a question that matches a value in the data is removed from it.
- A matching published estimate says nothing about the standard error. If the documents state no
  counts and no figure is published, no check can find a cluster variable that was left out.
- A reviewer's approval does not prove a design. The estimates cover sampling error only.
