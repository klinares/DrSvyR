# Surv_estimatoR

Means and proportions from a survey file, with a margin of error that respects the sample
design. A first slice: Taylor linearisation only (strata, one or more stages of clusters,
weights, an optional finite population correction). Replicate weights are refused.

The analyst says what to estimate, how the sample was drawn and which figures were published.
With a key, a postdoc agent proposes the design and a faculty agent reviews it and, later, the
results. R checks every value and computes every number.

## How to run

```r
shiny::runApp("Surv_estimatoR")
```

Headless, from the repository root:
`Rscript --no-init-file -e "shiny::runApp('Surv_estimatoR', port = 8765, launch.browser = FALSE)"`

**Side library.** btw and shinychat need S7 1.0.1. While the main library on the home machine
still has S7 0.2.2, start R with the side library first, for example by setting
`R_LIBS=C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix` (or `.libPaths()` in the console).
The tests add it themselves when the folder exists. `app.R` does not.

The library of methods passages is read from `data/store` when that folder exists, else from
`../SurvAI_Expert/data/store/mem/full` (or `EST_STORE_DIR`). Only the first travels with a
published app.

## Using it

1. Choose the data file and the report, say what to estimate, and press Approve.
2. With a key, press **Propose the design**. The page names the step in progress. **Stop** acts
   between steps: the step in progress finishes first.
3. Read the reviewer's verdict on bias and on variance. The proposal sits in the design fields
   and nothing is applied until you press Approve. A value you change gives a new design id, and
   the design is reviewed again before there can be a report.
4. Give the published figures (or say there are none, or that you did not look) and press
   Approve. R compares, estimates, and the reviewer judges the results.
5. Read the margin of error first. The report can be downloaded only when the faculty reviewer
   has approved both the design and the results of what is on the page.

With no key, fill the design in by hand. R's steps run at once, the result is marked
**Not reviewed**, and there is no report.

A changed request voids the results review but not the design review. A changed data file or
report starts the run again.

## What is not forgotten

Within one browser session:

- **Propose the design** again keeps the run, with its answers, verdicts and failed comparisons,
  while the data file and report are the same. Results that the reviewer refused are not put to it
  again for the same design, data, requests, figures and answers. If the call fails over an approved
  design, **Go back to the earlier design** restores it.
- **Start over**, another report or another data file starts a new run, which is given every failed
  comparison and every verdict that refused. A refusal of the same file still holds. After any
  change to the file the reviewer is asked again, and the report lists the earlier refusal.
- A failed comparison counts against every later file of the session: reproduce the figure or
  withdraw it with the reason "different file version". An unrelated survey that cannot reproduce
  it needs a new session (reload the page).

A new session starts clean. The design review, unlike the results review, is asked again whenever
it is needed, and a postdoc that words a reason differently gets the results judged again.

## Folders

| Path | What it holds |
|---|---|
| `app.R` | settings, packages, sources `R/`, state, page, server |
| `R/` | functions and constants only. `shell.R`, `fields.R`, `chat.R`, `llm.R`, `report.R` are the template's, byte for byte; `tool_run.R` is the live run, `run_estimator.R` the run's steps, `roles.R` the two agents |
| `www/` | styles, the interviewer's reflex file, `roles/` (the two system prompts), `skills/` |
| `tests/` | the tests, their scripted chat, `cases/` (planted right and wrong designs), `fixtures/` |

## Tests

All from inside `Surv_estimatoR/`. None calls a model.

```
Rscript --no-init-file tests/smoke.R        # the contract, the fields, the whole app path
Rscript --no-init-file tests/test_run.R     # one area; the same for the other test_*.R
Rscript --no-init-file tests/run_faults.R   # planted wrong designs, scored by R
Rscript --no-init-file tests/coverage.R     # interval coverage, long; writes tests/coverage.csv
```

The NHANES parts read a course file outside the repository (or `EST_NHANES`). Without it they
print SKIPPED; they do not pass.

**Checked by R, with no model.** Estimates against `survey`; R's design checks; the comparison
with published figures; the gate that keeps respondent values from a model; the report rules and
the report; the fields, approvals and hand route. In the app: that the proposal is not applied
before Approve, that the estimate equals `calc_run()`, which changes void which review, when the
download is refused, Stop, no key, Start over and a changed file (failed comparisons and refusals
kept), a failed proposal over an approved design, two-stage and weight-only proposals, and two
sessions one after the other.

**Exercised only with scripted replies: no model was run.** The postdoc's proposal, the faculty
verdicts, the plain-words text, the postdoc's question and the step-by-step run. The replies are
written by the tests, so they show that the code handles such a reply, not that a model gives
one. Tool choice, prompt following and structured output on real models are untested.

**Not tested.** How a live run looks in a browser (the page was only built, never watched), how
Stop behaves while a real call blocks the process, any streaming (none is used), two sessions at
the same moment, uploads of large files, and Posit Connect.

## Limits

- R is one process: while a step waits for a model, this app's other sessions on the same
  process wait too.
- A matching published estimate says nothing about the standard error. If the documents state no
  counts and no figure is published, no check can find a cluster variable that was left out.
- A reviewer's approval does not prove a design.
- Sampling error only.
