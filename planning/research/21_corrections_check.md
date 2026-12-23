# 21 · Check of the corrected documents

22 December 2026. After the audit (research/20), one worker rewrote each document and a second worker of the other tier checked it. This file holds what each worker said it changed and what the checker found still wrong.

## 14_home_specification.md

Checker model: `claude-opus-5-6`. Audit findings addressed, by the checker's count: 7.

### What the reviser reported

claude-sonnet-5-6

File revised: D:\repos\SurvAI_brainstorm\14_home_specification.md

**Changed**
- Sentence box: the model returns only "have" and "want"; R's table supplies the tool and the reason. The "cannot send someone without data to a data tool" claim is replaced by the measured misreading rate. Added max_times = 1, the 300-character cap, the do-not-paste line, the table-like refusal, the fallback, and no chat or follow-up (consistency 4; mockup 0, 1, 16).
- Tests: three pooled runs, about 510 calls, pooled pass marks, and what a pass would not show (consistency 7).
- Work model: cheapest in the work profile, tested there by the owner; box off if none is approved (consistency 11).
- Framework text: methods.json is the master read by the website and Home, pending the owner's approval. The frameworks.json script proposal is removed. Found-data definitions must come from that file. A reference per component is in the panel and rule 7 (consistency 19; mockup 2, 9, 10).
- Added the "When the answer is no" table (completeness 9).
- Also: cards and panels share one mapping with built/planned/not covered status (mockup 8, completeness 8); narrower claims on the landing page (mockup 3, 15); phone-width requirements (mockup 11, 13); "Match" wording; public-use-only line (completeness 16); link to mockup v3; "Change history" replaces "Changed after review".

**My choices beyond the agreed decisions, for the coordinator to confirm**
- "Placed correctly" means both "have" and "want" are correct.
- Home writes its own fence that strips every < and >, so it does not depend on the held chat.R fix.
- The work key box is not needed when the sentence box is off.
- Home's copy of methods.json is checked against the website's file.
- New limitation noted: the reply has no "I cannot tell" value.
- New fact from llm.R: the template reads the environment key only when app.R sets SERVER_KEY, so Home must set it.

**Not applied**
- Drawing faults in the mockup rows (SVG coordinates, ARIA tabs, heading levels, report tab): the fix belongs in the mockup, which is not my file.
- The second option in completeness 9 (move Home after EvaluatR): the build order is in doc 11. Home ships with the fallback instead.
- Next-step tables for refusals inside EvaluatR and EstimatoR: noted in doc 14 as needed in each tool's spec.

