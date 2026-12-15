# chaRt

chaRt turns one data file into publishable charts and a dashboard page. You bring a delimited
text file (CSV, TSV or similar). chaRt builds a data dictionary for it, then you work in a chat
beside a canvas of charts: ask a question, change a chart in words, or press a button. Each chart
can have a headline and a short summary whose numbers R checks against the chart's own data. The
charts can be exported as a dashboard page, a codebook page and the R code that redraws every chart.

Every chart and every summary describes the file, not a population. The data are general, not
survey microdata.

## The five-minute path

There are three pages, Start here, Charts and Methodology, and one chat docked on the right of
every page (the DrSvyR engine, `template/manager/DESIGN.md`).

1. **Start here.** Paste an API key into the key box and press "Use this key and check it". The
   check asks the endpoint for its list of models; no prompt is sent.
2. **Charts: the file.** Choose the file on the Data file card, which stays on the tab: your
   upload is what confirms it. chaRt reads it and shows what it read. Three values decide how the
   file is read and what a chart describes, and the chat interviews you for each in turn: the
   values that mean missing (R names those that look like codes, such as `-99`; the chat may
   propose one only when R flagged it or you typed it), the text columns of an Excel sheet to read
   as numbers, and what one row is ("one order"; "not known" is an answer). Each is proposed
   first. When they are filled, R posts its summary in the chat (the file as read, and what the
   values waiting would change), and they are applied only when you press **Approve** under the
   conversation. You can also fill them in by hand: the two cards are behind **Fill in by hand**
   (first, with no key), and that route ends in the same summary and Approve. Values confirmed for
   one file are shown as out of date when another file is read, and are proposed for it only when
   you press "Apply them to this file". **Start over**, in the chat's header, clears the values and
   the approval; the charts already drawn stay, and a "Use <file> again" button chooses the same
   upload again. The data dictionary's labels can be edited before Approve. The "Summary
   statistics" section under the dictionary needs no key and no model.
