# svysegment Phase 1 report: phone surveys (no model calls)

2026-12-08, Claude Code. No model calls were made. `R/engine.R` was not edited.

## Branch and commits

Started on `survai-hybrid` (clean apart from the untracked `svysegment/manager/`). Branch
`phone-workspace` was created from it. Nothing has been pushed.

1. `svysegment phase 1 step 0: keep manager/ out of the bundle; reference from the unedited code`
   (`.rscignore`, `.gitignore`, `tests/reference_phase1.rds`, `tests/reference_phase1_make.R`)
2. `svysegment phase 1: design kinds, checks and design_words()` (code and tests)
3. `svysegment phase 1: help, README and reflexes cover the three kinds`
4. `svysegment phase 1: report` (this file, with `DESIGN.md` and `phase1_prompt.md`)

## The reference (section 0.4)

`tests/reference_phase1_make.R` was run once on the unedited code. It wrote `tests/reference_phase1.rds`.
It calls the same functions as the screens:

- Design: `read_survey(demo_survey_path())`, then `build_design_frame(raw, map)` and
  `design_checks(dd)`. The map is `id = idnum, strata = estratopri, psu = upm, weight = wt`,
  the first nomination for each role, which is what the demo shows today.
- Items: `build_item_frame(raw, items, na_codes = detect_na_codes(raw, items)$code)` for the six
  smoke-test items.
- Search and Model: `search_sizes(cfg, dat)$fits[["3"]]`, where `dat` is
  `bind_cols(design frame, item_dat)[in_analysis, ]`. The settings are 40 starts, `n_short` 30,
  `n_keep` 8 and K = 3. Then `build_rep_design(full, cfg)` on the whole frame, and
  `measurement_se(cfg, dat, fit, rep_des, in_analysis)`.
- Saved: the design frame, the checks table, `survey::degf()` (81), `rep_des$scale`,
  `rep_des$rscales`, and the whole `measurement_se()` result (84 replicates, 0 failed).

`.gitignore` ignores `*.rds`, so the reference is let back in by name, the same way the demo
`.sav` is. It holds only values derived from that public file.

## Lines per file (`app.R` and `R/*.R`)

| File | Before | After |
|---|---:|---:|
| app.R | 190 | 191 |
| R/_disable_autoload.R | 5 | 5 |
| R/ai_reflexes.R | 75 | 75 |
| R/core.R | 717 | 721 |
| R/data.R | 824 | 1001 |
| R/engine.R | 705 | 705 |
| R/llm.R | 645 | 645 |
| R/model.R | 836 | 843 |
| R/plots.R | 194 | 194 |
| R/report_bundle.R | 479 | 479 |
| R/results.R | 1395 | 1396 |
| R/ui_data.R | 824 | 857 |
| R/ui_help.R | 349 | 353 |
| R/ui_model.R | 956 | 958 |
| R/ui_results.R | 518 | 518 |
| **Total** | **8712** | **8941 (+229)** |

**This breaks rule 8.7** (only Phase 3 may increase the total). The increase is new behaviour
with nothing yet to remove. In `R/data.R`: the constants, `design_groups()`, the interviewer
and group rows in `design_checks()`, and `design_words()` with its comments, about 175 lines.
In `R/ui_data.R`: the kind selector and the cache reset. Phase 2 removes six tab modules, which
should more than make up for it. I did not cut unrelated code to hit the number. See question 1.

## Tests (`Rscript --no-init-file tests/smoke.R`, exit 0)

| # | Test | Result |
|---|---|---|
| 1 | `documented` on the demo is identical to the reference: design frame, checks, degf, scale, rscales, intervals | pass (`identical()` on all six) |
| 2 | `interviewer`, with `upm` as the stand-in interviewer | pass: **84 interviewers, 84 replicates, 83 degrees of freedom**; every interval end finite. Workload: fewest 18, median 19, most 24 interviews; busiest share 0.015 |
| 3 | `groups` | pass: **50 replicates, 49 degrees of freedom**; every respondent's group is the same after the rows are shuffled (1,604 respondents, so 50 groups, not `floor(n/2)`) |
| 4 | Three missing interviewer IDs | pass: the "Missing interviewer IDs" row is `stop`, with value 3; `assert_design_ok()` refuses |
| 5 | `design_words()` | pass: the three methods exactly as in the prompt's table; the documented design paragraph matches today's text word for word; no field contains "margin of error" with `quota = TRUE` |

