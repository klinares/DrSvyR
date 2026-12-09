# svysegment Phase 2 report: the workspace page (no chat, no new model calls)

2026-12-09, Claude Code. No model calls were made: every test runs without a key. `R/engine.R`
was not edited. Nothing has been pushed.

## Commits (branch `phone-workspace`)

1. `svysegment phase 2 step 0: reference from the end of Phase 1` (`tests/reference_phase2.rds`,
   `tests/reference_phase2_make.R`, and a by-name exception in `.gitignore`)
2. `svysegment phase 2: model_key() hashes the items, weight and range only` (`R/llm.R`)
3. `svysegment phase 2: the Workspace page replaces six tabs` (`R/`, `app.R`, root `CLAUDE.md`)
4. `svysegment phase 2: README lists the screens and the one download`
5. `svysegment phase 2: smoke tests for the Workspace`
6. `svysegment phase 2: report and click-through` (this file, `phase2_click_through.md`,
   `DESIGN.md` as Kevin left it, and `phase2_prompt.md`)

Commits 2–4 were redone once, locally and before any push: two file deletions I had staged
early had ended up in commit 2, which would not have run on its own.

## Lines per file (`app.R` and `R/*.R`)

| File | Before | After |
|---|---:|---:|
| app.R | 191 | 181 |
| R/_disable_autoload.R | 5 | 5 |
| R/ai_reflexes.R | 75 | 75 |
| R/core.R | 721 | 654 |
| R/data.R | 1,001 | 1,029 |
| R/engine.R | 705 | 705 |
| R/llm.R | 645 | 653 |
| R/model.R | 843 | 799 |
| R/plots.R | 194 | 194 |
| R/report_bundle.R | 479 | 480 |
| R/results.R | 1,396 | 1,289 |
| R/ui_data.R | 857 | 671 |
| R/ui_help.R | 353 | 352 |
| R/ui_model.R | 958 | deleted |
| R/ui_results.R | 518 | deleted |
| R/ui_workspace.R | new | 847 |
| **Total** | **8,941** | **7,934** |

The total is 7,934, which is 778 below the 8,712 limit and 1,007 below where the phase started.
`R/` holds 12 files plus `_disable_autoload.R`, one fewer than before (rule 3).

## Deleted

**Files:** `R/ui_model.R` and `R/ui_results.R`.

**Modules:** `mod_search_ui/server`, `mod_model_ui/server`, `mod_labels_ui/server`
(`ui_model.R`); `mod_score_ui/server`, `mod_domains_ui/server`, `mod_report_ui/server`
(`ui_results.R`); `mod_recode_ui/server` (`ui_data.R`). `mod_config_ui/server` moved from
`ui_model.R` into `ui_data.R`, unchanged except as noted below.

**Functions with no caller left:** `export_data()` and `id_key()` (the scored-file export),
`demo_candidates()`, `numeric_summary()` and `demo_counts()` (used only by the Recode tab),
`observed_levels()` (used only by the Recode tab; card 4 uses the new `value_table()`), and
`plot_profiles()` (used only by the Search tab's per-count profile picker, which was not in the
report).

**Help text with no caller left:** the `WISE_HELP` entries `domains_pick`, `recode_map`,
`recode_cut`, `recode_result`, `profiles`, `final_model`, `scoring`, `report` and `report_save`.
`recode_audit` was rewritten as `recode`, and `finished` as `hypothesis`.

**State fields:** `demo_specs`, `demo_dat`, `demo_counts`, `recode_audit`,
`report_classification`, `report_html` and `outputs`. **Config fields:** `cfg$aux` and
`cfg$aux_labels`.

**How the unused-definitions check works:** every top-level `name <-` in `app.R` and `R/*.R` was
counted as a whole word in the code, with comments stripped. Names used only in their own
definition were deleted. A final run lists none and finds no name defined twice. Every
`help_box()` key exists, and every key is used.

## What was added

- `R/ui_workspace.R`: `mod_workspace_ui()` and `mod_workspace_server()`. Alongside them are the
  plain functions the cards call, which the smoke test also calls: `use_count()`, `score_all()`,
  `size_facts()`, `plot_sizes()`, `item_ranks()` and `fit_seconds()`. Also `ws_card()`,
  `ws_table()`, `WS_CARDS` and `MAX_REFITS`, which moved from `ui_model.R`.
- `R/data.R`: `value_table()`, `cut_map()`, `check_map()` and `RECODE_MIN_N` (30, marked as a
  working convention). `prompt_demo_grouping()` gains `ordered` and `failures` arguments, which
  the second call uses.
- `R/results.R`: `estimate_domain()` (one domain at a time) and `domain_rows()` (all domains in
  one table, for the report). `domain_estimates()` now takes
  `(scored, aux, rep_des, keep, K, weight, tick)` instead of `state`, and its body is otherwise
  unchanged.
- `design_words()` gains `estimator` ("design-based", or "model-based" under a quota) and
  `estimator_label`, the same word capitalised.

## Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

All pass. The full run, including the full-size search, exited with code 0.

| # | Test | Result |
|---|---|---|
| 1 | Phase 1's five tests (documented identical to `reference_phase1.rds`; interviewer; groups; missing interviewer ID; `design_words()`) | pass |
| 2 | `reference_phase2.rds` reproduced by the Workspace's functions. These are all `identical()` to the reference: the search statistics, the fit, the `measurement_se()` result (from `use_count()`), the names evidence, and the coverage (from `score_all()`). Recodes go through `value_table()`/`cut_map()` → `check_map()` → `build_demo_frame()`. With both domains at once, the refactored `domain_estimates()` is `identical()` to the reference (`dom` and `wald`). With one domain at a time, which is how card 4 runs it, `dom`, `marg` and the Wald estimates and covariance agree to `all.equal(tolerance = 1e-10)` (see mismatch 6) | pass |
| 3 | `check_map()`: one passing map, and a failing map for each rule whose message starts "Rule N:". Rule 6 is tested twice, once for under 30 interviews and once for a level empty in one replicate | pass |
| 4 | `model_key()` is the same after a PSU change and after a kind change (interviewer). It differs after dropping an item, after changing the range to 2:5, and for a resampled "second wave" with the same names | pass |
| 5 | `estimate_domain()` leaves the model, the intervals, the names and the search key `identical()` | pass |
| 6 | With no domains, `build_cfg()` and `config_summary()` build (no `aux` and no Domains rows), and the report builds and says "No groups were compared" | pass |
| 7 | The interviewer report HTML builds, contains "delete-one-interviewer jackknife", and has no "segments added", "survey with segments" or `_wise.` export name | pass |
| 8 | `shiny::shinyAppDir(".")` builds | pass |

Two extra checks that are not in `smoke.R`:

- **The module itself, driven with `shiny::testServer()`.** This ran on the demo through every
  card's observers: Fit, Use, Keep and Accept (which scores); Add refused without a hypothesis;
  a failing recode refused with "Rule 4: labels differ only in case or spacing"; a passing
  recode applied; a cut recode (q2) applied; Remove; the report downloaded; Use at a different
  count cleared cards 2–4 with the reason; and Refit removed an item, cleared card 1 and rebuilt
  the configuration.
- **A headless `runApp()`.** The page is served, with the six tabs and the four accordion items
  `c1`–`c4`.

## How long Fit and Use take on the demo

| Step | documented | interviewer | groups |
|---|---:|---:|---:|
| Fit, default range 2–10, 200 starts | 120.3 s | same | same |
| Fit, smoke settings (40 starts, 2–4) | 4.3 s | same | same |
| Use at 3 segments (diagnostics + `measurement_se()` over the replicates) | 1.1 s | 1.1 s | 1.0 s |
| Apply, two domains one at a time | 0.2 s | | |

Fit does not depend on the design kind. The search reads only the items and the weight, which is
also why `model_key()` no longer hashes the design, so one timing covers all three kinds. Use
runs over 84 replicates for documented and interviewer, and 50 for groups. The diagnostics are
cached by model key, so the second and third Use calls reuse them; the first call, including
the diagnostics, took 1.1 s. The card's time estimate is a linear rule taken from one demo
timing: 120 s × sum(counts) / 54 × respondents / 1,516 × items / 6.

## bslib functions used for the cards (bslib 0.12.0, shiny 1.14.0)

- `bslib::accordion(id, multiple = FALSE, open = "c1")`: four `bslib::accordion_panel()`s, so
  one card is open at a time.
- `bslib::accordion_panel_update(id, target, title = ...)` writes each closed card's one line:
  the decision, "Waiting on step N", or "(cleared: reason)".
- `bslib::accordion_panel_set(id, values)` opens the next card after a decision. It also closes a
  locked card again, together with "Card N opens once step M is decided". The observer watches
  `input$cards`, which the accordion reports.
- `bslib::layout_columns(col_widths = c(7, 5))`: chart on the left, findings and decision on the
  right. Each domain on card 4 is its own panel in a second `bslib::accordion()`.
- The evidence disclosure is a plain HTML `<details>`, which needs no JavaScript and is not a
  hand-built collapse.
- The cards sit in a flex row whose left slot (`div.ws-chat`, hidden while empty) is reserved for
  the Phase 3 chat. Filling it does not move the cards.

I checked the signatures against the installed help: `accordion(..., id, open, multiple)`,
`accordion_panel(title, ..., value)`, `accordion_panel_set(id, values, session)` and
`accordion_panel_update(id, target, ..., title, value, icon, session)`.

## The work folder

It is still needed for more than the logs and the cache:

- `cfg.R`, which the report's Specification tab reads back;
- `labels.csv` and its partial files, which bring names back when the same model is used again;
- `report.html`, which is written there and then copied to the download.