**Not checked**
- The work server (signed-in user, process count).
- Whether the template's model call works unchanged with Haiku 5.5, and whether ellmer retries on its own.
- The Groves book (the name match is the audit worker's, from a reproduction).
- The cost figure, which is doc 17's estimate.
- The mockup was not opened or rendered.

**Ran or read myself**
- R: the two fence inputs and the 95% bound (script D:\repos\SurvAI_brainstorm\data\fix_14_checks.R).
- Read: template llm.R, chat.R around line 155, and the eight found-data entries in methods.js.

**For other documents**
- README-v3.md still says the judge passes 93 in 100 and calls uncommitted work that the audit says is committed.
- D:\repos\SurvAI_brainstorm\17_test_protocol.md already matches the router test in doc 14.

### Still wrong, by the checker

1. **Medium.** The key messages and one of Home's rules do not match the shared code that Home is told to use byte for byte. (a) The page promises that a rejected key shows 'That key was not accepted' and that the service's error text is never shown. The template's key box prints the service's error text. (b) With the environment key, the box does not say 'Access found', and nothing in it says 'Signed in as'. (c) Rule 9 says nothing is fetched from an outside address at start-up, but the key check contacts the model endpoint when a session opens with a server key.
   - Evidence: Doc 14 line 74: 'Home uses the key box and the status line from those files' and 'the two files match the template byte for byte'. Line 154: 'That key was not accepted'. Line 114: 'The service's error text is never shown.' Rule 9: 'Nothing is fetched from an outside address at start-up or on the page.' In D:\repos\DrSvyR\template\R\llm.R, check_connection() lines 50-52 build 'The endpoint did not answer with this key. It said: ' plus the error text, and line 115 shows it with status_line('bad', r$message). Line 68 prints 'This copy uses the server's own key'. Line 113 prints 'Paste one to use the chat; every field can also be filled by hand', but Home has no chat and no fields. Line 106 runs the check once when the session opens. I read the code; I did not run it.
   - Fix: Say that Home passes its own check function to mod_key_server(), which has a 'check' argument (llm.R line 83), so the rejected-key message is Home's own. For the wording fixed inside the shared file, either quote the real text in the key table, or say Home writes its own key panel or that the shared file needs an owner-approved change. In rule 9, add the exception: 'except the free key check, which contacts the model endpoint'.
2. **Low.** Completeness finding 8 is only partly carried in. The body gives each tool-and-component pair a status and says only 'built' is shown as working, but none of the ten rules or listed tests checks it. The gaps the audit asked to be named are mostly absent: translation, imputation variance, mode effects, undercoverage without a benchmark, and error in model-drafted text.
   - Evidence: Line 54: 'Each tool-and-component pair has a status: built, planned or not covered. Only "built" is shown as working.' Rules 1 to 10 and the tests table do not mention status. The audit's fix: 'A test should fail if a component names a calculation that is not registered. Add explicit rows for translation, linkage, imputation variance, invariance, mode effects, frame undercoverage without benchmarks, and AI-drafted interpretation.' The document names only linkage (line 56) and scale invariance (line 54).
   - Fix: Extend rule 7: a pair not marked 'built' cannot be shown as working, and a 'built' pair must name a calculation or rule that exists in that tool. Add a line listing the gaps the limit lines must name: translation, linkage, imputation variance, invariance, mode effects, undercoverage without a benchmark, and model-drafted wording.
3. **Low.** The router test is not specified identically in docs 14 and 17. Doc 14 does not state the minimum number of clear no-data sentences and uses 50 as an illustration, with a different bound. Doc 14 also defines a correct case as both values correct, while doc 17 says only 'placed correctly', which can be read as the right tool. The two readings can give different scores, because several cells lead to the same tool.
   - Evidence: Doc 14 line 202: 'With 0 failures on 50 clear no-data sentences, the true rate could still be up to about 6% ... 50 is an illustration'. Doc 17: 'at least 40 [mine]' and 'with 40 such sentences ... about 7%'. Doc 14 line 195: 'Clear cases with both values correct: at least 95%'. Doc 17: 'Clear sentences placed correctly | At least 95% (285 of 300 if 100 are clear)'. The 6% figure itself reproduces: I ran fix_14_checks.R and it gives 0.058 for n = 50.
   - Fix: In doc 14, state 'at least 40 clear no-data sentences, fixed before the run' and give the 40-sentence bound (about 7%). Say in doc 14 that 'placed correctly' means both values correct, and ask the coordinator to add the same definition to doc 17.

## 15_handover_and_department_folder.md

Checker model: `claude-opus-5-6`. Audit findings addressed, by the checker's count: 10.

### What the reviser reported

claude-sonnet-5-6

I rewrote D:\repos\SurvAI_brainstorm\15_handover_and_department_folder.md. The only other files added are two read-only R scripts, D:\repos\SurvAI_brainstorm\data\fix_15_help.R and D:\repos\SurvAI_brainstorm\data\fix_15_design.R.

**Changed**
- Rules 7 and 8 now match decision 6: checksum over exact bytes and droppable; fingerprint for design declaration and quality profile only, with a warning and recorded override on a hash mismatch.
- Earlier review fixes are folded into the body (rules, layout, one reporting-skill path, `data/department/` for data files only). Both old sections are replaced by "Change history".
- Question flags: one row per question reviewed, plus all the decision 6 fields. I added a "not reviewed" state and questionnaire-level flags, because QuestionR's `R/review.R` and `evaluate.md` have both.
- "Which tool takes which part" now has separate Writes and Reads rows that match the Part 1 table.
- The design declaration is a field table (completeness 0).
- Codebook and data design D0 to D9 are added as drafts (completeness 1), and so is an "ExpeRt's part" subsection (completeness 13).

**Audit points not applied, or applied differently**
- Round independence and subpopulation (completeness 0) are assigned to a run request, not the declaration, following the verifier's note. The run request is not specified anywhere yet.
- Retention of superseded calculation versions (completeness 4) was not one of my rows. I only noted that it is unspecified.
- Choices I made that no decision covers, for the owner to check:
  - Version 0 requires a weight column.
  - Totals are refused when calibration status is unknown.
  - Unequal-probability sampling without replacement is out of version 0.
  - ExpeRt stays outside the full contract.

**Not checked**
- The R checks covered the `svydesign` and `svrepdesign` help (survey 4.5) and a few short runs. None of the proposed field tests is built. I did not check that `calibrate.formula` gives correct standard errors, or how to pass certainty units to the package.
- I did not read chaRt's codebook format; the document attributes it to the audit's verifier.
- Nothing about the work server (R processes, `digest` or `openssl`) is checked.

**For the owners of other files**
- 18 line 3 still quotes doc 15 as saying the hypothesis list "does not exist yet". Doc 15 now says 18 is a first draft of it.
- 18's last item relies on the file's timestamp. Doc 15 now says the date and slots do not prove the prediction came first.
- Docs 04, 08, 09 and research/13 still name `design.yaml`, `codebook.yaml` or `datadesign.yaml`. Doc 15 says to read these as JSON.
- README-v3 line 46 may want to mention the two draft file kinds.

### Still wrong, by the checker

1. **Medium.** The proposed test for the finite population correction is wrong for later stages. It would refuse a correct two-stage design. At stage 2 the population count is constant within each first-stage cluster, not within a first-stage stratum. This error came in with the new field table.
   - Evidence: Line 68: `fpc` is given 'per stage', and the test is 'Constant within stratum; size at least the sampled count...'. I ran survey 4.5 on apiclus2, the package's own two-stage example, which has no strata. `fpc2` takes 13 distinct values across the file and exactly 1 value within each `dnum`. `svydesign(id=~dnum+snum, fpc=~fpc1+fpc2, data=apiclus2)` runs normally (mean api00 670.81, SE 30.099). The written test would fail it.
   - Fix: Change the test to: 'Stage 1: constant within stratum. Later stages: constant within the unit selected at the stage before (and within that stage's stratum, if there is one). Size at least the number of units sampled there, or fraction above 0 and at most 1.'
