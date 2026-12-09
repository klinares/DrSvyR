# svysegment Phase 2: the workspace page (no chat, no new model calls)

Read `manager/DESIGN.md` sections 4, 6, 7, 8 and 11, and your own `manager/phase1_report.md`.
This phase replaces six tabs with one page of four cards, moves domains and recodes onto the
fourth card, and removes the Scoring tab, the scored survey file and the Recode tab. It adds no
chat and no new kind of model call. `R/engine.R` is not edited.

Work on `phone-workspace`. Do not push.

## 0. Before editing

1. Record lines per file (`app.R`, `R/*.R`). **The total must end below 8,712.** If it will not,
   stop and say why before cutting anything not named here.
2. Save a second reference from the code as it stands, `tests/reference_phase2.rds`, for the demo
   with its documented design and the smoke test's six items at 3 segments: the search
   statistics, the fitted parameters, the `measurement_se()` result, the names step's evidence
   for each segment (no model call), and `domain_estimates()` for two domains built with the
   existing recode functions. Phase 2 must reproduce all of it through the new page's functions.

## 1. Tabs

`WISE_TABS` becomes: Start here, 1. Project, 2. Design, 3. Items, 4. Review, 5. Workspace.

- Review no longer waits for domains. `build_cfg()` and `check_config_columns()` must accept a
  configuration with none.
- When Review is approved, the analyst is taken to the Workspace.

## 2. The page

One module, `mod_workspace_ui()` and `mod_workspace_server()`, in one file. Delete the modules
it replaces (`mod_search_*`, `mod_model_*`, `mod_labels_*`, `mod_score_*`, `mod_domains_*`,
`mod_report_*`, `mod_recode_*`) and any function left with no caller; run a check for unused
definitions and list what you deleted. A new file needs a deleted one (rule 3).

Layout, top to bottom:

- **Status strip**, always visible: file name, respondents in the analysis, the design in a few
  words from `design_words()` with the PSU count, model calls made this session, and a
  **Download report** button (enabled once names are accepted).
- **Four cards**, one open at a time. Use what bslib already provides for this (check the
  installed help for the accordion functions and how to open a panel from the server); do not
  hand-build collapsing. A closed card shows one line: the decision made, or "Waiting on step N".
  A card cannot be opened until the one before it is decided. When an earlier decision changes,
  later cards are cleared and say so.
- Build the page so that Phase 3 can put a chat column on the left without moving the cards.

Inside an open card: the chart on the left, the findings and the decision control on the right,
and a "Show the evidence" disclosure underneath holding the detailed tables and plots that card
has today. Nothing that is in today's report is removed from the report.

### Card 1: How many segments

- The analyst sets the range to fit (lowest and highest count; default today's
  `WISE_FIXED$K_range`), sees roughly how long it will take, and presses Fit. The range is part
  of the search key.
- Chart: segment sizes at each count, as point estimates.
- Findings: one row per count with facts R writes from the search statistics, and no verdicts:
  its rank on the fit criterion the app already uses, the smallest segment as a share and as an
  approximate number of interviews, and whether it converged. State on the card that intervals
  are computed for the count the analyst chooses.
- Decision: pick a count and press Use. That takes the fit from the search (never refits),
  checks the search key as today, and runs `measurement_se()`.
- Evidence: today's criterion plot and search table; the existing search reading if a key is set.

### Card 2: Items

- Chart: how the answers to each item differ across segments, items in rank order of
  discrimination, with the intervals from `measurement_se()`.
- Findings: each item's rank ("ranks 3 of 11"), and the top-ranked residual pairs listed as
  pairs. No thresholds, no "weak" or "strong" (DESIGN section 4).
- Decision: keep all items, or untick some and press Refit. Refit requires a one-line reason,
  logs it with `log_decision()`, rebuilds the item frame and configuration, clears the search
  and everything after it, and reopens card 1.
- Evidence: the discrimination plot, the residual table, the level-to-pattern ratio, the
  existing diagnostics reading.

### Card 3: Names

