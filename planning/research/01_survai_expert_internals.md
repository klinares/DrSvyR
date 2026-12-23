# 01. SurvAI_Expert internals: a deep read for the harness brainstorm

Researcher A, 2026-12-21. Project read: `D:\repos\DrSvyR\SurvAI_Expert` (branch `survai-chat-first`, last commit `c0ffe6d`).
Read-only. No model or API was called. Catalog CSVs were parsed with Python `csv`; the export and the DuckDB store were
read with small read-only R scripts (DuckDB opened `read_only = TRUE`, no extensions). Private files (`private_*`) were
counted only.

Labels used below: **[verified]** read in code or data; **[inferred]** my reading of intent; **[not verified]** could
not check. Section 8 is analysis, not fact.

---

## 0. One-picture summary

```mermaid
flowchart LR
  subgraph HOME["Home only: build/home/"]
    A[Originals: PDFs, .qmd/.Rmd, md books] -->|convert.R: page images to worker model, cached| B[data/markdown/*.md, flat, YAML header]
    B -->|catalog.R parse: cut passages, list $$ formulas, fenced code| C[data/catalog/*.csv line ranges, no text]
    C -->|catalog.R label: Gemma 4 31B / Gemini 4 argon, cached by prompt hash| C
  end
  I[inbox/ new files] -->|build/inbox.R, home or work| B
  B & C -->|build/store.R: text sliced from markdown, dedup, BM25 tables, embeddings| D[(data/store/survai.duckdb)]
  D -->|build/store.R export| E[data/store/mem/full/ .rds + .f32]
  E -->|memory_store, loaded once per R process| APP[Shiny app]
  D -->|build/skills.R: 9 worker calls| S[.claude/skills/*/SKILL.md, Claude Code only]
  APP --> P1[1 plan: worker] --> P2[2 hybrid search: no chat call] --> P3[3 rerank: worker] --> P4[4 answer: adviser] --> P5[5 check in R]
```

---

## 1. The store

### 1.1 End to end [verified]

| Step | Script | Input | Output | Model? |
|---|---|---|---|---|
| Convert | `build/home/convert.R` (home) or `build/inbox.R` (home or work) | PDFs (each page rendered at 150 dpi and sent to a vision model, one call a page, cached in `data/build/pages/`), `.qmd/.Rmd/.R` (no model), markdown books (copied) | `data/markdown/<prefix>_<doc_type>_<stem>.md`, one flat folder, YAML header: `id, source, course, course_title, doc_type, title, original, pages, sha256, converted_by, converted_at` | yes for PDFs (home: `google/gemini-4-argon`) |
| Catalog: parse | `build/home/catalog.R parse` | markdown | `passages.csv` (line ranges, no text), `formulas.csv` (every `$$...$$` that renders in KaTeX), `code.csv` (every fenced block, R parsed for packages/functions), `furniture.csv` (repeated headers/footers, setup chunks) | no |
| Catalog: label | `build/home/catalog.R label` (or `ids`, used by the inbox) | the same | label columns of the three CSVs | yes: passages and code by `google/gemma-4-31b-it`; formula groups by `google/gemini-4-argon` until a cost reserve, the rest by Gemma (`f_model` column records which) |
| Store | `build/store.R` | `data/markdown/` + `data/catalog/` (+ `private_*` versions when present) | `data/store/survai.duckdb`; `receipt.csv` (rows + md5 per source and table) | embeddings only |
| Export | end of `build/store.R`, or `build/store.R export` | DuckDB store | `data/store/mem/full/` (or `mem/public/` with `public`) | no |

Passage cutting constants (catalog.R and inbox.R): `MIN_CHARS 800`, `MAX_CHARS 2000`, `TINY_CHARS 200`, `SLIDE_MERGE_CHARS 1800`, `FURNITURE_SHARE 0.30`.

In `build/store.R::build()`: text is sliced from the markdown by line range (furniture lines dropped); duplicate passages
(same squished text) are collapsed into `passage_aliases` (public kept before private); duplicate code into `code_aliases`;
R code blocks are repaired by rule (`repair_code()`: `unescaped`, `prompts`, `output`, `joined` across page breaks) and get
`runnable` (parses after repair) and `usable` (not output, and not unparseable R). BM25 term tables are built per field with
`FIELD_WEIGHTS <- c(heading = 0.5, description = 0.5, topic = 5, formula = 1, fn = 0, text = 0.5)`. No DuckDB extension is
ever loaded (`allow_extensions = FALSE`); the vector check uses built-in `array_cosine_similarity`.

### 1.2 DuckDB tables (survai.duckdb, full store) [verified by `information_schema`]

| Table | Rows | Columns |
|---|---|---|
| `docs` | 473 | id, source, course, doc_type, pages, characters, equations, code_blocks, problems, usd, sha256, original, markdown, title, course_title |
| `passages` | 10,214 | passage_id, doc_id, source, course, doc_type, heading_path, page_from, page_to, line_from, line_to, chars, description, tse, stage, design, kind, topic, topic_free, pages, text, text_hash |
| `passage_aliases` | 150 | alias_id, passage_id, alias_doc_id |
| `passage_tags` | 56,560 | passage_id, facet, value (long form of tse/stage/design/kind/topic) |
| `formulas` | 4,228 | formula_id, passage_id, doc_id, source, page, line_from, line_to, latex, eq_number, latex_norm, group_id, f_model, name, role, f_design, f_tse, general, symbols, condition |
| `formula_symbols` | 10,552 | formula_id, symbol, meaning |
| `code` | 5,113 | code_id, passage_id, doc_id, source, language, line_from, line_to, page, is_output, parses, packages, functions, task, code, code_raw, repair, runnable, usable |
| `code_aliases` | 292 | alias_id, code_id, alias_doc_id |
| `code_functions` | 15,234 | code_id, package, fn |
| `term_fields` | 722,716 | term, passage_id, field, tf |
| `terms` / `term_stats` / `passage_len` | 565,212 / 28,871 / 10,214 | passage BM25 index |
| `formula_terms` / `formula_term_stats` / `formula_len` | 34,684 / 2,000 / 3,671 | formula-group BM25 index |
| `code_terms` / `code_term_stats` / `code_len` | 86,778 / 10,515 / 4,202 | code BM25 index |
| `field_weights` | 6 | field, w |
| `passage_vec` / `formula_vec` / `code_vec` | 10,214 / 3,687 / 4,215 | id, vec FLOAT[1536] |
| `embed_meta` | 1 | model `openai/text-embedding-3-large`, dimensions 1536, texts 18,116, built 2026-12-07 |
| `vocabulary` | 163 | facet, value, definition |
| `furniture` | 486 | doc_id, source, kind, text, norm, pages_with, pages_total, share, lines |

Store file: 164 MB (full), 142 MB (public).

### 1.3 The in-memory export `data/store/mem/full/` (what the app reads) [verified]

