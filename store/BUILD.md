# Building the store: instructions for Claude Code

You are building the survey methodology library that Surv_AI reads. Everything is computed on this
machine from files already in the repository. Follow the steps in order and stop at the first one
that fails; do not work around a failed check.

## Rules

- No model is called and no key is read by any step here. Never open, print or log a key or a
  `.Renviron` file.
- Never edit a file in `markdown/` or `catalog/`. Each text carries a hash that the catalog
  records, and the build stops when one no longer matches. If it stops, report which document; do
  not rehash to make it pass.
- Never write over an export that is there. `build/export_e5.R` refuses to; move the old folder
  aside first.
- Run every command from inside `store/` unless the step says otherwise, with `--no-init-file`.
- R code here follows: tidyverse, native pipe, no `for` or `while` loops (purrr), `=` inside
  function bodies and `<-` outside.

## What must be on the machine

| Needed | For |
|---|---|
| R (built and tested with 4.6.1), with `tidyverse`, `digest`, `DBI`, `duckdb`, `jsonlite` | the build and its tests |
| `ragnar`, `ellmer`, `btw`, `mcptools`, `shiny`, `shinychat`, `bslib`, `httr2`, `httpuv`, `callr`, `survey` | the search tools and the trial chat page (`tests/run_all.R` loads them) |
| `store/markdown/` (473 files) and `store/catalog/` (13 files) | the sources |
| `store/themes/`, `store/build/`, `store/R/`, `store/tests/` | the build, the search and the checks |
| `store/export_e5/full/` (79 MB, not in git: copy it over) | the vectors; see step 3 |

Check the sources arrived whole before building:

```
Rscript --no-init-file -e "stopifnot(length(list.files('markdown', pattern = '[.]md$')) == 473L, file.exists('catalog/receipt.csv'))"
```

## Step 1. Build

```
Rscript --no-init-file build/make.R
```

It runs three things, each only if the one before held:

1. `build/build_store.R` writes `export/base` and `export/full` from `markdown/` and
   `catalog/`. It reads passages by marker and stops on a hash mismatch.
2. `tests/test_build.R` checks the export against the catalog.
3. `tests/test_export_e5.R` checks that `export_e5/full` holds the tables just built.

Expected: three `DONE` lines and "The store is built and the export with vectors holds the same
tables." About one minute.

Expected counts in the export: 473 documents, 10,214 passages kept and 150 set aside as
duplicates, 4,228 formulas, 5,113 code blocks, 3,988 sections. A different count is a failure to
report, not to fix.

The store's version, printed in step 4 and held in `export/full/meta.rds`, is
`23be3e87a99e5d61b848209325fdaf43` for the files as committed on 1 January 2027. It was the same in a
fresh copy of the repository on the machine that wrote this guide.

If every document fails its hash at once, the files' line endings were changed on the way: they must
be LF, as `.gitattributes` sets for `store/markdown/` and `store/catalog/`.

If step 3 stops and prints commands for making the vectors again, go to step 3 below. Steps 1 and 2
having passed means the store itself is built and searchable by words.

## Step 2. Test

Two of the tests read the library as ragnar stores, which the build does not make. Make them first
(no model; about one minute together), then run every test:

```
Rscript --no-init-file build/library_store.R slice
Rscript --no-init-file build/library_store.R all
Rscript --no-init-file tests/run_all.R
```

Expected: "11 of 11 passed, 1 skipped", in about five minutes. The skipped one is
`test_library_vectors.R`: it needs `library/all/vectors.duckdb`, which is made from the e5 vectors of
the library's pieces (`cache/build/e5_large_v2/pieces.csv`, `.f32` and `.json`, 70 MB, not in git) by
`Rscript --no-init-file build/library_vectors.R all`. With those files copied over and that command
run, expect "12 of 12 passed". The last two lines check that the measured numbers in `README.md` are
those of `tests/eval_sections.csv`.

