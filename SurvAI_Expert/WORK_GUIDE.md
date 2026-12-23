# SurvAI Expert at work: guide for Claude Code

Read this file in full before doing anything in `SurvAI_Expert/` at work. It is complete on its own:
`README.md` only points here. Everything was built and tested at home under the `test` profile, through
exactly the code the `work` profile uses. Your job at work is to get it running on the Linux build
machine and on Posit Connect, check it, add documents, and keep the skills bank current. It is not to
redesign it.


## 1. What the tool is, and how an answer is made

SurvAI Expert is a Shiny app for survey researchers: sampling design, weighting, variance estimation,
nonresponse, measurement and questionnaire design, modelling with survey data. The Total Survey Error
framework is its lens. Its knowledge comes from a library of text, not from the model's memory:
graduate coursework from the Joint Program in Survey Methodology (18 courses: lectures, slides,
assignments, exams, R code), two open survey books, the IASS-WSS questionnaire design decks and, on the
private side only, the Practical Tools textbook and six papers on AI in questionnaire design. The
library is plain text in two flat folders (`data/markdown/`, `data/catalog/`): about 470 documents,
9,000 passages, 4,700 formulas with their symbols, 5,000 R code blocks.

An answer is made in five stages:

1. **Plan** (1 call, worker model): reads the question, writes search strings and tags, and decides
   whether it is a lookup or a request for advice.
2. **Hybrid search** (no chat call; 1 embedding request): BM25 keyword search and cosine
   similarity over the stored embeddings, both computed in R from the store's export held in memory,
   fused by reciprocal rank (`R/retrieve.R`, `R/memory.R`).
3. **Rerank** (1 call, worker model): the worker reads the top 40 passages and names the best 12; its
   order is fused with the search order. If the call fails, the search order stands.
4. **Answer** (1 call, adviser model): written from the passages, formulas and code found, with
   citations. Formulas are inserted from the catalog, never retyped by the model; each is followed by
   R code built from the library's code.
5. **Check** (no call): R checks citations, formula tokens, that code parses and that its functions
   exist, before the answer is shown.

So a question costs 3 chat calls. What the pipeline's models are told lives in `www/pipeline/`.

**Agent mode** (off by default, and not yet evaluated: `tests/eval.R` has not been run with it). With
`RETRIEVAL_MODE <- "agent"` in `app.R`, stages 2 and 3 are replaced by a loop in `R/agent.R`: after the plan, the
manager model (told by `www/pipeline/manager.md`) chooses the searches one at a time, each for passages,
formulas or R code, reading what the earlier ones found, until it answers "enough". Each search is a hybrid
search, and a passages search is reranked when `RERANK` is on. The adviser then answers from everything
found, and the check is the same. Go back with `RETRIEVAL_MODE <- "hybrid"`. Four limits in `app.R` end the
loop, and the answer is written from what was gathered so far:
- `AGENT_MAX_SEARCHES` (4): no search after the fourth.
- `AGENT_MAX_SECONDS` (120): no call or search starts after the loop's 120 seconds. Each call waits only
  for the time left (at least 5 seconds) and is made once, not three times. A search that starts just
  before the time is up can still run on for about 47 seconds (its embedding request, two tries of up to
  20 seconds, and a rerank of at least 5).
- `AGENT_MAX_USD` (0.10): no call after the known cost of the manager and the searches reaches it. It cannot
  work while the work profile's prices are NA: no cost is known, so nothing is added up. There
  `AGENT_MAX_TOKENS` is the limit that works.
- `AGENT_MAX_TOKENS` (60,000): no call after the manager's own tokens reach it.

The loop also ends, keeping what it has, when the manager's call or a search fails, or when its reply is not
usable twice; if nothing was gathered, the usual search runs. A question makes at most 14 model calls (the
plan 1, the manager 2 for each of 4 searches, one rerank for each, the answer 1) against 3 by default. The
interface says "up to 14", checks the call limits against 14 before the question and counts the calls really
made after it (14 when the question fails). The progress bar shows each search as it is made.

The app is built on the DrSvyR engine (the repository's `template/`): three pages (Start here, Ask,
Methodology). Ask is a chat, SurvAI's own (`R/tool_survai.R`), not the interview chat of the other tools:
it has no fields, no mode to choose and no Approve. Each message goes to `converse()` (`R/pipeline.R`):