23 files, about 117 MB. `MEM_COLUMNS` in `build/store.R` decides what is exported; only these columns survive.

| File | Rows | Holds |
|---|---|---|
| `docs.rds` | 473 | id, source, course, title, markdown |
| `passages.rds` | 10,214 | passage_id, doc_id, source, heading_path, pages, description, text |
| `passage_aliases.rds` | 150 | alias_id, passage_id |
| `passage_tags.rds` | 56,560 | passage_id, facet, value |
| `formulas.rds` | 4,228 | formula_id, group_id, passage_id, doc_id, source, page, line_from, name, role, f_design, general, latex, symbols, condition |
| `code.rds` | 5,113 | code_id, passage_id, doc_id, source, task, packages, functions, code, usable |
| `code_functions.rds` | 1,313 | fn (distinct names only, for the answer check) |
| `terms.rds`, `term_stats.rds`, `passage_len.rds` | | passage BM25 |
| `formula_terms.rds`, `formula_term_stats.rds`, `formula_len.rds` | | formula BM25 |
| `code_terms.rds`, `code_term_stats.rds`, `code_len.rds` | | code BM25 |
| `passage_vec.f32` + `_ids.rds` | 10,214 | 62.8 MB raw little-endian float32 |
| `formula_vec.f32` + `_ids.rds` | 3,687 | 22.7 MB |
| `code_vec.f32` + `_ids.rds` | 4,215 | 25.9 MB |
| `meta.rds` | | format 1, store "full", source, row counts, dimensions 1536, model, exported 2026-12-15 |

Not exported (so invisible to the app at run time): `passages.course`, `doc_type`, `topic_free`, `docs.course_title`,
`docs.doc_type`, `formulas.f_tse`, `f_model`, `code.language`, `runnable`, `repair`, `code_raw`, `formula_symbols`,
`vocabulary` (the app reads `data/catalog/vocabulary.csv` directly). The public export is the same shape (101 MB).

### 1.4 Catalog CSV columns [verified]

| File | Rows (public + private) | Columns |
|---|---|---|
| `manifest.csv` | 473 (one file; 7 rows point at `private_` markdown) | id, source, course, doc_type, pages, characters, equations, code_blocks, problems, usd, sha256, original, markdown |
| `passages.csv` | 8,953 + 1,411 | passage_id, doc_id, source, course, doc_type, heading_path, page_from, page_to, line_from, line_to, chars, description, tse, stage, design, kind, topic, topic_free |
| `formulas.csv` | 3,662 + 566 | formula_id, passage_id, doc_id, source, page, line_from, line_to, latex, eq_number, latex_norm, group_id, f_model, name, role, f_design, f_tse, general, symbols, condition |
| `code.csv` | 5,021 + 384 | code_id, passage_id, doc_id, source, language, line_from, line_to, page, is_output, parses, packages, functions, task |
| `furniture.csv` | 476 + 10 | doc_id, source, kind, text, norm, pages_with, pages_total, share, lines |
| `vocabulary.csv` | 163 | facet, value, definition |
| `receipt.csv` | 81 | tbl, source, rows, checksum |

Multi-valued labels are `;`-separated strings. Passage text is not in the catalog: only line ranges into the markdown.

### 1.5 Identity, sources, types, counts [verified]

- `doc_id` = `<source>/<original path without extension>`, e.g. `jpsm/applied_sampling_SURV625/lectures/Lecture5`.
- `passage_id` = `doc_id#p0001`; `formula_id` = `doc_id#f001`; `code_id` = `doc_id#c001`. Formulas also carry a
  10-hex `group_id` (same normalised LaTeX in several documents = one group; 3,687 groups).

| source | docs | private? | store passages | formulas | code (store) |
|---|---|---|---|---|---|
| jpsm (18 JPSM courses) | 434 | no | 8,227 | 3,589 | 4,253 |
| practools (Practical Tools textbook) | 1 | yes | 1,108 | 554 | 361 |
| tidysurvey (open book) | 17 | no | 341 | 46 | 450 |
| sampling (open "sampling techniques" book) | 12 | no | 102 | 26 | 30 |
| added (papers on AI in questionnaire design) | 6 | yes | 303 | 12 | 19 |
| training (IASS-WSS questionnaire design decks) | 3 | no | 133 | 1 | 0 |

doc_type: lecture 249, assignment 111, lab 74, book 29, reading 6, slides 3, textbook 1.

Courses (docs): SURV613 Machine Learning for Social Science 62; SURV615 Stat Methods & ML I 55; SURV616 Stat Methods & ML II 27;
SURV617 Applications of Statistical Modeling 23; SURV621 Fundamentals of Data Collection I 16; SURV622 Fundamentals of Data
Collection II 19; SURV625 Applied Sampling 20; SURV626 Sampling I 17; SURV632 Cognition, Communication and Survey Measurement 16;
SURV670 Survey Design Seminar 9; SURV701 Analysis of Complex Sample Survey Data 28; SURV720 TSE and Data Quality I 16; SURV721
TSE and Data Quality II 6; SURV727 Fundamentals of Computing and Data Display 46; SURV740 Fundamentals of Inference 25; SURV745
Practical Tools for Study Design and Inference 34; SURV751 Intro to ML and Big Data 5; SURV752 Intro to Data Visualization 10;
no course 39 (books, readings, decks).

Note on headline numbers: README says "about 9,000 passages, 4,700 formulas, 5,000 R code blocks". The data say 10,214 passages
(full, after dedup; 8,803 public), 4,228 formulas (3,662 public), 5,113 code rows of which 4,215 usable (3,986 usable public).
The "4,700 formulas" figure does not match the current catalog [verified mismatch].

### 1.6 Labels and the controlled vocabulary [verified]

`vocabulary.csv` is the controlled vocabulary (163 rows: facet, value, definition). Facets:

| facet | n | used on | values |
|---|---|---|---|
| `tse` | 12 | passages (`tse`, 0-2), formulas (`f_tse`, 0-2), plan `error_sources` | coverage, sampling, nonresponse, adjustment, specification, measurement, processing, analytic, selection (found data), linkage (found data), algorithmic (found data), none |
| `stage` | 13 | passages (0-2) | frame, sample design, sample selection, questionnaire, data collection, processing, weighting, imputation, estimation, variance estimation, modeling, reporting, none |
| `design` | 9 | passages (0-2), formulas (`f_design`) | SRS, systematic, stratified, cluster, multistage, PPS, two-phase, nonprobability, not design-specific |
| `kind` | 10 | passages (1-3) | definition, formula, derivation, worked example, R code, R output, table, guidance, exercise, administrative |
| `topic` | 107 | passages (1-3) | sampling frames ... MRP ... algorithmic fairness ... other |
| `role` | 12 | formulas (1) | estimator, variance, sample size, allocation, design effect, weight, test statistic, model, probability, bias, decomposition, other |

