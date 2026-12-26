# svysegment

<img src="../images/svysegment.png" alt="svysegment: respondent types found in a battery of survey questions" width="100%">

Finds a small number of distinct respondent types in a battery of related
survey questions, places every respondent it can reach in the type their
answers fit best, and compares those types across the groups you care about.
Every interval comes from replicate weights built on the survey's design and
carried from the model to the group estimates: a stratified jackknife where
the file has strata and sampling units, or a delete-one jackknife over the
interviewers, or over random groups of respondents, where it has only an
interviewer ID or only a weight. The report says which, and what it reflects.

The model is a weighted latent class analysis. If a battery is better
described by one continuum than by a handful of types, this is the wrong tool
for it.

You do not need to write any R. You do need to know your survey: which
variables carry the respondent identifier and the weight, and the stratum and
sampling unit or the interviewer where the file has them.

## Run it

```r
install.packages(c(
  "shiny", "bslib", "survey", "haven", "ggplot2", "purrr", "stringr",
  "tibble", "tidyr", "dplyr", "base64enc", "clue", "digest", "ellmer", "fs",
  "janitor", "jsonlite", "knitr", "matrixStats", "MetBrewer", "readr",
  "rlang", "S7", "shinychat", "viridis"))

shiny::runApp("svysegment")      # from the repository root
```

Or open `svysegment/app.R` in RStudio and press **Run App**.

An API key on the **Start here** screen lets a language model draft segment
names and written sections from figures the app has already computed, and
turns on the chat beside the Segments tab, which interviews you, fills the
fields, explains, points and drafts, but approves nothing: every step waits for
your Approve. It never sees a respondent record or a standard error. Without a
key you fill the fields by hand and approve the same summaries; the model, the
estimates and the report are identical, and only the drafted prose and the chat
are missing.

## Publish it to Posit Connect

```r
rsconnect::deployApp("svysegment", appName = "svysegment")
```

This folder is the deployable unit; `.rscignore` keeps this README and
`tests/` out of the bundle. Connect must be able to install the packages
above.

In the content's **Runtime** settings, set **Max connections per process = 1**.
The full model search takes about three minutes on the demonstration survey,
longer with more respondents or items, and occupies its R process for that
time; with one connection per process it holds up only the analyst who started
it. Size **Max processes** to the server's memory.

## The screens

Three pages across the bar. **Start here**; **Segments**, the tool's own tab;
and **Methodology**: what the tool is, the source of error it addresses and how
it was tested. The chat is docked on the right of every page. It interviews you
as a survey methodologist and fills the fields; R checks every value.

On **Segments**, the survey file is chosen in its box, which stays on the tab.
The setup cards (your survey and research question, the sample design, the
battery, the counts to fit) and the inputs of the four working cards (how many
segments, items, names, compare groups) are behind **Fill in by hand**, first
when there is no key; the working cards' results are always shown. The work
comes in five stages: the survey and its design, the battery and the search,
the number of segments, the items, and the names and the comparison. When a stage is filled, R posts its
summary in the chat (the design in words, the battery and R's check of it, the
counts to fit and the search's time estimate, and so on), and **Approve**, under
the conversation, starts that stage's step: the survey's Approve runs the
search, unless it has already run on exactly those settings. A stage waits for
the one before it, and a change ends the approval. **Start over**, in the chat's
header, clears every field and approval: the results shown before stay under
each card, marked stale, with an **Earlier report (before the restart)**
download when segments had been scored. A key pasted on Start here is checked
against the endpoint at once (its model list; no prompt is sent) and the page
says whether you can proceed. Charts are PNGs; pointing at a point shows its
value.

## What the analyst takes away

One download, **Download report** on the Segments tab's status strip. It first
shows each paragraph a model drafted, to edit and tick as reviewed; any left
unticked is marked "drafted by AI, not reviewed" in the report. The report is a
self-contained HTML file holding every table and figure, each domain's
hypothesis and recode, the variables examined, any items dropped, the decision
log and the specification. Any table can be saved from it as CSV. No respondent-level
file leaves the app. The session's working folder is temporary and is deleted
when the tab closes.

## What is where

| Path | What it is |
|---|---|
| `app.R` | Settings, packages, state, layout, server. Ends in `shinyApp(ui, server)`. |
| `R/` | Function definitions only, sourced by `app.R`. |
| `R/ui_help.R` | The **Start here** page (what the method is, who decides what, how to use it, best practice) and the content of **Methodology**. |
| `R/ui_shell.R` `www/drsvyr.css` | The DrSvyR shell and its styling: banner, bar, docked chat, Methodology layout. The same two files as in `template/`; change them there first. |
| `www/reports/` | The method report (PDF), linked from Start here. Shiny serves `www/` at the site root. |
| `www/logo/` | The office logo, `office_logo.png` unless `APP_LOGO` says otherwise. |
| `www/reflexes/svysegment.md` | svysegment's reflexes: what the chat and every model writing for the report know and may say, in the shared format, with no digits. Read after the shared `www/reflexes/interviewer.md`; edit it to change them; it is read on every request. |
| `www/reporting_style.md` | The reporting style with examples, sent only to the requests that write for the report. |
| `data/` | The demonstration survey (LAPOP AmericasBarometer, Ecuador 2023). |

## Settings

At the top of `app.R`:

- `APP_CLASSIFICATION`: the default answer to the chat's "Report classification" question. No banner is drawn on the screen or in the report.
- `APP_MAX_UPLOAD_MB`: the largest survey file accepted.
- `APP_LOGO`, `APP_OFFICE`: the logo file in `www/logo/`, and an optional office
  name beside it.

The language-model settings are `WISE_LLM_WORK` in `R/llm.R`: the endpoint,
the model ids, the key variable and where the key comes from, and `format`,
`"anthropic"` (the Messages API) or `"openai"` (an OpenAI-compatible endpoint).
The model is Claude Sonnet 5.5 (`claude-sonnet-5-5`) for every call, with the key
in `ANTHROPIC_API_KEY` or pasted on Start here. There is one set of settings;
`SVYSEGMENT_LLM`, if set, must be `work` or `sonnet`, which both mean it.

## Data acknowledgment

The demonstration uses the 2023 AmericasBarometer for Ecuador by the LAPOP Lab
at Vanderbilt University.
