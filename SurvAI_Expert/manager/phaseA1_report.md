# Phase A1: the search in memory, without DuckDB

Date: 2026-12-15. Branch `survai-memory-store`. No paid call was made in this phase.

## Result

The app starts and answers with neither `duckdb` nor `DBI` installed. It returns the same search
results as DuckDB, under the rule agreed for this phase: two items may trade places only where their
DuckDB scores differ by less than 0.000001.

DuckDB is still needed on the machine that builds the store, and for the tests that use it as the
reference.

## What changed

| File | Change |
|---|---|
| `build/store.R` | Writes the export at the end of a build. `export` (or `public export`) writes only the export of a store already built. The public export stops if the store holds a private document |
| `R/memory.R` (new) | Loads an export and answers every search and lookup from memory |
| `R/retrieve.R` | Each function that reads the store takes either a DuckDB connection or the memory store. `search_library()` keeps its signature and return value. `unpack_store()` is removed |
| `R/pipeline.R` | `store_con()` only, as approved: it loads the export once per R process |
| `app.R` | No database package. One store per process, shared by its sessions. New setting `MEMORY_DIR` |
| `build/public_bundle.R`, `build/Dockerfile.public` | Stage the public export in place of the gzipped store. Staging stops if the manifest lists DBI or duckdb |
| `WORK_GUIDE.md`, `README.md`, `tests/check_env.R` | Corrected for the above. `check_env.R app` checks only what the deployed app needs |
| `tests/parity.R`, `tests/smoke.R`, `tests/no_duckdb.R` (new) | The parity test, the new smoke checks, and the test without the two packages |
| `tests/eval.R`, `tests/live_check.R`, `tests/reference.R`, `build/ask.R`, `build/skills.R` | Search the memory store where they act as the app; attach DuckDB themselves where they run SQL |

The exports are in `data/store/mem/full/` (115 MB) and `data/store/mem/public/` (101 MB), not in git.
The largest file is 60 MB (full) and 54 MB (public).

## Parity

Run on the final code with `tests/parity.R memory`.

| | Full | Public |
|---|---|---|
| Saved lists compared | 939 | 939 |
| Same ids in the same order | 934 | 935 |
| Keyword lists identical to DuckDB | 354 of 354 | 354 of 354 |
| Vector lists identical to DuckDB | 301 of 306 | 302 of 306 |
| Metrics equal to the A0 metrics | yes | yes |

All 5 and 4 lists that differ are direct vector lists. In every one, two neighbours trade places. No
result of `search_library()` changed its ids or their order, in either mode or store.

| Store | Case | Table | Ranks | DuckDB score difference |
|---|---|---|---|---|
| full | nearest:8604 | formula_vec | 43, 44 | 0.000000715 |
| full | nearest:663 | passage_vec | 49, 50 | 0.000000030 |
| full | nearest:1810 | formula_vec | 87, 88 | 0.000000119 |
| full | nearest:537 | formula_vec | 89, 90 | 0.000000656 |
| full | nearest:6038 | passage_vec | 54, 55 | 0.000000298 |
| public | nearest:663 | passage_vec | 48, 49 | 0.000000030 |
| public | nearest:537 | formula_vec | 80, 81 | 0.000000656 |
| public | nearest:6038 | passage_vec | 54, 55 | 0.000000298 |
| public | nearest:3729 | code_vec | 91, 92 | 0.000000209 |

Cause: DuckDB computes the similarity in 4-byte numbers and R in 8-byte numbers. Proof: with DuckDB's
component lists put in place of the memory store's, every differing list becomes identical to the
reference.

One side effect: in the hybrid search for question 6038, in both stores, the fused scores of the two
swapped passages changed. The ids and their order did not.

## Other checks on the final code

- `tests/smoke.R`: all checks passed. A rerank with a recorded reply gives the same result on both
  backends, and so do an unusable reply and a failed rerank.
- `tests/no_duckdb.R`: all checks passed, for the full and the public store. In a library without the
  two packages the app serves its page and answers one question in hybrid mode with valid citations.
  Model replies were recorded.
- `tests/parity.R check`: DuckDB still gives 1,878 of 1,878 saved lists.
- Reported by the worker, code read by the adviser, not rerun: the export compared with DuckDB value by
  value; a staged public bundle that starts; the bundle's refusals; a manifest for the public bundle and
  for the work deploy list, each with 64 packages and neither DBI nor duckdb.

## Memory and time

| | Full | Public |
|---|---|---|
| R process after start and one question | about 540 MB | about 490 MB |
| App start | 5.5 s | 2.5 s |
| Loading the store | 1.8 s | 1.5 s |
| Typical search, no rerank (DuckDB: 0.17 and 0.16 s) | 0.14 s | 0.13 s |

Right after loading, before memory is freed, the process held about 670 MB (full). The true peak during
loading was not measured and is higher. These are Windows figures; Linux may differ.

## Not verified

- Nothing ran on Linux, on Posit Connect or in Docker.
- No live model or embedding call. The work endpoint's embedding model is untested.
- `eval.R`, `live_check.R`, `ask.R` and `skills.R` parse but were not run, because they can make paid calls.
- Questions outside the saved set can show other near-tie swaps of the same kind.

## Open points

1. **The work build machine must have `duckdb`.** The store has to be built there, with the work
   embedding model. If `duckdb` cannot be installed there either, the plan needs a change.
2. **The work deploy list ships files the app does not read.** It still includes all of `data/markdown/`
   and `data/catalog/`, as before. The app reads only `data/catalog/vocabulary.csv` from them. Dropping
   the rest would make the bundle smaller and leave out a second copy of private text. Proposed for A4.
3. **The repository's `CLAUDE.md`** still names only `survai.duckdb` in the SurvAI row. It was left alone.