Plus free text per item: passage `description` (one sentence, at most 25 words) and `topic_free` (up to 3 noun phrases,
11,794 distinct); formula `name`, `symbols` ("sym = meaning; ..."; only symbols the text defines), `condition`, `general`
(TRUE 3,487 / FALSE 725); code `task`.

How the vocabulary is used: (a) label prompts list it and replies are validated against it (`check_reply`, `obj_problems`
in catalog.R; invalid replies retried once, then salvaged); (b) the plan's JSON schema enumerates its values
(`plan_schema()`), so the plan can only emit valid tags; (c) the topic skills' areas are lists of topic values
(`SKILL_AREAS`, checked against the vocabulary).

What does not exist: no difficulty/level column, no course-to-topic map beyond the `course` column, no "arm" label
(representation vs measurement vs found data), no learning-objective or prerequisite links, no quality score per label,
no human-validated labels. The TSE values do already group naturally into the three arms the owner wants (representation:
coverage, sampling, nonresponse, adjustment; measurement: specification, measurement, processing; found data: selection,
linkage, algorithmic; plus analytic), but that grouping is not stored anywhere [verified absence; grouping is my reading].

TSE label coverage (full store, distinct passages per value): none 7,332; measurement 1,127; nonresponse 843; sampling 319;
coverage 287; processing 188; specification 170; adjustment 158; linkage 42; selection 42; analytic 39; algorithmic 22.
Only **2,864 of 10,214 passages (28%)** carry any TSE value. Formulas `f_tse` (catalog): sampling 1,312, nonresponse 210,
adjustment 142, measurement 131, coverage 27, others under 20, none 2,477.

Passages per course and arm (distinct passages with at least one TSE value in the arm; my grouping):

| course | passages | representation | measurement | found data |
|---|---|---|---|---|
| (no course: books, readings, decks) | 1,987 | 364 | 260 | 4 |
| SURV621 | 630 | 193 | 272 | 12 |
| SURV622 | 525 | 53 | 113 | 41 |
| SURV625 | 396 | 127 | 2 | 0 |
| SURV626 | 355 | 49 | 0 | 0 |
| SURV632 | 469 | 9 | 394 | 0 |
| SURV701 | 579 | 74 | 14 | 0 |
| SURV720 | 688 | 290 | 266 | 7 |
| SURV740 | 608 | 49 | 9 | 10 |
| SURV745 | 602 | 158 | 3 | 1 |
| SURV727 | 404 | 2 | 6 | 18 |
| SURV613/615/616/617/751/752 | 2,741 | 74 | 59 | 11 |
| SURV670/721 | 230 | 24 | 25 | 0 |

Read: found data is thin (about 106 tagged passages in all), and the estimation-heavy courses (SURV625/626/701/745) are
tagged mostly by `stage`/`topic`, not by `tse` (the labelling rule says a passage about computing an estimate gets tse
"none" unless it discusses an error source).

### 1.7 Embeddings [verified]

`openai/text-embedding-3-large` at 1,536 dimensions via OpenRouter (test/haiku/public profiles); 18,116 texts: passages
(heading + description + text), formula groups (name + symbols + parent passage description), usable code (task + functions
+ code). Cached one file per text in `data/build/embed_cache/` keyed by sha256 of model id + dimensions + text (18,087 files).
At work the store must be re-embedded with the work endpoint's embedding model (about 285 requests).

### 1.8 The "label cache" [verified]

`data/build/catalog_cache/`: every label reply, one JSON file per prompt hash (`prompt_hash(system, user, model_id)`),
5,726 files. A rerun pays only for prompts not in the cache. Sibling caches: `data/build/pages/` (page conversions),
`embed_cache/`, `query_embed_cache/` (tests). None of `data/build/` is in git.

### 1.9 Public/private split [verified]

- Private = file names starting `private_` (`NOT_IN_REPO_PREFIX` in app.R, `PRIVATE_PREFIX` in build scripts) plus the
  whole `practools` source. Currently 7 documents: the Practical Tools textbook and 6 added papers on AI in questionnaire
  design. Private rows go to `data/catalog/private_*.csv`; private markdown to `data/markdown/private_*.md`; both git-ignored.
- `build/store.R public` builds `survai_public.duckdb` without them; `export_memory()` refuses a public export holding a
  private doc; `app.R` refuses to start under `public` if `store_private_docs()` is non-empty; `build/skills.R` deletes any
  skill that names a private passage id and stops.
- The full export `mem/full/` holds private text and is deployed to the internal Connect, whose access list must match.

---

## 2. The pipeline (default mode, `RETRIEVAL_MODE = "hybrid"`) [verified]

Entry points: `converse()` (chat, R/pipeline.R) calls `chat_plan()`; if the plan holds a short `reply` (greeting, off-topic,
too vague; R accepts it only if at most 600 chars and free of digits, backticks, `$=<>`, `[S`, `{{`) the turn ends at 1 call.
Otherwise `ask()`: plan, gather, answer, `ask_result()` (check, renumber, render).

| Stage | Function | Role (LLM_ROLE) | Calls | Prompt file | What happens |
|---|---|---|---|---|---|
| 1 Plan | `plan_question()` / `chat_plan()` | worker | 1 (+1 if JSON invalid) | `plan.md` (+ `chat.md`, `persona.md` in chat) | JSON: `mode` lookup/advice, `decision`, `error_sources` (tse values, max 4), `intents` (formula/code/advice/concept), `tags` (tse/stage/design max 2, topic max 3, schema-enumerated), `parts` (max 4, each with up to 3 `queries`, `formula_query`, `code_query`), `more_than_four`. `clean_plan()` drops unknown values |
| 2 Search | `gather()` -> `search_library()` | embed only | 1 embedding request | none | Per query string (weight 1) plus the raw question (`RAW_WEIGHT 3`): BM25 (`BM25_K1 1.2`, `BM25_B 0.3`, top `BM25_N 30`, weight `KEYWORD_WEIGHT 6`) and cosine (top `VEC_N 100`, weight 1), fused by RRF (`RRF_K` hybrid 10). Tags **boost, never filter** (`TAG_BOOST 0.15`, untuned). Advice adds kind boost (guidance, worked example, definition). `PER_DOC 2` passages per document. Passages 10 (lookup) / 12 (advice); formulas 6 (80% from search, rest from inside the top 5 passages, general only); code 4 only if the plan wants code or formulas |
| 3 Rerank | `rerank_ids()` | worker | 1 | `rerank.md` | Worker sees top 40 passages (600 chars each) and returns `{"best": [...]}` up to 12; its order is RRF-fused at weight 0.5 with the search order. Failure keeps the search order |
| 4 Answer | `answer_question()` | adviser | 1 | `persona.md` + `answer.md` or `advise.md` (+ `voice.md` on public) | Sources labelled S1..Sn (passages, formulas, code), passage text cut to 3,000 chars |
| 5 Check | `check_answer()`, `renumber_sources()`, `render_answer()` | none | 0 | none | See below |