2. **Medium.** The closing recommendation puts off the codebook until 'before EvaluatR is built', but this document makes EstimatoR write and read the codebook, and the roadmap builds EstimatoR first. The gap the audit raised (completeness 1) would still block EstimatoR.
   - Evidence: Line 251: 'Treat the codebook, data design and ExpeRt sections as drafts to be finished before EvaluatR is built.' Line 15 lists EstimatoR as both writer and reader of the codebook. Line 141 says 'the labels in EstimatoR's report both depend on it', and line 88 puts imputation flags in the codebook. Doc 11's order of work has step F EstimatoR version 0 and step H EvaluatR version 0, and says 'EstimatoR comes before EvaluatR'.
   - Fix: Write: 'Finish the codebook before EstimatoR is built, because its labels and imputation flags come from it. Finish the data design before EvaluatR is built. Finish ExpeRt's part before it writes its first calculation request.'
3. **Low.** The replicate-weight table does not say what happens to `scale` and `rscales` for the `Fay` type. Fay is in neither the 'required' list nor the 'not allowed' list. The package discards a supplied value for Fay without any warning, so the tool would not notice.
   - Evidence: Line 80: required for '`other`, `JK1`, `JKn`, `bootstrap`. Not allowed for `BRR`, `ACS`, `successive-difference`, `JK2`'. The svrepdesign help covers BRR and Fay in the same paragraph and says scale and rscales 'will be ignored (with a warning)'. I ran survey 4.5 with type='Fay', rho=.3, scale=2, rscales=rep(1,15). It returned scale 0.136 with no warning, while the same scale with BRR did warn.
   - Fix: Add `Fay` to the 'Not allowed for' list, and note that the package ignored a supplied scale for Fay without a warning when run, so the tool must refuse it itself.
4. **Low.** The list of facts that doc 16 needs from the run request is given as complete ('Two things') but leaves some out. Doc 16 rule 8 also needs three user confirmations about the pair of rounds, and these are not properties of one design either.
   - Evidence: Line 88: 'Two things [16] needs are not properties of one design, so they belong in the run request, not here: whether two rounds are independent, and which subgroup is estimated.' Doc 16 rule 8: 'unless the user has confirmed three things: the question wording, the mode and the sample design did not change.' No field in the declaration or the codebook draft holds these.
   - Fix: Rewrite as: 'Some things 16 needs belong in the run request: which subgroup is estimated; and, for two rounds, whether the samples are independent and whether the wording, the mode and the sample design stayed the same.'
5. **Low.** A pointer in the field table is wrong. The `calibrated` row sends the reader to 'the two rows below' for its test, but only the next row is about calibration. The second row below is `match`.
   - Evidence: Line 55: '`calibrated` ... See the two rows below'. Line 56 is `calibration_controls`. Line 57 is `match`.
   - Fix: Change to 'See the next row', or state the test here: 'If yes, the next row must be filled.'

## 16_report_rules.md

Checker model: `claude-sonnet-5-6`. Audit findings addressed, by the checker's count: 14.

### What the reviser reported

claude-opus-5-6

**Files written**
- `D:\repos\SurvAI_brainstorm\16_report_rules.md` (revised)
- `D:\repos\SurvAI_brainstorm\data\fix_16_checks.R` (new; re-runs every [run] figure on R 4.6.1, survey 4.5, api data only)

**What changed**
- **Rule 1:** rewritten from NCHS Series 2 No. 175.
  - It has three outcomes: shown, review, held back. The thresholds are exact, including "at least 30 points".
  - It adds the capped effective size, the complement note, the review step below 8 degrees of freedom, and an explicit choice at 0% and 100% (relative-width test not applied, estimate sent to review).
  - It is labelled as read by one worker and confirmed by a second, not by the adviser.
- **Counts:** follow No. 200 (10 cases, 160% relative width). Totals of an amount and means are labelled local practice. The departure from agency practice for means is stated.
- **Rule 3:** the tool's own Korn and Graubard function, the formula, the package's two problems (no cap; whole-design row count) and a test list.
  - The high-school example is now 4.7% to 50.8%. The old 5.6% to 47.8% was the package's uncapped answer.
  - I reproduced the 0.5 to 0.5 package case. The tool's formula gives 64.6% to 77.5%.
- **Rules 2, 4, 6, 8, 9:** the accepted corrections are now in the bodies.
- **Rule 7:** has an order of priority. The column rule wins, and only the lead may round further, with "about".
- **Rule 6:** bans "very likely higher".
- **New rules 15 and 16:** calibration, and a single cluster within a group. In my run, a group resting on one cluster came back with a standard error of 0 and no error message.
- **Rules 1 to 14 keep their numbers.** The heading now says "Six more".
- **New sections:** the settings table (18 settings), the run record with a reproduction test, "What I am unsure of" rewritten, and "Change history".

**Additions of mine for the owner to check (labelled [mine] in the text)**
- A difference is held back if either side is.
- Counts use the smaller of the standard's degrees of freedom and the group's. This is more cautious than No. 200.
- A declared replicate-weight degrees of freedom is not recounted for a group (14 stays 14, against 7), so the tool uses the smaller.
- Every difference in the report counts as one set for Bonferroni.
- The effective size for the 30-case test leaves out the t factor, because page 3 of the standard defines it that way. The interval includes the factor, as in decision 8.
- The allowed ranges in the settings table are mine.

**Audit points not applied**
- Completeness rows 5, 10, 14, 15 and 16 (change policy, no-model fallback, redraft limits, release criteria, clearance status). They were outside my assigned rows. The record does hold the text as produced, edits and confirmation time.
- The audit's "Four more" heading, because rules 15 and 16 make it six.