1. The plan (worker) decides whether the message is a lookup or asks for advice. It may instead write a
   short reply when a search could not help: a greeting, "who are you?", something off the subject or too
   vague. R shows that reply only if it is short and holds no number, formula, code or citation; it costs
   the one call. Otherwise the message goes on.
2. The library is searched and the adviser answers, as `ask()` always has. 3 calls in all.

The last three exchanges go with each message. **Upload a report** (PDF or Word) reads the file at once:
one call, or one per part and one to combine for a long report. R picks what to look up from the report's
own words (`REPORT_TOPICS`, `R/report_reader.R`), and the summary's last section, how to read the design,
is written from those passages. The summary then goes with every later message until **New conversation**.
Who the chat is: `www/pipeline/persona.md`, put before the answer, advice, report and reply instructions.
**The persona and the chat's reply were written after the answers were last graded, so run step 8 again
before relying on the published scores.**



## 2. The work limits

- **ellmer only.** Every chat call goes through `ellmer::chat_openai_compatible()` to one
  OpenAI-compatible endpoint; embeddings go to that endpoint's `/embeddings` route through `httr2`
  (`R/embed.R`; ellmer 0.4.2 has no embedding function). Add no provider and no other client.
- **Four model roles** in `MODEL_PROFILES$work` (`app.R`): `worker` (plan, rerank, labels, page
  conversion), `adviser` (answers, advice, report reader, judge), `manager` (the search loop of agent
  mode, section 1; not called by default) and `embed` (the endpoint's embedding model). The planned
  models at work are Gemma 4 (worker), Opus 5 (adviser) and Sonnet 5.5 (manager). Copy each id exactly
  from the endpoint's own model list; never guess one. The worker model also writes the plan and the chat's short replies.
- **Call limit: 300 chat calls per 4 hours.** Count before you spend and tell Kevin the number before
  any step over 20 calls. In agent mode a question counts up to 14 calls. Ask Kevin whether embedding requests count against the same limit; until he
  says, treat them as if they do. `EMBED_PER_MINUTE` (default 600) throttles embedding requests.
- **Files, not folders.** Kevin uploads files one by one. The library is in two flat folders so that
  this works; never ask him to carry a folder tree.
- **Linux build machine, Linux Connect.** The store (`data/store/survai.duckdb`) is built on the build
  machine from the text and never copied between machines. The build also writes its export, the folder
  `data/store/mem/full/`, and the app reads only that folder. **DuckDB is needed on the build machine
  only and never on Connect:** the app attaches neither `duckdb` nor `DBI`. The vectors must come from
  the embedding model the work profile uses, so the store is still built on the work build machine.
  No DuckDB extension is ever installed or loaded (`allow_extensions = FALSE`); the build's vector check
  uses `array_cosine_similarity`, which is built in.
- **Memory.** The app loads the export once per R process, in about 2 seconds, and all of that
  process's sessions share it. The full store takes about 540 MB per R process.
- **Private files.** Names starting with `private_` are the private side. They are never uploaded to a
  public place and never committed to the public repository (DrSvyR). They reach work through the
  private repository; the inbox commits new ones there (section 7).


## 3. Repository rules (root `CLAUDE.md`)

1. Tidyverse style. Never `for` or `while`; use purrr.
2. Files in `R/` hold only function definitions and constants: no top-level calls, no `library()`, no
   name defined twice. Test the app with `shiny::shinyAppDir()`.
3. No parallelism (no future, furrr, parallel, mirai).
4. No new packages beyond those `tests/check_env.R` lists.
5. Do not invent package functions or arguments: check the installed help.
6. Small commits with clear messages. Never force-push. Ask before pushing.
7. Run R as `Rscript --no-init-file ...` from inside `SurvAI_Expert/`, as Connect does.


## 4. File map

| File | What it is |
| --- | --- |
| `app.R` | Settings (section 1: profiles, limits, classification), package checks, layout, server |
| `R/_disable_autoload.R` | Empty; stops Shiny loading `R/` twice. Keep it |
| `R/retrieve.R` | The search: `search_library()`, `store_connect()` (the build and tests only), `library_counts()`; BM25, vectors, fusion, rerank. It answers from a DuckDB connection or from a memory store |
| `R/memory.R` | The memory store: `memory_store(dir)` loads an export folder; the BM25 and vector search in R, the same answers as DuckDB. The app uses only this |
| `R/embed.R` | Embeddings through `httr2`: `embed_texts()`, `query_embedder()` |
| `R/agent.R` | Agent mode (`RETRIEVAL_MODE <- "agent"`): the manager's search loop, its limits and the check of its replies (`agent_validate()`) |
| `R/pipeline.R` | Model calls through ellmer; plan, gather, answer, `ask()`; `store_con()` loads the export once per process |
| `R/render.R` | Answer check and rendering (markdown, KaTeX) |
| `R/report_reader.R` | The report's text, what to look up for it, and its summary |
| `R/tool_survai.R` | The Ask page: the chat, the upload, New conversation, Download; the Start here text; the key box's check |
| `R/ui.R` | The answer as shown, Methodology, the source window, the call counter |
| `R/shell.R`, `R/llm.R`, `www/drsvyr.css`, `tests/contract.R` | The engine's shared files: the same bytes as in `template/`. Never edit them here; change `template/` first (root `CLAUDE.md`) |
| `www/survai.css` | This tool's own styles |
| `www/pipeline/persona.md` | Who the chat is: the persona, before every answer |
| `www/pipeline/chat.md` | When the plan may write a short reply instead of searching |
| `www/pipeline/report_library.md` | How the report's summary uses the library's passages |
| `www/start_here.md`, `www/methodology.md` | The Start here and Methodology pages |
| `www/fw_tse.png`, `www/what_it_does.png` | The two figures on Start here |
| `www/pipeline/plan.md` | What the worker is told when planning a search |
| `www/pipeline/rerank.md` | What the worker is told when reranking |
| `www/pipeline/manager.md` | What the manager is told in agent mode when it chooses the searches |
| `www/pipeline/answer.md` | What the adviser is told for a lookup answer |
| `www/pipeline/advise.md` | What the adviser is told for advice |
| `www/pipeline/report.md` | What the adviser is told when reading a technical report |
| `www/pipeline/voice.md` | Kevin's voice, for answers on the public profile only |
| `data/markdown/*.md` | The library, one flat folder (public and `private_*`) |
| `data/catalog/manifest.csv` | One row per document: id, source, course, type, markdown path |
| `data/catalog/passages.csv`, `formulas.csv`, `code.csv`, `furniture.csv` | Passages with labels, formulas with symbols, code blocks, repeated page furniture |
| `data/catalog/vocabulary.csv` | The label vocabulary: topics, error sources, roles |
| `data/catalog/receipt.csv` | Row counts and checksums the store build compares against |
| `data/store/survai.duckdb` | The store, built on the build machine (not in git). Needed by the build and the tests, never by the app |
| `data/store/mem/full/` | The export of the store: `.rds` tables, raw float vector files, `meta.rds`. What the app reads and what is deployed (not in git; holds the private documents). `data/store/mem/public/` is the same for the public store |
| `data/build/` | Caches: embeddings, converted pages, waiting private originals (not in git) |
| `build/store.R` | Builds the store and its embeddings, then writes the export. `build/store.R export` writes only the export of a store already built |
| `build/inbox.R` | Adds files from `inbox/`: convert, catalog, label, manifest, store |
| `build/ask.R` | The library from a shell: `search` and `ask` |
| `build/skills.R` | Writes the skills bank in `.claude/skills/` |
| `build/skills/*.md` | Templates for the survey-library and survey-methodologist skills |
| `build/home/` | Home only (full-library conversion, `D:/` paths). Delete at work (step 11) |
| `.claude/skills/*/SKILL.md` | The skills bank Claude Code loads (section 9) |
| `inbox/` | Files waiting to be added; finished public files move to `inbox/done/` |
| `tests/check_env.R` | Machine check: packages, V8, poppler, DuckDB, the export. `tests/check_env.R app` checks only what the deployed app needs (no DuckDB) |
| `tests/smoke.R` | No-call tests of the app, search and rendering; runs the contract test and compares the reference |
| `tests/parity.R` | Compares the search on the memory store with the search on DuckDB, the reference. `vectors` and `save` make embedding calls: never run them without asking |
| `tests/no_duckdb.R` | The app starts and answers, in the default mode and in agent mode, in a library with neither DBI nor duckdb, under both profiles (no call, no key) |
| `tests/reference.R`, `tests/reference_requests.rds` | Every request R assembles and what the search returns, saved before the engine; the smoke test rebuilds it and compares |
| `tests/live_check.R` | Home only: the chat and one question with real calls, 16 at most on the test profile (`LIVE_DRY=1` checks it with no call) |
| `tests/eval.R` | Retrieval comparison (`compare`), accuracy (`answers`), advice (`advice`) |
| `tests/gold.csv`, `tests/advice.csv` | The gold questions and the 12 advice situations |
| `tests/retrieval_compare.md` | Home comparison: keyword, vector, hybrid, hybrid + rerank |
| `tests/eval_report_home.md`, `tests/eval_report_test.md` | Home answer reports (`_test`: test-profile models) |


## 5. Set-up at work

Work through the steps in order. Stop at the first that fails and report it to Kevin with the exact
error. Log each step's outcome in `WORK_STATUS.md` in this folder, one dated line per step.

| Step | Chat calls | Embedding requests |
| --- | --- | --- |
| 1 files present | 0 | 0 |
| 2 environment check | 0 | 0 |
| 3 fill the work profile | 0 | 0 |
| 4 build the store with embeddings | 0 | about 285 (18,100 texts in batches of 64) |
| 5 smoke and search tests | 0 | 2 |
| 6 two console questions | 6 | 2 |
| 7 advice test | 48 | 12 |
| 8 accuracy test | 280 | about 140 |
| 8b agent mode against the default (optional) | about 480, in two windows | about 200 |
| 9 try the app | 3 per question | 1 per question |
| 10 deploy | 0 | 0 |
| 11 clean-up | 0 | 0 |

The accuracy test needs a 4-hour window to itself (280 of 300). Steps 6 and 7 fit together in another
window. If embedding requests count against the limit, step 4 also needs a window of its own.

**1. Files present.** From inside `SurvAI_Expert/`: `data/markdown/` holds about 470 `.md` files at the
top level, `data/catalog/` holds the seven catalog files above (plus their `private_*` versions if the
private side was uploaded), and every `markdown` path in `manifest.csv` exists, except private ones when
the private side is absent. *Pass:* no missing file, or only `private_*` ones and Kevin knows.

**2. Environment check.** `Rscript --no-init-file tests/check_env.R`. It checks the packages, ellmer
0.4.2 or later, KaTeX through V8, poppler for pdftools (optional: without it PDFs are skipped by the
inbox and the report upload), DuckDB with extensions off and `array_cosine_similarity`, and whether the
export exists, loads and is not older than the store (it will not exist before step 4). `tests/check_env.R app`
checks only what the deployed app needs, with no DuckDB, KaTeX and the export. Do not install
system libraries yourself; tell Kevin what is missing. *Pass:* the last line is "Environment ready."

**3. Fill the work profile.** In `app.R`, section 1, `MODEL_PROFILES$work`: `base_url` (ending before
`/chat/completions`), `key_env` (the name of the variable holding the key: already
`SURVAI_WORK_API_KEY`; change it only if the key is kept under another name), `worker$id` (the endpoint's
name for Gemma 4), `adviser$id` (Opus 5), `manager$id` (Sonnet 5.5), each copied exactly from the endpoint's own
model list, `embed$id` and `embed$dimensions` (the embedding model and its vector size). Leave `json = "prompt"` and `effort = NULL` for now. Set `CALLS_PER_WINDOW <- 300`,
`APP_OFFICE`, the logo named by `APP_LOGO` in `www/logo/`, and `APP_SOURCE_URL`.
Kevin sets `SURVAI_PROFILE=work` and the key variable (`SURVAI_WORK_API_KEY`) in `.Renviron`. Never print, log or write the key.
*Pass:* `grep -n "<" app.R` shows no angle-bracket placeholder left in the work profile.

**4. Build the store with embeddings.** `Rscript --no-init-file build/store.R`. The keyword store is
built first with no network; then every passage, formula group and code block is embedded and cached in
`data/build/embed_cache/`, so an interrupted run carries on where it stopped. At its end it writes the
export the app reads, `data/store/mem/full/`. To write only the export from a store already built, run
`Rscript --no-init-file build/store.R export` (no build, no model call). *Pass:* it ends
"Receipt: identical" (without the private side the `practools` and private `added` rows are missing,
which is expected), reports the vectors stored with the work embedding model, and prints the
"Export data/store/mem/full" line.

**5. Smoke and search tests.** `Rscript --no-init-file tests/smoke.R`, then
`Rscript --no-init-file build/ask.R search "design effect of cluster sampling"` and
`... search "trim raked weights"`. *Pass:* smoke ends "All checks passed."; each search says
"Mode: hybrid" and prints passages, formulas with LaTeX and R code. "keyword" means the embedding call
failed: read the message it printed.

**6. Two console questions.**
`Rscript --no-init-file build/ask.R ask "What is the design effect from unequal weighting?"` and
`... ask "After raking, my weights run from 0.1 to 25. Should I trim them?"`. *Pass:* the first gives a
formula and an R example with sources; the second has the headings What I understand, Options, What I
would do, What to check; both say "search: hybrid + rerank". If a call is refused, the error names the
setting; once both work, try `json = "response_format"` for each role and keep it if accepted.

**7. Advice test.** `Rscript --no-init-file tests/eval.R advice` (48 calls; ask first). *Pass:* the
report says how many of the 12 situations passed; give Kevin the summary lines and the points missed,
side by side with `tests/eval_report_home.md`.

**8. Accuracy test.** `Rscript --no-init-file tests/eval.R answers` (280 calls, a whole window; ask
first). *Pass:* `tests/eval_report.md` is written; give Kevin its top lines next to the home report.

**8b. Agent mode against the default search (optional).** `Rscript --no-init-file tests/eval.R modes 40` with
`SURVAI_PROFILE=work` (ask first). It plans each question once, searches both ways, answers from each, and has the
manager's model grade both answers. A run stops by itself before 270 chat calls; run the same command again
4 hours later and it goes on from `tests/mode_compare.csv`. Stop when the report, `tests/mode_compare.md`, says 40
are answered and judged. The answers themselves go to `data/build/mode_compare_answers.csv`, which is not in git.
Delete `tests/mode_compare.csv` to start afresh, for instance after changing a model. *Pass:* give Kevin the report.
Agent mode is worth switching on only if its answers are graded better by more than chance (the p value), and the
extra calls and seconds are acceptable. 40 questions show large differences only.

**9. Try the app.** `shiny::runApp()` from inside `SurvAI_Expert/`. Kevin pastes the key on Start here,
asks a question in the chat and then a follow-up, describes a survey and asks what to do (the answer should
come as advice, unasked), asks for a formula and for R code, says hello, and uploads one real technical
report and asks about it. *Pass:* each works, and the call counter moves by 3 per question and by 1 for a greeting (in agent mode, by the calls made, up to 14).

**10. Deploy.** Kevin does this. From inside `SurvAI_Expert/`:

```r
rsconnect::deployApp(appDir = ".", appName = "SurvAI_Expert",
  appFiles = c("app.R", list.files("R", full.names = TRUE), list.files("www", recursive = TRUE, full.names = TRUE),
               "data/catalog/vocabulary.csv", list.files("data/store/mem/full", full.names = TRUE)))
```

- **The files:** about 117 MB, nearly all of it the export in `data/store/mem/full/`. The app reads nothing else:
  `data/markdown/`, the other catalog files, the DuckDB store, `build/`, `tests/`, `inbox/`, `manager/` and the guides
  stay out (there is no `.rscignore`). Connect needs neither `duckdb` nor `DBI`. The export holds the private
  documents, so the app's access list must be no wider than the people who may read them.
- **Variables:** in the content's Vars, set `SURVAI_PROFILE` to `work`. Each user pastes their key on Start here.
  Or, for the copy on the server's key (Claude Haiku 5.5 on the Claude API, `tests/model_compare.md`): set `SURVAI_PROFILE`
  to `haiku`, `ANTHROPIC_API_KEY` to the key and `SURVAI_PASSWORD` to the password, typed into Vars yourself. Connect
  keeps them encrypted and out of the bundle; neither is ever written in a file. Every visitor then uses that key with
  no call limit, after giving the password. Questions and the passages found, private ones included, go to Anthropic
  and the search is by keywords. Only if `SURVAI_EMBED_API_KEY` (an OpenRouter key, for the store's embedding model) is
  also set is the search by meaning too, and the question's search strings then go to OpenRouter.
- **Runtime settings:** Max connections per process = 1. A question blocks its R process until it is answered, so a
  second person on the same process would wait. Set Max processes to the number of people served at once that the
  memory allows: a process used about 530 MB on Windows at home; allow 1 GB each until it is measured on Connect.
  Min processes = 1 spares the first visitor the start-up (2 to 6 seconds at home).
- **Time of an answer:** not measured with the work models. At home with Sonnet 5.5 the plan took a median of 2.5
  seconds and the answer about 7; the rerank adds about 1. In agent mode the searching can take up to 120 seconds, and
  about 47 more when a search is running at the limit. Steps 8 and 8b report the real times.
- **Redeploy** after every rebuild of the store: the export is part of the bundle.

*Pass:* the deployed app starts and answers one question.

**11. Clean-up.** Delete `build/home/` if it was uploaded. Delete the `test`, `sonnet` and `public` entries of `MODEL_PROFILES` (`public` is the hosted copy on the open web, README "Deploy"; also `build/public_bundle.R` and `build/Dockerfile.public`)
in `app.R`. Delete `tests/eval_report_test.md`. Then confirm nothing home-specific is left:
`grep -rIn -i -E "D:/|openrouter" --exclude-dir=data . | grep -v -E "WORK_GUIDE.md|README.md|^./tests/|^./manager/"` prints only comments, the `haiku` entry of `app.R`, the key check in `R/tool_survai.R` and the guard in `model_chat()` (this
guide names them only to tell you to remove them; `data/` is left out because it holds the binary store
and course text). Rerun `tests/smoke.R`. *Pass:* the grep
prints only those and smoke ends "All checks passed."


## 6. Day to day

- Questions from the console: `build/ask.R ask "..."` (3 calls) or, in R, `source("app.R"); ask("...")`.
- After any change to `R/`, `www/` or `app.R`: `tests/smoke.R`. After a change to a reflex file, also
  `tests/eval.R advice` (48 calls; ask first).


## 7. Adding documents (the inbox)

Put new `.pdf`, `.R`, `.qmd`, `.Rmd` or `.md` files in `inbox/` (flat). The name carries the metadata:
`SURV###` anywhere makes it that course's material (source `jpsm`), otherwise an added reading; one of
lecture, assignment, lab, notes, reading, slides, book sets the type; `private_` at the start puts it on
the private side.

Estimate first: one worker call per PDF page (count pages with `pdftools::pdf_info(f)$pages`), plus about
one label call per 10 passages, 8 formulas or 10 code blocks, plus embedding requests for the new texts.
Tell Kevin the number, then run `Rscript --no-init-file build/inbox.R`.

In one run it converts each file (PDF pages rendered to images and read by the worker, cached in
`data/build/pages/`; R and Quarto files with no model), writes the markdown and its manifest row, cuts
passages, formulas and code, labels them with the worker, merges the catalog, rebuilds the store with
the new embeddings, and moves each finished public file to `inbox/done/`. It ends with the calls used and
the cost. A rerun pays nothing twice.

Private files: after the store is rebuilt, the private markdown, the `private_*` catalog files and the
original are copied into the clone of the private repository named by `SURVAI_PRIVATE_REPO` (same layout
under `SurvAI_Expert/`) and committed there; push that repository yourself after Kevin agrees. Without
the variable, the originals wait in `data/build/private_inbox/` (ignored by git). Never stage a
`private_*` file in DrSvyR: before any commit, `git status --short | grep private_` must print nothing.

After adding documents: `tests/smoke.R`, then regenerate the skills (section 8), then redeploy.


## 8. Regenerating the skills bank

`Rscript --no-init-file build/skills.R` rewrites `.claude/skills/`: `survey-library` (how to search the
library from a shell), `survey-methodologist` (written from `www/pipeline/answer.md` and `advise.md`, so
there is one source of truth) and nine topic skills (sampling design; sample size and design effects;
estimation and variance; weighting and calibration; nonresponse and missing data; measurement and
questionnaire design; total survey error and data quality; modelling survey data; causal inference and
machine learning). Topic skills use the public catalog only and stop the run if a private document
reaches one. It makes 9 worker calls (the checks of each area) and prints the line count of each skill;
each topic skill stays under 150 lines. Rerun it after the library or the reflex files change, and
commit the result.


## 9. Using the skills bank from Claude Code

Claude Code loads project skills from `.claude/skills/<name>/SKILL.md`. Start Claude Code in
`SurvAI_Expert/` (or, from the repository root, open a file in `SurvAI_Expert/` once, or run
`/add-dir SurvAI_Expert`) and the skills appear in the `/` menu. Use `survey-library` to search before
answering a survey methodology question or writing survey R code: `build/ask.R search` costs one
embedding request and no chat call; `build/ask.R ask` runs the full pipeline (3 calls). Cite passage ids
as printed. Use `survey-methodologist` for how to answer and advise, and the topic skills for the key
formulas, R patterns, checks and searches of an area.


## 10. What to edit to change behaviour

| To change | Edit |
| --- | --- |
| What the pipeline's models are told | `www/pipeline/*.md` (then rerun `build/skills.R`) |
| Who the chat is, and when it replies without searching | `www/pipeline/persona.md`, `www/pipeline/chat.md` |
| What is looked up for an uploaded report | `REPORT_TOPICS` in `R/report_reader.R` |
| Start here and Methodology text | `www/start_here.md`, `www/methodology.md` (Start here speaks to a lay audience) |
| The models, endpoint, call limit | `app.R`, section 1 |
| Whether citations show to users | `SHOW_SOURCES` in `app.R` (keep `FALSE` unless Kevin asks) |
| Keyword search only, or no rerank | `RETRIEVAL_MODE <- "keyword"`, `RERANK <- FALSE` in `app.R` |
| Agent mode on or off, and its limits | `RETRIEVAL_MODE <- "agent"` or `"hybrid"`, `AGENT_MAX_SEARCHES`, `AGENT_MAX_SECONDS`, `AGENT_MAX_USD`, `AGENT_MAX_TOKENS` in `app.R` |
| What the manager is told | `www/pipeline/manager.md` |
| The topic skills' areas | `SKILL_AREAS` in `build/skills.R` |


## 11. What not to do

- Do not run anything in `build/home/`: it names home folders and home models.
- Do not copy or commit the store, its export (`data/store/mem/`), `data/build/` or any `private_*` file.
- Do not change retrieval weights, passage cutting or the store schema to fix one question; the weights
  were tuned on half of the gold questions and checked on the other half.
- Do not let a model retype formulas; they are always inserted from the catalog.
- Do not spend more than 20 calls without telling Kevin first.
- Do not change the checks on the manager's replies in `agent_validate()` (`R/agent.R`) without the smoke tests.
- Do not install a DuckDB extension or a package that is not in `tests/check_env.R`.


## 12. Troubleshooting

| Symptom | Likely cause | What to do |
| --- | --- | --- |
| `check_env.R` FAIL on packages | Package missing | Tell Kevin which; he installs them |
| `The store data/store/mem/full is missing` (or `has no meta.rds`, `is incomplete`) | The export was not written, or not deployed | `build/store.R export`, then redeploy with the export's files in `appFiles` |
| `... is not filled in` | A `<placeholder>` left in the work profile | Step 3 |
| `No key: set the variable ...` | `key_env` names an unset variable | Check `.Renviron` and `key_env` |
| Search says "Mode: keyword" | Embedding call failed, no vectors, or vectors from another model | Read the message; rerun `build/store.R` after changing `embed` |
| Every receipt table differs | Different DuckDB version | Compare the row counts; report |
| A call refused naming `json` or `effort` | Endpoint does not support it | Set it back to `"prompt"` or `NULL` |
| "Rerank failed; keeping the search order" | Worker call failed | Answers still work; check the worker id |
| 429 errors on embeddings | Rate limit | Lower `EMBED_PER_MINUTE` in `app.R`; rerun (cached) |
| PDFs left in the inbox | pdftools or poppler missing | Install them, or convert at home |
| Formulas show as raw TeX | `katex` or V8 missing | `tests/check_env.R` |
| A command makes no progress for 5 minutes | Hung call or file | Stop it, write down which file or call in `WORK_STATUS.md`, then retry |


## 13. Upgrades

**ragnar (checked 2026-12-07, ragnar 0.3.0 with duckdb 1.5.5).** Not usable as it stands: its
`ragnar_store_connect()` runs `INSTALL fts; INSTALL vss; LOAD fts; LOAD vss;`, so it downloads DuckDB
extensions at run time, which a Linux Connect server without internet and this app's no-extension rule
both forbid. A swap behind `search_library()` would need the extension files shipped with the app and
loaded from a local `extension_directory` (a rule change to agree with the server's owner), the store
rebuilt with ragnar using `embed_texts()` as its embedding function, `ragnar_retrieve()` in place of the
BM25 SQL, `nearest()` and `rrf_fuse()` with the worker rerank kept, and `tests/eval.R compare rerank`
rerun to show it is at least as good. Details in `README.md`.