- Chart: the profile per segment with intervals (`plot_profiles_ci()`).
- Decision: the name and description of each segment, drafted by the existing call when a key
  is set, edited and accepted by the analyst. Uploading saved names stays if it exists today.
- On accept, scoring runs with no screen of its own (`predict_segments()` and whatever the
  Scoring tab computed that the domain estimates and the report need: the scored frame, the
  score design, coverage, assignment quality, the shares). Coverage and assignment quality go
  under "Show the evidence" and stay in the report.

### Card 4: Compare groups

- The analyst adds a variable from the file. Any variable is allowed, not only demographics.
- For each: a one-line hypothesis (required, stored in `state`, logged), then the recode step,
  then the result.
- **Recode before the comparison is shown.** The recode step shows only that variable's own
  distribution: weighted share and number of interviews per value. The existing "Suggest
  groupings" call may fill the map when a key is set.
- A map, whoever wrote it, is applied only if `check_map()` passes. Write `check_map()` as one
  function returning the list of failures, checking DESIGN section 6 items 1 to 6. Minimum
  interviews per new level is a constant, `RECODE_MIN_N` (30), marked as a working convention.
  "Non-empty in every replicate" is checked against the replicate weights of the current design.
  A suggested map that fails is sent back once with the failures; a second failure shows "could
  not recode this" and leaves the boxes for the analyst.
- The analyst sees a before-and-after table and presses Apply. Then `domain_estimates()` runs
  for that variable and the card shows dots with intervals by group, the pairs R found to
  differ, and the existing reading when a key is set.
- Added domains are listed as rows; each opens to its result. A domain can be removed. The
  count of domains examined (including removed ones) is kept in `state` for the Phase 4 report.
- Adding, recoding or removing a domain never changes the search key, the model or the names.

## 3. Removals

- The Scoring tab, `export_data()` and everything that writes or offers the scored survey file.
  `predict_segments()` stays.
- The Recode tab. Its functions (`apply_map()`, `build_demo_frame()`, the nonresponse handling)
  stay where card 4 uses them.
- The Outputs tab. The report download moves to the status strip. If the session work folder is
  then needed only for the log files and the cache, say so in the report; do not remove the
  folder code in this phase.
- README: the tab list, and "What the analyst takes away" (one download).

## 4. Two changes from the Phase 1 review

1. **`model_key()`** hashes the items, their categories, the settings it hashes today, the range
   of counts, and the data restricted to the item columns and the weight. Not `id`, `strata` or
   `psu`. Two waves with the same variable names must still get different keys.
2. **"Design-based" under a quota.** Add the estimator word to `design_words()` and use it in
   every label, caption, column name and toggle this phase touches. List any you leave for
   Phase 4.

## 5. Tests (add to `tests/smoke.R`; no model calls)

1. Phase 1's five tests still pass.
2. Everything in `tests/reference_phase2.rds` is reproduced by the functions the Workspace calls.
3. `check_map()`: one passing map, and one failing map for each of the six rules, each failure
   naming its rule.
4. `model_key()` is the same after the PSU column or design kind changes, different after an
   item is dropped, different after the range of counts changes, and different for a second
   data file with the same variable names.
5. Adding a domain leaves `state`-free equivalents of the model, the intervals and the names
   untouched (compare objects before and after `domain_estimates()`).
6. With no domains, the configuration builds and the report builds.
7. The report HTML for the `interviewer` kind builds, names the delete-one-interviewer
   jackknife, and offers no scored file.
8. The app object builds with `shiny::shinyAppDir(".")`.

Also write `manager/phase2_click_through.md`: a numbered list of what Kevin should click on the
demo to see every card, the stale-card behaviour and a failed recode, in under 20 steps.

## 6. Report: `manager/phase2_report.md`

- Commits.
- Lines per file before and after, and the total against 8,712.
- Functions and files deleted.
- Each test, pass or fail.
- How long Fit and Use take on the demo for each design kind.
- Which bslib functions you used for the cards, with the installed version.
- Where this prompt did not match the code, and what you did instead.
- Questions for the manager.

Then stop. Do not start Phase 3.
