# SurvAI Expert at work: guide for Claude Code

Read this file in full before doing anything in `SurvAI_Expert/` at work. Then read `README.md` in
this folder and `CLAUDE.md` at the repository root. Where this guide and `README.md` disagree on a
command, this guide wins at work; where they disagree on what the app does, `README.md` wins.

Everything here was built and tested at home. Your job at work is to get it running on the work
machine and on Posit Connect, check it, and later add new documents. It is not to redesign it.


## 1. What the tool is

SurvAI Expert is a Shiny app for survey researchers: applied sampling design, survey estimation,
measurement, and data science with survey and found data. The Total Survey Error framework is at
its heart: the tool helps anyone producing a survey estimate think about each source of error.

Its knowledge comes from a library of text, not from the model's memory:

- graduate coursework from the Joint Program in Survey Methodology (18 courses: lecture notes,
  slides, assignments, exams, R code), converted to markdown;
- two open survey books (the Tidy Survey Book; Sampling and Survey Techniques);
- the IASS-WSS questionnaire design training decks (Sessions 1 to 3);
- on the private side only: the Practical Tools textbook and six published papers on AI in
  questionnaire design.

Every display formula in that library has been cataloged and checked to render. Every passage and
code block has been labelled. All of it is plain text in two flat folders, so it can be uploaded
file by file.

### The five tabs

| Tab | What it does | Model calls |
| --- | --- | --- |
| Start here | What the tool is for, two figures, the key box and the call count | 0 |
| Ask | A question, or a situation to get advice on (options, trade-offs by source of error, a recommendation), with optional details of the analyst's survey ("My survey") | 2 per question |
| Formulas | Searches the stored formulas; each shows its symbols, R examples from the library, and a "Show me how in R" button | 0; 2 for the button |
| Report reader | Reads a survey's technical report (PDF or Word) into an analyst's checklist | 1, or one per part plus 1 for a long report |
| Methodology | Sources of error, what the library holds, how answers are produced and checked, how it was tested, limits | 0 |

### How an answer is made

1. **Plan** (model call 1): the model reads the question and writes a search plan; it also decides
   whether the message is a lookup or a request for advice.
2. **Gather** (no model): keyword search (BM25 in SQL) over the DuckDB store returns passages,
   formulas and R code.
3. **Answer** (model call 2): the model writes from the gathered material only. Formulas are
   inserted as stored, never retyped by the model; each formula is followed by an R example built
   from the library's code.
4. **Check** (no model): R checks the answer's citations against what was retrieved before it is
   shown. `SHOW_SOURCES <- FALSE` hides citations from users but they are still checked.

What the model is told lives in `www/reflexes/` (`plan.md`, `answer.md`, `advise.md`,
`report.md`). These are plain text and are the place to change the model's behaviour.


## 2. The environment at work, and its limits

- **Model access.** Only through `ellmer`, to one OpenAI-compatible endpoint. Do not add other
  providers or call an API by hand.
- **Models.** The app uses Opus 5 (the `work` entry of `MODEL_PROFILES` in `app.R`). The build
  scripts use the same `work` entry.
- **Call limit.** 300 model calls per 4 hours. Count before you spend. Ask Kevin before any step
  that will use more than 20 calls, and say how many.
- **Uploads.** Kevin can upload files, not folders. Never ask him to carry a folder tree; the
  library is in two flat folders for this reason.
- **The store is built here.** `data/store/survai.duckdb` is never copied between machines. It is
  rebuilt from the text, with no model and no network, in about 20 seconds.
- **No home paths.** The `SOURCES` list in `build/01_convert.R` names folders on Kevin's home PC
  (`D:/...`). Never run the modes that use it (`dry`, `pilot`, `all`, `jpsm` or any source name,
  `rewrite`, `figures`, `flatten`). At work only `inbox` and `inbox dry` are used.
- **Private files.** Files whose names start with `private_` must never be uploaded to a public
  place or committed to the public repository.


## 3. Repository rules (from the root `CLAUDE.md`)

1. Tidyverse style. Never `for` or `while`; use purrr.
2. Files in `R/` hold only function definitions and constants. No top-level calls, no
   `library()`. No name defined twice. Test with `shiny::shinyAppDir()`, not `source("app.R")`.
3. No parallelism (no future, furrr, parallel, mirai).
4. No package scaffolding.
5. Assets only in `www/` or `data/`.
6. Do not invent package functions or arguments: check the installed help.
7. Small commits with clear messages. Never force-push. Ask before pushing.

Run R as `Rscript --no-init-file ...` from inside `SurvAI_Expert/`, so a personal `.Rprofile`
stays out, as on Connect.


## 4. Files

