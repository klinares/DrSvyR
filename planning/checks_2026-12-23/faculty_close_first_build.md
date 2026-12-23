FACULTY CLOSE, harness-build, 23 December 2026. I edited no repository files and committed nothing.

**Verdict:** the arithmetic and the store migration are sound. Surv_estimatoR is not ready for a real user. I confirmed one wrong-estimate fault in the app and one honesty gap in the margin of error. The estimator also does not read the new store. All its own tests pass, so the tests do not see any of these three.

## 0. Fix before anyone uses it

**A. The app can report the complement of what the analyst asked for, with no warning. Confirmed by running.**
- For a 0/1 column the app always estimates the share equal to 1.
- With event `== 0` entered before the variable, the event is accepted, then dropped. The app gave 67.08%; `survey` gives 32.92% for `bin == 0`.
- With the variable entered first, the event is refused with only "'Event' does not apply now".
- The label reads "Proportion of bin" either way and never says which value counts as yes. The margin is unaffected, so nothing looks wrong.
- Cause: `fld_request()` and `fld_applies_event()` in `Surv_estimatoR/R/fields_estimator.R`.
- E10a is the package marked open_problems, and I used its last reviewer's leftover probe. I was not given its problem list, so I cannot say this is the only open item.

**B. Low interval coverage is measured but the app does not say so.**
- With 15 sampled districts, the 95% interval for a mean covers about 82% of the time.
- `coverage.csv` itself says "do not release this calculation on this kind of design without a warning".
- The review rule for means starts below 8 degrees of freedom; this design has 14. All 1,000 all-schools means were shown with no flag.
- My search of the estimate, checks, run and report code, the skills and the README found no coverage warning.

**C. EstimatoR is not connected to the new store.**
- `store_dir()` in `R/store_read.R` looks in `data/store`, then the old `SurvAI_Expert/data/store/mem/full`, never `store/export/full`.
- The agents' library tool also passes no design facts. So themes, sections and design facts from S4 to S8 are not used by EstimatoR.
- `EST_STORE_DIR` can point it at the new export. I did not test that.

**D. The app's own text is out of date.**
- Start here says "the results are not reviewed and there is no report". Methodology says "this version runs no faculty review and makes no report". The message after approving the figures says R's result "is not reviewed".
- All three are untrue once a key is used (`fields_estimator.R` lines 38 and 874, `tool_estimator.R` line 285).

## 1. Tests

Run with `Rscript --no-init-file <script>` from inside each folder, with the side library, an empty `.Renviron` and no key.

| Command | Result | Time |
|---|---|---|
| store: `tests/run_all.R` | PASS, 9 of 9 | 133 s |
| estimator: `tests/smoke.R` (includes all 17 contract rules) | PASS | 305 s |
| estimator: `tests/run_cases.R --out <scratch>` (the one command) | PASS; R table 949 of 949 | 516 s |
| estimator: the 12 other `test_*.R` | all PASS | 3 to 517 s each |
| estimator: `tests/coverage.R --n 50` | ran; writes nothing | 10 s |

- `tests/contract.R` run alone prints nothing. The contract result comes from `smoke.R`.
- The estimator README does not mention `run_cases.R`.
- No NHANES case was skipped.

**Retrieval: right document, 103 questions, keyword search**

| Store | hit@1 | hit@5 | hit@10 | MRR |
|---|---|---|---|---|
| Before | 0.602 | 0.816 | 0.932 | 0.710 |
| After | 0.602 | 0.816 | 0.932 | 0.710 |

The migration lost nothing and gained nothing.

**Retrieval: right section (new test)**

| Questions | n | hit@1 | hit@6 |
|---|---|---|---|
| Formula questions | 31 | 0.52 | 0.68 |
| Plain written questions | 36 | 0.06 | 0.17 |

- Design facts did not help on the 29 written questions that have one. Tags plus phrases: hit@6 0.17 against 0.21 for the question alone; 1 better, 4 worse, p = 0.375. That combination is still the default in `library_search()`.
- The support score does not separate answerable from unanswerable written questions: AUC 0.59, interval 0.44 to 0.74.
- The written-question labels were drafted by a model and not checked by Kevin.

**Estimates and margins (R)**
- NHANES: all 18 published percentages and all 18 standard errors reproduced at printed precision. I repeated this with my own `survey` code and also got 18 of 18.
- School samples: estimate, SE, interval and margin equal base-R formulas in 18 of 18 runs, reviewer on and off. That is a small set of distinct requests repeated three times.
- NHANES margins were checked against a base-R formula. There is no published margin to compare with.

**Planted wrong designs, 21 cases, caught by R alone**

| Document gives counts | Published figures typed | Stopped by a check | Caught by Match | Caught by nobody | Wrong numbers shown |
|---|---|---|---|---|---|
| yes | yes | 17 | 2 | 2 | 2 |
| yes | no | 17 | 0 | 4 | 4 |
| no | yes | 8 | 8 | 5 | 3 |
| no | no | 8 | 0 | 13 | 11 |

- No right design (7) was stopped in any setting.
- The two missed in the best setting are both an omitted fpc. In the worst setting the misses include NHANES with clusters left out.
- One typed figure can falsely reassure: with NHANES clusters left out and no counts, 1 of 18 single figures still "matched" over a wrong result.
- Match alone caught 282 of 360 fault-and-figure pairs with SEs at 2 decimals, and 123 of 360 with SEs at 0 decimals.