The rest of the smoke test still passes. The full search took 119.9 s, and its log-likelihoods
match the small search. The app also loads with `shiny::shinyAppDir(".")`. A further script,
not committed, ran `config_summary()`, `status_table()` and the report phrases for all three kinds
with and without the quota box. For `documented` without the box, every rendered phrase is
unchanged.

## What was built

- **Design screen.** "How was this sample drawn?" offers the three kinds, default
  `documented`, and below it the quota tick box. Selectors are shown per kind: id, stratum,
  sampling unit and weight; or id, interviewer and weight; or id and weight. Both choices go
  into `state$design_kind` and `state$design_quota` when **Check design** is pressed, and into
  `cfg$design_kind` and `cfg$design_quota` in `build_cfg()`. That freezes them at Review, and
  `write_cfg()` writes them to `cfg.R`.
- **`build_design_frame(raw, map, kind)`** still returns `id, strata, psu, wt`.
  - `interviewer`: `psu` is `design_key(interviewer)` and `strata` is `"all"`.
  - `groups`: `strata` is `"all"` and `psu` comes from `design_groups(id)`. Respondents are
    sorted by `digest::digest(id, serialize = FALSE)` in radix order (the same in every locale),
    then dealt into `DESIGN_GROUPS` (50) groups in turn, or `floor(n/2)` groups under 100
    respondents. No random number generator is used.
- **`design_checks(dd, kind)`.**
  - `documented` is unchanged (test 1).
  - The others drop the strata rows.
  - `interviewer` adds: missing IDs (stop), number of interviewers (stop under 2), fewest,
    median and most interviews, the busiest interviewer's share (warn above
    `DESIGN_SHARE_WARN` = 0.20), and degrees of freedom (warn under `DESIGN_DF_WARN` = 30).
  - `groups` adds the number of groups (stop under 2) and degrees of freedom.
  - The constants are at the top of `R/data.R`, with a comment saying they are this project's
    working conventions.
- **`assert_design_ok()` at Review.** Confirmed. The Review commit observer calls
  `assert_design_ok(state$design_checks)` before writing anything, and refuses any `stop` row.
  The new stop rows are ordinary `stop` rows, so they are refused there with no further change
  (test 4).
- **`build_rep_design()`** is untouched. One stratum with 84 or 50 PSUs passes its
  singleton-stratum check.

## Strings changed, by file

`design_words(kind, quota, n_psu, n_strata)` is in `R/data.R`. It returns a list of phrases,
because each place needs a different one: `name`, `units`, `method`, `technical`, `reflects`,
`drawn`, `caveat`, `claim`, `basis`, `narrower` and `strata`. `cfg_design_words(state)` calls it
with the frozen `cfg` and the frame's counts. All the branching on the kind is inside
`design_words()`.

- **R/ui_data.R**, the Design verdict: "Replicate weights will be {name} over **N** {units}."
  For `documented` this reads as today. It is followed by `caveat` when that is not empty.
  New UI text: the kind labels, the quota box, the "Interviewer" selector.
- **R/model.R** `config_summary()`: the design rows are built from the map. "Strata / PSUs"
  is shown only when there are strata. Two rows are new for every kind: "How the sample was
  drawn" (the kind's label, plus "; selected by quota, not at random") and "Variance"
  (`method`).
- **R/ui_model.R**, the "Design confirmed" decision-log entry now lists the map as
  `role = column` and adds "Variance: {method}". For `documented` this changes wording slightly:
  it was "stratum = …, PSU = …" and is now "strata = …, psu = …" plus the Variance clause.
- **R/results.R**:
  - `status_table(w)`: the first claim and basis come from `claim` and `basis`. The
    singleton-stratum row is left out where there are no strata, using the table's existing
    `filter(!is.na(Claim))`.
  - `model_evidence()`: "Every interval is from a {name} with …".
  - "What was done" paragraph: `drawn`.
  - Width-ratio sentence: `narrower`.
  - Technical box: "Variance throughout is {technical}."
  - `report_caveats()`: a new first caveat, `caveat`. It is absent for `documented` without the
    quota box.
- **R/report_bundle.R**: `status_table(cfg_design_words(state))`.
- **R/core.R**, the `design` help: two sentences added on files without strata or sampling
  units, and on the quota box.
- **R/ui_help.R**, Start here: one sentence added to the margin-of-error paragraph. "Project and
  Design" now reads "the respondent id and weight, and the stratum and sampling unit or the
  interviewer where the file has them."