The search must score no lower than these on `tests/gold.csv` (103 questions, by words alone):
hit@1 0.602, hit@5 0.816, hit@10 0.932. `tests/test_full.R` enforces it.

## Step 3. Vectors

Search by meaning needs one vector per passage, made with `intfloat/e5-large-v2` (1,024 numbers,
texts prefixed `passage: `, questions prefixed `query: `, mean pooled, length 1).

**The simple way: copy `export_e5/full/` from the machine where it was made.** It is not in git.
Then run `build/make.R` again; its third step confirms the copy matches the store just built.

**Making them again** is needed only when a text in `markdown/` changed. It takes hours on a
processor and needs Python with `torch`, `transformers` and `numpy`, and the model's files already
in the Hugging Face cache (the script never downloads):

```
Rscript --no-init-file build/export_e5.R texts
python build/embed_e5_local.py cache/build/e5_large_v2/store.csv cache/build/e5_large_v2/store passage
Rscript --no-init-file build/export_e5.R
```

Move the old `export_e5/full` aside before the last command. When no text changed and only the tables
did (the vectors in `cache/build/e5_large_v2/store.f32` still fit), the last command alone writes the
export again, with no embedding. A stopped run of the Python script
goes on from where it was when started again with the same arguments.

Not scripted, so ask before attempting: making the passage vectors through an embedding endpoint
instead of on the machine. Vectors from another model, or from the same model with other pooling,
cannot be mixed with these.

Without vectors nothing breaks: Surv_AI searches by words.

## Step 4. Give the store to Surv_AI

From inside `tools/SurvAI/`:

```
Rscript --no-init-file build/copy_store.R
```

It copies `../../store/export_e5/full` and `../../store/catalog/vocabulary.csv` to `tools/SurvAI/data/store`,
checks each copy by md5, and prints the store's version. If it says `app.R` names another version,
put the line it prints into `tools/SurvAI/app.R`. Then, still inside `tools/SurvAI/`:

```
Rscript --no-init-file tests/run_all.R
```

Expected: "25 of 25 test files passed". These tests use recorded replies only: no paid call.

For search by meaning at run time, the profile's `embed` role in `tools/SurvAI/app.R` must name the
endpoint's id for e5-large-v2, with `vectors_model = "intfloat/e5-large-v2"`. With any other
embedding model the app searches by words, by design.

## Step 5. Skills drawn from the store

The store is also where a tool's skills are written from. Nothing is built in this step; it says
where things are. QuestionR's skills are `tools/QuestionR/www/skills/<name>/SKILL.md`, each the one
home of its rules, in the format of `tools/QuestionR/www/skills/README.md`. A rule's `Source` line
names the library document it was drafted from, and `tools/QuestionR/www/sources.csv` gives each
cited document's number here. The first skill written this way is `response-scales`. Adding or
changing a rule changes what a model
is sent and the checksums in `tools/QuestionR/tests/smoke.R`: do it only when Kevin says so.

## Next: the tools

With the store built and given to Surv_AI, `tools/BUILD.md` sets up the four tools.

## What to report

One screen: which steps passed, the counts from step 1, the three hit rates, the store version
printed in step 4, and anything that stopped, quoted as printed. Say plainly what was not run.

## Where things are

| Path | Holds |
|---|---|
| `markdown/` | one file per document, `D001.md` to `D473.md`, with passage markers |
| `catalog/` | passages, formulas, code, vocabulary, and `receipt.csv` with every file's checksum (taken with LF line endings, so it holds on any machine; `tests/test_build.R` checks it); `provenance.csv` says where each document came from |
| `themes/` | the theme tree and the map from design facts to themes |
| `build/make.R` | the one build command; `build.R`, `extend.R`, `themes.R`, `sections.R`, `library_store.R` hold its functions |
| `R/` | the search (`memory.R`, `retrieve.R`, `library_search.R`), support score and search log |
| `export/`, `export_e5/` | what the build writes; never in git |
| `tests/` | the tests, the gold questions and the measured numbers |
