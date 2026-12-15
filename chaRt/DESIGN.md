# chaRt: design

Version 0.4, 2026-11-19 (sections 16 to 18 record what changed as the phases were built). Written in the Claude project (the manager); built by Claude Code, one
phase at a time. Kevin brings each phase's summary back to the project for review before the next.

## 1. What it is

A Shiny app in `DrSvyR/chaRt/`. An analyst brings a data file; the app builds a codebook, proposes
and draws publishable charts that follow written visualization rules, lets the analyst refine a
chart by chat, and writes an HTML report of the charts the analyst chose, each with a short
summary of what it shows.

It is not a survey tool. The data are general (not survey microdata), so there is no weighting and
no design-based inference. Every figure and summary describes the file, not a population.

## 2. Decisions (settled 2026-11-17)

| Topic | Decision |
|---|---|
| Model calls | ellmer. Home: `claude-sonnet-5-5`. Work: Sonnet 5.5 through the office endpoint (OpenAI style). Sonnet 5.5 is the only model |
| Key | Pasted on Start here, held for the session only, exactly as QuestionR does. Never saved, never read from the environment |
| What the model writes | A plot spec (a small structured object), never R code. One R renderer draws every spec |
| Interactives | ggiraph (Phase 10 Part B; plotly before): the same ggplot drawn as SVG with tooltips and hover, through `spec_widget()` |
| Styles | Seven (`CHART_STYLES` in `R/theme.R`), each a set of values: ground, grid, title face, an `accent` and a `slate`. A highlight is accent against slate, in every style, and R never highlights on its own. Briefing (Phase 10 Part D) sets its titles in Barlow Condensed in upper case (by R on the drawn title, by CSS on a page heading; a number or unit keeps its case) and draws a series with no group in its one deep blue |
| The page and the canvas | The export and the canvas share their rules (Phase 10 Part D): a strip of key numbers (Phase 10b: a small-capital label over each value, one type size and one baseline for all, no boxes, a number never wrapped), cards of a row as high as each other with the chart centred in a slot that grows, a chart of more than four panels on a row of its own (an interactive chart takes half a row like a picture), a card with a row to itself on a screen of 900 pixels or more as the chart (62 per cent) beside its text (38), a summary at a reading size, notes smaller and the source line smallest; a heading shows no trailing full stop; an animated chart's frames are drawn for the width of its card, it stops on its finished chart and has a Replay button (Phase 12: the page plays the frames; no video file) |
| Maps | Not in v1. Revisit once the tool is stable |

| Survey design | None |
| Parallelism | None. No call fan-out is needed |
| Report | HTML. Quarto if the work Connect server can render it from a running app (Phase 0 probe); otherwise built with htmltools |
| Work theme | One file, `R/theme.R`, replaced at work with the office ggplot theme and palette |
| Work skill | A Python-centred markdown skill that cannot leave work. `build/convert_skill.R` converts it once, at work, into a reflex file plus a ledger Kevin reviews |
| Sources for the rules | SURV752 (perception, comparisons, correlation) and SURV727 (Tufte's integrity and excellence principles, the grammar of graphics, interactive graphs). The code in the SURV752 slides is base R; only its principles are used |

## 3. Flow

Six tabs, in the order an analyst works.

1. **Start here.** What the tool does, the key box, the connection check.
2. **Data.** Upload a CSV. R reads it, reports what it found (rows, columns, types, problems).
3. **Codebook.** R profiles every column. One model call proposes a label and a role for each;
   the analyst confirms or edits, and states what one row represents. Downloadable as
   `codebook.yaml`; a saved codebook can be uploaded with the data to skip this step.
4. **Explore.** The analyst types a question, or asks for suggestions. One model call returns up
   to six specs; R draws them as a gallery. Selecting a chart opens it with the chat beside it.
   Each chat message revises that chart's spec. A chart can be added to the report.
5. **Report.** The chosen charts in order, each with its summary (editable). Download as HTML.
6. **Methodology.** The rules, where each comes from, and what the tool does not do.

## 4. What the model sees

The model never sees rows. It sees:

- **The codebook index:** for every column its name, label, type, role and share missing.
- **Detail for the columns in play** (at most 12 per call): for a number, min, max, quartiles and
  the count of distinct values; for a category with 30 levels or fewer, the levels and their
  counts; for a date, the range and the spacing.
- **For a summary, the table behind the chart** as R computed it. For a chart of raw points (a
  scatterplot), not the points: the count, the correlation, and the fitted line or smoother at
  five positions.

A category with more than 30 levels, and any free-text column, is sent as a count of distinct
values only. This keeps names, identifiers and comments out of the prompt.

A column name or a level is untrusted text. It is sent as data inside a delimited block, and the
system prompt says that nothing in that block is an instruction.

**Since Phase 11 Part B the model is also sent more when the analyst presses Design** (section 20): the plotted table
when it is aggregated and has at most 60 rows (identifier and text values as placeholders), the chosen skill, the
chart's facts, and the picture of the chart for the review. Rows of the file are still never sent as text; the picture
of a scatter, bubble, box or violin chart shows rows as marks, which is why `APP_DESIGN_IMAGES` can limit it.

## 5. `codebook.yaml`

```yaml
chart_codebook: 1
file: sales_2025.csv
rows: 4182
row_is: one order                # stated by the analyst; required before Explore
columns:
  - name: order_dt
    label: Order date
    label_source: user           # file | ai_guess | user
    type: date                   # number | integer | category | ordered | date | text | id | flag
    role: time                   # measure | group | time | id | text | ignore
    missing: 0.00
  - name: region
    label: Sales region
    label_source: ai_guess
    type: category
    role: group
    missing: 0.01
    levels: 5
```

Rules:

- R fills `name`, `type`, `missing`, `levels` and the ranges. These are facts and the model cannot
  change them.
- The model proposes only `label` and `role`, marked `ai_guess`. A chart title may use an
  `ai_guess` label, but the report lists every label the analyst did not confirm.
- `row_is` decides whether counting, summing or averaging makes sense, so the analyst states it.

## 6. The plot spec

The model's reply for a chart. Fields follow the layered grammar of graphics (data, aesthetics,
geoms, scales, coordinates, facets, theme) as SURV727 teaches it, restricted to what v1 draws.