Prompt files (`www/pipeline/`, 3,574 words total):
- `plan.md` (597 words): the plan schema above; queries in course words, synonyms, R function names; advice parts are angles
  of one decision, one per error source or option.
- `rerank.md` (145): judge helpfulness, prefer passages holding the formula/code asked for, return ids only.
- `manager.md` (320): agent mode search loop (section 3).
- `answer.md` (731): TSE lens for design/collection/weighting/estimation/quality questions; every factual sentence cited
  `[S1]` or prefixed "Not from the library:" (at most two); "Check:" when sources disagree; never write display equations,
  write `{{F:F1}}` tokens; after a formula, a short R example from the code sources (survey/srvyr, tidyverse, no loops,
  placeholder names defined once); about 200 words; "What to check" list at the end.
- `advise.md` (736): headings What I understand / Options / What I would do / How to do it / What to check / To sharpen this;
  each option's effect on error sources and cost; own reasoning prefixed "My assessment:"; never treat nonprobability or
  clustered samples as SRS; about 400 words.
- `persona.md` (158): expert survey methodologist with UMD and U-M training; an AI, never claims a degree or experience.
- `chat.md` (186): when the plan may write a short reply instead of searching.
- `report.md` (327): 8-section technical-report summary with page numbers, "not stated" where silent, a design call in R.
- `report_library.md` (137): section 9 "How to read this design" from library passages, cited.
- `voice.md` (237): public profile only; first person as Kevin, says it is an AI.

How formulas and code get in: the adviser never types LaTeX for a display formula; it writes `{{F:F3}}` and
`render_md()` swaps in the stored `latex` (KaTeX to MathML, server side), with a "source" link when sources are shown. R code
is written by the adviser "built from the code sources given" (it is generated text, not a stored block pasted in).