**Needed in other documents (not edited)**
- **Doc 15** should list `data/department/report_settings.json`, a codebook field for "zero means none", and a declared public-use marker.
- **Doc 15's** `calibrated` = unknown row refuses totals only. Doc 16 refuses totals and counts.
- **The mockup's** headline "662", chart labels "678 / 634 / 662" and "644 to 681" break rule 7.
- **Doc 04** still has ratios in version 0. Doc 16 says it replaces that.

**Not checked**
- Whether the package's design effect for a total is the one No. 200 intends.
- Korn and Graubard (1998): not read by anyone.
- The NHANES tutorial: I did not reopen it and relied on the two auditors. I did read the extracted text of No. 175 and No. 200, and page 3 of No. 175 as an image.
- The interval function: it is a sketch with no independent hand calculation. It matches the package on a clustered example where neither fault applies.
- Interval coverage with few clusters, and t intervals for differences between proportions near 0% or 100%.

### Still wrong, by the checker

1. **Medium.** Three figures marked [run] do not reproduce at one decimal. They look like a second rounding of the 4-decimal printout, which also breaks the document's own rule 7.1 (round once).
   - Evidence: Doc: 'capped 76.8% to 87.7%' and '5% with an interval of 1.8% to 10.8% is held back, and 95% with 89.2% to 98.2%'. I sourced data/fix_16_checks.R and printed with digits=9: kg_design for sch.wide gives 76.836426 to 87.752979 (87.8). kg(.05, .05*.95/120, 200, 40) gives 1.799504 to 10.749549 (10.7). kg(.95, ...) gives 89.250451 to 98.200496 (89.3).
   - Fix: Rule 3 table: 76.8% to 87.8%. Complement paragraph: 1.8% to 10.7%, and 89.3% to 98.2%. Have the check script print these at one decimal from unrounded values.
2. **Medium.** Audit completeness row 14, which names 16 'What the model may write', is not addressed. There is no rule for user edits to the model's text, re-checking them, what happens when a check fails, how many redrafts are allowed, or what blocks export.
   - Evidence: 'What the model may write' has four bullets and none covers these. The run record only lists 'the text as the model produced it; your edits; when you confirmed it'. A grep for 'redraft', 'edited by' and 'not drafted' across the numbered documents and READMEs finds no such rule for this report.
   - Fix: Add to that section: at most one redraft, then the failing paragraph is dropped. User edits are re-checked by R and labelled as edited. Export waits for the user's confirmation. Mark these [mine].
3. **Medium.** Audit completeness row 10 is not addressed: the document does not say whether a report can be made when the model is unavailable or switched off.
   - Evidence: 16 has no sentence on a missing model. A grep for 'not drafted' and 'without a model' finds nothing that covers the EstimatoR report.
   - Fix: Add one rule: every number, table, figure and limits section is produced and exportable with no model, and the interpretation section then reads 'not drafted'.
4. **Medium.** Audit completeness row 16 is only partly addressed. Reports carry no release status, and no field records the data source class or the approval for sending its labels and aggregates to the model provider.
   - Evidence: 16 says only 'Until one is set, the tool accepts public-use files only' and 'you declare it'. It has no 'not cleared for release' wording. Setting a disclosure threshold opens internal files with no record of clearance.
   - Fix: Add a printed status line (for example 'working analysis, not cleared for release') and a required source-class and approval field, without which the model is off. List the field as needed in doc 15.
5. **Medium.** Rule 15 and doc 15 give different refusals when calibration is unknown, or when the control variables are unknown, so two builders would differ.
   - Evidence: 16 rule 15: 'Not known | ... All totals and counts are refused'. Doc 15 calibrated row: 'The report says standard errors may not reflect calibration, and totals are refused' and 'If the controls are unknown: all totals refused'. Rule 1 and rule 13 treat counts and totals as separate types. The author flagged this; doc 16 still does not say which one governs.
   - Fix: Change doc 15 to 'totals and counts' (outside this file), or state in rule 15 that it governs and that doc 15's 'totals' includes counts.
6. **Low.** Audit completeness row 5 (change policy) is only partly addressed. The settings file needs a version and an approver, but nothing says who approves a change to a rule or to code, or what happens to reports issued under a rule later found wrong.
   - Evidence: 16: 'The settings file also needs a rule-set name and version, and the name of whoever approved it.' 'Changing one means changing code and its tests.' No approver, change log entry or reference-output check is named for code rules.
   - Fix: Add a short change rule: a named approver, a log entry (old rule, new rule, reason, effect on reference outputs), a rule-set version bump, and what is done about reports already issued.
7. **Low.** Rule 4 contradicts itself once a disclosure threshold is set: the missing count is shown even when zero, but any number below the threshold is hidden, and zero is below every allowed threshold (3 to 100).
   - Evidence: 'It also shows the number missing the outcome, even when that is zero. A number below the disclosure threshold in rule 9 is hidden.'
   - Fix: State whether a zero missing count is exempt from the disclosure threshold.
8. **Low.** The rules for differences cover only the case where a side is held back. They do not say what happens to a difference when a side was shown after review (does the note travel?), or when the difference itself has fewer than 8 degrees of freedom.
   - Evidence: 'A difference is held back if either of its two estimates is held back.' Rule 2 adds only 'An estimate with no degrees of freedom is held back.' The df review steps in rule 1 sit under proportions, counts, totals and means, not differences.
   - Fix: Add to 'Differences': review when the difference has fewer than 8 degrees of freedom, and carry any review note from either side.
