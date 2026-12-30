# Morning report, 30 December 2026

## The decision I need from you

**May I change SurvAI so that Surv_ExpeRt reads the new store?** The e5 export is ready
(`store/export_v2_e5/full`), and you said you would switch the app with it. The switch is not a copy:
SurvAI has code that assumes the old ids. The list is below. I have not touched SurvAI.

My advice: yes, on a branch step, keyword search first, vectors when work's e5 call is wired in.

## What stands this morning

| Piece | State | Gold questions (hit@1 / 5 / 10) |
|---|---|---|
| Current search on the old export | unchanged | 0.602 / 0.816 / 0.932 |
| Current search on `export_v2` (checked text, short ids) | works | 0.602 / 0.816 / 0.932 |
| Same, app's hybrid with e5 vectors (`export_v2_e5`) | works | 0.592 / 0.835 / 0.922 |
| e5 vectors alone | works | 0.515 / 0.728 / 0.786 |
| ragnar keyword + e5 (trial store, tools, chat page) | works, **gate not passed** | 0.553 / 0.786 / 0.874 |

All 14 store tests pass. Two commits overnight on `harness-build`, nothing pushed. No paid call.

## Frank read

- **The functioning store is `export_v2_e5` under the current search.** Ragnar does not pass your gate,
  with or without e5, so by your rule the current search stays. The ragnar store, the seven tools and
  the chat page work and are tested, as a trial.
- **e5 adds little on this test.** Hybrid is one question lower at 1 and two higher at 5. Devil's
  advocate: the gold questions were written from the documents and the keyword weights were tuned on
  half of them, so the test favours keywords. It cannot show what vectors do for a user's own wording.
  That is judgement, not a finding.
- **The 512-token limit bites.** 2,181 of 18,115 store texts (and 4,794 of 12,122 trial pieces) are
  longer; their tails are not in the vector.
- **No key is in any store.** The export's `meta.rds` and the ragnar store record model, 1,024
  dimensions, both prefixes and the limit. The ragnar store's saved function only looks up an option.

## What the SurvAI switch needs (read from the code, not run)

1. `SurvAI/R/retrieve.R` line 289 still cuts ids at "#": copy the store's one-line fix. Same pattern in
   `pipeline.R:280` and `store_read.R:201, 213`.
2. `build/copy_store.R` points at `../store/export/full` and `catalog/vocabulary.csv`; `STORE_VERSION`
   in `app.R` must be the new one.
3. Book hiding uses file-name prefixes (`store_read.R:36`); with short ids it must rest on `doc_type`.
   This guards the "reference only, never the passage" rule, so it needs its own test.
4. The Methodology table has no label for source "library".
5. Embedding: no place to add "query: " to the question, and the home profile names another model, so
   the app would fall back to keyword search silently. Work's profile needs the e5 id and 1,024.
6. Tests: 30 recorded ids, `gold.csv` document ids, and the reference hashes are for the old export.

## One thing to know

Loading Python through reticulate in a test made it download 58 packages from PyPI into its own cache
(ragnar sets reticulate to a managed Python). I did not intend that. I replaced that path: the home
embedder now starts the Python script directly, and nothing uses reticulate.

## Where the detail is

- Scores: `store/tests/score_export_e5.csv`, `store/tests/score_library_e5.csv`
- Export: `store/build/export_e5.R`; trial vectors: `store/build/library_vectors.R`, `store/R/library_embed.R`
- Still open: skill file not yet loaded through btw; build_v2 not folded into build.R; new formulas and
  code on restored pages have no catalog rows; GPU build of torch not downloaded (you had not said yes).