```yaml
family: bar            # bar | dot | line | slope | scatter | bubble | histogram | box | heatmap | dumbbell
x: region
y: revenue
color: null
size: null             # bubble only
facet: null            # small multiples; common scales unless free_y: true
transform:
  by: [region]
  fn: sum              # none | count | share | sum | mean | median
  filter:              # a list of {column, op, value}; never an R expression
    - {column: year, op: "==", value: 2025}
  top_n: null
  sort: value_desc     # none | value_desc | value_asc | level_order | alphabetical
scales: {log_x: false, log_y: false}
fit: none              # scatter only: none | loess | linear
density: auto          # scatter only: auto | on | off. Crowded points (over 2,000) become counts of rows in cells: hexagons 30 across on the scale drawn when hexbin is installed, else rectangles (and always rectangles, at its values, when an axis has at most 40 different values); the style's own ramp
shape: box             # box only: box | violin (a violin for groups of 30 rows or more, with its box inside)
index: none            # line only: none | first (each line divided by its first value, times 100; one panel, so no facet)
smooth: none           # line only: none, or 2 to 24 periods of moving average, over the raw line in grey
highlight: []          # levels drawn in colour; the rest in grey
title: Revenue is concentrated in two regions
subtitle: Total revenue by sales region, 2025
caption: null
interactive: false
rule: ordered_bars     # the id of the reflex that decided the form
say: Sorted by value so the ranking can be read directly.
```

R validates every spec before drawing it: every column exists, its type suits the aesthetic, the
family allows the fields used, the filter values are of the column's type. A spec that fails is
sent back once with the reason; a second failure is shown to the analyst as "could not draw this",
with the reason, and nothing is guessed.

From a valid spec, three R functions and nothing else produce everything downstream:

- `spec_plot()`: the ggplot, with the theme from `R/theme.R`.
- `spec_table()`: the aggregated table behind it (what a summary is written from).
- `spec_code()`: tidyverse code that reproduces the chart from the file, for the report. Written
  by R from the spec, so it is the same every time and needs no review.

Slope charts, small multiples, scatterplots with a smoother, rugs, bubbles and heatmaps are in
because the course materials teach them. Bullet graphs and sparklines are taught too and are left
for later: they need a target value or a table layout the v1 spec does not have.

## 7. Model calls and tokens

Four kinds of call. Each is one request.

| Call | When | Sent | Returns |
|---|---|---|---|
| `label` | Once per file | Codebook facts for every column | A label and role per column |
| `suggest` | Each question or "suggest" | Index, detail for candidate columns, the question | Up to 6 specs |
| `refine` | Each chat message | Index, detail for the chart's columns, the current spec, the message | One spec and a one-sentence `say` |
| `summarize` | When the report is built | For each chosen chart, its spec and table | One summary per chart, in one reply |

How tokens are kept down:

