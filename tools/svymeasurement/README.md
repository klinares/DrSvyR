# svymeasurement

<img src="../../images/svymeasurement.png" alt="svymeasurement: one scale drawn with four questions, three that follow it closely and one that does not" width="100%">

Checks what a battery of related survey questions measures, how well it
measures it, and how groups compare on it. You say which questions belong
together; the tool fits that structure to the answers, reports how closely each
question follows what it is meant to measure, and places groups of respondents
on the resulting scales. Every interval comes from replicate weights built on
the survey's design and carried from the model to the group estimates.

The model is a weighted confirmatory factor analysis. It treats what is
measured as a range people sit along. If a battery is better described by a
handful of distinct types of respondent, use `svysegment` instead.

You do not need to write any R. You do need to know your survey: which
variables carry the respondent identifier and the weight, and the stratum and
sampling unit or the interviewer where the file has them.

## Run it

```r
install.packages(c(
  "shiny", "bslib", "survey", "haven", "ggplot2", "purrr", "stringr",
  "tibble", "tidyr", "dplyr", "base64enc", "digest", "ellmer", "fs",
  "htmltools", "httr2", "janitor", "jsonlite", "knitr", "lavaan", "MetBrewer",
  "pbivnorm", "readr", "rlang", "S7", "shinychat", "viridis"))

shiny::runApp("tools/svymeasurement")      # from the repository root
```

Or open `svymeasurement/app.R` in RStudio and press **Run App**. If the app
stops at the chat package with a message about S7, the installed S7 is too old:
update it, or put a newer one in a library of its own and name that library in
`R_LIBS` before starting R.

An API key on the **Start here** screen turns on the AI assistant. It
interviews you beside the page, fills the fields, explains, and drafts the
factor names and the written sections from figures the tool has already
computed. It approves nothing: every step waits for your Approve. It never sees
a respondent record or a standard error. Without a key you fill the fields by
hand and approve the same summaries; the model, the estimates and the report's
tables are identical, and only the drafted prose and the chat are missing.

## The five steps

The work is on the **Measurement** tab, with the chat on its right. When a step
is filled, the tool posts its summary in the chat, and **Approve** starts it. A
step waits for the one before it, and a change ends the approval.

1. **The survey and its design.** The file, what it is about, and how the
   sample was drawn. Approve builds the design and checks it.
2. **The battery and the search.** The questions, which codes are nonresponse,
   whether answers are ordered categories or continuous, and how many factors
   to explore. Approve compares the answers with random ones and fits
   exploratory solutions.
3. **The structure.** Which questions measure which factor, and how the factors
   relate. Approve fits it, and fits it again on every replicate of the sample.
4. **The items.** Keep every question and accept the model, or go back once to
   remove some, with a reason that is logged. A model with an impossible
   solution cannot be accepted.
5. **The names and the comparisons.** Name the factors, then compare groups: a
   variable, a hypothesis written before the result is shown, and a recode.

**Start over**, in the chat's header, clears every field and approval. The
earlier results stay under each card, marked stale, with an **Earlier report
(before the restart)** download when a model had been accepted. The setup cards
and the inputs of the working cards are behind **Fill in by hand**.

## Three kinds of design

| The file has | Intervals come from | They reflect |
|---|---|---|
| Strata, sampling units and a weight | A stratified jackknife that leaves out one sampling unit at a time | The clusters, the strata and the weights |
| An interviewer ID and a weight | A jackknife that leaves out one interviewer at a time | How alike one interviewer's respondents are, and the weights |
| Only a weight | A jackknife over random groups of respondents | The weights only |

The report says which was used and what it reflects. A stratum with a single
sampling unit stops the analysis; joining strata is left to a methodologist.

## Four structures

| Structure | What it says |
|---|---|
| One factor | Every question measures the same thing. |
| Correlated factors | The questions measure several things that go together. |
| Second-order | Several things that are all parts of one broader thing. Needs at least three. |
| Bifactor | One thing every question measures, plus narrower things some questions share. With only two narrower things, one needs four questions, or one question must be left out of both. |

## What is reported

One download, **Download report** on the Measurement tab's status strip. It
first shows each paragraph a model drafted, to edit and tick as reviewed; any
left unticked is marked "Drafted by AI, not reviewed" in the report. The report
is one HTML file that opens without a connection. It holds:

- the survey, its design, and the checks on it;
- the evidence on the number of factors, and the exploratory solutions;
- the factors: names, descriptions, what a high position means;
- the model: loadings with intervals, how the factors relate, fit, reliability,
  what is left over between questions, the same factors as other structures,
  and how the refits went;
- each comparison: the hypothesis, the group means three ways with the ones
  estimated inside the model first, every pair tested, the strongest question
  on the questionnaire's own scale, the recode and the cautions;
- what not to overclaim, how the numbers were made, and the decision log.

Every table can be saved from it as CSV. A value whose interval is too wide to
mean anything is printed as "not determined", with no number. No
respondent-level file leaves the app. The session's working folder is temporary
and is deleted when the tab closes.

## Limits