What the check verifies (`check_answer()`, no model): every `[S#]` exists among sources (`bad_cites`); every `{{F:}}` token
is a formula id given (`bad_tokens`); no display math in prose; every ```r block parses (`code_parses`); every called function
is in the library's `code_functions`, base R, the base packages or the exports of packages named in the gathered code
(`unverified`); counts of uncited prose units (`prose_units()`, with exemptions for "What to check", "My assessment:",
"Not from the library:", "Check:"); missing advice headings. Flags are shown under the answer (`flag_notes()`); uncited
sentences get a dotted underline only when `SHOW_SOURCES` is TRUE (default FALSE). The check never blocks or retries an
answer; it only annotates [verified].

Conversation memory: `context` reactive per session; `add_turn()` keeps the last `CONTEXT_TURNS = 3` exchanges, each answer
cut to `CONTEXT_ANSWER_CHARS = 1500`, prepended to the plan and answer prompts. Cleared by "New conversation". Nothing is
persisted across sessions.

Report upload (`R/report_reader.R`, not on public profile): PDF via pdftools (refuses scans under 200 chars of text) or
.docx via xml2; one adviser call if under `REPORT_MAX_CHARS = 300000`, else one per part plus one to combine. R picks up to
5 library queries by regex over the report (`REPORT_TOPICS`: cluster/PSU, strata, PPS, replicates, Taylor, raking/calibration,
nonresponse adjustment, trimming, imputation, response rate, nonprobability, dual frame, mode effects), retrieves 8 passages
(no rerank), and the final call writes section 9 from them. The summary (up to 12,000 chars) joins every later message.

Calls per question: 3 (plan, rerank, answer) in default mode; 1 for a plain reply.

---

## 3. Agent mode (`R/agent.R`) [verified]

On by profile: `work` and `haiku` set `retrieval = "agent"`; the global default `RETRIEVAL_MODE <- "hybrid"` applies to
`test` and `public`. (README and WORK_GUIDE section 1 still say "off by default and not yet evaluated"; app.R comments and
commit `a01aeb7` turned it on for work and haiku.)

The loop replaces stages 2-3 only; plan before and answer/check after are unchanged (`agent_gather()` returns what
`gather()` returns).

- Protocol: no native tool calling ("the work endpoint has no tool calling"). Each manager turn is a plain chat call
  (kind `manager`, role `manager`, `LLM_MAX_TOKENS manager = 4000`) whose reply must be one JSON object:
  `{"action":"search","kind":"passages"|"formulas"|"code","query":"..."}` or `{"action":"answer"}` (`AGENT_SCHEMA`, sent as
  `response_format` when the profile allows).
- `agent_validate()`: rejects non-JSON, array fields, unknown action/kind, empty or over 200-char query, a repeated search
  (`agent_key()` normalises case and punctuation), or "answer" before any search. One retry with a fixed sentence from
  `AGENT_PROBLEMS`; a second bad reply ends the loop (`invalid_reply`).
- Each search: `search_library()` for that kind only, the manager's query as its own question (the plan's question is not
  added), plan tags as boosts; `AGENT_K` passages 6 / formulas 4 / code 3; passages searches are reranked when `RERANK`.
- What the manager sees (`agent_user()`): question, plan mode/decision/parts, searches left, then every search so far as
  numbered one-line extracts (300 chars) between `=== BEGIN RESULTS <random 20-char token> ===` markers; marker-like lines
  dropped (`AGENT_MARKER_RX`). Prompt-injection defence: the reply can only cause another library search.
- Stops (`AGENT_STOP`): answered, max_searches (`AGENT_MAX_SEARCHES 4`), max_seconds (`AGENT_MAX_SECONDS 120`, each call's
  timeout = time left, min 5 s, `ellmer_max_tries = 1`), max_usd (`AGENT_MAX_USD 0.10`, inert when prices are NA as at
  work), max_tokens (`AGENT_MAX_TOKENS 60000` manager tokens; the working cost limit at work), invalid_reply,
  manager_failed, search_failed, nothing_gathered (falls back to the usual `gather()`).
- Implemented as recursion (`agent_loop()` calls itself), not a while loop, to satisfy rule 1.
- Calls: at most 14 (`agent_max_calls() = 2 + 4 * (2 + RERANK)`); the UI pre-checks limits against 14 and counts the real
  number after.

`manager/agent_harness_plan.md` (2026-12-19, "not built"): one service, two front doors: the Shiny app for people, an MCP
endpoint on Connect for agents (plumber2 answering `initialize`, `tools/list`, `tools/call`, or a Python MCP server in front
of an R REST API; "check that it does" serve HTTP). Deterministic, no-model tools: `search_library(query, kind, k)`,
`get_passage(id, around)`, `get_formula(group_id)`, `get_code(id)`, `check_answer(text, source_ids)`, later
`find_concepts(text)` with a concept graph; optional paid tools `ask(question)` and `read_report(file)`. The app's agent mode
would become a tool-calling loop over the same tool layer, with per-question limits, a trace per question (each tool call,
arguments, results, tokens), versioned prompts, and a gate (`tests/models.R` + `tests/plain.csv`) before any model or prompt
change ships. Order: model test, tool layer as plain R functions, MCP read-only at work, agent mode on the tools with traces,
concept graph and generated questions.

`manager/agentic_search_prompt.md`: the brief that produced phases A0-A4, with an Opus adviser / Sonnet worker team
pattern, the problem (work Connect cannot install duckdb; work endpoint has no tool calling), and the phase plan.

Phase reports:

| Phase | Concluded |
|---|---|
| A0 baseline | Parity reference: 1,878 result lists. Question-only retrieval, full store: keyword hit@5 0.816 / MRR 0.710; hybrid 0.835 / 0.723. Public: keyword 0.777 / 0.682; hybrid 0.806 / 0.686. 18,116 vectors = 106 MB disk, 212 MB in memory as doubles |
| A1 memory store | App runs with neither duckdb nor DBI. Parity: 934/939 (full) and 935/939 (public) lists identical; all differences are adjacent swaps with DuckDB score gaps under 1e-6 (float32 vs float64). No `search_library()` result changed. Memory about 540 MB (full) / 490 MB (public) per process; app start 5.5 / 2.5 s; store load 1.8 / 1.5 s; typical search 0.14 s |
| A2 agent mode | Built with recorded replies only; 192 smoke checks pass, including an injected-instruction document. "Whether agent mode gives better answers is not known" |
| A3 reranker ($2.28, 84 questions) | Sonnet 5.5 hit@5 0.917, MRR 0.746; Gemma 4 31B 0.869 / 0.699; Gemma 4 26B 0.869 / 0.706; no rerank 0.833 / 0.721. Gemma fails the "holds up" rule but is "good enough to start with" in default mode. Equation questions are where Gemma loses (hit@5 0.733 vs 0.833). Agent vs default comparison not run |
| A4 deploy notes | Deploy list = app.R, R/, www/, vocabulary.csv, mem/full (117 MB). Max connections per process = 1; Max processes sized to memory, allow 1 GB each. Agent mode vs default to be run at work (`tests/eval.R modes 40`, about 480 calls in two windows) |

Agent-mode model comparison (`tests/model_compare.md`, 2026-12-19, live, $10.30, 24 gold questions x 2 wordings, each model
running plan + manager + rerank + answer alone, judged by Sonnet 5.5):

| Model | Correct, course words | Correct, plain words | Source found | Median s | Searches | USD/question |
|---|---|---|---|---|---|---|
| Claude Sonnet 5.5 (baseline) | 92% | 100% | 65% | 22 | 1.9 | 0.0849 |
| Claude Haiku 5.5 | 96% | 92% | 65% | 24 | 2.3 | 0.0056 |
| Gemma 4 31B | 88% | 62% | 60% | 18 | 1.8 | 0.0050 |
| Gemma 4 26B-A4B | 79% | 42% | 67% | 9 | 1.8 | 0.0013 |
| Gemma 4 12B (local 4-bit) | 83% | 50% | 62% | 86 | 1.5 | 0 |
| Gemma 4 E4B (local) | 67% | 25% | 58% | 23 | 1.7 | 0 |
| Gemma 4 E2B (local) | 62% | 17% | 60% | 13 | 1.9 | 0 |

All had 100% valid citations and 0 failures. The report warns: differences under about 15 points may be chance; the judge
is the baseline model.

Never evaluated: agent mode against the default search on the same questions (`tests/eval.R modes`, `tests/mode_compare.md`
does not exist); advice cases in agent mode; the chat's short replies; the persona (written after the last graded run;
WORK_GUIDE says rerun step 8); anything with the work endpoint, work embedding model, Linux or Posit Connect; real answer
latency and memory at work; mixed-role setups (Gemma worker + Sonnet manager + Opus adviser) as a combination; prompt
injection with a live model.

---

## 4. The skills bank [verified]

`build/skills.R` (run from SurvAI_Expert/, sources `app.R`, opens the DuckDB store too) writes `.claude/skills/<name>/SKILL.md`:

- Inputs: the public catalog only (manifest rows whose markdown is not `private_`), `vocabulary.csv` topic definitions,
  formulas from DuckDB, code via keyword `search_library()`, the templates `build/skills/survey-library.md` and
  `build/skills/survey-methodologist.md`, and `www/pipeline/answer.md` + `advise.md` (inserted verbatim; confirmed identical
  to the current files).
- A topic skill holds: frontmatter (name, description listing its topics); "When to use" (vocabulary definitions of its
  topics); "Key formulas" (up to `SKILL_FORMULAS = 6` formula groups that are general, role not "other", named, with symbols,
  found in at least `SKILL_MIN_DOCS = 2` public documents, and render in KaTeX), each with stored LaTeX, symbols, source
  passage id, document count, and an "R pattern" (first public, runnable R block under 14 lines a keyword search of the
  formula name finds, with its passage id); "Checks a methodologist makes" (one worker call per area over 30 public guidance
  passages; 6-8 checks, each kept only if it cites a passage id that was given); "Search for more" (`build/ask.R search`
  commands). Capped at 149 lines.
- Grounding: every formula, R pattern and check carries a passage id in brackets
  (e.g. `[jpsm/complex_sample_data_SURV701/assignments/hw2_surv701_Linares#p0003]`), so Claude Code can follow it with
  `build/ask.R search`. A leak check deletes any skill naming a private id.
- Cost: 9 worker calls. Sizes: 59-173 lines, 3.1-9.9 KB each, 1,478 lines in all. Last generated 2026-12-08.

| Skill | Lines | Scope |
|---|---|---|
| survey-library | 59 | How to search the library from a shell (`build/ask.R search` no chat call; `ask` 3 calls) and cite passage ids. Counts: 466 public docs, 8,803 passages, 3,662 formulas, 3,986 usable R blocks |
| survey-methodologist | 173 | The adviser's answer and advice rules (answer.md + advise.md) adapted for Claude Code (cite ids, write LaTeX in `$$`) |
| sampling-design | 122 | frames, coverage, SRS, systematic, stratification, allocation, cluster, multistage, PPS, two-phase, area, multiple frames, nonprobability, rare populations, panels |
| sample-size-and-design-effects | 148 | sample size, design effect, ICC, cost models, survey management |
| estimation-and-variance | 135 | HT, ratio, GREG, domains, means/totals/proportions, CIs, quantiles, Taylor, replication, fpc, df, variance components |
| weighting-and-calibration | 132 | base weights, nonresponse adjustment, propensity, poststratification, raking, calibration, trimming |
| nonresponse-and-missing-data | 127 | imputation, MI, item nonresponse, mechanisms, response rates, nonresponse bias, adaptive design, paradata, incentives, contact |
| measurement-and-questionnaire-design | 126 | interviewer and mode effects, web/phone/F2F, wording, scales, cognition, satisficing, social desirability, context effects, pretesting, reliability, validity, measurement error and latent models |
| total-survey-error-and-data-quality | 122 | TSE, MSE, data quality, coding/editing, record linkage, admin data, found/big data, scraping/APIs, privacy |
| modelling-survey-data | 129 | survey-weighted regression, linear/logistic/GLM, multilevel, GEE, survival, categorical, SAE, MRP, Bayesian |
| causal-inference-and-machine-learning | 126 | causal inference, experiments, CV, trees/ensembles, regularization, clustering, neural nets, text, metrics, interpretable ML, fairness, dimension reduction |

Run-time use: **Claude Code only.** No file in `app.R`, `R/` or `www/` reads `.claude/` or any SKILL.md [verified by search].
The app uses `www/pipeline/*.md` directly; the skills are a derived, Claude-Code-facing copy of the same rules plus
curated formula/code/check extracts.

Staleness notes: the survey-methodologist SKILL.md and the header of `build/skills.R` say the rules come from
`www/reflexes/answer.md`; that folder does not exist (the code reads `PIPELINE_DIR = "www/pipeline"`). `persona.md`,
`chat.md` and `manager.md` are not in any skill.

---

## 5. Model profiles (`MODEL_PROFILES` in app.R) [verified]

Selected by env var `SURVAI_PROFILE`; unset: `work` once its `base_url` is filled in, else `test`. A profile's optional
`retrieval` overrides `RETRIEVAL_MODE`; `server_key = TRUE` uses the server's key; `api_args` adds body fields to pipeline
calls. Each chat role: `id`, `effort` (NULL sends nothing), `json` ("response_format" = schema enforced by endpoint, or
"prompt" = asked in words, parsed in R, asked once more), `price` c(input, output) USD per million. Embed role: `id`,
`dimensions`, `batch` 64, `max_chars` 24000, `price`.

| Profile | base_url | key_env | retrieval | worker | adviser | manager | embed |
|---|---|---|---|---|---|---|---|
| work | `<work base url...>` (placeholder) | SURVAI_WORK_API_KEY | agent | `<Gemma 4 id>`, json prompt, price NA | `<Opus 5 id>`, prompt, NA | `<Sonnet 5.5 id>`, prompt, NA | `<embedding model id>`, dims NA |
| test | openrouter.ai/api/v1 | OPENROUTER_API_KEY | (hybrid) | `anthropic/claude-sonnet-5.5`, response_format, 2/10 | same | same | `openai/text-embedding-3-large`, 1536, 0.13 |
| haiku | openrouter | OPENROUTER_API_KEY, `server_key = TRUE` | agent | `anthropic/claude-haiku-5.5`, response_format, 0.1/0.5 | same | same | same embed |
| public | openrouter, `api_args = list(provider = list(require_parameters = TRUE))` | OPENROUTER_API_KEY (server key, since PUBLIC) | (hybrid) | `meta-llama/llama-4-maverick`, response_format, 0.35/1 | same | same | same embed |

Kinds of call to roles (`LLM_ROLE`): plan, rerank, convert, label, skill -> worker; answer, judge, report -> adviser;
manager -> manager. `LLM_MAX_TOKENS`: plan 4000, rerank 4000, answer 16000, judge 6000, report 32000, convert 8000,
label 8000, skill 8000, manager 4000. `LLM_TIMEOUT_S 600`.

Call caps: `CALLS_PER_WINDOW` NA (at work: 300) per session in `CALLS_WINDOW_HOURS = 4`; `CALLS_PER_DAY` NA. Public:
30 per session window, 600 per day (counted in a file under `dirname(tempdir())`, shared by the app's processes on one
machine). `PASSWORD_REQUIRED` for server-key non-public copies (haiku): `SURVAI_PASSWORD`. `EMBED_PER_MINUTE 600`.

Keys: never in files; `key_env` names a variable; in the app a key pasted on Start here lives in `.app_keys` per session
token (shared `R/llm.R`), or the server's env var when `SERVER_KEY`; errors are scrubbed (`gsub(key, "[key]")`); the
conversation download removes the key. Anthropic keys (`sk-ant-`) are refused because embeddings need an OpenAI-compatible
endpoint.

All chat calls go through `ellmer::chat_openai_compatible()` (ellmer 0.4.2+, args checked at start-up); embeddings through
`httr2` (ellmer 0.4.2 has no embedding function).

---

## 6. Evals [verified]

| Test set | Rows | Columns | Use |
|---|---|---|---|
| `tests/gold.csv` | 108 (103 used: 3 unmapped R scripts, 2 non-questions) | id, origin, doc_type, course, kind (concept 43, equation 35, code 30), item_id, gold_latex, question, ref_answer, doc_id | Retrieval (is the source document found, rank) and answers (judge). Tuning half / held-out half by seed 20261115. Most from SURV625/615 (10 each), SURV740/701 (9) |
| `tests/advice.csv` | 12 | id, scenario, must (pipe-separated points), must_not | Advice: points raised and forbidden advice, graded by a judge |
| `tests/plain.csv` | 24 | id, plain | The same gold questions reworded in plain language (agent-mode model test) |
| `tests/parity_*.csv/.f32`, `reference.R` | 1,878 lists, 103 x 1,536 vectors | | DuckDB vs memory parity; request-assembly reference for smoke |

`tests/eval.R` modes: `compare [rerank]` (keyword / vector / hybrid / hybrid+rerank, hit@1/5/10, MRR over the first 50,
pass rule), `rerankers [n]`, `modes [n]` (default vs agent, never run), `answers` (plan, retrieve, answer, no-model checks,
judge), `advice`. Grading: an LLM judge (`JUDGE_SYSTEM`) given the question, answer, sources and two passages of the gold
document returns verdict correct / partly correct / incorrect, count of unsupported claims, `wrongly_said_missing`, reason.
Advice judge counts `must` points covered and `must_not` violations. The judge is the adviser role (same model as the answer
in the home runs).

Latest results:

| Report | Date, model | Key numbers |
|---|---|---|
| `retrieval_compare.md` | 2026-12-08, test profile (rerank by `qwen/qwen4-35b-a3b`) | hit@5: keyword 0.816, vector 0.728, hybrid 0.835, hybrid+rerank 0.883; MRR 0.710 / 0.593 / 0.723 / 0.786. Equation MRR 0.644 -> 0.641: pass rule "Did not pass" |
| `eval_report.md` (= `_home`) | 2026-11-27, Sonnet 5.5 | 40 answered: 39 correct, 1 incorrect (PS subclassification weights); planned hit@10 0.90; equation questions 23/34 found a gold formula; 91 unsupported claims across 40; 180 calls, $2.33; median plan 2.5 s, search 0.2 s, answer 6.5 s |
| `eval_report_test.md` | 2026-12-08, qwen4-35b-a3b | 38/40 correct, 2 partly; formula tokens valid in 90% of answers; 280 calls, $0.19 |
| `advice_report.md` | 2026-11-27, Sonnet 5.5 | 11/12 pass; 41/47 points (87%); 0 wrong advice; 2 method misstatements; 36 calls, $0.76 |
| `reranker_compare.md` | 2026-12-15 | see A3 above |
| `model_compare.md` | 2026-12-19 | see section 3 |

Methodology page claims (98% correct, 90% hit@10, 11 of 12 advice) come from the 2026-11-27 runs, before the persona, the
chat front end, the memory store and agent mode.

---

## 7. Constraints that bind a multi-agent expansion [verified unless marked]

1. **No `for`/`while`** (root CLAUDE.md rule 1): loops are purrr or recursion (agent.R uses recursion).
2. **R/ files hold only definitions and constants; no two files may define the same name**; R/ is sourced flat,
   alphabetically, into globalenv (rule 2). Many agents in many files means a naming discipline.
3. **No parallelism**: no future, furrr, parallel, mirai (rule 3). The one exception is QuestionR's concurrent HTTP
   requests inside one R process. ExtendedTask is not used because it needs mirai. So a question **blocks its R process**;
   Connect must use Max connections per process = 1 and Max processes sized to memory.
4. **No package scaffolding** (rule 4): no DESCRIPTION/NAMESPACE/`system.file()`. WORK_GUIDE: no package beyond
   `tests/check_env.R`'s list (app: shiny, bslib, dplyr, purrr, stringr, tibble, tidyr, commonmark, ellmer, htmltools, httr2,
   jsonlite, katex, V8, rlang, xml2, shinychat, S7; build adds readr, tidyverse, DBI, duckdb, digest). Adding btw or commons
   would need that list changed and agreed [inferred: neither appears anywhere in SurvAI_Expert today, verified by search].