`dict/data-dict.yaml` is still written at Review but is no longer offered anywhere (question 3).
The folder code is unchanged.

## "Design-based" under a quota

These now use `design_words()`:

- the status strip;
- card 4's legend and its gap table;
- the report's profile caption, domain paragraph and domain figure legend;
- the report-writer evidence line.

Left for Phase 4:

- the report's JavaScript estimator toggle (`data-est="Design-based"`), and the `estimator`
  values in the CSVs;
- the internal key `"Design-based"` in `domain_estimates()`, `pick_estimator()`,
  `domain_separations()` and `resolved_pairs()`. That key is data, not display, and engine.R is
  frozen;
- the report's technical boxes ("design-based Wald test", "design-based intervals do not
  overlap") and the Domains tab note;
- the `status_table()` row "tested on the design-based column";
- the `WISE_HELP` texts `domains`, `estimator_gap` and `resolved`.

## Where the prompt did not match the code, and what I did

1. **`check_config_columns()` does not exist.** The domain columns lived in `build_cfg()`,
   `config_summary()` and `write_data_dict()`, so I removed them from all three. A configuration
   with no domains builds (test 6).
2. **No names upload exists today.** What exists is the saved names file, keyed by
   `model_key()`. It stays: names saved for a model come back when that count is used again.
3. **The reference-level selector is gone.** Nothing computed against it, and card 4 has no step
   for it. The data dictionary no longer lists a reference.
4. **DESIGN 6 rules 4 and 5 no longer allow leaving a real category out.** The old Recode tab
   allowed a blank box to exclude a category. Now a blank is accepted only for a value whose
   label reads as nonresponse, which becomes "Not stated"; any other blank fails rule 4, and
   rule 5 fails with it (question 2).
5. **"Not stated" is exempt from rule 6.** It is made by rule 2, not by the map, and is often a
   handful of interviews in a few PSUs, so it would fail "non-empty in every replicate" with
   nothing the analyst could do about it. It is estimated and left out of the tests, as before
   (question 1).
6. **One domain at a time is equal, not bit-identical.** The prompt asks for `domain_estimates()`
   per variable. Run with both domains at once, the result is identical to the reference. Run
   one at a time, the dot estimates, intervals, composition and Wald covariance agree to 1e-10:
   the replicate covariance is computed on smaller matrices, so the floating-point summation
   differs. Holm was already within each domain, so the pairs reported are the same. The
   replicate travel diagnostics for domains (`unstable`, `travel_ratio`, `n_wild`) are now per
   domain; the report does not print them. No estimate moves beyond rounding.
7. **The classification text box went with the Outputs tab.** The report carries
   `APP_CLASSIFICATION` from `app.R`.
8. **The on-screen report preview went with the Outputs tab.** The download builds the report
   directly. With a key, it first reads any domain not read yet and writes the summary.
9. **Renaming does not clear card 4.** Accepting names again keeps the scores and the domains,
   because no number depends on a name. Scoring runs only when there is no scored frame for the
   current model.
10. **Approving Review again no longer clears the search.** It clears the intervals and
    everything after them. As before, card 1's Use refuses a search whose key no longer matches.
    A change on Design also keeps the search and the names, since the key ignores the design,
    and the cleared cards say so.
11. **Card 4 does not offer some variable names.** A variable whose name is a column of the
    scored frame is left out of the picker: `wt`, `id`, `strata`, `psu`, the items, `segment`
    and so on. Adding the demo's `wt` as a domain would otherwise have overwritten the weight.
12. **Numeric variables.** One with more than 30 substantive values gets cut points instead of
    one box per value, and `cut_map()` turns the cut into a map so that `check_map()` checks
    both the same way.
13. **The discrimination table's `flag` column is hidden on card 2.** That column says
    "contributes little" below 0.15, which is a threshold, against DESIGN 4. The report's
    `diagnostic_sentences()` still uses it, because nothing in today's report may be removed.
    That is for Phase 4.
14. **Hypotheses and who proposed each recode are stored and logged** (per domain in
    `state$domains`, and in `02_recodes.md`), and `state$domains_examined` counts every Add. The
    report does not print them yet; that is Phase 4.
15. **The model-call count.** `.llm_state$calls` counts for the whole process. The strip shows
    the increase since the session opened, which is exact with Max connections per process = 1.

## Questions for the manager

1. Is exempting "Not stated" from rule 6 right (mismatch 5)? The alternative is to merge
   nonresponse into nothing, which rule 2 forbids.
2. Should an analyst still be able to leave a real category out of a comparison (mismatch 4)?
   Rules 4 and 5 as written say no.
3. `data-dict.yaml` is written at Review and offered nowhere. Drop it in Phase 4, or put it in
   the report?
4. `RECODE_MIN_N` counts interviews in the whole file. Should it count only the respondents who
   were scored, which is what the estimates rest on?
5. Card 1's chart shows point estimates, as the prompt says. DESIGN 4's table says "with
   intervals". I followed the prompt.