```
SurvAI_Expert/
  app.R              settings (top of file), packages, layout, server
  R/                 retrieve.R, llm.R, render.R, report.R, ui.R (+ _disable_autoload.R)
  www/               start_here.md, methodology.md, reflexes/, fw_tse.svg, what_it_does.svg, logo/
  data/markdown/     the library: one flat folder of .md files (public + private_*)
  data/catalog/      one flat folder of .csv files: manifest, passages, formulas, code,
                     furniture, vocabulary, receipt (+ private_* versions)
  data/store/        survai.duckdb, built here (not in git)
  data/build/        caches made by the inbox (not in git, not deployed)
  build/             01_convert.R, 02_catalog.R, 03_store.R (not deployed)
  inbox/             new files to add (not in git, not deployed)
  tests/             smoke.R, eval.R, gold.csv, advice.csv, eval_report_home.md (not deployed)
```

Markdown file names are `<prefix>_<doc_type>_<name>.md`: the prefix is the course (`SURV625`) for
coursework, otherwise the source (`tidysurvey`, `sampling`, `training`, `added`), or `private_` for
the private side. Each file starts with a YAML header (id, source, course, doc_type, title,
original, pages, sha256). The store finds files through `data/catalog/manifest.csv`, column
`markdown`; passages, formulas and code are keyed by `doc_id`. Never rename a markdown file without
updating the manifest.


## 5. First set-up at work

Work through these in order. Stop at the first step that fails and report it to Kevin with the
exact error. Record each step's outcome in `WORK_STATUS.md` (create it in this folder; it is a
log for Kevin, one dated line per step).

### Step 1. Files present

Check, from inside `SurvAI_Expert/`:

- `data/markdown/` holds about 475 `.md` files, all at the top level (no subfolders), including
  `private_*` files if Kevin uploaded the private side;
- `data/catalog/` holds `manifest.csv`, `passages.csv`, `formulas.csv`, `code.csv`,
  `furniture.csv`, `vocabulary.csv`, `receipt.csv`, and their `private_*` versions;
- every `markdown` path in `manifest.csv` exists, except private ones if the private side is
  absent. List any missing file by name.

### Step 2. Packages

```r
need <- c("shiny", "bslib", "dplyr", "purrr", "stringr", "tibble", "tidyverse", "DBI", "duckdb",
          "commonmark", "coro", "ellmer", "htmltools", "jsonlite", "katex", "later", "pdftools",
          "promises", "tidyr", "xml2", "digest", "S7", "rsconnect")
setdiff(need, rownames(installed.packages()))
packageVersion("ellmer")   # 0.4.2 or later
packageVersion("duckdb")   # home build used 1.5.5
```

Tell Kevin what is missing; do not install system libraries yourself.

### Step 3. Build the store (no model calls)

```
Rscript --no-init-file build/03_store.R
```

It ends with a receipt check against `data/catalog/receipt.csv`. "Receipt: identical" is the
goal. Without the private side, the `practools` and private `added` rows are missing; that is
expected. If every table differs, a different DuckDB version is the likely cause: report the row
counts, which should still match.

### Step 4. Fill the work profile

In `app.R`, section 1:

- `MODEL_PROFILES$work$base_url`: the endpoint, ending before `/chat/completions`;
- `MODEL_PROFILES$work$id`: the endpoint's name for Opus 5;
- leave `json = "prompt"`, `stream = FALSE`, `effort = NULL` for now;
- `CALLS_PER_WINDOW <- 300`;
- `KEY_ENV`: the name of the environment variable that holds the work key;
- `APP_CLASSIFICATION`, `APP_OFFICE`, and the logo in `www/logo/` named as `APP_LOGO`;
- `APP_SOURCE_URL`: the internal copy of the repository, if there is one.

Kevin sets `SURVAI_PROFILE=work` and the key variable in `.Renviron`. Never print, log or write
the key anywhere.

### Step 5. Tests with no model calls

```
Rscript --no-init-file tests/smoke.R     # every line "ok"
Rscript --no-init-file tests/eval.R      # search test
```

Compare the search figures with `tests/eval_report_home.md` (hit@5, hit@10, MRR, by source and by
question type). A small difference is expected if the private side is absent. Report the two side
by side.

### Step 6. Two console questions (4 calls)

```r
setwd("SurvAI_Expert"); source("app.R")
ask("What is the design effect from unequal weighting?")$answer
ask("After raking, my weights run from 0.1 to 25. Should I trim them?")$answer
```

The first should give a formula and an R example. The second should have the headings "What I
understand", "Options", "What I would do" and "What to check". If a call is refused, the error
names the setting to change. Once both work, try one at a time: `stream = TRUE`, then
`json = "response_format"`. Keep whichever the endpoint accepts.

### Step 7. Advice test (about 36 calls; ask first)

```
Rscript --no-init-file tests/eval.R advice
```

Report from `tests/advice_report.md`: situations passed out of 12, and the points missed.

### Step 8. Accuracy test (about 180 calls, about 25 minutes; ask first)

```
Rscript --no-init-file tests/eval.R answers
```