5. **Shared-file contract**: `R/shell.R`, `R/llm.R`, `www/drsvyr.css`, `tests/contract.R` are byte-identical to `template/`;
   change them in `template/` first. Shared `llm.R` still describes "Claude Sonnet 5.5 is the only model".
6. **Assets only in `www/` or `data/`**; no `addResourcePath()` (rule 5).
7. **Do not change statistical behaviour** without being asked (rule 6); WORK_GUIDE: do not retune retrieval weights,
   passage cutting or the store schema for one question; formulas are never retyped by a model.
8. **One OpenAI-compatible endpoint, ellmer only**, no other client or provider; **no native tool calling at work**, so any
   agent protocol must be JSON-in-prompt validated in R.
9. **Call budget at work: 300 chat calls per 4 hours**; tell Kevin before any step over 20 calls; embedding requests treated
   as counting until he says otherwise. Agent mode already costs up to 14 per question.
10. **No DuckDB at run time on Connect, no DuckDB extensions anywhere** (`allow_extensions = FALSE`); ragnar was rejected
    for this reason (it installs fts/vss).
11. **Memory**: about 540 MB per R process with the full export (490 MB public); allow 1 GB until measured on Connect.
12. **Cost caps**: `AGENT_MAX_USD` is inert at work (prices NA); `AGENT_MAX_TOKENS` is the real cap there.
13. **Privacy**: private text in `mem/full/`; the deployed app's access list must be limited; nothing `private_` committed.
14. **No paid tests at home** (owner memory); paid evals run at work (WORK_GUIDE 8b).