- Whether each question works the same way in every group is not tested. A
  difference between groups may be about how they understand a question.
- Some models have more than one set of loadings that fits equally well. The tool
  checks for this and does not accept such a model. The usual case is a bifactor
  model with only two narrower factors of three questions or fewer: add a third,
  give one of them a fourth question, or leave a question on the general factor
  alone. The check looks near the solution found; a bifactor model is also
  fitted from two other starting points, the others from one only.
- The fit indices are weighted but take no account of clusters or strata. The
  correlations left over between questions are tested with the design, and are
  the better guide.
- The intervals take the chosen structure as given.
- With ordered categories, only respondents who answered every question are in
  the analysis.
- The tests are adjusted for the pairs of groups within a variable, not for the
  number of variables examined.

## Test it

From inside `svymeasurement/`:

| Command | What it checks | Time |
|---|---|---|
| `Rscript --no-init-file tests/smoke.R` | The app loads, the code rules, the shared contract test, and two analyses from the file to the report | 5 minutes |
| `Rscript --no-init-file tests/state_check.R` | Every step and every way back, without a page | 4 minutes |
| `Rscript --no-init-file tests/pages_check.R` | Every card and figure draws | 4 minutes |
| `Rscript --no-init-file tests/engine_check.R` | The statistics, on simulated surveys with known answers. Needs `semTools` for the reliability comparison | 13 minutes |
| `Rscript --no-init-file tests/llm_check.R` | The connection to the language model. **Makes real calls**, at most 15 | |
| `Rscript --no-init-file tests/live_chat.R` | The chat with the real model. **Makes real calls**, at most 15 | |

The first four make no model call. If S7 in the main library is too old for
`shinychat`, put `R_LIBS="<path to the library with the newer S7>"` before the
command.

## Publish it to Posit Connect

```r
rsconnect::deployApp("tools/svymeasurement", appName = "svymeasurement")
```

This folder is the deployable unit; `.rscignore` keeps this README, `tests/`
and `manager/` out of the bundle. Connect must be able to install the packages
above. In the content's **Runtime** settings, set **Max connections per process
= 1**: fitting a model on every replicate, and each comparison, occupies its R
process, and with one connection per process it holds up only the analyst who
started it. Size **Max processes** to the server's memory.

## What is where

| Path | What it is |
|---|---|
| `app.R` | Settings, packages, state, layout, server. Ends in `shinyApp(ui, server)`. |
| `R/` | Function definitions only, sourced by `app.R`. |
| `R/engine.R` | The statistics: design, fitting, replicates, reliability, group comparison. |
| `R/data.R` `R/model.R` `R/results.R` | The survey file and its design; the search and the model; the comparisons and the facts the writing is given. |
| `R/fields_svymeasurement.R` `R/apply_svymeasurement.R` `R/interview_svymeasurement.R` | The fields and their checks; what each approved field computes; the summaries and what each Approve does. |
| `R/ui_data.R` `R/ui_workspace.R` `R/ui_help.R` `R/plots.R` | The setup cards; the working cards; **Start here** and **Methodology**; the figures. |
| `R/report_bundle.R` | The report. It reuses the cards' own tables, so the two cannot disagree. |
| `R/ai_reflexes.R` `R/llm_svymeasurement.R` | The writing requests and the check of every number in a reply. |
| `R/shell.R` `R/fields.R` `R/chat.R` `R/llm.R` `R/report.R` `www/drsvyr.css` `www/reflexes/interviewer.md` `tests/contract.R` | Shared with every tool. The same files as in `template/`; change them there first. |
| `www/svymeasurement.css` | This tool's own styles. |
| `www/reflexes/svymeasurement.md` `www/reflexes/svymeasurement_chat.md` | What the AI assistant knows and may say, read on every request. The second is for the chat only. |
| `www/reporting_style.md` | How the report's writing should sound, with examples. Sent only to the requests that write for the report. |
| `www/reports/` | The method report (PDF), linked from Start here. |
| `www/logo/` | The office logo, `office_logo.png` unless `APP_LOGO` says otherwise. |
| `data/` | The demonstration survey (LAPOP AmericasBarometer, Ecuador 2023). |
| `manager/` | The design notes and a sample report. Not deployed. |

## Settings

At the top of `app.R`:

- `APP_CLASSIFICATION`: the default answer to the chat's "Report classification" question. No banner is drawn on the screen or in the report.
- `APP_MAX_UPLOAD_MB`: the largest survey file accepted.
- `APP_LOGO`, `APP_OFFICE`: the logo file in `www/logo/`, and an optional office
  name beside it.
- `APP_SOURCE_URL`: where the Source code button goes.

The language-model settings are `APP_LLM` in the shared `R/llm.R`: the endpoint,
the model id, the key variable, and `format`, `"anthropic"` (the Messages API) or
`"openai"` (an OpenAI-compatible endpoint). The environment variable
`SVYMEASUREMENT_MODEL`, if set, names another model for every call, for a
cheaper run at home.

## Data acknowledgment

The demonstration uses the 2023 AmericasBarometer for Ecuador by the LAPOP Lab.