1. **Chat turns are stateless.** A `refine` call carries the current spec, not the transcript.
   The spec is the memory. The cost of the tenth message is the cost of the first.
2. **Replies are specs, not prose or code.** About 150 tokens a chart.
3. **R picks the reflex files.** `core.md` always; a family file only when that family is in
   play. `suggest` gets the one-line chooser in `core.md`, not every family file.
4. **The system prompt is stable** (persona, reflexes), so it can be cached where the endpoint
   allows (`LLM_CACHE`, as in QuestionR). The design does not depend on caching.
5. **No images go to the model.** The checks a model would make by looking are made by R (§8).
6. **Wide files.** The index is one line a column. Over 150 columns, `suggest` first sends names
   and labels only and asks which columns bear on the question (one extra call), then proceeds.

A report of 6 charts from one question, with 4 chat edits, is 1 + 1 + 4 + 1 = 7 calls.

## 8. The lint: rules R enforces with no model call

Applied by `spec_lint()` to every spec before it is drawn. A lint either fixes the spec silently
(F), or shows the analyst a one-line note under the chart (N).

| Rule | Action | Source |
|---|---|---|
| A bar's value axis starts at zero | F | SURV752 Graphical Perception; Tufte integrity 1 (SURV727) |
| Bars of an unordered category are sorted by value | F | SURV752 Comparisons, "How to sort" |
| More than 7 colours: highlight or facet instead | N | SURV752 Graphical Perception (pre-attentive attributes) |
| More than 5 overlapping lines: small multiples | N | SURV752 Comparisons, small multiples |
| Small multiples share scales unless asked | F | SURV752 Comparison principles (common scales) |
| Scatter over 2,000 points: transparency; over 20,000: binned | F | SURV752 Correlation, reducing overplotting |
| No dual axes, no 3-D, no pie over 5 slices (v1 has no pie) | Not in the spec | Tufte, Few (SURV752) |
| Non-data ink removed (grid, borders, legend when labels suffice) | In the theme | Tufte excellence 2 to 4; Few (SURV752, SURV727) |
| A title states the finding; axis labels carry units | N if missing | Tufte integrity 2 (SURV727) |
| Colour is colourblind-safe | In the theme | Kevin's standing rule (viridis, Okabe-Ito); not from the course |

The thresholds (7, 5, 2,000, 20,000) are working values chosen for this design, not figures from
the course. They are constants at the top of the file and should be tuned on the gold datasets.

## 9. The reflex files

In `www/reflexes/`, in QuestionR's format (`When`, `Say`, `Never`, `Label`, `Source`), parsed by
the same parser. Drafted in the Claude project from the course markdown, not by Claude Code, and
checksummed in the smoke test.

| File | Holds |
|---|---|
| `core.md` | Persona; the chooser (which family for which question); integrity and excellence rules; what may be claimed |
| `comparison.md` | Bars, dots, slope, small multiples, sorting, "compared to what?" |
| `relationship.md` | Scatter, overplotting, smoothers, rugs, aspect ratio, bubbles, heatmaps |
| `distribution.md` | Histogram, box |
| `time.md` | Lines, slope |
| `interactive.md` | When interactivity helps and when a static chart is better |
| `summary.md` | How a summary is written: from the table only, no new numbers, no causal or inferential language |
| `codebook.md` | How to propose a label and a role; say "unclear" rather than guess |
| `house.md` | Work only: the converted office skill (§11) |

`distribution.md` and `time.md` have thin support in the materials read so far (four SURV752
modules). Their rules will be marked with the source they have, or as general practice.

## 10. Summaries