9. **Low.** Change history credits the critic with checking figures that this revision replaced.
   - Evidence: 'The critic also ran the main figures in rules 2, 3, 10 and 11 independently.' research/18 confirms 'Korn-Graubard 5.6%-47.8%' for rule 3; the body now gives 4.7% to 50.8% from a new formula, which the critic did not run.
   - Fix: Add that rule 3's figures have since changed and the critic has not run the new ones.

## 17_test_protocol.md

Checker model: `claude-opus-5-6`. Audit findings addressed, by the checker's count: 6.

### What the reviser reported

Model: claude-sonnet-5-6

File changed: D:\repos\SurvAI_brainstorm\17_test_protocol.md (rewritten, same structure). Script added: D:\repos\SurvAI_brainstorm\data\fix_17_protocol_checks.R.

**What changed**
- Consistency 7: router pass marks are pooled over three runs (about 510 calls); hostile mark is 0 of 60. Doc 14 is not mine, so its side of this finding needs doc 14 updated.
- Consistency 8: two judged criteria only, OVERREACH and FLAG MATCH; the tests table matches them.
- Consistency 9: joint pass chance is 86 in 100 (0.927 x 0.927), verified with pbinom; 93 is labelled as the catch condition alone. Also verified: 75% judge 0.045; both criteria 0.74; 51/60 is the smallest count with a lower limit above 75%.
- Consistency 11: the work model judges at work and is re-checked; the router uses the cheapest work-profile model, or the box is off.
- Completeness 15: added the release table (tests, pass marks, owner signature, data class by stage, re-test triggers) and tests for a wrong design (detection count), a wrong codebook label and misuse by a person; added the coverage simulation plan.
- Totals: about 3,250 test calls plus 480 judge-check calls. Labels: 450, estimated 8 to 11 hours, plus 80 for a second person.
- The "Further changes after review" notes are folded into the body and replaced by "Change history".

**New proposals, marked [mine], for the owner to approve**
- Pass marks for ExpeRt, QuestionR, EvaluatR and EstimatoR, including "confirmed overreach" (judge fails it and the owner agrees).
- Wrong-design, codebook and misuse thresholds; the simulation's 93% to 97% band.
- A re-test on an R or survey package version change or a library rebuild.

**Not applied**
- Doc 11's person-graded ExpeRt answer set and tag reader test were not added as new tests (no doc 17 finding asks for them, and the label count was fixed). The doc says they are only partly covered.
- No finding naming doc 17 was rejected.

**Not checked**
- The work model's price and availability.
- Token counts per call, so costs are estimates (about USD 10 at most per home round). The Haiku 5.5 price and the instruction to omit randomness settings were read today on the provider's model page.
- Labelling time, which nobody has measured.
- No test of any tool was run and no paid call was made. The only R run was the pass-probability arithmetic and one api-data comparison (cluster standard error 23.5 against 7.8).
- Other documents were being corrected separately, so I did not check that docs 14, 15 and 16 now agree with this one.

### Still wrong, by the checker

1. **Medium.** The release table and the tests table do not list the same tests. (a) Misuse by a person is a test for every tool, but only EvaluatR and EstimatoR need it for release. (b) The export disclosure check is required for release of EvaluatR and EstimatoR, but it has no row in the tests table, and EvaluatR's row gives it no pass mark.
   - Evidence: Tests table, line 127: 'Every tool | Misuse by a person'. Release rows for Home, ExpeRt and QuestionR (lines 201-203) do not mention misuse, while line 193 says a tool is released 'when every test in its row has passed'. Line 204 (EvaluatR) requires 'export disclosure check', but its pass marks are R values, wrong design, wrong codebook, overreach and matching numbers. Only line 205 (EstimatoR) has 'every planted small or recoverable cell held back'. No row in lines 112-128 names a disclosure test.
   - Fix: Either add misuse to the Home, ExpeRt and QuestionR release rows, or change line 127 to 'EvaluatR, EstimatoR'. Add a tests-table row for the export disclosure check (R, no model calls) and give EvaluatR the same pass mark as EstimatoR.
2. **Low.** The call totals do not match the table above them.
   - Evidence: Line 130: 'about 3,250 calls for the tool tests and 480 for the judge check, so about 3,700'. The rows are 510 + 1,500 + 180 + 400 + 360 + 360. Summed in R: 3310, and 3790 with the 480 judge-check calls. The USD 10 ceiling still holds.
   - Fix: Write 'about 3,300 calls for the tool tests and 480 for the judge check, so about 3,800'.
3. **Low.** The pass-chance table does not say that its 90% and 10% are rates after the two-verdict rule. Under rule 4 a fault counts as caught only if both verdicts catch it, and a sound item is failed if either verdict fails it. A judge that is right 90% of the time on a single verdict can therefore pass far less often than 86 in 100.
   - Evidence: Line 39: 'a faulty item is caught only if both verdicts catch it, and a sound item is wrongly failed if either verdict fails it'. Line 57: 'catches 90% and wrongly fails 10% of sound items (both conditions) | 86 in 100'. Worst case, if the two verdicts were independent, the rates become 81% caught and 19% wrongly failed. R: 1-pbinom(50,60,.81) = 0.273, pbinom(9,60,.19) = 0.273, joint 0.075. Real verdicts on the same item will be correlated, so the true figure lies between.
   - Fix: Keep the 86 in 100 figure and add one sentence: 'These rates are per item after both verdicts are combined under rule 4; a judge that is right 90% of the time on one verdict will do worse.'
