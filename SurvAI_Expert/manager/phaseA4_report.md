# Phase A4 and close: deploy notes, and what is left to do at work

Date: 2026-12-15. Branch `survai-memory-store`, committed locally, not pushed, not deployed. Kevin stopped the paid
tests at home: the rest of Phase A3 is his to run at work.

## Where the project stands

| Phase | State |
|---|---|
| A0 reference for the search | done |
| A1 search in memory, no `duckdb` or `DBI` in the app | done |
| A2 agent mode | done, off by default |
| A3 evaluation | reranker compared (84 questions, $2.28); **agent mode not evaluated**, script ready for work |
| A4 deploy notes | done: `WORK_GUIDE.md`, section 5, step 10 |

## Done in this step

- `tests/eval.R modes [n]` compares the default search with agent mode. Under the work profile it uses the work models,
  stops before 270 chat calls and goes on when run again. It has been run with recorded replies only, under the test
  profile and under a work profile with stand-in ids and no prices. No live model has run it.
- `WORK_GUIDE.md`: step 8b runs that comparison; step 10 has the files, variables, runtime settings and times.
- The deploy list no longer has `data/markdown/`, nor `data/catalog/` except `vocabulary.csv`. A copy of the app with
  only the listed files (117 MB) started and answered a question in each mode, with recorded replies.

## Tests on the final code

`tests/smoke.R` 192 checks passed; `tests/no_duckdb.R` passed; `tests/parity.R check` every list identical;
`tests/parity.R memory` agrees under the near-tie rule of A1.

## Not verified

- Whether agent mode gives better answers, and how a live manager behaves.
- Anything on Connect or Linux, with the work endpoint, or with the work embedding model.
- The time of an answer and the memory of a process at work.

## To do at work, in order

1. Fill `MODEL_PROFILES$work` in `app.R` with ids copied from the endpoint's list.
2. Build the store there with the work embedding model. The build machine needs `duckdb`; Connect does not.
3. Follow steps 5 to 9 of `WORK_GUIDE.md`; step 8b decides whether agent mode is switched on.
4. Deploy, step 10.

If agent mode is switched on, correct `www/methodology.md` ("three calls") and the model list in `www/reflexes/survai.md`.
