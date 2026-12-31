# The knowledge store

<img src="../images/store.png" alt="The knowledge store: passages, formulas and code" width="100%">

The survey methodology library that the DrSvyR tools read: passages from course materials, books and
added readings, with keyword and vector search, parent sections and a theme tree. This folder is not
an app.

## What the store is for

It serves three purposes, and a document is added once to serve all three (Kevin, 31 December 2026):

1. **Knowledge share.** An analyst asks about a topic and reads what the library holds on it.
2. **The engine for Surv_ExpeRt.** Its answers, formulas and code come from searches of this store.
3. **Building agent skills.** The written skills the tools' assistants follow are drafted from the
   store's documents, and name the documents they were drafted from.

So a tool keeps no private copy of a source document: the document goes into the store, and the tool's
skills cite it there.

## Rebuild

From inside `store/`. No model is called and no key is read.

```
Rscript --no-init-file build/make.R      # the store the tools read: export/, checked, and whether export_e5/ still matches it
Rscript --no-init-file build/library_store.R all   # and once with slice: the ragnar trial stores two tests read
Rscript --no-init-file tests/run_all.R   # every test, then the numbers below; a test whose store is not there is skipped and said so
```

`build/make.R` runs `build/build_store.R` (which reads `markdown/` by marker and stops when a text no
longer has the hash that `catalog/` records), then the checks of that build, then says whether
`export_e5/full` (the same tables with e5-large-v2 vectors) is still current. When it is not, it
prints the commands that make the vectors again on this machine; it does not run them.
Surv_AI reads a copy of `export_e5/full`, made by `tools/SurvAI/build/copy_store.R`.

`build/build.R` and `build/extend.R` hold the build's functions and run nothing on their own.
The first store and its sources were removed on 30 December 2026 (git history holds them).
`catalog/provenance.csv` says where each document came from, and `tests/baseline_keyword_first_store.csv` keeps the
first store's scores, which the tests hold the present store to (hit@1, hit@5 and hit@10 no lower).
[`BUILD.md`](BUILD.md) is the same build written as step-by-step instructions for Claude Code on another
machine.
After a change that should move the numbers, `Rscript --no-init-file tests/eval_sections.R` rewrites
`tests/eval_sections.csv` and the numbers block below.

## Folders

| Folder | Holds | In git |
|---|---|---|
| `markdown/`, `catalog/` | the sources the tools' store is built from: every page checked, short ids, markers and hashes | yes |
| `cache/build/` | the caches of the conversion, labelling and embedding runs that made the sources and vectors | no |
| `themes/` | theme tree, aliases, the map from design facts to themes and search phrases | yes |
| `build/` | `make.R` (the one command) and the build scripts it runs | yes |
| `R/` | search, support score, retrieval log (functions only) | yes |
| `export/`, `export_e5/` | what `build/make.R` writes and the same with vectors; the tools read `export_e5/full` | no |
| `library/`, `library_app/`, `skills/` | the trial of the same library as a ragnar store, its lookup tools, a chat page and the skill it loads through btw | scripts yes, stores no |
| `tests/` | tests, gold questions, evaluation | yes |

## How a tool reads it

From inside `store/`:

```r
library(dplyr); library(purrr); library(stringr); library(tibble)
walk(file.path("R", c("retrieve.R", "memory.R", "embed.R", "design_facts.R", "support.R",
                      "search_log.R", "library_search.R")), source)
store <- memory_store("export/full")   # export_e5/full for the same with vectors
found <- library_search(store, "Do I need the finite population correction?",
                        facts = list(fpc = "yes"), k = 6L, log_dir = "logs")
citation(found[1, ])
```

A tool elsewhere passes its own path to `memory_store()` and, when it gives facts,
`design_map = read_design_facts("<store>/themes/design_facts.csv")`.

- Each row is a section (`unit = "passage"` for passages) with its text, score and `support`.
- Where `show_text` is FALSE (books and textbooks), the text is for the agent. A user sees only the
  reference, from `citation()`.
- `library_search()` uses the tags and phrases of the design facts by default
  (`use = c("tags", "phrases")`). That default was set in the design, not chosen from the evaluation.
  `use = character()` searches with the question alone.
- The log holds the question, ids and scores, never passage text. Pass `clean` if a question could
  hold data.

