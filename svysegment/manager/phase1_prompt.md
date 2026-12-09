# svysegment Phase 1: phone surveys (no model calls)

Read `manager/DESIGN.md` first, sections 1, 3 and 8. This phase adds two design kinds and changes
wording. It does not touch the model, the chat, the layout or `R/engine.R`.

## 0. Before editing anything

1. Report the current branch and `git status`. Create branch `phone-workspace` from it.
2. Add `manager` to `.rscignore` so this folder is not deployed.
3. Record lines per file: `R/*.R` and `app.R`.
4. Save a reference from the unedited code to `tests/reference_phase1.rds`, using the demo survey
   and the design the demo uses today. It must hold enough to prove nothing moved:
   the design frame, the `design_checks()` table, `degf()` and the replicate scale factors from
   `build_rep_design()`, and the intervals from one small fit (the smoke test's six items, 3
   segments, 40 starts) through the same functions the Model screen calls. Say in the report
   exactly which functions you called.

## 1. The design kind

On the Design screen, above the variable selectors, add one choice, "How was this sample drawn?":

| Value | Label | Selectors shown |
|---|---|---|
| `documented` | Strata and sampling units are in the file | id, stratum, sampling unit, weight (as today) |
| `interviewer` | Phone survey with an interviewer ID | id, interviewer, weight |
| `groups` | Only a weight is in the file | id, weight |

Default `documented`, so the demo behaves as it does now.

Below it, one tick box: "Respondents were selected by quota, not at random". It changes wording
only (section 4).

Store both in `state` (`design_kind`, `design_quota`) and carry them into `cfg` when the
configuration is built, so they are frozen at Review and reach the report.

## 2. The design frame

`build_design_frame()` still returns `id`, `strata`, `psu`, `wt`, so nothing downstream changes.

- `interviewer`: `psu` is the interviewer column through `design_key()`; `strata` is the constant
  `"all"`.
- `groups`: `strata` is `"all"`; `psu` is one of `DESIGN_GROUPS` (a constant, 50) groups. Assign
  them without the random number generator, so the result does not depend on row order or on
  session state: order respondents by `digest::digest()` of their id, then deal them into groups
  in turn. If there are fewer than `2 * DESIGN_GROUPS` respondents, use `floor(n / 2)` groups.
- `documented`: unchanged.

Do not edit `build_rep_design()`. One constant stratum with two or more PSUs passes its check,
and `JKn` with one stratum is the delete-one jackknife.

## 3. The checks

`design_checks()` takes the kind. For `documented` its table must be identical to the reference.
For the other two:

- Drop the "Strata" and "Smallest stratum" rows.
- `interviewer`: rows for the number of interviewers; the fewest, median and most interviews per
  interviewer; the share of all interviews done by the busiest interviewer; and the degrees of
  freedom (PSUs minus one).
- `groups`: rows for the number of groups and the degrees of freedom.
- **stop** when any respondent has a missing interviewer ID (state the count), and when there are
  fewer than 2 PSUs.
- **warn** when the degrees of freedom are below `DESIGN_DF_WARN` (a constant, 30), and when one
  interviewer did more than `DESIGN_SHARE_WARN` (a constant, 0.20) of the interviews.

Put both constants at the top of the file with a comment saying they are working conventions of
this project, not figures from the literature.

`assert_design_ok()` is already called at Review; the new stop rows take effect there with no
further change. Confirm that in the report.

## 4. The wording

Today the text says "stratified jackknife", "strata", "sampling units" and "margin of error" in
fixed strings. Find every one (at least: the verdict on the Design screen in `R/ui_data.R`; the
configuration summary in `R/model.R`; `R/results.R` near lines 802, 824, 892, 1004, 1023 and
1041; the help text in `R/core.R` and `R/ui_help.R`; `www/ai_reflexes.md` line 47; `README.md`).

Write one function, `design_words(kind, quota, n_psu, n_strata)`, that returns the phrases the
text needs, and have every place call it. Do not scatter `if (kind == ...)` through the files.

| Kind | Method | What it reflects |
|---|---|---|
| `documented` | a stratified jackknife over N sampling units in H strata | the survey's design: strata, clusters and weights |
| `interviewer` | a delete-one-interviewer jackknife over N interviewers | the weights, and how much answers vary between interviewers; it is not sample clustering, and weighting adjustments are treated as fixed |
| `groups` | a delete-one-group jackknife over N random groups of respondents | the weights only; weighting adjustments are treated as fixed |

With the quota box ticked: say the intervals are model-based and hold if selection is unrelated
to the answers once the weighting variables are accounted for; do not use "margin of error".

For `documented` with the box unticked, the rendered text must read as it does today.

## 5. Caches

A change of design kind, PSU column or quota box must invalidate the intervals and everything
after them. It need not invalidate the search or the fit, which do not use the design. Check how
`cached()` and `model_key()` are used for the intervals and report what you found; change the
smallest thing that makes this true.

## 6. Tests (add to `tests/smoke.R`, no model calls)

1. `documented` on the demo: everything saved in `tests/reference_phase1.rds` is identical.
2. `interviewer` on the demo, using the demo's sampling-unit column as a stand-in interviewer:
   the design builds, the number of replicates equals the number of interviewers, and the degrees
   of freedom equal that number minus one. The small fit's intervals are finite.
3. `groups` on the demo: 50 replicates, 49 degrees of freedom, and the group of every respondent
   is the same after the rows are shuffled.
4. A missing interviewer ID gives a stop row, and `assert_design_ok()` refuses it.
5. `design_words()` returns the three methods above, and with `quota = TRUE` its text does not
   contain "margin of error".

## 7. Report: `manager/phase1_report.md`

- Branch and commits.
- Lines per file, before and after, and the total.
- Each test, pass or fail, with the numbers for tests 2 and 3.
- Every string you changed, by file.
- What you found about caches (section 5).
- Anything in this prompt that did not match the code, and what you did instead.
- Questions for the manager.

Then stop. Do not start Phase 2.