---

## 8. Extension points and risks (ANALYSIS, my own reading)

### 8.1 Where a router -> specialist -> worker -> reviewer hierarchy plugs in

```mermaid
flowchart TB
  Q[question] --> R["ROUTER = plan stage (exists): plan_question() already returns mode, error_sources (tse), tags, parts"]
  R -->|error_sources / tags map to arms| F1[Faculty: Representation]
  R --> F2[Faculty: Measurement]
  R --> F3[Faculty: Found data]
  F1 --> PD1["Postdocs: coverage / sampling / nonresponse / adjustment = agent_gather() with a scoped search + own manager prompt"]
  PD1 --> W["Doctoral students = deterministic tools: search_library(kind), formula lookup, code lookup, later R execution"]
  W --> PD1
  PD1 --> F1
  F1 --> ADV["Adviser answer (exists): answer_question()"]
  ADV --> REV["Reviewer: check_answer() exists (deterministic); add a model reviewer pass here"]
```

Least-disruption seams, in order:

1. **Router = the existing plan.** `plan_question()` already emits `error_sources` constrained to the TSE vocabulary, plus
   `mode`, `parts`, `tags`. A faculty router is a deterministic map from those values to arms, no new call needed.
2. **Postdoc = a parameterised `agent_gather()`.** It already takes `plan`, has a system prompt file (`manager.md`), a
   validated JSON protocol, budgets, and returns the `gather()` shape, so the answer and check are untouched. A postdoc is
   the same loop with (a) its own prompt `www/pipeline/<postdoc>.md`, (b) a scope filter on searches, (c) its own budget.
   Merging several postdocs' gatherings reuses `agent_merged()` / `gathered_from()`.
3. **Search scoping needs one new argument.** `search_library()` and `mem_passages()` treat tags as boosts only. A hard
   `filter = list(tse = ..., course = ...)` argument applied to `con$t$passage_tags` (memory) and the SQL twin would scope
   an agent to an arm or error source; `tests/parity.R` must then be extended.
4. **Roles.** `LLM_ROLE` / `LLM_MAX_TOKENS` map kinds to profile roles; new kinds (faculty, postdoc, reviewer) and new roles
   in `MODEL_PROFILES` slot in the same way `manager` was added in A2.
5. **Reviewer.** `ask_result()` is the single place after the answer; a model reviewer (e.g. a faculty pass that reads the
   answer plus `check_answer()` flags and either accepts or asks for one revision) fits there. Today the check only
   annotates; it never sends an answer back.
6. **Tool layer.** `agent_harness_plan.md`'s deterministic tools (`search_library`, `get_passage`, `get_formula`,
   `get_code`, `check_answer`) are the natural "doctoral student skills" shared by the app and Claude Code (MCP).
7. **Traces.** `retrieval$agent` already records searches, stops, tokens; extending it to a per-agent trace is the
   supervision record "every agent reports upward" needs.

### 8.2 What the store would need for agents scoped by arm or error source

- An **arm mapping**: e.g. a `vocabulary` column `arm` on `tse` rows (representation / measurement / found data /
  analytic / none), or a new facet. Cheap, no relabelling.
- **Export the missing columns**: `passages.course`, `doc_type`; `docs.course_title`; `formulas.f_tse` (currently dropped
  by `MEM_COLUMNS`, so a formula cannot be scoped by error source at run time); `code.language`, `runnable`.
- **Better TSE recall**: 72% of passages are tse "none"; estimation and variance material is labelled by stage/topic. An
  agent scoped strictly by `tse` would miss most of SURV625/626/701/745. A scope should be defined over
  tse OR stage OR topic (e.g. the sampling postdoc owns tse sampling + stages sample design/selection/variance estimation +
  the sampling topics), stored as an explicit table `agent_scope(agent, facet, value)`.