## Measured

Keyword search only, scored by R.

- **Baseline.** In the first table, `baseline` is the first store, now retired, as scored when it was
  there (`tests/baseline_keyword_first_store.csv`); `export/full` is the present store, without vectors.
- **Variants.** `tags` adds the theme tags of the design facts, `phrases` adds their search phrases,
  `both` adds both. Part A is formula questions, labelled by R; part B is written questions.
- **Comparison.** Only part B questions with at least one design fact. Better and worse count questions
  whose first right section ranks higher or lower than with the question alone; p is the two-sided exact
  sign test. A comparison this small cannot detect a moderate gain, so no variant is switched on by
  default because of it. With fewer than six discordant pairs the test cannot reach p < 0.05 at all.
- **Splits.** Nothing was chosen on 'test'.
- **AUC interval.** 95% percentile bootstrap over questions, resampled within the answerable and the
  unanswerable group, 2000 draws, fixed seed. Part B alone is the fairer figure: part A questions were
  written from the documents that answer them.
- **Support score.** The idf share of the question's words found in the best single passage. It counts
  words; it cannot tell that a passage answers the question.

What the table below says today, plainly: written questions (part B) reach a right section far less
often than formula questions (part A), and on part B the support score separates answerable from
unanswerable questions no better than chance can explain (the AUC interval includes 0.5). Do not gate
an answer on it.

<!-- numbers:start (written by tests/eval_sections.R; do not edit by hand) -->

Store: 473 documents, 10214 passages, 3988 sections, 41 themes.

**Right document found** (keyword search, `tests/gold.csv`):

| questions | store | n | hit@1 | hit@5 | hit@10 | MRR |
|---|---|---|---|---|---|---|
| all | baseline | 103 | 0.6019 | 0.8155 | 0.932 | 0.7097 |
| all | export/full | 103 | 0.6019 | 0.8155 | 0.932 | 0.7096 |
| code | baseline | 27 | 0.6296 | 0.8519 | 0.9259 | 0.7311 |
| code | export/full | 27 | 0.6296 | 0.8519 | 0.9259 | 0.7311 |
| concept | baseline | 41 | 0.6341 | 0.8537 | 0.9512 | 0.7513 |
| concept | export/full | 41 | 0.6341 | 0.8537 | 0.9512 | 0.7513 |
| equation | baseline | 35 | 0.5429 | 0.7429 | 0.9143 | 0.6444 |
| equation | export/full | 35 | 0.5429 | 0.7429 | 0.9143 | 0.6442 |

**Right section found** (`tests/gold_sections.csv`; better, worse and p are against the question alone):

| questions | split | variant | n | n with a fact | hit@1 | hit@3 | hit@6 | MRR@6 | better | worse | sign test p |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A | tune | question_only | 15 | 0 | 0.5333 | 0.6667 | 0.6667 | 0.6 | - | - | - |
| A | test | question_only | 16 | 0 | 0.5 | 0.6875 | 0.6875 | 0.5729 | - | - | - |
| A | all | question_only | 31 | 0 | 0.5161 | 0.6774 | 0.6774 | 0.586 | - | - | - |
| B | tune | question_only | 18 | 14 | 0.1111 | 0.1111 | 0.1667 | 0.125 | - | - | - |
| B | test | question_only | 18 | 15 | 0 | 0.1111 | 0.1667 | 0.0463 | - | - | - |
| B | all | question_only | 36 | 29 | 0.0556 | 0.1111 | 0.1667 | 0.0856 | - | - | - |
| B with a fact | tune | question_only | 14 | 14 | 0.1429 | 0.1429 | 0.2143 | 0.1607 | - | - | - |
| B with a fact | test | question_only | 15 | 15 | 0 | 0.1333 | 0.2 | 0.0556 | - | - | - |
| B with a fact | all | question_only | 29 | 29 | 0.069 | 0.1379 | 0.2069 | 0.1063 | - | - | - |
| B with a fact | tune | tags | 14 | 14 | 0.0714 | 0.1429 | 0.2857 | 0.1429 | 1 | 1 | 1 |
| B with a fact | test | tags | 15 | 15 | 0 | 0.0667 | 0.2 | 0.05 | 0 | 1 | 1 |
| B with a fact | all | tags | 29 | 29 | 0.0345 | 0.1034 | 0.2414 | 0.0948 | 1 | 2 | 1 |
| B with a fact | tune | phrases | 14 | 14 | 0 | 0.2143 | 0.2857 | 0.125 | 1 | 2 | 1 |
| B with a fact | test | phrases | 15 | 15 | 0 | 0.1333 | 0.2 | 0.0556 | 0 | 0 | - |
| B with a fact | all | phrases | 29 | 29 | 0 | 0.1724 | 0.2414 | 0.0891 | 1 | 2 | 1 |
| B with a fact | tune | both | 14 | 14 | 0.0714 | 0.1429 | 0.2143 | 0.125 | 1 | 3 | 0.625 |
| B with a fact | test | both | 15 | 15 | 0 | 0.1333 | 0.1333 | 0.0444 | 0 | 1 | 1 |
| B with a fact | all | both | 29 | 29 | 0.0345 | 0.1379 | 0.1724 | 0.0833 | 1 | 4 | 0.375 |

