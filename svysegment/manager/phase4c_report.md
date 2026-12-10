# svysegment Phase 4c report: the degrees of freedom, and cut recodes

2026-12-09, Claude Code. Written by a new worker session: the earlier one could not be found, so
this one started from the files in this folder. `answers_phase4.md` was read first. No model
calls. `R/engine.R` was not edited. Nothing has been pushed. Nothing is marked BLOCKING.

## 1. The degrees of freedom

**Answer: the 81 was a test artefact (the first of the three cases). `survey::degf()` gives 83
for the interviewer design. The app's intervals for that design were computed with 83 all
along. No estimate and no interval changed in this phase.**

### 1.1 Each kind on the demo, whole frame

From `build_design_frame()` then `build_rep_design()` on the whole frame (design columns plus
item columns, as card 1 builds it). The rank is `qr(weights(rep_des, "analysis"), tol = 1e-5)$rank`,
which is what `survey::degf()` takes one from.

| Kind | PSUs | Strata | Replicates | Rank of the replicate weights | `survey::degf()` |
|---|---:|---:|---:|---:|---:|
| documented | 84 | 3 | 84 | 82 | 81 |
| interviewer | 84 | 1 | 84 | 84 | 83 |
| groups | 50 | 1 | 50 | 50 | 49 |

Each is PSUs minus strata, as a stratified jackknife should give.

### 1.2 What the Workspace computes

`state$measure` is what `use_count()` returns on card 1's Use. It builds the replicate design
with `build_rep_design()` from `state$design_dat` plus the item columns, and
`measurement_se()` stores `as.integer(degf(rep_des))` of that design. Called for each kind with
the same search:

| Kind | `measure$degf` | `measure$replicates` |
|---|---:|---:|
| documented | 81 | 84 |
| interviewer | 83 | 84 |
| groups | 49 | 50 |

So the Workspace's figure for the interviewer kind is 83, from the interviewer replicate design.

### 1.3 Where the 81 came from

`tests/smoke.R` built its report states with

```r
full_state = function(dd, kind, measure) c(st, list(..., design_dat = dd, ..., measure = measure, ...))
```

`st` already had elements named `design_dat` and `measure` (the documented design's). `c()` on
two lists keeps both, and `$` reads the first. So the state called "interviewer" in 2b-3 and
P4-3 had:

- `names(s9)`: `design_dat` twice and `measure` twice;
- `s9$measure$degf` = 81 and `s9$design_dat` with 3 strata: the documented design's.

The report printed `state$measure$degf`, so it printed 81. The Phase 4 report's sentence
"`survey::degf()` of the replicate design gives 81 for 84 interviewers" was wrong: that figure
was never the interviewer design's. Phase 1's test 2 (83) was right.

The same fixture also gave those "interviewer" reports domain estimates from the documented
scoring design. The checks made on them were about wording and still pass on a correct state.

### 1.4 Can the app itself carry a `measure` across designs?

No. Check design, when the map, the kind or the quota box differs, sets `measure`, the
scoring design, the domains and the rest to NULL before storing the new frame (`ui_data.R`,
the `input$check` observer). New check P4c-2 drives `mod_design_server` with a documented state
holding intervals and domains, presses Check design as interviewer, and finds both NULL and the
checks row reading 83.

### 1.5 The fix, and one place

- **The fixture:** `full_state()` now replaces `st`'s elements instead of appending, and the
  interviewer reports take their domain from a scoring design built on the interviewer frame
  (`score_all()` then `estimate_domain()`).
- **One place:** the degrees of freedom are `survey::degf()` of the replicate design that
  `build_rep_design()` makes. Nothing computes "PSUs minus one" any more.
  - New `design_degf(design_dat)` in `R/data.R` builds that design from the design frame and
    returns its `degf()`, or NA when the frame cannot make a design (a stop row is shown then).
  - **Design screen:** the "Degrees of freedom" row of `design_checks()` reads `design_degf()`.
  - **Status strip:** it did not show the figure. It now reads "…, 84 interviewers, 83 degrees
    of freedom, model-based", from `design_degf(state$design_dat)`, held in a reactive so the
    strip's 4-second refresh does not rebuild the design.
  - **Intervals:** unchanged. `measurement_se()` and `domain_estimates()` call `degf(rep_des)`
    on the replicate design they are given, which is the same call on the same design.
  - **Report:** prints `state$measure$degf`, the figure the intervals used; without intervals,
    `design_degf(state$design_dat)`.
- The documented kind still has no "Degrees of freedom" row on the Design screen, because its
  checks table must stay identical to the Phase 1 reference. `design_degf()` gives 81 for it.

## 2. Long cut recodes

A variable recoded by cut points prints each group as a range in the report's recode table:
"16-29 | 16 to 29" (first to last value present in the file), not the list of values. Card 4's
Apply stores `cut` on the domain so `recode_table()` knows. Excluded values and Not stated
print as before, and a map written value by value still lists its values.

## 3. From Phase 4b

Nothing to do.

## Lines (`app.R` and `R/*.R`)

| File | Phase 4b | Phase 4c |
|---|---:|---:|
| R/data.R | 1,039 | 1,047 |
| R/results.R | 1,343 | 1,345 |
| R/ui_workspace.R | 1,170 | 1,171 |
| Every other file | 4,563 | 4,563 |
| **Total** | **8,115** | **8,126** |

Up 11, within the limit of 15.

## Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

The full run passed (exit 0). Both references are reproduced (test 1 and P2-2), so the
documented design's checks, intervals and domains are as before. The full search took 124 s.

- **P4c-1**, for documented, interviewer and groups, with 81, 83 and 49 written in:
  - `design_degf()` of each design frame;
  - the Design screen's row (83 and 49; none for documented);
  - `survey::degf()` of `build_rep_design()` on the whole frame;
  - `use_count()`'s `measure$degf`;
  - the domain stage's `degf` and its Wald `df` (documented 81, interviewer 83);
  - the interviewer report state: `measure$degf` 83, one stratum, no duplicated name;
  - the report's "Degrees of freedom the intervals use" cell (interviewer 83, groups 49);
  - the report writer's evidence: "84 replicates and 83 design degrees of freedom".
- **P4c-2:** Check design under another kind clears the intervals and the domains.
- **P3-5** also checks the strip: "84 PSUs, 81 degrees of freedom, design-based".
- **P4-2** also checks the cut range, and that the list of ages is gone.

## Commits (branch `phone-workspace`)

1. `svysegment phase 4c: degrees of freedom from the replicate design in one place; cut recodes as ranges`
   (`R/data.R`, `R/results.R`, `R/ui_workspace.R`, `tests/smoke.R`)
2. `svysegment phase 4c: report` (this file; `QUEUE.md`, `answers_phase4.md` and
   `phase4d_prompt.md` as the manager left them)

## Questions (none BLOCKING)

1. **The strip now shows the degrees of freedom.** The answer listed the strip among the
   places that read the figure, and it showed none, so I added it. Say if it should go.
2. **A "Degrees of freedom" row for the documented kind** on the Design screen would mean
   remaking `tests/reference_phase1.rds`, whose checks table has no such row. Not done.
3. **Not tested in a browser**, as before: the strip and the Design screen were driven through
   `shiny::testServer`.

Going on to Phase 4d, as the queue says.