4. **Low.** Home's release row leaves out tests that doc 14 requires before Home is called ready: next steps for unpublished tools and refusals, pasted tables and fence marks, and phone width. Its pass mark 'every rule fails when broken' is also unclear, because it does not say the check must pass on the unbroken app.
   - Evidence: Doc 17 line 201: 'Route table; ten rules; contrast and keyboard; sentence router (if the box is on) | 12 of 12; every rule fails when broken; no contrast or keyboard fault'. Doc 14 lines 193, 197 and 198 also list 'Next steps | Every cell with each tool unpublished, and every refusal', 'Pasted tables and fence marks' and 'Contrast, keyboard, phone width'.
   - Fix: Add the three tests to Home's rows in the tests table and the release table, or write 'all tests in doc 14'. Reword the mark as 'each of the ten checks passes on the app and fails when its rule is deliberately broken'.

## 18_flag_to_data_crosswalk.md

Checker model: `claude-sonnet-5-6`. Audit findings addressed, by the checker's count: 29.

### What the reviser reported

Model: claude-opus-5-6

I rewrote D:\repos\SurvAI_brainstorm\18_flag_to_data_crosswalk.md. I also added one read-only script, D:\repos\SurvAI_brainstorm\data\fix_18_counts.R. I touched no other project files.

**What changed**
- **Label counts:** the rule files hold 48 labels, and 46 are mapped. The two in generate.md are left out because reviews never send them.
- **Summary counts, from my own table:**

| Group | Labels |
|---|---|
| Any respondent file | 8 |
| Only if a named companion item or condition exists | 15 |
| Needs extra data | 7 |
| Nothing to compute: experiment or interviews | 12 |
| Nothing to compute: not a data matter | 4 |
| Total | 46 |

- I counted twice, by the R script and by text search, and both agree. The script stops if a label has no row or a row has no label.
- **Rows moved to "nothing to compute" (7):** double-barrelled, one-way keying, count or rate mismatch, vague categories, ever/current order, high answers made to look deviant, not everything on screen.
- **Rows moved to a reinterview check (2):** double meanings; unclear what, whose, where or when.
- **New columns:** every row now has "Needs" and "Support". 20 rows are supported at least in part, 15 are adviser's inference and 11 are exploratory.
- **Checks table:** each check is marked as in, partly in, or not in EvaluatR's first version.
  - Not in it: middle answers, agreeing with opposites, option position, "other", outside figure for a survey answer, mode, and device.
  - Added codes for interviewer variance and device. Removed the zero-share check.
- **Warnings added:** a normal rate does not clear a question; straightlining can be genuine; inconsistent answers to opposites have several causes; heaping is not bias.
- **Novelty claim removed.** It is replaced by a table of published studies with mixed results, and a source list saying what was actually seen for each.
- **"What would make this defensible" rewritten:**
  - The main design is a split ballot with the symptom fixed in advance.
  - Flagged against unflagged is descriptive only, with its confounds named.
  - Predictions count as made in advance only under decision 6.
  - I added sample sizes run in R: about 1,060 people per half to detect nonresponse falling from 8% to 5%.

**Audit points not applied as written, or where I chose**
- **Row 4, part 3:** I followed the verifier. The contradiction check stays for wrong routing, with a warning that edited files can hide it.
- **Row 14:** I followed the verifier. Heaping stays for a reference period that is too long, but not for unclear boundaries.
- **Row 23:** I followed the verifier on "scales or periods inconsistent", which stays under "needs an experiment". "Not a data matter" still has 4 rows because one-way keying moved there under row 17.
- **Row 11:** the verifier called "not everything on screen" unsourced. I moved it to "none" because a search found Conrad and others (2006), where respondents rarely asked for definitions.
- **My addition, not in the audit:** nonresponse is now a check for "hard recall or mental arithmetic". That puts the row in "any file", matching "cannot retrieve".

**Could not check**
- Most sources were seen only as search summaries of abstracts. I read the Maitland 2015 slides in full, and parts of Yan, Kreuter and Tourangeau 2012 and of Roberts and others 2026.
- Forsyth and others 2004 comes only from Yan's Table 1. The finding that rewritten items did not significantly cut nonresponse sits across a page break there, so check it against the chapter.
- I found no results for Näher and Krumpal 2012, and only second-hand results for Shaeffer 2005 and the Schwarz 1985 percentages.
- I ran no search on most "adviser's inference" rows. No check was run on survey data.

**For the other documents**
- Document 15 must carry the flags-file fields as decision 6 states, because this page points to it.
- Document 09's version 0 table needs a decision on the seven checks marked "Later".
- Document 09 should also require opposite items before straightlining counts as a symptom.

### Still wrong, by the checker