**Support score**, distribution:

| part | split | questions | n | min | q1 | median | q3 | max |
|---|---|---|---|---|---|---|---|---|
| A | tune | answerable | 15 | 0.5707 | 0.8448 | 0.9163 | 1 | 1 |
| A | test | answerable | 16 | 0.654 | 0.8188 | 0.8646 | 1 | 1 |
| A | all | answerable | 31 | 0.5707 | 0.8329 | 0.9089 | 1 | 1 |
| B | tune | answerable | 18 | 0.304 | 0.4231 | 0.4813 | 0.58 | 1 |
| B | test | answerable | 18 | 0.2469 | 0.3615 | 0.4649 | 0.5599 | 0.7958 |
| B | all | answerable | 36 | 0.2469 | 0.4043 | 0.4691 | 0.5737 | 1 |
| B | tune | unanswerable | 10 | 0.338 | 0.3689 | 0.4304 | 0.477 | 0.6423 |
| B | test | unanswerable | 10 | 0.3306 | 0.3843 | 0.4255 | 0.5231 | 0.6646 |
| B | all | unanswerable | 20 | 0.3306 | 0.3693 | 0.4255 | 0.4956 | 0.6646 |

AUC, answerable against the unanswerable questions of part B:

| answerable from | split | n answerable | n unanswerable | AUC | 95% low | 95% high |
|---|---|---|---|---|---|---|
| B | tune | 18 | 10 | 0.65 | 0.4332 | 0.8501 |
| B | test | 18 | 10 | 0.5278 | 0.3111 | 0.7279 |
| B | all | 36 | 20 | 0.5889 | 0.4375 | 0.7375 |
| A+B | tune | 33 | 10 | 0.8061 | 0.6545 | 0.9243 |
| A+B | test | 34 | 10 | 0.7471 | 0.5999 | 0.8824 |
| A+B | all | 67 | 20 | 0.7761 | 0.6761 | 0.8642 |

Threshold, chosen on part B 'tune', **provisional**:

| split | threshold | n answerable | answerable at or above | n unanswerable | unanswerable below |
|---|---|---|---|---|---|
| tune | 0.4853 | 18 | 0.5 | 10 | 0.8 |
| test | 0.4853 | 18 | 0.4444 | 10 | 0.7 |

<!-- numbers:end -->

## Not known

- **The labels.** Part B of `gold_sections.csv` was drafted by a model and not checked by Kevin. Its
  candidate passages were found mostly with the same keyword search that is scored here, so a right
  section that search misses is more likely to be unlabelled. The figures may flatter it, and may
  understate a variant that finds other sections.
- **The document questions** were written from the documents, and the search's field weights were tuned
  on half of them.
- **The theme map** from design facts to tags and phrases is a judgement. The passages' tags it rests on
  were made by a model and not audited.
- **Vectors** work only with the embedding model that made them (`model` in `export_e5/full/meta.rds`).
  Vector search and the model that reorders results (rerank) were not run here; a rerank at work is
  untested.
- **New documents** cannot be added from this folder yet. The scripts that convert, label and embed a
  document were part of the earlier app `SurvAI_Expert/build/`, which left the repository on 27 December
  2026 (in git history before commit `8e1665d`). Their caches are kept in `cache/build/`.
- **Work server.** Nothing was tried on Posit Connect.