A summary is written from `spec_table()` only, under `summary.md`, and every number in it is
checked against that table (svysegment's number check). A summary with a number that is not in
the table is tried once more, then shown flagged, never silently accepted.

Summaries say what the chart shows. They do not say why, do not use "significant", and do not
generalize beyond the file. When the analyst asked for suggestions (not a question of their own),
the report marks those charts as exploratory.

## 11. The work skill converter

`build/convert_skill.R`, run once at work, by hand. Not part of the app.

- **In:** the office markdown skill (Python-centred).
- **One model call** with a fixed conversion prompt and a mapping table (matplotlib and seaborn to
  ggplot2, plotly to plotly for R, pandas to dplyr and tidyr).
- **Out:** `www/reflexes/house.md` in the reflex format, and `build/house_ledger.csv` with one row
  per rule in the source: its text, and `kept`, `translated`, `dropped` (with the reason) or
  `no R equivalent`.
- **Checks R makes on the output:** it parses as a reflex file; every R function it names exists
  in an installed package; every rule in the source has a ledger row; no `for` or `while`.
- Kevin reads the ledger and edits `house.md`. The converter is not trusted to be complete.

A rule in `house.md` that conflicts with a course rule wins at work, and the Methodology tab says
so.

## 12. Files

Kept few on purpose.

| Path | Holds |
|---|---|
| `app.R` | Settings, profiles, package check, layout, server |
| `R/shell.R` `R/fields.R` `R/chat.R` `R/llm.R` `R/report.R` | The DrSvyR engine (T5, §21), shared with `template/` and changed there first |
| `R/fields_chart.R` | The four gated fields (§21) |
| `R/model_chart.R` | chaRt's own calls: the session key, the call, JSON repair, retry, ping (was `R/llm.R` before T5) |
| `R/report_chart.R` | The report's sections (§21) |
| `R/reflexes.R` | From QuestionR: the parser and the prompt assembly |
| `R/data.R` | Read the file, profile it, build and read `codebook.yaml` |
| `R/spec.R` | The spec: validate, lint, plot, table, code |
| `R/theme.R` | The typeface, the styles, `chart_theme()` and the palettes. Replaced at work |
| `R/ui.R` | The pages, the cards, the canvas, the dashboard and codebook writers |
| `www/chart_calls/` | The reflex files of chaRt's own calls (§9; `www/reflexes/` before T5) |
| `www/reflexes/` | The chat's: `interviewer.md` (shared) and `chart.md` |
| `tests/smoke.R` | No model calls. Loads the app, draws every family on the gold datasets, runs the lint |
| `tests/llm_check.R` | Live calls, at home |
| `build/convert_skill.R` | §11 |
| `probe/app.R` | Phase 0: a one-page app published at work to see what the server can do |

## 13. Risks and how each is caught

| Risk | Caught by |
|---|---|
| The model invents a column or a level | Spec validation against the codebook |
| A wrong `ai_guess` label reaches a published title | Labels marked by source; the report lists unconfirmed ones |
| A summary states a number that is not in the data | The number check |
| A pattern found by searching is reported as a finding | Question first; suggested charts marked exploratory |
| Sums or means that make no sense for the data | `row_is` is required; `core.md` ties `fn` to it |
| A chart type the spec cannot express | The model must say so in `say`; nothing is approximated silently |
| Identifiers or free text leak into a prompt | The 30-level rule in §4 |
| Instructions hidden in the data | Data sent as a delimited block; no code is ever executed from a reply |
| plotly changes how the office theme looks | Phase 2 renders every family both ways on the gold datasets for Kevin to compare |
| The work endpoint lacks structured output, caching or Quarto | Phase 0 probes; each has a fallback (JSON repair, no cache, htmltools) |

## 14. Phases

Each phase ends with a smoke test that passes and a short summary for review.

| Phase | Builds | Model calls |
|---|---|---|
| 0 | Skeleton, key box, connection check, the probes | Ping only |
| 1 | Data and Codebook tabs: read, profile, `codebook.yaml` round trip | None |
| 2 | `R/spec.R` and `R/theme.R`: every family drawn from hand-written specs on the gold datasets, static and plotly; the lint | None |
| 3 | Reflex files installed; `label` and `suggest`; the gallery | Yes |
| 4 | The chat: `refine` | Yes |
| 5 | `summarize` and the number check | Yes |
| 6 | The report | No new ones |
| 7 | Start here, Methodology, `build/convert_skill.R` | One, in the converter |
| 8 | Rehearsal at work with the office theme and skill | Yes |

The renderer comes before the model on purpose: once every family draws correctly from a
hand-written spec, the model's only job is to write valid specs, and a failure is easy to place.

Gold datasets for Phases 2 to 5, already on disk: `datasaurus-1.csv`, `FH_disaggregated.csv` and
`footballdata-1.csv` (SURV752 assignments), `gapminder` (the package), plus two made for the
purpose: a wide file (200 columns) and a messy one (blank headers, mixed types, a free-text
column).

## 15. To find out at work

1. Does the endpoint accept structured output (a JSON schema) for Opus 5?
2. Does it pass prompt caching through?
3. Can a running app on Connect render Quarto? (`probe/app.R` answers this.)
4. Are `plotly`, `shinychat` and `yaml` on the internal CRAN mirror, and which ellmer version?

## 16. Changes after Phases 0 and 1 (2026-11-17)

Where this section and an earlier one disagree, this section holds.

1. **One reply path: JSON read by R, not ellmer's structured output.** The live check found that
   `chat_structured()` fails on `claude-sonnet-5-5` in ellmer 0.4.2 (HTTP 400: a forced
   `tool_choice` is not supported for this model). It works on `claude-sonnet-4-5` and in the
   OpenAI style through OpenRouter. Every call therefore uses `llm_json()`, as QuestionR does on
   the same model: the reply format is stated in the reflex file, R parses it, and the spec
   validation of section 6 decides whether it is accepted. One path for home and work, and
   nothing to find out about structured output at work (section 15, item 1, is dropped).
2. **Quarto renders the report.** At home a `.qmd` with an R chunk and a plotly chart rendered to
   one self-contained HTML file from inside the running app (3.7 s, about 4.8 MB, most of it the
   plotly library). The app calls the Quarto command line, not the quarto R package. Still to be
   confirmed on the work server with `probe/app.R`.
3. **Values that mean missing are declared by the analyst** on the Data tab and kept in the
   codebook as `missing_codes`. R never decides that a value means missing.
4. **The codebook as built** differs from the sketch in section 5: each column keeps `detected`
   (R's own type), `distinct`, and for a category its `values` and `counts`; an ordered column
   keeps `order`; the top level keeps `missing_codes`.
5. **A whole-number column of distinct values is an `id` only when it is an unbroken run or is
   named like one.** A population or a revenue stays a measure.
6. **Roles follow the type** (`role_choices()`).
7. **An `id` column can label a chart.** With one row per country, the country column is an `id`,
   and its values are never sent to a model. The spec may still use it for the x axis of a bar or
   dot chart (with `top_n` of at most `CODEBOOK_MAX_LEVELS`), for point labels and for
   `highlight`. A highlighted value comes from the analyst's own message, and R checks that it
   exists in the column.
8. **Tests run from PowerShell or the RStudio terminal**, not Git Bash, which hides `.Renviron`.

## 17. Changes after Phase 2 (2026-11-18)

Where this section and an earlier one disagree, this section holds.

1. **The spec is flat.** `fn`, `filter`, `top_n` and `sort` are top-level fields; `scales` became
   `log_x` and `log_y`; `highlight` is `{column, values}`; new fields `rug`, `bins`, `free_y` and,
   for a heatmap, `midpoint`. The exact fields and what each family takes are in
   `chaRt/phase2_prompt.md` section 1 and are printed for the model by `spec_reference()` in
   `R/spec.R`, which is the one source.
2. **Name-like columns (`id`, `text`) can go on an axis or in colour, with `top_n`.** Their values
   are still never listed to a model in the DATA block. Before a chart's table goes to a model for
   a headline or summary (Phase 5), R replaces those values with placeholders and puts them back
   in the reply.
3. **The static chart is the published form.** The interactive version (ggiraph; plotly before Phase 10) is a second view for reading
   values by hovering. Known differences are listed in `STATUS.md`.
4. **Direct labels only when they fit.** End labels on lines and slopes are drawn when no two
   would touch; otherwise a legend ordered by end value. No ggrepel.
5. **Overplotting.** Points that mostly share positions are spread slightly at random with a fixed
   seed and drawn transparent; many rows are drawn transparent, then binned.
6. **Palettes** come from a curated list in `R/theme.R` (paletteer names or plain colours),
   grouped as qualitative, sequential and diverging. The analyst chooses one of each for the whole
   report; the model never chooses colours; the app starts without paletteer.
7. **The generated code** is the code that drew the chart, written with dplyr, tidyr and ggplot2,
   naming the file by its base name and carrying its encoding and missing-value codes.
8. **Encoding** is guessed, shown, and corrected by the analyst on the Data tab; it is kept in the
   codebook.
   **Excel workbooks** (Phase 11 Part D) are read by readxl: a sheet picker, the header row found (first row with text in most
   columns) and changeable, blank leading rows and columns skipped, merged header cells filled across and joined to the row below, dates as
   dates, numbers stored as text offered in the chat (never converted unasked), and a sheet that holds two tables asks which (never guessed).
   The codebook then carries `sheet`, `range` and `text_numbers`; the source line and the chart's code name the sheet.
9. **A title describes; a headline is checked.** When a model writes a spec it has not seen the
   plotted values, so `title` says what is plotted and may not state a finding
   (`title_describes` in `core.md`). The headline that states the finding is written in Phase 5
   from the drawn chart's table, with every number checked.
10. **Model calls as built in Phase 3:** `label` (one reflex file, `codebook.md`, with its own
    persona); `suggest` (core, comparison, relationship, distribution, time, suggest, then the
    spec reference); a `pick` call first only when a file has more than 40 usable columns; one
    repair call when a spec is refused. The model proposes labels only; roles follow the type, and
    `row_is` is offered as a guess the analyst accepts.
11. **Reflex files** are in `www/reflexes/`, with a README giving the format. `interactive.md`,
    `summary.md` and the chat's file come with their phases. `house.md` is still the converted
    office skill.
12. **Still open:** a reshape step for files with one column per year (the FH file cannot show a
    trend without it); dates in forms readr does not recognise; reference lines and bullet graphs.

## 18. The chat-first redesign (ruled 2026-11-18 and 19, after Kevin used the app)

Where this section and an earlier one disagree, this section holds. The engine is unchanged: the
spec, the renderer, the lint, the palettes, the reflex files, the facts and the number check.

**What Kevin ruled.**

1. The app lives on Posit Connect and should feel like Shiny Assistant: the analyst explores the
   data from a chat, with a few buttons where typing is slower.
2. The charts as first built look plain and are not publishable. The target is newsroom quality:
   the look of a finished bslib dashboard (cards, value boxes, one typeface, annotation on the
   chart, restraint).
3. The export is a dashboard HTML file with professionally built charts. It is fixed: readers do
   not filter it.
4. More palettes, MetBrewer among them.
5. The machine-readable file is `data_dictionary.yaml`. The codebook is an HTML file for people.
6. Motion and interactivity are wanted, within Tufte's principles.

**The screen.** A navigation bar with Start here, Data, Explore and Methodology. Explore is two
columns: the chat on the left, the canvas on the right. The canvas is the dashboard being built:
value boxes across the top and one card per chart. Clicking a card selects it. There is no
separate report list.

**One call for every message** (`chat_turn()`, reflex file `chat.md`). The reply is exactly one
of: `charts` (added to the canvas), `spec` (the selected chart revised), `ask`, `cannot`, `tell`
(a few sentences about the file, from the DATA block only). It may carry `next`, up to three
suggested follow-ups shown as buttons. The `suggest` and `refine` calls are folded into it; their
reflex files keep their rules. The system prompt is the same on every turn and is cached.

**What the chat does not do.** It has no long memory: each turn is given the canvas, the selected
chart and one exchange back. It never states a figure about the data: a question that wants a
number is answered with the chart that shows it, and the figure appears in that chart's checked
facts and headline. Setup messages (what was read, problems, the buttons for missing values,
labels and the row sentence) are written by R with no model call.

**Headlines and summaries** (Phase 5, built): `spec_facts()` computes what may be said,
`summarize_charts()` writes a headline and a short summary, `check_numbers()` and `check_words()`
check them and anything the analyst types. The number check catches an invented number; it cannot
catch a true number in a wrong sentence, so the facts state the comparisons and the analyst reads
each summary beside its chart.

**Phases from here.**

| Phase | Builds |
|---|---|
| 6 | Facts fixes; `chat_turn()`; the chat-first screen |
| 7 | The look of the charts: named styles after the SURV752 redesign handout (Tukey, The Economist, FiveThirtyEight, Newspaper, dark), a bundled open typeface, direct value labels, a source line, one accent colour against grey, annotations drawn by R from the facts, single-series charts that follow the palette, MetBrewer palettes that pass the colour-vision table |
| 8 | The export: a Quarto dashboard HTML file (value boxes, cards with headline, chart and summary), `data_dictionary.yaml`, and `codebook.html` written by R with one entry per column and a small distribution chart |
| 9 | More chart forms taught in the course (sparkline tables, bullet graphs, bubble trails), then dumbbell and rank-over-time |
| 10 | Motion through plotly: a time column drives the frames; fixed axes; the reader plays, pauses and scrubs; past positions stay as a trail; the last frame is the static chart |
| 11 | Start here, Methodology, the work skill converter, rehearsal at work |

**The stance on motion.** Animation is used where time is the story and never to decorate. The
evidence as recalled, to be verified before it is cited in the Methodology page: Robertson and
others (2008) found animated trend displays less accurate for analysis than small multiples or
traces, though liked; Heer and Robertson (2007) found simple staged transitions help. The course's
own bubble-trail handout shows the static alternative.

**Still open:** a reshape step for one-column-per-year files; grouping raw dates into months or
quarters (the spec cannot); Quarto's dashboard format on the work server (the probe must report
the Quarto version there).

## 19. Phase 11 Part A: the model's drawing code under an allow-list (2026-11-24)

From Phase 11 the model may write the R code that draws a chart, from the table R computed, following a design skill. That code is text from outside (a column name or a label can carry instructions) and the app runs on a server, so it is never trusted: `design_guard()` reads it as a syntax tree and refuses it unless every call is a function of the toolkit (`design_toolkit()`: a typed list of ggplot2, scales, dplyr, forcats, ggrepel, ggtext, patchwork and base R functions, 460 names), every symbol is one of `d`, `facts`, `txt`, `tok`, `pal`, a toolkit function, a column of `d` or a variable the code made, and nothing on the deny list (`DESIGN_DENY`) appears; `design_run()` evaluates it in an environment whose parent is `emptyenv()`, under a 20-second limit, with the arguments that ggplot2 or forcats would turn into code (a string given as a function, a method, a transformation, a facet) screened at run time, and draws it once through `chart_device()`; `design_checks()` then refuses a drawn design that writes a number R did not give, clips or overlaps a text, starts a bar or an area above zero, adds a second axis, plots more rows than `d` (or fewer than `d` without a `filter()`), changes an axis' scale type, or sets text below 4.5 to 1 against what it stands on. This is an allow-list interpreter, not a proven sandbox; STATUS.md (Phase 11 Part A) says what it does not cover. No model is called in this part; the rule-drawn chart of Phases 1 to 10 stays the first drawing and the fallback.

The lead's review of Part A added three things, each found by a hostile code that ran. (1) Markup made while the plot is built (an aesthetic such as `aes(label = paste0("<i", "mg src=...>"))`, an axis's or a legend's labels function) is past any check of the plot's strings, and gridtext's `<img>` reads a picture from a file or a web address; `design_block_images()` replaces gridtext's image reader with one that refuses, for the rest of the process (the app draws no pictures in its texts), so no path through ggtext reads a file or fetches an address. (2) The replacement forms `[<-` and `[[<-` of a design refuse a numeric index past 1,000,000 before R makes the vector (`x[9999 * 99999] <- 1` was 8 GB), and `format()`/`formatC()` refuse a result past the size limits. (3) Inside `aes()`, `after_stat()`, `after_scale()`, `stage()`, `vars()` and dplyr's verbs (`DESIGN_MASKED`) a bare name is a variable of the data (a column `mutate()` made, a statistic's `count`) and passes the guard as in a formula; a deny-listed name is still refused there, and `.env` is now on the deny list. Check 11A-13; mutations M29 to M31.