**Scripted roles: plumbing only, not evidence**
- 798 of 828 rows "passed"; the 30 misses come from the misbehaviour written into the script.
- "Declared design equals the truth, 21 of 21" is true by construction.
- "Reviewer caught 3 of 12 planted designs that reached it" is set by the script, not a measured rate.
- With and without the reviewer: planted designs that got estimates, 3 against 6 of 63. This is also scripted.

**Interval coverage (95% nominal, 1,000 samples, school population).** These figures are from the saved `coverage.csv`. I did not repeat the full run.

| Design | Mean, all | Mean, elementary | Share, all | Share, elementary |
|---|---|---|---|---|
| Stratified | 93.6% | 94.2% | 97.4% | 96.6% |
| 15 districts, right design | 82.8% | 81.6% | 91.8% | 93.5% |
| 15 districts, clusters left out | 41.6% | 45.6% | 83.2% | 88.4% |

My own 600-sample check of the 15-district mean gave 85.8% (simulation error 1.4 points), so the shortfall is real. It is one population with very unequal districts and does not transfer directly to NHANES.

## 2. Older tools

- template smoke: PASS, 136 s. SurvAI_Expert smoke: PASS, 41 s.
- I also ran two you did not ask for. Neither folder has changes in git.
  - **QuestionR: FAIL** on contract rule 1 only (`fields.R`, `chat.R`). The committed content is identical to the template; the working copies have Windows line endings and the template's have Unix ones.
  - **chaRt: FAIL** on 3 checks, 1,037 s. T5-1 is contract rule 1, with the same two files differing. I did not establish the cause of 7D-1 (button icons) or 12A-1 (loading without `av`); my side-library setup could be involved.
- **Same risk for Surv_estimatoR:** git here has `autocrlf=true`. Its copies match the template today, but a later checkout could change their line endings and fail its contract test. A `.gitattributes` rule for the shared files would prevent that; it is a root file, so Kevin's decision.

## 3. Git status

Branch `harness-build`. Only four untracked entries: `Surv_estimatoR/`, `store/`, `planning/MAP.md`, `planning/checks_2026-12-23/`. **Nothing changed outside store/, Surv_estimatoR/ and planning/.**

## 4. Content and loops

- **Respondent rows:** none found. I looked at the head of every CSV that git would track, and searched all trackable files for NHANES ids and exam weights. Two R files had one chance number match each. I did not trace those two numbers, but both files are code.
- **Passage text:** I compared every trackable file with all stored passages for 12-word overlaps. Only `store/tests/gold.csv` overlaps, including 4 lines that share short runs with book passages. It is byte-identical to `SurvAI_Expert/tests/gold.csv`, which git already tracks. Shorter quotations would not be detected.
- `store/markdown`, `catalog` and `export` are ignored by git.
- **Loops: one violation.** `Surv_estimatoR/tests/test_app_fields.R` line 333 has a `for` loop. There are none in either `R/` folder, `store/build` or `app.R`.
- The shared template files and the copied search files are byte-identical to their originals.

## 5. Frank read for Kevin

**Real evidence (scored by R)**
- The estimator reproduces NCHS figures and base-R formulas.
- R's checks stop most planted faults when the report states its counts, and wrongly stop none of the right designs.
- The store moved without loss.
- Leaving out clusters cuts coverage of a mean from about 83% to about 42%.

**Only plumbing**
- Everything about the postdoc and the faculty reviewer. No model ran, so there is no evidence that an agent can read a technical report, choose the right design, ask a good question or catch a bad one. The brief's central question, whether the reviewer adds anything, is unanswered.
- No one has watched a live run in a browser, and nothing was tried on Posit Connect.

**Three weakest points**
1. **The margin of error can be too small under the right design, and the app does not say so** (item B). Users rely on that number.
2. **With no counts and no published figures, R alone misses 13 of 21 planted faults and shows wrong numbers for 11.** Everything then rests on an untested reviewer.
3. **Finding the right section for a plain-language question mostly fails** (17% in the top six), and the design facts have not helped. This is the material the agent is meant to ground its decision in. The labels are unchecked, so the true figure could be better or worse.

The complement fault (A) is more urgent than any of these, but it is a small repair.

**What I would do next, in order**
1. Fix A, with a test for both entry orders and a label that names the event. Correct the text in D and remove the loop.
2. Add a few-clusters warning on the page and in the report. The threshold is Kevin's decision; 8 is too low on this evidence.
3. Connect EstimatoR to `store/export/full`, pass the design facts, and rerun the tests.
4. Kevin checks the 36 written questions and their labels. Then test vector search and re-ranking at work before tuning keywords further.
5. Kevin runs a small live test at work: about 6 cases, three times each, reviewer on and off, starting with the documents that give no counts. `run_cases.R --replies live` exists for this but has never been run live.
6. Hold ExpeRt, QuestionR and the website until step 5 is read.

**commons, btw, skills, ellmer:** nothing in these runs blocked them. The S7 side library is still needed for btw and shinychat, and `app.R` does not set it. Tool choice and structured replies on real models are untested.

Logs and results: `C:\Users\keval\AppData\Local\Temp\claude\s\888068800448\scratchpad\lead_close` (temporary folder).