- **Course-to-agent ownership**: an `agent_courses(agent, course)` table would ground "faculty" in real courses (e.g.
  measurement: SURV632, SURV621; representation: SURV625/626/745/701; found data: SURV622/727).
- **Label provenance and quality**: which model labelled each passage (only formulas have `f_model`), and a small
  human-checked sample per arm to measure label accuracy before agents depend on it.
- **Skills as data**: the topic skills could be a store table (area, topic list, formula group ids, code ids, checks with
  passage ids) so the app and the agents read the same skill definitions instead of Claude-only SKILL.md files.

### 8.3 What SurvAI_EstimatoR could reuse, and what is missing

Reusable:
- **Formulas**: 3,487 general formulas with `role` (estimator 700, variance 810, design effect 150, weight 150, sample size
  170, allocation 54) and `f_design`, with symbols and conditions: a ready index of "which estimator for which design",
  shown verbatim with `{{F:}}` rendering.
- **R code**: 4,061 usable R blocks that parse; survey-package calls are present (functions named in code:
  svydesign 73 blocks, svymean 73, svytotal 59, survey_mean 56, as_survey_design 30, svyglm 25, svyby 23, as_survey_rep 19,
  calibrate 16, PracTools BW2stageSRS 13, strAlloc 10, nProp 9, nCont 9, postStratify 9, pclass 7, svrepdesign 5,
  clusOpt2 5, svyquantile 4, trimWeights 2, svyratio 2, deffK 2).
- **Passages** for explaining results and choosing methods; the report reader's design extraction (section 7 of
  `report.md` writes a design call from a technical report).
- **The check**: `check_answer()` (parse, known functions) is a first gate for generated code.

Missing for a tool that RUNS estimates:
- "runnable" means **parses**, not **executes**: no block has been run; many depend on course datasets, earlier chunks or
  `library()` setup that sits in `furniture` (setup chunks are removed from passages).
- No datasets in the store, no link from a code block to the data it needs, no expected outputs, no tests.
- No mapping formula group -> R function -> argument (e.g. "HT total variance under PPS with replacement" -> `svytotal` on a
  `svydesign(ids, probs)`), which an estimation agent needs to be trustworthy.
- No execution sandbox; the app is told it "does not see or run your data". Running user data inside the Shiny process
  under the no-parallelism rule means estimation blocks the process too.
- Rule 6 (do not change statistical behaviour) and the "never retype formulas" principle suggest EstimatoR should call
  curated, tested R functions (survey/srvyr/PracTools), not execute scraped blocks [inferred].

Shared store or not: the export format (`memory_store(dir)`) is self-contained and could be loaded by a second app, but
each app is its own Connect content with its own R processes, so each pays about 500 MB per process [inferred from A1
figures]. One app with two tabs shares one load per process.

### 8.4 Biggest risks I see

1. **Blocking and budget multiply.** One question already blocks a process for up to about 2-3 minutes in agent mode and
   makes up to 14 calls; three faculty x N postdocs could reach dozens of calls per question against 300 per 4 hours, with
   no parallelism allowed. Budgets must be hierarchical (a question budget split across agents).
2. **No tool calling at work.** Every agent must use the JSON-in-prompt protocol with R validation; btw/ellmer tool
   features that assume native tool calling may not work on the work endpoint [inferred; btw/commons not examined here].
3. **Labels are model-made and unvalidated**, and tags only boost (`TAG_BOOST` untuned, gold carries no tags). Scoping
   agents by labels turns soft signals into hard walls.
4. **Thin found-data arm** (about 106 tse-tagged passages, mostly SURV622/727) versus a measurement arm dominated by SURV632.
5. **Evaluation is thin for a hierarchy**: 24-40 questions, the judge is the baseline model, agent vs default never run,
   advice never run in agent mode, no per-arm gold set.
6. **Drift in documentation**: README/WORK_GUIDE say agent mode is off; work and haiku profiles turn it on. Methodology says
   3 calls. Skills reference `www/reflexes/`. A2 report names `R/fields_survai.R`, which does not exist. A larger harness
   needs one source of truth.
7. **Private text in agents' context**: every additional model call sends private passages to the provider (already noted
   for the haiku profile in WORK_GUIDE).
8. **Global-namespace code**: R/ sourced flat into globalenv with no duplicate names; a dozen agent files risk collisions
   and make testing harder; per-agent behaviour is better as data (prompt files + scope tables) than as code.

---

## 9. Mentions of EstimatoR, other tools, or a harness [verified by search over DrSvyR `*.md`, `*.R`, `*.csv`]

- "EstimatoR", "SurvAI_Estim", "estimator tool", "sister tool", "future tool": **no mention anywhere in DrSvyR**.
- "harness": only `SurvAI_Expert/manager/agent_harness_plan.md` ("The harness inside the app", section 3 above) and an
  unrelated chaRt test string.
- Related future-facing ideas in the project: the MCP service plan (agent_harness_plan.md); a concept graph and generated
  questions for plain-language retrieval; a separate rerank role (A3 "Open"); `tests/eval.R modes` to decide agent mode at
  work. Sister apps in the repo (svysegment, QuestionR, chaRt, template) share the engine but not the store.

---

## Facts I am sure of / Inferences / Not verified

**Sure (read in code or data):**
- Store: 473 docs (466 public), 10,214 passages, 4,228 formulas in 3,687 groups, 5,113 code rows (4,215 usable, 4,061
  runnable R), 18,116 vectors of `text-embedding-3-large` at 1,536 dims; export 23 files about 117 MB; ~540 MB per process.
- Controlled vocabulary of 163 values over 6 facets; 12 TSE values already include three "(found data)" sources; tags boost
  and never filter; only 28% of passages carry a TSE value; no arm, difficulty or human-validated labels exist.
- The export drops course/doc_type on passages and f_tse on formulas.
- Pipeline: plan (worker), hybrid search (no chat call), rerank (worker), answer (adviser), check in R; 3 calls; memory of 3
  turns; report reader with library section 9.
- Agent mode: JSON loop validated by `agent_validate()`, 4 searches / 120 s / $0.10 / 60k tokens, up to 14 calls; on for
  work and haiku profiles; never compared with the default mode.
- Skills bank: 11 SKILL.md files, Claude Code only, generated from the public catalog with passage-id citations.
- No mention of EstimatoR anywhere.

**Inferences:**
- The natural router is the existing plan's `error_sources`; postdocs are parameterised `agent_gather()` loops.
- EstimatoR should run curated, tested functions rather than scraped course blocks.
- Two separate Connect apps sharing the export would each load it (about 500 MB per process each).
- btw/commons would need to be added to the approved package list; neither is used today.

**Not verified:**
- Anything at work: endpoint, model ids, tool-calling support, embedding model, Linux/Connect memory and latency.
- Accuracy of the model-made labels (no human check found).
- Whether any R code block executes successfully (only parsing was checked by the build).
- The content of `private_*` files beyond counts and topic (a practical sampling/weighting textbook; papers on AI in
  questionnaire design).