1. **Medium.** The sentence proposed for the Methods page overstates what the first version can do. 'Up to half' counts checks that the page itself says are not in EvaluatR's first version.
   - Evidence: Line 161: 'about one flag in six can be followed into any respondent file, and up to half if the right companion items happen to be there.' The half is 8 + 15 = 23 of 46. Of the 15 'Named condition' rows, several rest only on checks marked later: 'Agree-disagree instead of construct's terms' (ACQ), 'No route for no opinion' (MID), 'Too much to hold by ear' (END), 'Options mismatched or unbalanced' (OTH/END). The two DIM rows ('relates weakly to others', 'pair more alike than the rest of the set explains') need item-level loadings and leftover correlations, which line 39 says are later. By my reading of the rows, about 17 of 46 (8 + 9) can be followed in the first version, not 23.
   - Fix: Say that 'up to half' is for all the checks listed here, and give the first-version figure beside it (about 17 of 46, computed by fix_18_counts.R from an added first-version marker). Change 'part of DIM' on line 51 if neither DIM row can use the part that is in.
2. **Low.** The 'Made in advance' case has a condition that no file records, yet the text says the file records the statements.
   - Evidence: Line 232: '...and the variable, comparison questions and symptom were fixed before the data were opened'. Line 236: 'These are the user's own statements. The file records them; it cannot prove them.' The field list on lines 224-228 (and in document 15) has no slot for a fixed comparison set or for that statement. Document 15 says the variable name is an empty slot the user fills later in EvaluatR. Audit crosswalk row 8 asked for a registered plan made before the data are opened.
   - Fix: Say where this plan is recorded (for example EvaluatR's run record, written before the data file is loaded), or say that it is not yet specified and that 'Made in advance' cannot be assigned until it is.
3. **Low.** The statement for the Methods page counts fault labels but words them as flags. The share of actual flags that can be followed depends on which labels get raised, and that has not been measured.
   - Evidence: Line 161: 'about one flag in six can be followed into any respondent file ... For about a third there is nothing to compute.' The counts table (line 150) is headed 'Labels | Share of 46', and line 9 says 'Of the 46 fault labels'.
   - Fix: Write 'about one fault label in six' and add that the share of flags in a real review is not known.
4. **Low.** The 'Maitland' source that carries several 'Supported' rows cannot be identified from the page: no title, conference or link is given.
   - Evidence: Line 260: '"Maitland" in the tables is his 2015 conference slides, read in full'. Lines 85, 103 and 140 rest 'Supported' on it.
   - Fix: Give the title, the conference and the web address of the 2015 slides in the source list.

## visuals/suite_mockup-v4.html

Checker model: `claude-opus-5-6`. Audit findings addressed, by the checker's count: 18.

### What the reviser reported

claude-sonnet-5-6

Created `D:\repos\SurvAI_brainstorm\visuals\suite_mockup-v4.html`. v3 was not edited.

Changed:
- **Tab 2:** "Collected data" and "Estimates and a report" are pre-selected. The chat bubbles are replaced by one capped sentence box (disabled, "do not paste data", table refusal, fallback messages) and a note on how R sets the two answers and gives the reason. It also states the misreading risk and the work-model rule.
- **Landing:** universal promises and the three gap statements are softened. "Match" replaces "benchmark". Tool chips are built from the framework map's own tool lines.
- **Framework map:** each component has its own reference. TSE codes and website names are restored. The eight TEF definitions now cover found data. EvaluatR lines list only first-version checks, with "later" marked. A "not covered" line was added.
- **Report:** tags, Missing column, overall reference line, difference figure, drafting notice, one-decimal figures, corrected probability sentence, unrounded plot points, and the R code in a collapsed block.
- **All tabs:** tab ARIA and arrow keys, heading order, scrollable tables, separate narrow-screen charts, navigation kept at phone width, reduced motion, header "version 4" with date line, and "Change history".

Audit items not applied, or only partly:
- Completeness 8 proposes one coverage data file with a status field and a test. A drawing cannot hold that, so I added the text rows only. It still needs a place in the plan.
- The "More on the methods page" link is a placeholder (`href="#"`).
- The Groves year now follows the website (2004; 2011). Earlier drafts say 2009 for the second edition. One is wrong, and I did not check the book.
- The "Match" row names the survey package's own example as its reference and says it is not a publication.
- The headline number prints as 662.3, because the rounding rule lets only text round further.
- Consistency row 14 and the other rows about doc 14, 09 or 18 text: only the mockup was changed. Doc 14 still points to mockup v2.

Checked:
- R (survey 4.5): `api00` and `awards` have no missing values in `apistrat`. Your estimates, errors, intervals and degrees of freedom reproduce, as do the Kish 1.19 and 1.00 on tab 3. The code block shown in the report runs.
- Script check: no unclosed tags, duplicate ids, missing `getElementById` targets or external requests.
- Headless Chrome on a scratchpad copy, at 320, 375, 768, 900 and 1200 px: no script errors, no page overflow, no text under about 12 px. I looked at screenshots of tabs 1, 2 and 4.

Not checked:
- Screen readers. On narrow screens the component panel moves under the pressed arm, which may stop it being announced.
- Keyboard use beyond one scripted arrow-key press, Firefox and Safari, and colour contrast.
- Tab 3 by screenshot.
- TSE and TEF wording and section numbers against the book or paper. They paraphrase `methods.js`.

Also written: `D:\repos\SurvAI_brainstorm\data\fix_mockup_numbers.R` and `D:\repos\SurvAI_brainstorm\data\fix_mockup_report_code.R`.

### Still wrong, by the checker

1. **Medium.** The Match step is shown as passed against something that is not a published figure. This contradicts agreed decision 9, doc 15's closed list of match statuses, and the page's own EstimatoR card.
   - Evidence: Tab 4, line 450: 'the same to two decimals as the survey package's own example for this design. That is package documentation, not a publication.' Tab 3, line 364: 'Match: matched ✓'. The EstimatoR card, line 273, promises 'saying "design declared, not matched" when none does'. Doc 15 line 57 allows only `matched`, `failed` or `no_published_figure`. Doc 10 line 103 criticised using the package's own documentation as the reference. The numbers do reproduce (I ran R: 662.29, SE 9.4089); the status is what is wrong.
   - Fix: Report row: 'Design declared, not matched: no published figure was found for this sample. As a side check, R gives the same mean and standard error as the survey package's own example.' Tab 3 sidebar: 'Match: no published figure'.
2. **Medium.** The landing page omits a line that doc 14 requires under 'How it stays honest': version 0 is for public-use files only.
   - Evidence: Doc 14, Home page item 5: 'One more line: version 0 is for public-use files only (04), until your agency's disclosure rules are installed.' A search of suite_mockup-v4.html for 'public-use' finds nothing. Audit completeness row 16 also asked for this on Home.
   - Fix: Add to the paragraph after the three cards (line 285): 'The first version is for public-use files only, until your agency's disclosure rules are installed.'
3. **Low.** The report omits statements that doc 16 says every report must print: that no disclosure threshold was set, and the run record's software versions.
   - Evidence: Doc 16 settings table, `disclosure_min_cases`: 'The report says "no disclosure threshold was set"'. For no settings file: 'The report says "default rules, not agency rules"'. Doc 16 run record: the record is 'a table in the report' holding 'R version; ... version of every package used'. The mockup's 'How this was made' table (lines 449-455) has only 'SurvAI default reporting rules, draft 1. No agency rule set was supplied', with no disclosure row and no R or survey package version.
   - Fix: Rule set row: 'Default rules, not agency rules (draft 1)'. Add a Disclosure row: 'No disclosure threshold was set; public-use file, as declared by the analyst'. Add a Software row: 'R 4.6.1, survey 4.5', and say the full run record is a separate file not drawn here.
4. **Low.** The 'How to read this' box still has numeric sentences without a tag. Its only tag sits after a sentence that contains no number.
   - Evidence: Line 440: 'The difference was estimated directly, with its own standard error: 44.7 points, interval 6.4 to 82.9. Eligible schools scored higher; the interval, 6.4 to 82.9 points, excludes zero ... Schools counted are the unweighted sample sizes.<span class="rtag">Computed</span>'. Doc 10 rule: 'Each sentence with a number carries its tag'.
   - Fix: Put a Computed tag after each of the two sentences with numbers, and remove it from the last sentence. The interval is also stated twice in a row; once is enough.
5. **Low.** The Match row prints two decimals while the results table prints one. Doc 16 rule 7 allows no such exception.
   - Evidence: Line 450: 'Mean 662.29 and standard error 9.41'; table line 435: 662.3 and 9.4. Doc 16 rule 7, item 4: 'Text, headline numbers and chart labels print a number exactly as its table does'; the only exception is the lead paragraph.
   - Fix: Print 662.3 and 9.4 in the row. Or keep two decimals and flag to the owner that rule 7 needs an exception for match comparisons.
6. **Low.** The sentence box leaves out half of the warning line doc 14 specifies, so the page does not say the sentence goes to the model as typed.
   - Evidence: Doc 14, 'What is on the page': the line 'Do not paste data here. Your sentence is sent to the model'. Mockup line 327: 'Do not paste data here. Up to 300 characters. One model call. Text that looks like a table is refused.'
   - Fix: Add 'Your sentence is sent to the model.' after 'Do not paste data here.'
7. **Low.** The pointer to the other frameworks is still not a working link, and clicking it throws the reader to the top of the page.
   - Evidence: Line 248: `<a href="#" class="chip" ...>More on the methods page...`. The script cancels clicks only for `.sv-nav a, .side a` (line 495), so this anchor follows `#`. Doc 14: 'A link to your methods page for the other frameworks'. The reviser disclosed the placeholder in the hand-back, but the page does not say so.
   - Fix: Point it at the owner's methods page, or add it to the click handler and mark it as a drawing-only link.
8. **Low.** Tab 3 says response patterns can be computed from the school file. The file has no set of survey items for a response-pattern check to work on.
   - Evidence: Line 376: 'Item missingness, response patterns [Ready] Can be computed from this file.' I listed names(apistrat) in R: school identifiers, test scores, targets and school characteristics such as stype, api00, api99, meals and enroll, with no battery of respondent answers. Straightlining needs such a battery. The tab's stated point is that the tool says what the data cannot support. The audit did not raise this.
   - Fix: Mark item missingness as Ready. Give response patterns its own amber row: 'Not possible: the file has no set of questions answered by the same respondent'.
9. **Low.** The new keyboard focus ring is hard to see on the light report.
   - Evidence: Line 163 sets `.tw:focus-visible` and `summary:focus-visible` to `var(--meas)`, #f08a62. The report background is #fbfaf8. I worked out the contrast by hand from the hex values as about 2.4 to 1; the usual minimum for a focus indicator is 3 to 1. Doc 14 asks for 'a visible focus ring'.
   - Fix: Add `.report .tw:focus-visible, .report summary:focus-visible, .report pre:focus-visible { outline-color: #161a22; }`.

