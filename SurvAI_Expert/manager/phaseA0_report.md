# Phase A0: baseline

2026-12-14, branch `survai-memory-store`, from `main` at `3bd589c`. No app code changed.

## What was built

| File | What it is |
| --- | --- |
| `tests/parity.R` | `vectors` (embeds the gold questions, once), `save` (writes the reference), `check` (searches again and compares; exit 1 on a difference) |
| `tests/parity_vectors.f32`, `.csv` | The fixed query vectors (103 x 1,536, 4-byte numbers), and each question's id and text hash |
| `tests/parity_reference.csv` | 1,878 result lists: the length and one hash of the ordered ids each. No ids, because this repository is public |
| `tests/parity_metrics.csv` | The scores below |
| `data/build/parity/reference.csv` | The same lists with ids and scores. Not in git: `check` needs it, and it exists on the home machine only |

The lists cover both stores: 103 gold questions and 2 tagged plans in keyword and hybrid mode
(passages, formulas, code), and the nearest 100 ids in each vector table for each gold question.

## Results

Question text alone, no search plan, no rerank. 103 of the 108 gold rows are used: 2 are not questions
and 3 do not map to a document.

| store | mode | hit@1 | hit@5 | hit@10 | MRR |
| --- | --- | --- | --- | --- | --- |
| full | keyword | 0.602 | 0.816 | 0.932 | 0.710 |
| full | hybrid | 0.621 | 0.835 | 0.932 | 0.723 |
| public | keyword | 0.583 | 0.777 | 0.883 | 0.682 |
| public | hybrid | 0.583 | 0.806 | 0.883 | 0.686 |

- The full store's hit@5, hit@10 and MRR equal those of 2026-12-08 in `tests/retrieval_compare.md`.
- `tests/parity.R check`, run by the worker and again by the adviser, each in a fresh process: 1,878 of
  1,878 lists identical, scores included. The DuckDB search is repeatable. About 75 s.
- `tests/smoke.R`: "All checks passed.", about 17 s.
- Paid calls: `eval.R` has no mode free of them (`compare` embeds the questions), so it was not run.
  Kevin approved one embedding run instead: 2 calls, 2,190 tokens, USD 0.00028. No chat call.

## Measured for A1 (throwaway prototype, full store)

- 18,116 vectors: 106 MB on disk, 212 MB in memory as R numbers. The other tables: about 57 MB.
  R and its packages come on top. One product over all three vector tables: about 36 ms.
- R against DuckDB on 180 made-up vector searches: the same 100 ids every time, the same order in 175.
  In the other 5 the swapped scores differed by less than 0.000001 (DuckDB computes in 4-byte numbers).
- Connect's dependency scan finds `DBI` and `duckdb` in `app.R` and `DBI` in `R/pipeline.R`
  (`store_con()`). No other package the app uses needs either.

## Not verified

- The hybrid search with the rerank, and anything that needs a chat model.
- The work endpoint's embedding model: every vector here is from `openai/text-embedding-3-large` on
  OpenRouter.
- Tagged searches with their own vectors: the 2 tagged plans borrow vectors from gold questions.

## Next: Phase A1, the store in memory

1. `build/store.R` exports `data/store/mem/`, the full and public stores in separate folders.
2. The in-memory search, checked against this reference. `check` compares scores to 17 digits and will
   need a stated tolerance for them; the order of ids stays the test.
3. `app.R` loads the files once per process and runs in a library without `duckdb` or `DBI`.
4. The bundle, `Dockerfile.public`, `WORK_GUIDE.md` and `check_env.R`.

Kevin decides first:

- whether near-ties (scores less than 0.000001 apart) may swap, each one listed in the report;
- whether `store_con()` in `R/pipeline.R` may change, so that it no longer calls `DBI`.
