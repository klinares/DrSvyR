FACULTY CLOSE 2, harness-build, 23 December 2026. I edited no repository files and committed nothing. File hashes under Surv_estimatoR, store, template and SurvAI_Expert were the same before and after my runs.

**Verdict:** all three fixes hold, every test passes, and no number moved. The app no longer reports the complement of what was asked. The estimator can now go to Kevin for a supervised trial. It is still not proven with a real model.

## 1. Tests

Run from inside each folder with `Rscript --no-init-file`, the side library, an empty `.Renviron` and no key. No paid call was made.

| Command | Result | Time |
|---|---|---|
| store: `tests/run_all.R` | "9 of 9 passed." | 149 s |
| estimator: `tests/smoke.R` | "All checks passed." | 354 s |
| estimator: `tests/run_cases.R --out <scratch>` | exit 0; R table 949 of 949; scripted table 798 of 828 | 525 s |
| estimator: all 14 `tests/test_*.R` | all exit 0 | 3 to 472 s each |
| template: `tests/smoke.R` | "All checks passed." | 130 s |
| SurvAI_Expert: `tests/smoke.R` | "All checks passed." | 41 s |

- The case results file (2,791 rows) is identical to last night's.
- The 30 scripted misses are the ones written into the script. That table is still plumbing, not evidence about a model.
- No NHANES case was skipped.

## 2. The three fixes

**A. Complement fault: fixed.** I reran the 0/1 column in the app, using the 15-district sample.

| Event | Event entered first | Variable entered first | `survey` directly |
|---|---|---|---|
| `== 0` | 28.96%, SE 3.30 | same | 28.96%, SE 3.30 |
| `== 1` | 71.04%, SE 3.30 | same | 71.04%, SE 3.30 |

- The label now names the event: "Share with bin equal to 0".
- A 0/1 column can no longer be approved without an event.
- An event that does not fit (`== 2` or `== Yes` on a 0/1 column, `== 0` on a TRUE/FALSE column) is refused in both orders. With the event first, the refusal comes at Approve: "Nothing was approved. R refused Event: ...".
- Missing values, text, factor and labelled 0/1 columns also gave the right side.
- Minor: `== false` in lower case is refused, and `in 0, 1` is accepted and shows 100%. Neither misleads.

**B. Few-clusters caution: works, but it is broad.**
- The rule is below 30 degrees of freedom. It adds a note only; it changes no number and holds nothing back.
- The 15-district design (14 degrees of freedom) shows: "caution, the margin of error is likely too small: only 14 degrees of freedom (sampled clusters minus strata)". The tests confirm it on the page, in the report and in the table the reviewer sees.
- **NHANES has 15 degrees of freedom, so all 18 percentages, and the overall mean I ran, carry the caution.** They stay "shown". Any single two-year NHANES analysis under this design will carry it.
- The stratified school sample does not carry it. The two-stage sample (39 overall, 34 for elementary schools) does not either.
- My judgement: showing it is right for the 15 districts, where about 82% coverage was measured. For NHANES "likely too small" says more than we know, because coverage was never simulated for that design. "May be too small" would be safer there.

**C. Store: connected.**
- With no setting, the estimator read `../store/export/full` (with sections, 473 documents, version fc5eaf6d...). The committed version read the old `SurvAI_Expert` export.
- The run log now names the folder and version. Design facts are passed and logged.
- The facts do not widen the search, because last night's test showed no gain. So the connection is right, but finding the right section is no better: still 17% in the top six for plain questions.
- One library call in the test returned about 17,000 characters, because whole sections come back. That will add to the cost of live runs.
- A published app needs `store/export/full` copied into `Surv_estimatoR/data/store`. That folder does not exist yet.

The out-of-date text (item D) and the one loop in the tests are also corrected.

## 3. Did any number move? No.

- I ran the committed and the changed code on the same 46 result rows: 27 school rows, the 18 NHANES percentages and one NHANES mean. Estimate, SE, interval, margin, degrees of freedom, counts and status are identical.
- NHANES: 18 of 18 percentages and 18 of 18 standard errors match the published figures at printed precision.
- School samples, overall mean and share equal to direct `survey` results:

| Sample | Mean | SE | Margin |
|---|---|---|---|
| Stratified | 662.29 | 9.41 | 18.56 |
| 15 districts | 644.17 | 23.54 | 50.49 |
| Two-stage | 670.81 | 30.10 | 60.88 |

- I did not rerun the full coverage simulation. No calculation changed.

## 4. Code rules and git

- **Loops:** none. I searched the text and also parsed 64 R files (estimator `R/`, tests and `app.R`; store `R/` and `build/`). There are no duplicate function names in the estimator's `R/`.
- The eight shared template files and the seven files copied from `store/` are byte-identical to their originals.
- Nothing is staged. All changes are inside `Surv_estimatoR/`.
- **Changed, 16 files (+452, -54):**
  - `app.R`, `README.md`
  - in `R/`: `estimate`, `fields_estimator`, `measures`, `report_estimator`, `report_rules`, `roles`, `run_estimator`, `store_read`, `tool_estimator`, `tool_run`
  - in `tests/`: `test_app_fields`, `test_estimate`, `test_read`, `test_report`
- **New, 6 files:** `R/design_facts.R`, `R/library_search.R`, `R/search_log.R`, `R/support.R`, `tests/test_store.R`, `www/design_facts.csv`.
- Git warns that it will change the line endings of the changed files. The shared-file risk from last night is still there.

**Not done:** no live model, no browser, no Posit Connect. I did not rerun QuestionR or chaRt, which failed last night. I did not repeat the search for respondent rows and passage text on tonight's new files.

## 5. Open for Kevin

1. **Commit tonight's changes?** They are uncommitted.
2. **The caution:** is 30 the right threshold, and should it say "likely" or "may be"? Only about 14 and 197 degrees of freedom were simulated. A simulation at 20, 30, 40 and 60, and one shaped like NHANES, would settle it.
3. **A live test at work:** about 6 cases, three times each, reviewer on and off. Start with documents that give no counts. Whether the reviewer adds anything is still unanswered.
4. **The weakest case is unchanged:** with no counts and no published figures, R alone misses 13 of 21 planted faults and shows wrong numbers for 11.
5. **Check the 36 written retrieval questions and their labels** before anyone tunes the search.
6. **Line endings:** approve a `.gitattributes` rule for the shared files. Line endings are why QuestionR fails its contract test. chaRt's other two failures are unexplained.
7. **Before publishing:** copy the store export into the app folder, and decide how the app will find the S7 side library.

Logs and scripts: `C:\Users\keval\AppData\Local\Temp\claude\s\888068800448\scratchpad\lead_close2` (temporary folder).