Steps 6 to 8 together use about 220 calls, so run them in one 4-hour window while nobody uses the
app. Compare `tests/eval_report.md` with `tests/eval_report_home.md`. The top of each report is
written for reporting upward: give Kevin those lines.

### Step 9. Try the app

`shiny::runApp("SurvAI_Expert")`. Kevin pastes the key on Start here, asks a question, asks for
advice with "My survey" filled in, looks up a formula, and uploads one real technical report to
the Report reader.

### Step 10. Deploy

```r
rsconnect::deployApp("SurvAI_Expert", appName = "SurvAI_Expert")
```

`.rscignore` leaves out `build/`, `tests/`, `inbox/`, `data/build/`, `README.md` and this guide.
The store, `data/markdown/` and `data/catalog/` go with the app; the bundle is well under 500 MB.
Check that the deployed app starts and answers one question.


## 6. Adding documents at work

New PDFs, R scripts, `.qmd`, `.Rmd` or `.md` files go into `SurvAI_Expert/inbox/` (flat). The file
name carries the metadata:

- `SURV###` anywhere: that course (source `jpsm`); otherwise source `added`;
- one of the words lecture, assignment, lab, notes, reading, slides, book: the document type
  (default `reading`);
- `private_` at the start: the private side.

For example `SURV625_lecture_week3.pdf` becomes `data/markdown/SURV625_lecture_week3.md`.

Always estimate first:

```
Rscript --no-init-file build/01_convert.R inbox dry
```

This prints pages and the estimate in calls (pages, plus about one label call per ten passages,
plus one image test). Tell Kevin the number of calls before running:

```
Rscript --no-init-file build/01_convert.R inbox
```

What it does, in one run:

1. **Image test.** Before the first PDF it sends one page as an image. If the endpoint refuses
   images, PDFs are read as plain text instead (no maths, no tables) and every page is listed in
   `data/build/convert_problems.csv`. Tell Kevin if this happens: slides with formulas then need
   converting at home.
2. **Convert.** PDFs page by page with the work model; R code into fenced blocks with no model;
   `.qmd`/`.Rmd` with no model.
3. **Write** the flat markdown file with its header, and its manifest row.
4. **Catalog and label** the new documents only (`02_catalog.R ids`, run for you).
5. **Rebuild the store** (`03_store.R`).
6. **Move** each finished file to `inbox/done/`. A failed file stays in `inbox/`, with the reason
   in `convert_problems.csv`.

The run stops cleanly before `BUILD_CALL_CAP` calls (250 at work by default; set the variable to
change it). Pages and labels already paid for are cached in `data/build/`, so running it again in
the next window carries on. It ends by printing the calls used and the calls left.

After adding documents: run `tests/smoke.R` and `tests/eval.R` again, compare the search figures
with the previous run, then redeploy. A new document can push older passages down the rankings;
if hit@10 falls by more than 2 points, report the questions affected and do not tune retrieval
without Kevin.

Never delete `data/build/` while an inbox run is unfinished: it holds the paid page cache.


## 7. Changing behaviour

- Model instructions: `www/reflexes/*.md`. Edit the text; no code change.
- Start here and Methodology text: `www/start_here.md`, `www/methodology.md`. Start here must
  speak to a lay audience: users will not know what JPSM or an R package is.
- The two figures: `www/fw_tse.svg`, `www/what_it_does.svg`. Keep each file name and the
  `<title>` inside it.
- Sources shown to users: `SHOW_SOURCES` in `app.R` (keep `FALSE` unless Kevin asks).

After any change, run `tests/smoke.R`. After a change to a reflex file, also run
`tests/eval.R advice` (36 calls; ask first).


## 8. What not to do

- Do not run the home conversion modes of `01_convert.R` (section 2).
- Do not copy or commit the store.
- Do not change retrieval weights, chunking or the store schema to fix one question.
- Do not let the model retype formulas: they are always inserted from the catalog.
- Do not publish or commit any `private_*` file.
- Do not spend more than 20 calls without telling Kevin first.


## 9. When something goes wrong

| Symptom | Likely cause | What to do |
| --- | --- | --- |
| `The store ... is missing` | Store not built | Step 3 |
| Every receipt table differs | Different DuckDB version | Compare row counts; report |
| A call refused naming `json`, `stream` or `effort` | Endpoint does not support it | Set that one back to the safe value |
| `Set the environment variable ...` | Key variable unset or wrong name | Check `KEY_ENV` and `.Renviron` |
| Inbox stops at the cap | Call limit reached | Wait for the window; run again |
| Inbox reads PDFs as plain text | Endpoint refuses images | Tell Kevin; convert at home |
| Formulas show as raw TeX | `katex` missing or failed | Check the package; run `tests/smoke.R` |
| A command makes no progress for 5 minutes | Hung call or file | Stop it, find the file or call, write it in `WORK_STATUS.md` before retrying |