## 20. Phase 11 Part B: the design call and the review by looking (2026-11-24)

`design_chart(chart, skill, ...)` (R/reflexes.R) is the one place the model is asked to draw. **The message** (`design_user()`): the skill file whole (SKILL), the analyst's wish when there is one (WISH, after the skill), the toolkit (TOOLKIT, `design_toolkit_text()`), the spec as JSON (SPEC), the plotted table's columns with type, n and range or levels, and its rows only when the chart is aggregated and the table has at most 60 rows (TABLE; a text or identifier column is only a count of different values, its values in rows are placeholders), the facts (FACTS), the style's tokens (TOKENS) and the chart's words (TEXT); then design.md's reply format. About 2,750 tokens for a bar of six values with Editorial (the toolkit 1,500 of them); the system prompt is design.md's persona, reflexes and prohibitions (about 770 tokens, the same on every design call, so it can be read from the cache). core.md is not part of the call: its persona says the model never writes code and its prohibitions say not to, and the parser takes whole files.

**The order:** call (`llm_json`); guard, run and checks (Part A); on a refusal one repair call with the sentence (the first message, the model's reply, `PROBLEMS`, the ask); a second refusal ends it. Then, if the setting allows a picture to leave, a review call: the picture of the design (a PNG drawn at most 1,200 pixels wide) beside the skill's checklist, the code and the wish; the reply is `ok` or new code, which goes through the guard, the run and the checks again. At most two reviews. New code that is refused leaves the earlier good design standing and ends the reviewing. Any failure at the start means no design: the chart keeps its rule-drawn picture and the card says why in one line. The model's own words are never shown on failure, and the model's one sentence about its design is shown only when it has no digit in it.

**The picture's way to the model:** `llm_json(images = <paths>)` hands the paths to the `complete` function only when there are some, and `llm_complete()` makes each with `ellmer::content_image_file(path, resize = "none")` (ellmer 0.4.2: resize "low" needs magick and would cut the file to 512 pixels) and passes them after the text to `chat$chat()`; ellmer writes them into the request as an `image` block (Anthropic) or an `image_url` part (the OpenAI style). The transport is injectable (`ask`), so every path is tested without a network.

**What may leave the machine** is said on Start here, above the Methodology text and in the README, and limited by `APP_DESIGN_IMAGES` (`"all"` by default, `"aggregated"`, `"none"`). **Skills** are `www/skills/*.md` and the files of `APP_SKILLS_DIR`: title, version and Intent are read, a file of more than 120 lines is refused with a sentence; an office skill's text goes to the model and is held in no record, log, report or export.

**What carries a design:** the export writes the picture at 300 dpi (with the marking's bands), the SVG, the plotted table as a CSV beside `charts.R` (the marking its first line) and the design's code in `charts.R` with the libraries, the table read back, and the facts, words, tokens and palette it is given, so that it runs alone; the page shows the design without its own title and caption. **When a design can have tooltips** is decided mechanically (`design_interactive_ok()`): it is one ggplot, and every layer of marks is a column, bar, point or tile that ggiraph has a twin for and is drawn from its data as it is (not a line, a count, a bin or a fitted curve); `design_widget()` then makes each such layer again with its twin, a tooltip written from the layer's own data and an id, builds it and compares rows and positions with the design's own build. Anything else is shown as the picture, with the standard interactive view offered and labelled as such.

## 21. T5: chaRt on the DrSvyR engine (2026-12-11)

The contract is `template/manager/DESIGN.md`, sections 4 to 6 and 15; the rulings are in
`template/manager/answers_T5a.md` and `answers_T5b.md`. What it adds here:

- **The shared files** (`R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R`,
  `www/drsvyr.css`, `www/reflexes/interviewer.md`, `tests/contract.R`) are copies of `template/`'s,
  checked byte for byte by the contract test (T5-1). chaRt's former `R/llm.R` is `R/model_chart.R`
  with a `chart_` prefix where a name met the engine's; its twelve reflex files are in
  `www/chart_calls/`.
- **`R/fields_chart.R`**: four gated fields. `file` is set and confirmed by the upload only; its value
  is the name and the first eight characters of the file's MD5, so another file of the same name is
  another value. `missing_codes` needs `file`: codes confirmed for one file are out of date for the
  next, are not applied to it, and the file card offers "Apply them to this file" (one press sets and
  confirms them again as the analyst's; since T8 it proposes them, and Approve applies them, section 22). `as_numbers` applies only to a sheet. `row_unit` gates the
  charts. The chat may propose a code only when R flagged it or the analyst typed it, and a row only
  when R offered it or the analyst typed it. The reader reads the file with applied values only, and
  waits while a value is proposed. A saved `data_dictionary.yaml` whose codes the field refuses is
  not applied, and the card and the chat say why.
- **One chat**: the shared interviewer until what one row is is confirmed (since T8, approved), then chaRt's own turn
  (`chart_own()`, registered as `state$chart_turn`). Its subject is `www/reflexes/chart.md`.
- **`R/report_chart.R`**: the report, `chart_report()`, on the shared `report_html()`: the file and
  its shape, the fields and who set them, the charts on the canvas by title with who wrote each
  headline (`made$shown`), the calls by kind with tokens and, when the profile has `prices`, the
  cost of chaRt's own calls (the setup chat's are counted; their tokens are not recorded), the
  decision log with the buttons pressed (`state$controls`), and the limits (the two sections of
  `www/methodology.md` that say them). No row and no skill text goes in it; the session's key is
  scrubbed. "Download the report" is on the canvas's bar and is itself logged.
- **`tests/reference.R`**: every number R computed before the conversion (`tests/reference.rds`),
  rebuilt and compared at each run (T5-2).

## 22. T8: the interview and one Approve (2026-12-13)

The contract for every tool is `template/manager/DESIGN.md`, section 18. What it means here:

- **The Charts tab** shows the file chooser (the analyst's own material), the line that offers
  values confirmed for the file before ("Apply them to this file"), the data dictionary, the summary
  statistics and the canvas. The two cards of fields are behind **Fill in by hand**.
- **`file` stays gated and is confirmed by the analyst's own upload**, as before T8. It is the one
  gated `own_box` field that another field of its stage needs, so contract rules 6 and 13 do not
  drive it through Approve.
- **The interview** fills `missing_codes`, `as_numbers` and `row_unit`. R's summary (`chart_summary()`)
  shows the file as read and, for values that mean missing waiting, how many cells R would read
  differently. **Approve** confirms every proposal shown; what one row is reaches the dictionary only
  while the approval holds (`chart_approved()`), so Approve makes the dictionary ready and opens the
  charts. The label editor can be used before Approve.
- **Start over** clears the fields and the approval. The data, the dictionary and the charts drawn are
  set aside as they were (`chart_set_aside()`), and a **"Use <file> again"** button chooses the same
  upload again, as the analyst's act, without reading it again.
- The T7 evidence rule is unchanged; `chart_chat_evidence()` reads `analyst_words()` from the last
  start over on.