3. **Ask.** Once you have approved the values, the same chat is chaRt's: press "Label the columns"
   (one model call that writes a label for every column, marked "AI guess"), type a question ("How
   has revenue changed by region?"), or press "Suggest charts" on the canvas's bar. A chart is drawn
   for each answer and added to the canvas.
4. **Choose.** Click a chart to select it and change it in words ("sort by value", "make it a
   line"). "Style" sets one of seven styles (Clean, Minimal, Magazine, Data desk, Newspaper, Dark, Briefing: an off-white ground, a hairline grid across the chart, condensed upper-case titles, one deep blue and slate greys) and
   the palettes for every chart. In every style a highlight is the style's accent against its slate grey, and R never colours the largest bar by itself. Beyond bars, lines, scatters, histograms, boxes and heatmaps there are a
   dumbbell (each group's two values, for exactly two periods or conditions, on one scale), a density view
   (a scatter of more than 2,000 points becomes counts of rows, in the style's own colours, by itself: hexagons 30 across when the `hexbin` package is installed, rectangles when it is not, and rectangles at the values of an axis that has at most 40 different values), a violin with its box
   (when you ask for the shape: filled lightly in the series colour, with the outlying rows as dots), lines indexed to 100 at their first period (to compare growth: all in one panel, the lines you highlight in the accent and the others in grey, named at their ends), a moving
   average over the raw line (when you ask for a trend), and call-outs: a marked point is a small box with a
   thin leader. A card can be shown as an interactive chart ("Interactive": the same chart as an SVG, with a tooltip and hover on each mark and no zoom) or a
   animated chart ("Animate": its marks come in, then its labels, and it stops on the finished chart; the browser plays the frames, no video file is made). "Write headlines" gives each chart a headline and a summary. The "In
   dashboard" switch and Move up and Move down on each card choose what goes in the dashboard and in
   what order. "Add a summary table" puts a table of descriptive statistics on the canvas.
5. **Export.** "Export dashboard" asks for a title, subtitle, author, date and introduction, a
   classification marking (it starts as the marking shown above every screen, `APP_CLASSIFICATION` in
   `app.R`; it cannot be blank and is at most 80 characters), up to three key numbers (a strip of at most six at the top of the page: each a small-capital label over its value, with the file's
   rows, columns and period), and for each
   chart a picture, an interactive chart or an animated chart, each drawn for the size of its card (a card with a row to itself, on a wide screen, has the chart on the left and the text on the right; an animated chart's frames are written into the page, it plays once when it scrolls into view and stops on the finished chart, with a Replay button; with less motion asked for, without script and in print it is the finished chart). "Build the dashboard" makes
   `<marking>_dashboard_<date>.zip` (the marking in lower case with other characters as underscores,
   so `unclassified_dashboard_2026-11-22.zip`) with `dashboard.html` and `codebook.html` (each one
   file), `data_dictionary.yaml`, `charts.R` and a `charts/` folder (PNG at 300 dpi, SVG when
   svglite is installed, CSV for a table; an animated chart is a PNG and SVG there like any other, and moves only in the page). Everything in it carries the marking: a
   red band at the top and the bottom of each page (and of every printed page), of each PNG and SVG
   and of every frame of an animated chart, and a first line `# <marking>` in `charts.R`, the dictionary and
   each CSV (a program that reads a CSV must skip that one line: `readr::read_csv(file, skip = 1)`).
   The marking is yours to state: the app does not judge or change it, and it is never sent to the model.

6. **The report.** "Download the report" on the canvas's bar writes one HTML file, the record of the
   session: the file's name and shape, each of the three values and who set it, the charts on the
   canvas by title with who wrote each headline (R, the model after its checks, or you), the model
   calls by kind with their tokens and, at the profile's prices, their cost, the decision log (every
   value proposed, refused or confirmed, and every button pressed) and the limits. It holds no row
   of the file and no office skill's text, and the session's key is scrubbed from it. The dashboard
   zip is the product; the report is the record.

The Methodology page says how a chart is chosen and drawn and where each rule comes from.

## Design: the model draws, R computes

Each card has **Design**, and the canvas has **Design all**. The chart appears at once in the rule-drawn form and stays the
fall-back: a design is a second drawing of the same table, made by the model following a **design skill** (a markdown file; the
Style dialog lists them with each one's Intent line, and has "Design new charts automatically", off at first, because a design
costs two to four model calls). R computes the spec, the plotted table and the facts as always. The model writes drawing code
for that table; R refuses code that calls anything outside a list of functions (`design_toolkit()`), runs what remains in an
environment that holds nothing else, and refuses a drawing that cuts a bar's zero, drops rows, adds a second axis, writes a
number that is not in the facts, or clips, overlaps or lowers the contrast of its text. A refusal is one sentence the model is
shown once. Then the model looks at the picture and either says it is fine or sends corrected code, which is checked in the same
way, at most twice. If anything fails the card keeps its standard drawing and says in one line why.

A designed card shows "Designed with <skill>", a switch between the designed and the standard drawing, and Code shows the
code the model wrote with the table it draws. In the chat, "design this", "redesign this", "make it look better" and "make it
publication ready" start a design with no chat call; a message that asks for a specific look ("put the legend inside", "make the
title bigger") goes to the design call as the analyst's WISH. The export carries the picture, the 300 dpi file, the code as part of
`charts.R` with the table beside it as a CSV so the script runs alone, and the classification marking on all of it. The interactive
view of a designed chart has tooltips when every layer of marks is one ggiraph has a twin for (bars, columns, points and tiles drawn from
their data as they are; not lines, counts, bins or fitted curves); otherwise the card offers the picture and the standard interactive view, labelled as such.

This is an allow-list interpreter, not a proven sandbox: see `DESIGN.md` section 19.

| Setting in `app.R` | What it is |
|---|---|
| `APP_DESIGN_IMAGES` | `"all"` (the default), `"aggregated"` or `"none"`: which pictures may be sent to the model for the review. |
| `APP_SKILLS_DIR` | A folder of the office's own design skills (markdown files of at most 120 lines: a title, `Version:`, an Intent section and a checklist for the review; see `www/skills/README.md`). `""` for none. They are read where the app runs. The text of an office skill goes to the model with a design call and is never written to a log, a report or an export. |

`ggrepel`, `ggtext`, `patchwork` and `forcats` are optional: a design may use their functions when they are installed, and
`app.R` names them in `requireNamespace()` calls so that a deployment asks Connect for them.

## What it will not do

- It does not apply survey weights or a sample design. Summary statistics and their 95% intervals
  assume a simple random sample of independent rows, and say so under every table.
- It runs code the model wrote only when you press Design, and then only under an allow-list of functions, with R
  checking the drawing (see "Design" below). Everywhere else the model returns a small structured specification;
  R checks it and draws every chart. The model does not choose colours: a designed chart uses the style's own colours and palette.
- It does not clean, reshape or join data. It reads one delimited text file of up to 50 MB.
- It does not test hypotheses or fit models. A chart can show a fitted line; that is a drawing, not
  a test.
- It does not need Quarto or pandoc, and it does not use X11. Charts are drawn with ragg, else R's
  cairo, else svglite.
- It keeps nothing between sessions. The file, the canvas and the key are gone when the tab closes;
  download the dictionary and the dashboard.

## The key rule

**The model never receives the rows of your file as text, and every number comes from R.**

- The model is sent the data dictionary (file name, row count, what a row is, and each column's name,
  label, type, role and share missing) and, for the columns in play, a summary: a number's range and
  quartiles, a category's levels and counts (30 levels or fewer), a date's range. A column of
  identifiers or free text is sent as a count of distinct values only. Writing a headline sends the
  numbers R computed for that chart's table, with names in identifier and text columns replaced by
  placeholders.
- **Design sends more, and says so.** When you press Design on a chart, the model is also sent the table the chart plots
  if that table is aggregated and has at most 60 rows (never rows of your file; the names in identifier and text columns
  are placeholders), the design skill you chose and the chart's facts. It then looks at the picture of the chart, to correct
  its own drawing. The picture of a scatter, bubble, box or violin chart shows individual rows as marks, so those rows can
  be read from it. `APP_DESIGN_IMAGES` in `app.R` limits this: `"all"` (the default) sends the picture of every chart that is
  designed, `"aggregated"` sends only pictures of charts drawn from aggregated tables, and `"none"` sends no picture (a
  design is then not reviewed by looking). Start here and the Methodology page say the same in the app.
- R computes every number. A headline, a summary or a chat answer that states a number is checked
  against what R computed; a failed text is sent back once and then shown flagged.
- A picture and an animated chart in the exported dashboard hold no rows. An interactive chart holds the
  values of every row it plots (in its tooltips, to three significant digits, and in the drawing),
  and the export dialog says so beside the choice.

**The key.** The app reads the key only from the box on Start here. It is held in memory for the
session, never saved, never written to a log or to the exports, and never read from the
environment: an `ANTHROPIC_API_KEY` in `.Renviron` is ignored by the app. Only the test scripts in
`tests/` read the environment, and only at home.

## Run it here

Install the packages once. These are required (the app stops at start-up and names any that is
missing):

```r
install.packages(c("shiny", "bslib", "purrr", "commonmark", "digest", "dplyr", "ellmer", "ggiraph",
                   "ggplot2", "htmltools", "httr2", "jsonlite", "readr", "rlang", "S7", "scales",
                   "shinychat", "tibble", "tidyr", "yaml", "zip"))
```

These are optional and the app starts without them: `ragg` (the usual chart device), `svglite`
(SVG files in the export), `systemfonts` (the bundled typefaces), `paletteer` (more palettes),
`png` (animated designed charts) and `hexbin` (the density view is hexagons with it and rectangles without; `install.packages("hexbin")`; a deployment asks Connect for it when it is installed where the app is published). Built and tested with ellmer 0.4.2 and R 4.6.

From the folder that holds `chaRt/` (the repository root), in R, RStudio or an R terminal:

```r
shiny::runApp("chaRt")
```

or from a shell: `Rscript -e "shiny::runApp('chaRt', launch.browser = TRUE)"`. Open the app, paste a
key on Start here, and go on to Data.

The model is chosen by a profile in `app.R` (section 1): `home` is `claude-sonnet-5-5` on
Anthropic's API; `work` is an OpenAI-style endpoint whose base URL and model id are placeholders to
fill in at work; there it is Sonnet 5.5 as well, the only model the app uses. The environment variable `CHART_PROFILE` picks one; without it `APP_DEFAULT_PROFILE`
(`home`) is used. The banner, logo, upload limit and Source code link are in the same section.

## Using your office's ggplot theme

If your office has a ggplot theme function, chaRt can use it as a chart style and make it the default. The file stays where it
is (on the work machine): it is read when the app starts and is never copied into this folder. Five settings at the top of `app.R`:

| Setting | What it is |
|---|---|
| `APP_THEME_FILE` | The path of the R file that defines the theme function. `""` (the default) means none. Keep the file outside `chaRt/`, so that it is not committed or published. |
| `APP_THEME_FUNCTION` | The name of the function in that file. It is called with no arguments and must return a ggplot theme. |
| `APP_THEME_NAME` | What the Style dialog calls the style (`"Office"`). |
| `APP_THEME_ACCENT` | The colour of a highlighted mark, which a theme cannot give. |
| `APP_THEME_SLATE` | The colour of the marks behind a highlight, which a theme cannot give either. |

When the app starts, it sources the file into an environment of its own and calls the function. It reads every element with
`ggplot2::calc_element()` and fills a style from it (`style_from_theme()` in `R/theme.R`), with your theme added last.
- **Code that comes with a chart:** it carries your theme's values as a plain `theme()` call, so it runs on a machine without
  the file.
- **When the theme can't be used:** a missing file, a syntax error or a wrong function name leaves the usual default style. The
  app still starts, and Start here says why in one sentence.
- **Missing fonts:** a font your theme names that this machine does not have is drawn in the default sans, and Start here
  names it.
- **Colours that fail the contrast checks:** they are listed on Start here as a warning.

Two stand-ins are in `tests/`, a light one and a dark one, to try the settings with. For example, set `APP_THEME_FILE` to
`"tests/theme_standin_light.R"` and `APP_THEME_FUNCTION` to `"theme_standin_light"`.

## Publish: the probe first, then the app

Both go to Posit Connect with `rsconnect`. Run these yourself at work; nothing here publishes.

1. **The probe** is a separate one-page app that needs only shiny, makes no model call and needs no
   key. It reports the server's R and package versions, whether Quarto is found, how a chart draws
   without X11 (ragg, cairo, svglite, and a font), and how long the 44 frames of an animated chart take to draw
   (1080 by 760) and what they weigh in a page.
   Publish it, open it, wait for the tables to fill in, and copy the text under "Copy results":

   ```r
   rsconnect::deployApp("chaRt/probe", appName = "chaRt-probe")
   ```

2. **The app.** What goes up is decided by `.rscignore`: `app.R`, `R/` and `www/` (the reflex
   files, the typefaces and `methodology.md`) are in; `tests/`, `probe/`, `build/`, the notes
   (`README.md`, `DESIGN.md`, `STATUS.md`) and any `.Renviron` are out. `rsconnect::listDeploymentFiles("chaRt")` lists the bundle without publishing it, and
   `tests/smoke.R` checks that list. Then:

   ```r
   rsconnect::deployApp("chaRt", appName = "chaRt")
   ```

   Connect needs the packages above installed for it. Set `CHART_PROFILE` as an environment
   variable of the content if it should not use `home`. Users paste their own key on Start here.

## Tests

From inside `chaRt/`, in PowerShell or the RStudio terminal (not Git Bash). Neither of these makes
a model call, and they must be run one after the other, never together:

```
Rscript --no-init-file tests/smoke.R
$env:CHART_SMOKE = "heavy"; Rscript --no-init-file tests/smoke.R; Remove-Item Env:CHART_SMOKE
```

The first is the fast run and the second the heavy run (see `STATUS.md` for what is in each and how
long they take). `tests/llm_check.R` makes live model calls and needs `ANTHROPIC_API_KEY` in the
environment; it saves the replies to `tests/live_replies.rds` (git-ignored, made by the first live run), which
the tests do not need. Check 7b-11 reads one invented-data reply from `tests/reply_7b11.rds`, which is committed.

## What is in this folder

| Path | What it is |
|---|---|
| `app.R` | Settings, profiles, the packages check, the page and the server |
| `R/data.R` | Reading a file, the data dictionary, summary statistics |
| `R/spec.R` | The chart spec, its checks, the ggplot, the interactive version (ggiraph), the R code of a chart, the frames of an animated chart |
| `R/theme.R` | The typefaces, the seven styles, the palettes, the one chart device |
| `R/shell.R`, `R/fields.R`, `R/chat.R`, `R/llm.R`, `R/report.R` | The DrSvyR engine, shared: the same bytes as in `template/`, changed there first (the pages, the fields and their cards, the chat, the key box, the report). Not edited here |
| `R/fields_chart.R` | chaRt's four fields (the file, values that mean missing, text columns read as numbers, what one row is), the tool's name and tab, the control log |
| `R/model_chart.R` | chaRt's own model calls: the session key, the call, JSON repair, retry, the connection check |
| `R/reflexes.R` | The prompts and the model calls (labels, chat, headlines, design) with their number and word checks, the design skills |
| `R/report_chart.R` | The report: the sections chaRt gives the shared `report_html()` |
| `R/ui.R` | Every page, the cards, the canvas, the dashboard and codebook writers |
| `www/chart_calls/` | The rules chaRt's own calls give the model, one markdown file per topic, written outside this repository |
| `www/reflexes/` | The chat's rules: `interviewer.md` (shared) and `chart.md` (chaRt's subject) |
| `www/drsvyr.css`, `www/chart.css` | The engine's styles (shared) and chaRt's own, under `.app-tool-chart` |
| `www/fonts/` | Inter, Source Serif 4 and Barlow Condensed (SemiBold and Bold: the Briefing style's titles), under the SIL Open Font License |
| `www/methodology.md` | The text of the Methodology page |
| `probe/app.R` | The probe |
| `tests/` | `smoke.R` and the files it needs (`contract.R`, the engine's test, shared; `reference.R` and `reference.rds`, every number R computed before chaRt moved onto the engine): the gold specs and their gallery, the live check, the motion and theme helpers, the sample file `tests/data/orders.csv`. Not deployed |
| `DESIGN.md`, `STATUS.md` | The design, and where the build stands |

## Backlog

Not built in version 1.0. Each is something the app does not do yet, or does only in part; none is
hidden from the analyst where it matters.

- **Identifiers used as chart labels.** Caution: a column of identifiers whose values repeat (a
  customer id on many tickets) is typed as a category, so it can be charted, and its values then
  appear as labels on the card, in `charts/` and on the exported page. To build: a name that marks an
  identifier (`id`, `_id`, `uuid`, `key`) with more than 20 values is typed as one even when values
  repeat; an identifier is not offered as a grouping; a chart that names its values says so.
- **Order of categories.** Bands that begin with a number ("18-29", "Under 25,000") and words of a
  known scale (low to high, never to always, strongly disagree to strongly agree) are not put in order
  when a file is read. Today the order is set by hand in the data dictionary (type "ordered").
- **The ordinal note on charts.** The summary table says that the mean of a short scale (a 1 to 5
  item) treats the steps of the scale as equal; a chart of that mean does not say it yet.
- **Full-row chart height.** A single-panel chart with a row of the page to itself is drawn at its
  old proportions and is too tall (a box chart of three groups is about 1,300 by 700 pixels). To
  build: 2.4 wide to 1 high for a single panel in a full row, as a named constant.
- **The automatic log axis for skewed histograms.** A long-tailed measure (order revenue, skewness
  15.6) is drawn as a few bars at the left of the panel. The histogram can already take a log x axis
  from its spec (`log_x`); R does not choose it by itself yet (proposed: every value above zero and a
  skewness above 2, said in the description line and in FACTS, and undone by asking for a linear scale).
- **A histogram that piles up at both ends.** Its headline still gives the median. A bimodality
  coefficient (threshold 0.555) was proposed and held back.
- **Counts by month from a timestamp.** A date or a time can be an axis, but rows cannot be binned by
  day, week or month to count them. The app refuses and says so.
- **Durations.** No duration from two timestamps (time to close a ticket). The app refuses and says so.
- **Money written as text.** "$32.66" in a CSV is read as text and not offered for conversion to a
  number (an Excel sheet's numbers stored as text are offered). The app refuses and says so.
- **Wide to long.** A file with one column per year cannot be reshaped to one row per year. The app
  refuses and says so.
- **Survey weights and design.** chaRt applies no weight and no design: every row counts once, and
  the 95% intervals assume a simple random sample. When a file has a column that looks like a weight
  or a stratum or cluster, the read message says so and ends: "For estimates of a population, use
  survey software with the weights and the design." The summary table's interval line does not yet
  add that the intervals may be too narrow for such a file.