- **www/ai_reflexes.md** line 47, `design_based`: "(a stratified jackknife on the sampled
  clusters)" became "comes from the replicate design the evidence names under THE SURVEY DESIGN,
  with what it does and does not reflect". Added to Never: "where the evidence says the intervals
  are model-based do not call them margins of error". Version 1.2 → 1.3.
- **README.md**: the opening paragraph names the three methods, and "which variables carry…"
  covers the interviewer.

## Caches (section 5)

What I found:

- **Intervals and domain estimates are not cached.** `cached()` is used only for the
  diagnostics (`cached("diag", model_key(...))`). `measurement_se()` and the domain estimates are
  recomputed each time their buttons are pressed, from `state$design_dat` and `state$cfg` as they
  stand then. So there was no stale cache. There was stale state, though: re-checking the design
  never cleared `state$measure`, the scoring or the domains. A design change could leave the old
  intervals showing beside the new design, and `cfg` (now carrying the kind) would not match it.
- **`model_key()` hashes the fit data**, which is `bind_cols(design_dat, item_dat)` and so
  includes `id`, `strata`, `psu` and `wt`. A change of PSU column or kind (strata becomes `"all"`)
  changes the search key. The Model step then refuses the old search and asks for it to be run
  again. The search already goes stale on a design change, even though the fit uses only the
  items and `wt`. Changing only the quota box leaves the key alone.

The smallest change: when **Check design** produces a different (map, kind, quota), the observer
clears these:

- the configuration (`cfg`, `cfg_paths`, `config_readback`);
- the model state that the Review commit clears anyway;
- `measure`;
- scoring, domains, report and outputs.

The search and its fits are kept. Three Search panels now also wait for `cfg`, so they do not draw
with no configuration (`req(state$search, state$cfg)`). The analyst approves Review again. If only
the quota changed, the existing search is used and the intervals are rerun. If the columns changed,
`model_key()` still asks for a new search, as it did before. I left `model_key()` alone (question 3).

## Where the prompt did not match the code

1. **The prompt's method strings and "reads as it does today" cannot both hold for `documented`.**
   Today's places use different words: "stratified jackknife over N PSUs", "a stratified jackknife
   over the N primary sampling units", "from N sampling units". None of them is "…over N sampling
   units in H strata". So `design_words()` returns each place's own phrase. For `documented` these
   are today's words, and the table's `method` goes only where there was no text before (the new
   config row and the decision log).
2. **The help text, README and reflexes do not call `design_words()`.** They are fixed text with no
   run behind them: Start here is built before any file is read, and the reflexes are markdown sent
   as instructions. I reworded them to cover all three kinds. The run's own kind reaches the
   writing model through `model_evidence()` and `report_caveats()`, which do call it.
3. **The reference file was ignored by git.** I added a by-name exception in `.gitignore`.
4. **The design kind and quota take effect when Check design is pressed**, like the column
   selectors, not when they are toggled.
5. **Unasked additions:**
   - an `interviewer` pattern in `DESIGN_PATTERNS`, so a likely interviewer column is offered
     first (the demo has none);
   - the constants `DESIGN_KINDS`, `DESIGN_ROLES` and `DESIGN_ROLE_LABELS`, so the selectors,
     config summary and frame share one list of roles.
6. **The `manager/` files were committed** on this branch with the report, so the branch carries
   its own instructions. `.rscignore` keeps them out of the bundle.
7. **In the demo, `upm` has 84 distinct codes**, the same as the PSU count nested in strata. The
   interviewer stand-in therefore has as many PSUs as the documented design, and test 2's degrees
   of freedom are 83, against 81.

## Questions for the manager

1. **Line count.** Phase 1 adds 229 lines. Accept this until Phase 2's removals, or should I trim
   now (mainly the comments in `R/data.R`)?
2. **"Design-based" under a quota.** The quota box changes the design paragraph, the technical
   box, the caveats and the Design screen. Other places still say "design-based": the estimator
   toggle and column, the profile caption ("95 per cent design-based intervals"), and the domain
   note in the HTML report. Should those also say "model-based" when the box is ticked, in Phase 4?
3. **`model_key()`.** Should the search key hash only the items and the weight, so that changing
   the design no longer invalidates the search? That would change every key once, including the
   saved-names keys, which live in the session folder only. I did not do it, because Phase 1 only
   needed the intervals to be invalidated.
4. **The workload table on a real phone file**, to answer DESIGN §10.2. Can you send the
   interviewer count, or run the Design screen on one at work?
5. **The fixed header tagline** in `app.R` ("with margins from the survey's own design") was left
   as it is. Change it in Phase 4's Start here pass?
