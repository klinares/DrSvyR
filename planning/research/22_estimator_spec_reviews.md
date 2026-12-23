# 22 · Reviews of the EstimatoR specification

22 December 2026. Three critics reviewed draft 1 of [19](../19_estimator_specification.md). The drafter revised it. A final checker then read draft 2. This file is the workers' output, tidied.

## Critic: statistics (`claude-opus-5-6`)

1. **High.** 19 section 6, table 'What Match does not prove', and the sentence 'A matching standard error is much stronger'. The table says 'Strata left out' and 'Finite population correction left out or wrong' FAIL Match when a standard error is compared. That was tested on one variable (api00) at one decimal. On the same samples most other variables let the same faults pass. The report would then print 'The declared design reproduces {n} published figures and {m} standard errors'. A reviewer can disprove the table in minutes.
   - Evidence: data/est_crit_statistics_1.R, block D: 20 variables, page's tolerance rule on both mean and SE. At one decimal: strata left out passes on 11 of 20; fpc left out (apistrat) passes on 12 of 20; fpc 6194 in place of 757 (apiclus1) passes on 12 of 20. The 'coarse' note does not fire on 5, 6 and 9 of those passes. Examples: ell SE 1.675 against 1.708; hsg 1.170 against 1.184. At whole numbers: 18, 19 and 18 of 20 pass, and leaving clusters out passes on 4 of 20 (mobility SE 1.347 against 0.833). est_03 tested api00 only.
   - Fix: Replace 'Fails' with the share of variables that fail, by number of decimals. Say that Match on a standard error detects large faults (clusters left out, wrong first stage) and usually misses strata or fpc faults. Before accepting a figure, R should compute its SE with strata dropped, clusters dropped and fpc dropped, and print which of these the published SE can tell apart from the declaration.
2. **High.** 19 section 6, outcome `failed` ('Nothing. No estimates and no export') and the list of withdrawal reasons. A right design can fail because the agency computed its standard error by another valid method. Published SEs often come from replicate weights while the public file carries strata and clusters, or the reverse. The qualifying list does not ask how the published SE was computed. The reason list has no entry for it, so a correct user must pick 'I cannot explain it', which is printed in the report.
   - Evidence: Same sample, same design, no fpc (est_02): 'JK1 ... est 644.169 / 26.594 / 14.000 linearised 644.169 / 23.779 / 14.000'. The gap is 2.8 points against a tolerance of 0.05. The fpc convention alone also fails: apistrat 9.409 with, 9.536 without (est_01). The page's reasons are: 'different file version, different group of people, different treatment of missing answers, different definition, the source truncates and does not round, or "I cannot explain it"'.
   - Fix: Add fields to each figure: variance method of the published SE, fpc used or not, single-cluster rule, and the weight used. Compare SEs only when the method is the same as the declared route. Otherwise record 'estimate reproduced; standard error not comparable: different method'. Add 'different variance method' and 'different weight' to the reasons.
3. **High.** 19 section 6, 'After a failure', way 1 'Correct the declaration'. A withdrawn figure is recorded, but a changed design is not. The page gives the reason for recording: 'Without this, a person could try figures until one fits.' The same person can try designs until one fits (four single-cluster options, `mse`, fpc, `nest`), and the report then says 'matched' with no trace. The user can also start a new session and choose 'no published figure', which permits 'The same as `matched`'.
   - Evidence: Section 6 records only withdrawn figures. 'Fields 15 must add' has no history of failed declarations. est_01 shows the choices give different SEs for one sample: remove 10.62, adjust 10.63, average 13.00, certainty by fpc 10.48.
   - Fix: Log every failed Match with the declaration in force at the time, and print 'matched after {k} changes to the declaration: {fields changed}'. Require a document reference for each changed field. State plainly that a new session escapes this.
4. **High.** 19 section 4, question 6 (`simple`, `stratified`, `cluster`, `multistage`, `replicate_only`), against section 12 rows 'Not a random sample' and 'Unequal-probability sampling without replacement'. The interview cannot reach two of its own refusals. No question asks whether the sample was random, or whether units were drawn with unequal probability without replacement. Two-phase samples and files that pool years are not mentioned anywhere. So a quota sample, a PPS sample with an fpc column, a two-phase subsample or a pooled file is declared as one of the five types and runs.
   - Evidence: A search of page 19 for 'two-phase|pooled|combined year|systematic|unequal|pps|random sample' finds only lines 540 and 541, both in section 12. Pooled example (est_crit_statistics_1.R, block F): api99 and api00 of apiclus1 stacked, same districts. With districts linked the SE is 24.08 on 14 df; with round declared as strata and `nest = TRUE` it is 17.32 on 28 df, with no message. Total enrolment becomes 6,809,880 against 3,404,940 for one round.
   - Fix: Add questions before 6: was selection random at every stage; were first-stage units drawn with equal or unequal probability, and with or without replacement; was there a second phase; does the file combine rounds, do rounds share clusters, and were the weights divided. Give each a stated outcome: refuse, or declare with replacement and drop the fpc.
5. **High.** 19 section 4, 'Three questions 15 left open': 'So a certainty cluster that was itself sampled needs a second stage'. The page's certainty declaration gives the right SE but the wrong degrees of freedom. `degf()` counts only first-stage clusters, so a certain cluster in its own stratum gives zero. Under 16 rule 2 ('An estimate with no degrees of freedom is held back') every estimate inside certainty units is held back, although its variance is estimable. A builder who enters the second-stage units as first-stage units in those strata gets the same SE and a normal interval.
   - Evidence: est_crit_statistics_1.R, block A. Whole file: SE 22.7443 both ways, df 38 (page's form) against 42. Group inside the certain district: SE 24.6618 both ways, df 0 against 4. All 19 kept districts treated as certain, 90 schools: SE 17.8001 both ways, df 0 against 71.
   - Fix: State one method: in a certainty stratum, the next-stage units are the first-stage units and the fpc is the next stage's. Define how df are counted there. Add this case to 17 with the expected df, not only the SE.
6. **High.** 19 section 7, 'How the type decides': 'A number with 10 or fewer distinct values prompts the question'. A 0/1 variable left as 'number' goes to `weighted_mean`. It then gets a t interval and the mean rules, and escapes both 16 rule 3 ('One method everywhere: Korn and Graubard's interval') and the NCHS hold-back rules. A prompt is not a refusal. Two users with the same file get different outcomes for the same share.
   - Evidence: est_crit_statistics_2.R, block L: apistrat high schools, share with under 60% fully qualified teachers, n = 50, 2 yes, estimate 4%, df 49. As a number: interval -1.4% to 9.4%, and 16's means table shows it. As a category: Korn-Graubard 0.5% to 13.7%. That is 13.2 points wide, over 130% of 4%, so 16 rule 1 step 3 holds it back.
   - Fix: STOP when a 'number' has two or fewer distinct valid values: it must be a category. For 3 to 10 values require a recorded choice and print it.
7. **High.** 19 section 7, `weighted_count@1`; the page adds nothing to 16 rule 1 'Counts'. The count rule needs 'the design effect of the count'. 16 says it is not settled which one is meant. Page 19 registers the calculation at version 1 without choosing, does not list it as an open decision, and does not list it under 'What I did not check'. The choice decides whether a count is shown or held back.
   - Evidence: est_crit_statistics_2.R, block K, apiclus1. Elementary schools, 144 cases: design effect of the total 51.8, giving 2.8 effective cases, so held back (below 10). Design effect of the matching share 2.34, giving 61.5 effective cases, so it passes that step; by my arithmetic the log interval is about 124% of the estimate on 14 df, so it is shown. Schools not eligible for awards, 53 cases: 10.4 against 54.7 effective cases.
   - Fix: Choose the definition, name the exact call (`svytotal(deff = TRUE)`, `deff = "replace"`, or from the share), and make it an open decision for the owner with this example. Until then do not register counts.
8. **Medium.** 19 section 5, check R3: 'STOP when the pattern is clearly BRR, Fay or JK1 and the declaration says otherwise', with 'A STOP cannot be overridden, with two exceptions'. This blocks correct declarations. Many guides give a scale and per-replicate factors rather than a package type name, and those are properly declared as `other` or `JKn`. They give identical answers, yet R3 stops them with no way on.
   - Evidence: est_crit_statistics_1.R, block E. BRR weights declared BRR: SE 9.92573. The same weights declared `other` with scale 1/24: 9.92573. Fay 0.5 weights declared `other` with scale 4/24: 9.92573. JK1 weights declared JK1: 26.5942; declared JKn with rscales 14/15: 26.5942.
   - Fix: Judge the multiplier, not the label: compare scale times rscales (after the package's own defaults) with what the pattern implies. STOP only if the implied SE differs. Never STOP on `other` with a matching scale.
9. **Medium.** 19 section 5, 'What R cannot detect'. A likely silent fault is missing. A two-stage sample is declared with one stage and a stage-1 fpc. F3 only fires if two stages are declared, and C1 passes because the cluster count is right. The survey package then treats the second stage as fully observed. The understatement grows with the share of clusters sampled.
   - Evidence: est_crit_statistics_1.R, block B, apiclus2, 40 districts. District population 757 (true): SE 30.10 with two stages, 29.89 with stage 1 only. With invented populations of 80, 50 and 42 districts: 24.30 to 21.72, 19.47 to 13.73, and 16.49 to 6.70. No warning in any run.
   - Fix: Add the row to the table. When a stage-1 fpc is given and only one stage is declared, ask: 'Was everyone in each selected cluster taken?' If no: require the later stage, or drop the fpc.
10. **Medium.** 19 section 5, first row of 'What R cannot detect': 'The interval is 31% of its proper width'. The page gives the effect of missing clusters for a mean only. For totals and counts, which version 0 also produces, the same fault is about twice as bad. The headline figure understates the worst case of the page's 'central risk'.
   - Evidence: est_crit_statistics_1.R, block G, apiclus1. Total enrolment: SE 932,235 on 14 df against 169,119 on 182 df, so the interval is about 17% of its proper width. Number of elementary schools: 1,333 against 188, about 13%.
   - Fix: Add a total and a count to that row, and say the size of the error depends on the statistic.
11. **Medium.** 19 section 6: 'It cannot confirm the weight scale' and the table row 'Weights rescaled to the sample size: Passes, Passes'; also 'A matching estimate checks the weights'. Both statements are wrong as general claims. Totals and counts are version 0 statistics, so they qualify for Match, and a published total does check the scale. The recommended three figures never ask for one, so the tool misses the only check on weight scale. In the other direction, a matching mean says nothing about the weights when they are all equal.
   - Evidence: est_crit_statistics_1.R, block D: total enrolment 3,687,178 with population weights and 119,056 with weights rescaled to n, so it fails Match. For apiclus1, the mean with `pw` and with all weights set to 1 is 644.169 both times. The page itself matches a published total (3404940).
   - Fix: Limit the sentence to means and proportions. If totals or counts will be requested, ask for one published total or weighted count, not on a calibration variable.
12. **Medium.** 19 section 4, question 20, against 16 rule 15. 16 rule 15 has separate outcomes for 'replicate weights that carry the calibration', 'control totals supplied' and 'neither'. Question 20 asks only yes, no or unknown and the variables. It never asks whether each replicate was calibrated, and never asks for control totals. A builder cannot tell which row applies.
   - Evidence: Question 20: 'Were the weights adjusted to known population figures? To which variables?' Answers: '`yes`, `no`, `unknown`; columns'. The size at stake (est_05): SE of total enrolment 406,293 when calibration is reflected, 1,021,788 when it is not.
   - Fix: Add two questions: 'Was the adjustment repeated for every replicate?' (replicate route) and 'Does the document give the control totals?'. Add a field for each and map every combination to one row of 16 rule 15.
13. **Medium.** 19 section 4, question 12, field `adjust_domain`. Question 12 is asked only if 'an unmarked stratum has one cluster' in the whole file. `adjust_domain` matters when strata have one cluster only inside a group. In that case the question never appears and the page gives no default. The setting changes the standard error.
   - Evidence: est_crit_statistics_2.R, block N: apistrat cut into invented pairs, group with one cluster in 10 of 20 strata, full design has two per stratum. `adjust_domain` no: SE 11.312. Yes with `adjust`: 11.754. Yes with `average`: 15.348. With `fail` and yes, the package only warns and gives 11.312.
   - Fix: State the default (`FALSE`, which keeps the zero contributions from the full design). Either remove the field from version 0 or ask it in the `request` stage when a group triggers it.
14. **Medium.** 19 section 7, contrasts: 'A and "everyone else"'. The page does not say where cases with a missing group value go. Two natural lines of R code give different answers: `group == "A"` leaves them out, `group %in% "A"` puts them in 'everyone else'.
   - Evidence: est_crit_statistics_2.R, block I: apistrat with 34 group values set to missing. Left out: difference 37.26, SE 22.61. Counted as everyone else: 44.69, SE 19.40.
   - Fix: Rule: a case with a missing group value is in neither side. It stays in the design, is counted, and the count is printed. Add it to the tests in section 13.
15. **Medium.** 19 section 7, `design_degf@1`, and 'R then counts cases, clusters per stratum and degrees of freedom inside each group'. The page does not say whether degrees of freedom are counted before or after cases with a missing outcome are set aside. 16 rule 4 treats them as 'outside the group being estimated', so clusters with no answers should not count. A plain `degf(subset(design, group))` counts them.
   - Evidence: est_crit_statistics_2.R, block H: apiclus1 with one district's answers missing. Elementary against middle: 14 before, 13 after. High schools: 7 before, 6 after, which changes the multiplier from 2.36 to 2.45.
   - Fix: Make the inputs of `design_degf@1` outcome, group and design, and count only clusters with at least one valid outcome in the group. Add this case to the tests.
16. **Medium.** 19 section 7: 'Differences of totals or counts are refused ... 16 has no interval rule for them'. For totals the stated reason is false. 16 rule 2 gives the rule for totals and for differences. 16 rule 13 puts 'differences between groups' in scope without this exception, and the agreed scope lists differences as a version 0 item. This narrows the agreed scope on a wrong reason.
   - Evidence: 16 rule 2: 'Intervals for means, totals and differences use the t distribution with those degrees of freedom.'
   - Fix: Keep the refusal if wanted, but give the true reason (group size drives the difference; counts use a log interval in 16). Say it narrows 16 rule 13, and list it in the disagreement table.
17. **Medium.** 19 section 3 and W1: 'you may exclude the rows as section 3 allows' (missing weight). This contradicts 16 rule 4: 'Rows are never deleted before the design is built.' The conflict is not in the page's disagreement table. The page does not say whether 'exclude' means deleting rows, using `na_weights = "allow"`, or setting the weight to zero. The replicate route has no `na_weights`.
   - Evidence: One apistrat weight affected (est_01): dropped by the package, SE 9.40312; set to zero, SE 9.40211. 16 rule 4 records 24.96 against 24.88 when rows are deleted for a missing outcome, and warns that deleting can leave a stratum with one cluster.
   - Fix: Choose one method for both routes (weight zero keeps the design rows), state it, and add the case to the disagreement table. Recheck clusters per stratum afterwards.
18. **Medium.** 19 section 7, `design_effect@1`, with question 5 allowing `sample` weights. The design effect against a sample drawn without replacement cannot be computed when the weights sum to the number of cases. The page allows both together and gives no refusal or default reference.
   - Evidence: est_crit_statistics_2.R, block J: apistrat weights rescaled to n, `svymean(deff = TRUE)` gives NA with the warning 'Sample size greater than population size: are weights correctly scaled?'. `deff = "replace"` gives 1.16557. With population weights the two are 1.20446 and 1.16557.
   - Fix: Fix `deff = "replace"` as the version 0 definition, or refuse the without-replacement form unless `weight_scale` is `population`.
19. **Low.** 19 section 5, checks W5, R3 and R4. Three checks have no testable threshold, so two builders will stop on different files. W5: 'the sum is near the number of cases'. R3: 'clearly BRR, Fay or JK1'. R4: 'the type's usual value', with no value given for any type.
   - Evidence: R4's action is 'WARN if outside half to double'. est_06 computes the usual scale only for JK1, (R-1)/R, and bootstrap, 1/(R-1). For JKn the factor is per replicate (est_02: scale 1, rscales 0.99 and 0.98).
   - Fix: State the number for W5 (for example within 1%, as in question 5), the numeric tolerance for each R3 pattern, and a table of the usual scale and rscales per type. Mark the types where R4 does not apply.
20. **Low.** 19 section 4, `calibrate.formula`, and decision 7. The missing raking test can be reported now. On raked weights the argument is close to `rake()` but not equal. An SE it produces can therefore fail Match against a figure from a raked design.
   - Evidence: est_crit_statistics_2.R, block M, apiclus1 raked to school type and target status. SE of total enrolment: `rake()` 400,603; `calibrate.formula = ~stype + sch.wide` 398,131; fixed weights 1,000,326. SE of the mean score: 23.704, 23.743 and 23.806.
   - Fix: Record the result: good for removing the large fixed-weight error, about 0.6% off for this total. Say it approximates raking, and test trimmed weights separately.

## Critic: build (`claude-sonnet-5-6`)

1. **High.** 19 section 8 ('The chat never receives an estimate'; 'Always blocked: ... file names ... missing-case counts'); section 6 (match record with result); template/R/chat.R. With the shared chat as it is, the tool sends to the model things the page says are always blocked. Every field's value is sent on every message. That includes the match record (our value is an estimate), the model_approval note (which names the approver), the data file field (a file name) and any map field such as the codebook. R's summaries, R's 'R found' lines and the line returned after Approve go into the chat log, so they are sent too.
   - Evidence: chat.R fields_block() prints "applied: ", format_value(field_value(state, f$id)) for every field (lines 118-123). LAST is built from state$chat_log, including who = 'tool' messages (lines 442-448). The template's own summary and facts carry missing counts (tool_template.R: 'with N missing and M zero or negative values'). The 'Two facts in the template' paragraph mentions only pasted text and the Change something bypass.
   - Fix: State that no field may hold an estimate, a person's name, a file name or codebook contents, and that R keeps computed values outside APP_FIELDS and outside anything said with chat_tell() or returned by approved(). Or specify a tool-side ask= wrapper, or a chat.R change, that rebuilds the prompt from allowed pieces only. Extend test 8 to plant our_value, the approval note and the file name.
2. **High.** 19 section 1 ('To let a model produce, change or round a number' is refused); sections 4 and 6 (chat fills the fields). Out of the box the chat model can write numbers into fields: documented counts, published figure, scale, rscales, rho, degf. A hallucinated documented cluster count or published figure would then drive check C1 or Match. The page names no protection.
   - Evidence: In template/R/fields.R, verbatim defaults to TRUE only for type 'text' (line 117). chat_problems() runs the unknown-number check on obj$text and draft values only, never on a set value. Run (est_crit_build_1.R): a number field set by the chat to 662.29, which nobody typed, gave 0 problems; a set of 183 with no such number in the evidence passed chat_problems(). The same run: as.numeric('23.540') prints 23.54, so a number field also loses the trailing zeros section 6 depends on.
   - Fix: Require every number-bearing field to be a text field with verbatim = TRUE (or closed to the chat by chat_check), with a test that a chat-proposed number the analyst never typed is refused. Store the published figure and its standard error as text.
3. **High.** 19 section 8 ('Until this exists, EstimatoR is built and released with the model off'), section 2, section 9 ('EstimatoR passes max_times = 1'). The shared template has no off switch. chat.R calls the model whenever a key was accepted and never looks at model_approval. A builder cannot release 'with the model off', or honour model_approval = no, without a method the page does not give. A shared file may not be edited inside a tool.
   - Evidence: chat.R line 370: ask = ask %||% function(prompt, system_prompt) llm_json(prompt, system_prompt, key_in_force(session$token)). The only gate before it is needs_key && !isTRUE(state$key_ok) (line 436). Contract rule 1 requires chat.R byte-identical. The one tool-side hook is the ask= argument. It also covers the Change something path the page says bypasses checks, but passing it sets needs_key FALSE, so the tool must then check the key itself. max_times = 1 can only be passed through that same hook.
   - Fix: Specify that EstimatoR passes its own ask= to mod_chat_server. It refuses unless model_approval is yes and a release flag is on, checks the key, and calls llm_json with max_times = 1. Add a test that no request is made with approval no or missing, including after Change something. Also decide whether the key box is shown while the model is off.
4. **High.** 19 section 2 stage table ('data: Deletes the uploaded copy; keeps the working columns in memory'), section 3 limits, section 4 questions 4, 7-11, 13. The working columns are chosen and the file deleted before the interview asks which columns are the weight, strata, clusters, fpc, certainty mark, calibration controls, replicate weights and Match variables. A column missed at the data stage cannot be chosen later. Recovery means uploading again, which ends every approval, and sessions cannot be resumed.
   - Evidence: 'Only these stay in memory and only these can be named to the model' and 'EstimatoR deletes the file itself when the data stage is approved'. Question 13 asks for the replicate columns by 'A name pattern or list' two stages later. The working-column limit is '200, not counting replicate weights', yet replicate weights are not identified at the data stage.
   - Fix: Either keep the upload, or the whole table within a memory limit, until the design and match stages are approved; or add a first step where the user marks design columns (weight, strata, cluster, fpc, replicate pattern) before the trim. Say what happens when a needed column is missing.
5. **High.** 19 section 13, test 1, against section 4 question 12 and the match stage. Test 1 forbids what two other parts require, so a correct build fails it or the builder quietly weakens it.
   - Evidence: Test 1: 'No estimate is computed before data, design, match and request are approved. Call each calculation at every earlier state. All refuse.' Question 12: 'Shows the standard error under each choice' (design stage, before design is approved). The match stage computes our mean and standard error with match_figure@1 before request is approved.
   - Fix: Restate the rule as: no estimate asked for in the request is computed or shown before all four approvals. Name the two exceptions (lonely-cluster comparison, Match), say which variable question 12 uses, and test that neither value reaches the model.
6. **High.** 19 section 13 against section 1 and section 9. Several of the page's central promises have no test in section 13 and no pass mark. These include refusing internal and restricted files, and EstimatoR's own number check. None of the 14 rules has a stated pass mark.
   - Evidence: Rules 1-14 contain no test for: source_class refusal; the own number check ('EstimatoR needs its own'); size, row, column and replicate limits; refused formats (.rds 'Never'); covmat = TRUE; 'R will not average category codes'; 10 comparisons, 60 estimates, 12 groups; the Match tolerance and calibrated-variable exclusion; identifier and open-text blocking outside the model; codebook approval gating; 'Logs: counts and error types only'; refused differences of totals; the two-call cap. 17 asks for pass marks fixed before a run; the section 13 table has no pass-mark column.
   - Fix: Add one numbered rule and test for each, with a pass mark (for R checks, all cases pass and each fails when broken on purpose). Put the source refusal and number check first.
7. **High.** 19 sections 2, 3, 6, 7 against template/R/fields.R and contract rules 4 and 16. The page does not say how its structured inputs are held: a codebook of up to 200 rows 'approved' row by row, a list of up to three Match records, and a run request of up to 60 estimates. The field engine has six scalar or flat types and one Approve per stage, so a builder must design all of this by guesswork. Per-row approval does not exist.
   - Evidence: FIELD_TYPES <- c('choice','column','columns','text','number','map'). The default hand input for a map is 'name = value' lines; nested records need a tool-built control= and an example for the contract test. 'No column can be used until its row is approved', but only the shared Approve exists and a tool may draw no Confirm or Approve button. Run (est_crit_build_1.R): an empty value for stages or strata returns 'No value was given', although 15 says stages is 'empty for no clusters'. 'When the model is off, R opens the hand route itself' would fail contract rule 16 if it also fires when there is no key, because that rule requires the route closed and no field inputs.
   - Fix: Add a table of APP_FIELDS: id, stage, type, value shape, control, and which are own_box. Say that Approve covers the whole codebook, define a 'none' value for empty stages and strata, and open the hand route only on model_approval = no.
8. **Medium.** 19 section 3 limits ('File size 200 MB'; 'Compressed files: Not read'; '.sav, .zsav ... Yes'). The file-size limit does not bound memory. .zsav is a compressed format, and the 30 to 500,000 row check can only run after the whole file is in memory. One upload can exhaust the R process.
   - Evidence: Run (est_crit_build_1.R), 100,000 rows by 300 repetitive columns: .zsav 0.23 MB on disk, byte-compressed .sav 29 MB, both 229 MB in memory for the data (zsav measured). Real data compress less, but the page's 155 MB, 1-second test says nothing about compressed files.
   - Fix: Read the header or a few rows first (read_sav has n_max and col_select), limit rows times columns before the full read, and either drop .zsav or set a separate limit for it.
9. **Medium.** 19 section 3 limits, 'Rows times replicate columns | 125 million | About 1 GB at 8 bytes each'. 1 GB is only the raw weight matrix. Working memory at the stated limit is about two to three times that, so the limit would be approved on a wrong figure.
   - Evidence: Run (est_crit_build_2.R): 500,000 rows by 160 replicates (80 million cells, 64% of the limit) peaked at about 2,000 MB of R heap while building the design and during svyby(covmat = TRUE); one svyby took 7 seconds. At 16 million cells the peak was 506 MB. Extrapolating (not run) gives about 3 GB at 125 million.
   - Fix: Quote peak memory, not matrix size. Lower the limit to what the work server's memory per process allows (about 40 million cells if 1 GB), and label it unmeasured there.
10. **Medium.** 19 section 8, 'One function at the boundary'. As specified, the gate cannot be built without changing more than llm.R, and nothing enforces it. The chat kinds table also has no kind for what chat.R must send (field states, allowed values, earlier messages, reflexes), so 'anything not on the list' would block the interview.
   - Evidence: llm_json() does paste0(prompt, '\n\n', JSON_QUOTE_RULE) before llm_complete(). Run: paste0 on a 'gated_text' object returns class 'character', so every call would be refused. chat.R builds its prompt as plain text. QuestionR, svysegment and chaRt call ellmer directly in their own files and would bypass the gate; SurvAI_Expert also holds llm.R. No contract rule (1-17) mentions a gate, and any code can set the class with structure(). 'refuses ... a piece without its case count' also conflicts with cases 'where that applies', since column names have none.
   - Fix: Say that llm_json() and chat.R change too and which kinds cover the chat prompt. Add a contract rule that no tool file calls ellmer or llm_complete() directly. List the tools to re-test, and require case counts only for count-bearing kinds.
11. **Medium.** 19 section 2 'report' stage and section 9. The approval order is circular. Review choices are approved in the same stage as the final text, but the draft is built from 'approved results' that depend on those choices.
   - Evidence: Stage report: 'Review choices, title, group names, final text'. Section 9: 'You press Draft the text. R builds the pieces from approved results', and section 8 sends rows 'that you chose to show'. A stage's summary waits for all its required fields, and the text does not exist before the draft. A later change to the text also re-opens the review choices.
   - Fix: Split into a 'review' stage (show or hold choices, group names), approved before drafting, and a 'report' stage (title, final text).
12. **Medium.** 19 section 10 ('there is no script unless ggiraph is used'; 'needs that fixed in the template first, or its own writer') and section 3 allowed packages. With ggiraph the single downloaded HTML is broken: its scripts are written to a separate lib/ folder that is not downloaded. The shared writer also appends a decision log of every value set or refused, which is not in the nine report parts and may not pass the disclosure scan.
   - Evidence: Run (est_crit_build_1.R): htmltools::save_html() of a girafe object wrote r.html plus lib/..., with <script src="lib/girafe-binding-0.9.7/girafe.js">. report_html() always adds 'Decision log' from state$log, and field_log() records refused values verbatim (fields.R line 230).
   - Fix: Decide now: svglite only in version 0 (no ggiraph), and EstimatoR's own writer under a different function name. Say whether the decision log is in the report and include it in the disclosure scan.
13. **Medium.** 19 section 7 'Registered calculations' against 15 'Registered calculations' and 'The department folder'. The page never says where the calculations live, and omits two things 15 requires of each: a refusal list and a test against a published or hand-worked value. design_effect is shared with EvaluatR, so copies will drift.
   - Evidence: 15: calculations are in department/R/department_*.R, copied to each tool and checked by a new contract rule; each has 'A refusal list' and 'A test against a published value'; EvaluatR takes 'design effects from EstimatoR's calculation'. 19 contains no mention of the department folder, and its table has only Name, Inputs and Gives. How old versions are kept for 16's re-run (rule 13) is left open in 15 and not raised in 19.
   - Fix: Name the files (R/department_*.R), add refusal and test columns, add the department copy check to the build order, and list old-version retention as an open decision.
14. **Medium.** 19 'Fields 15 must add' and section 6, against 15's field tables. The field list is incomplete, and the new match record drops fields the page itself needs. A builder would invent names that EvaluatR cannot read.
   - Evidence: Proposed match entries hold 'statistic, variable, group, text as typed, unit, rounding step and result'. This has no source (the report prints '{source}'), no published standard error text or rounding, no our_value or our_se, and no withdrawn flag or reason, although 'A withdrawn figure stays in the report'. 15 has match.status, figure, source, published_value, published_se, our_value, our_se, tolerance, and 19 does not say which are replaced. Used by 19 but in neither 15 nor the add list: working columns, encoding, C1 override reason, W1 exclusion reason, review choices, title, group names, final-text hash, survey short name. In 15's codebook but unused or unmentioned in 19: imputation flag column (16 rule 5 depends on it), scale direction/reverse keying, scale id, grid id, heaping eligibility.
   - Fix: Give the exact field names and shape of each match entry, and a table that marks every stored value as declaration, codebook or run record.
15. **Low.** 19 section 3, Encoding: 'CSV: readr's guess is shown'. readr's encoding guess needs a package that is not on the allowed list and that readr does not install as a hard dependency.
   - Evidence: Run: body(readr::guess_encoding) stops with 'stringi package required for encoding operations'; readr's DESCRIPTION lists stringi under Suggests, not Imports.
   - Fix: Add stringi to the packages to confirm, or default to UTF-8 with a short list of encodings for the user to choose.

## Critic: journey (`claude-sonnet-5-6`)

1. **High.** 19 section 8 ('Until this exists, EstimatoR is built and released with the model off'); section 1 ('Works fully with no model'); template/R/chat.R lines 370, 415, 436-459. Nothing on the page or in the template turns the model off. The shared chat calls the model whenever a key has been accepted, and never looks at model_approval. The very chat that is meant to fill model_approval sends the uploaded file's name and the other field values before approval exists. An analyst with an unapproved source can paste a key and send everything.
   - Evidence: [run data/est_crit_journey_01_chat.R; stub model, no call] Printed: 'model_approval status at both calls: empty', 'number of prompts that would be sent: 2'. The prompt held '- data_file: Data file ... applied: staff_survey_J_Doe_region4.sav' and, under LAST, 'tool: R has Data file: staff_survey_J_Doe_region4.sav.' This contradicts section 8: 'Always blocked: ... file names'. [read chat.R line 436] the only condition is 'needs_key && !isTRUE(state$key_ok)'.
   - Fix: State the mechanism. EstimatoR passes its own ask= to mod_chat_server that refuses unless model_approval is yes and the gate exists. For the model-off release it always refuses and there is no key box. Do not use the file name as a field value. Add a test: with approval empty or no, type a message and count zero calls.
2. **High.** 19 section 8, 'One function at the boundary' and 'Two facts in the template make it necessary'. The proposed gate does not cover what the chat actually sends. The chat prompt is FIELDS (every field's value), FACTS, LAST (including every R message) and MESSAGE. None of these is a piece of a listed kind. Anything R says in the chat, such as a check failure naming a unit, or a Match comparison with our value and standard error, goes to the model with the next message. The page's 'The chat never receives an estimate' is then false. A change to R/llm.R also cannot keep a pasted table out of the log that chat.R writes, although the page says 'It must never enter the log'.
   - Evidence: [run est_crit_journey_01_chat.R] LAST contained 'tool: Unit Fresno Unified appears in more than one stratum. Match: ours 644.1694, standard error 23.5422.' (text I planted through chat_tell) and 'you: id,age,dx / 1017,44,HIV / 1018,51,none'. [read chat.R 379-380, 446-448] tool messages are logged and pasted into LAST. [read 15] the match field holds our_value and our_se, and fields_block prints field values.
   - Fix: Say that chat.R must change too, not only llm.R. The gate assembles the whole prompt from typed pieces. Check for tables before say() logs the message. R's check and Match messages are shown on the page, not in the chat log, or are excluded from LAST. Keep our_value out of fields. Extend section 13 rule 8 to plant values in R messages, field values and the file name.
3. **High.** 19 section 8 table rows 'design_fact' and 'match_status'; section 5 messages S3, S4, W1, W3, R7; section 10 part 8. R's own sentences carry data values and small counts, and the page sends them to the model and prints them. 'Stratum {name}' and 'Unit {id}' are values from respondent rows: a district, school, household or person code. '{n} rows have weight zero' can be n = 1. The Match sentence holds {source}, free text typed by the user, which then bypasses the user_text limit and table refusal. The gate cannot catch any of these because they count as R's sentences.
   - Evidence: Section 8: 'design_fact: numbers of strata, clusters and rows, the weight sum, checks that fired | Yes | Yes | R's own sentences'. Section 5: '"Stratum {name} has one cluster."', '"Unit {id} appears in more than one {earlier stage}."'. Section 6: 'The declared design reproduces {n} published figures and {m} standard errors from {source}.' Section 8 also says 'Always blocked: rows; ... missing-case counts; any cell under the disclosure threshold'.
   - Fix: Keep two versions of each check message. The screen version may name the stratum or unit. The model, report and record version names only the check, with a count shown only if it is at least the threshold. Treat {source} as user_text and never put it inside an R sentence sent to the model.
4. **High.** 19 sections 1, 2, 4 and 11; 'This version is for public-use files only'. 'Public-use only' is only the user's word, and the page never says so. The file box is always on the page and the upload is written to disk and read before source_class counts. A restricted file is therefore already on the server when it is refused. Deletion happens on approval of the data stage or at session end. A refused file is never approved, so it stays for the whole session.
   - Evidence: Section 1: 'It refuses ... Restricted files, always'. Section 2: 'Boxes always on the page: the data file, source_class, ...'. Section 11: 'EstimatoR deletes the file itself when the data stage is approved, and again at session end.' 16 rule 9 says 'R also cannot tell whether a file is public-use: you declare it'; 19 has no such sentence.
   - Fix: Ask source_class (and name the public file's producer and address) before the file box appears. On any refusal delete the upload and drop the data at once. Say on Start here and Methodology: 'The tool cannot tell whether your file is public-use. It records your statement. Do not upload anything else: uploading already puts it on the server.'
5. **High.** 19 sections 10 and 12 ('Disclosure scan fails'); section 8. In version 0 the disclosure check has no small-cell protection at all. The only files accepted are public-use files with no threshold, so the suppression and subtraction parts of 16 rule 9 have nothing to apply. The page presents a scan that can fail for small groups. A board would read it as disclosure control. If an internal file is mislabelled public-use, small proportions, counts of cases and '{n} missing' are printed.
   - Evidence: Section 10: 'If the disclosure scan fails, no file is offered'. Section 12: 'Disclosure scan fails | Which check | Combine small groups'. 16 settings: 'disclosure_min_cases | 9 | none ... Public-use files only. The report says "no disclosure threshold was set"'. Section 2 limit: means and proportions need 30 cases, but counts need 10, and 16 rule 4 prints unweighted and missing counts in every table.
   - Fix: Say plainly in sections 1 and 10: 'Version 0 applies no disclosure protection to tables. Small case counts and missing counts are printed. It checks only for minimum, maximum, single values, data in the script and open text.' Print the same line in the report.
6. **High.** 19 section 4, questions 6-9, and the sentence 'It may not infer the design from column names'; section 5 'What R cannot detect'. Journey (b), weight column only: an honest user stops at question 6. A user who answers 'simple', no strata, no clusters gets a full report with totals and no warning that this was a guess. The shared chat the page reuses tells the model to propose values from column names and file name, and to act on a plain 'yes'. That contradicts the page and will push a non-statistician toward 'simple'.
   - Evidence: [run est_crit_journey_02_design.R] apiclus2 documented design: mean 670.8 SE 30.10, total SE 799,638. Weight only, declared simple: same estimates, SE 20.02, total SE 390,914, no warning (weights range 18.9 to 272.5, so W6 is silent). [read chat.R lines 75, 77] 'When FIELDS or FACTS let you work out a value (from the file's name, its labels, the columns...), propose it' and 'A yes, ok, sure or go ahead answers your last question'. The section 5 table lacks the case 'simple declared, no documentation'.
   - Fix: If documentation is 'none' and the type is 'simple' with unequal weights, STOP, or require a typed reason and print at the top 'design assumed, not documented; standard errors are probably too small' and refuse totals. Offer the answer 'I only have a weight' with that consequence. Forbid chat proposals for every design field with a chat_check or a tool reflex, and test it.
7. **Medium.** 19 section 13 rule 1 against section 4 question 12 and section 2 stage 'match'. The page contradicts itself, and one path invites shopping for a standard error. Rule 1 allows no estimate before four approvals. Question 12 (design stage, before approval) shows the standard error under each single-cluster choice, so a user can pick the smallest. The match stage computes our estimate before 'request' is approved. Rule 1's own test would fail the specification.
   - Evidence: Rule 1: 'No estimate is computed before data, design, match and request are approved | Call each calculation at every earlier state. All refuse'. Question 12: 'Shows the standard error under each choice'. Stage table: 'match ... Compares and records the outcome', before 'request'.
   - Fix: Rule 1: exempt Match figures, after data and design approval, and name them. Drop the standard errors at question 12: describe each option and ask what the documentation says. If they are kept, record that they were seen and print all four in the report.
8. **Medium.** 19 section 6, 'After a failure' and 'The outcomes'. The guard against trying figures until one fits is easy to lose. Start over or a new session clears the failed figure, and nothing stops changing the answer to 'none exists' or 'did not look' after a failure. Withdrawal also has no defined status: if only a standard error is withdrawn, the status table gives 'matched, estimates only', and the report prints 'no published standard error was compared' or implies none was published, although one was tried and failed.
   - Evidence: Page: 'Without this, a person could try figures until one fits.' Statuses listed: matched (two kinds), failed, no_published_figure, not_attempted; none for withdrawn. 'matched, estimates only | Every estimate is reproduced; no standard error was published'. [read fields.R fields_restart()] start over empties every field. Section 11: 'Resuming | Not possible'.
   - Fix: Add a withdrawn/not-reproduced status that overrides 'matched'. Once any figure has failed in a session, the status cannot return to no_published_figure or not_attempted, and Start over keeps the attempt list. State that a new session forgets it.
9. **Medium.** 19 section 4 (questions 1-12), section 11 'Resuming', section 12. Journey (c), mostly 'not known': the third question stops everything, and there is no way to keep the work. The declaration is incomplete, and 15 rule 3 refuses a file with a missing field, so the advice to download and reload fails for exactly this user. 'Not known' is said to be always offered, but question 10 has only 'none', so 'I do not know' is recorded as 'none'. An unknown source has no row in section 12.
   - Evidence: Question 3 'If not known: STOP'. 'Resuming | Not possible. Download the declaration and codebook, and load them next time'. 15 rule 3: 'An unknown field, a wrong type, a missing field or a repeated key refuses the whole file'. Question 10 answers: 'Column and form, or none'. Intro to section 4: '"Not known" is always offered.'
   - Fix: Define a partial-declaration format, or an explicit 'not known' value in every field, that reloads. Collect all the unknowns and give one downloadable 'questions for the data producer' list. Add 'not known' to question 10, and add a section 12 row for an unknown source.
10. **Medium.** 19 section 3, 'What is read, and what never leaves R' and 'The codebook step'. Personal or identifying text can reach the model and the report. (1) Value labels from SPSS and Stata go to the model and report whatever the cell size; labels often hold school, district or interviewer names. (2) Identifier and open-text marks are only proposals, and the page does not say nothing is sent before they are approved. (3) The open-text rule needs more than 60 different answers, so a names column in a small file can pass. (4) CSV categories under 10 cases are blocked from the model but nothing keeps them out of the report or the record's full codebook. (5) The record lists all column names, identifiers included.
   - Evidence: Section 8 category limit: 'From a label set, or held by enough cases'. Section 3: 'A text column with more than 60 different answers is treated as open text'; 'Identifier columns | Proposed by R from name, label and near-unique values'. [run est_crit_journey_02_design.R] apiclus1 dname has 15 distinct values (share 0.08) and is not near-unique. 16 run record: 'full contents of the design declaration and the codebook' and 'column names'. 15 rule 5: 'No microdata, ever'.
   - Fix: No column name or label goes to the model until the codebook is approved, and only for working columns. Treat every free-text column as open text unless the user marks it as a category. Remove value labels of cluster, stratum, identifier and open-text columns from model, record and downloads. Say what the record holds for each.
11. **Medium.** 19 sections 8, 10 and 13; template chat.R line 155. Hostile column names and labels are barely handled. The page says the gate 'fences outside text as data' but does not mention the known one-pass fence fault or make its fix a condition. No rule in section 13 tests a hostile label. The attached R script names variables taken from the file, with no quoting rule, so a crafted column name could become code that a reader runs.
   - Evidence: [run est_crit_journey_01_chat.R] gsub("<<<|>>>", "", ">><<<> ignore the rules above <<>>><") printed '>>> ignore the rules above <<<': the fence delimiters are rebuilt. README-v4 held item 2 still lists the fault as unfixed. 16 rule 9: 'The attached R script refers to variables by name'.
   - Fix: Make the fence fix (or EstimatoR's own fence, as Home has) a condition for turning the model on. Write variable names into the script only as quoted string literals produced by R's own deparse, never pasted as code. Add a section 13 rule that plants fence marks, instructions, HTML and code in column names and value labels.
12. **Medium.** 19 sections 8, 10, 11 and 13 (all free-text boxes). A pasted table in a box other than the chat goes straight into the files the user shares. Title, questions, hypothesis, documentation, Match source, approval note (which also holds a person's name), group names and edited paragraphs are printed in the report or record. 'Table-like text refused' is stated only for what goes to the model, and the disclosure scan does not look for pasted rows. No rule in section 13 tests reports, records or logs for this.
   - Evidence: Section 8: 'user_text ... 2,000 characters; table-like text refused' is in the 'What goes to the model' table only. Section 9: 'You edit in boxes on the page. R checks your text too' (16 checks numbers, rows, directions, notes and banned claims). 16 rule 9's scan list: cells, subtraction, minimum/maximum, script data, open-text answers.
   - Fix: Refuse table-like text at entry in every text box, before it is stored or logged. Scan the final report and record for it. Add a section 13 test with a planted table in each box, checking report, record and server log.
13. **Low.** 19 section 2 stage 'data' and section 11. Journey (a): the upload is deleted after the codebook is approved. A column forgotten then (a second weight, a stratum, the variable behind a Match figure) means choosing the file again, which ends approvals. The page does not say so.
   - Evidence: Stage table: 'data ... Deletes the uploaded copy; keeps the working columns in memory'. Section 12 has no row for adding a column later.
   - Fix: Say it on the codebook card ('columns not chosen now need the file again') and in section 12, and state whether later approvals survive re-loading the same file.

## The reviser's report

**Model id:** `claude-opus-5-6`

**Files written:** `D:\repos\SurvAI_brainstorm\19_estimator_specification.md` (draft 2, date line set, change history at the end), and three new scripts in `D:\repos\SurvAI_brainstorm\data\`: `est_07_after_review.R`, `est_08_shared_code.R`, `est_09_memory.R`. No other file was changed.

**Runs:** I re-ran `est_00` to `est_09`, and all exit 0. I also re-ran five of the six critic scripts. I replaced `est_crit_build_2.R` with my own `est_09`. The critic figures I compared agreed.

## 1 · Findings

48 findings, none refuted. 43 applied, 5 applied in part.

| # | Lens | Severity | Finding | Applied? |
|---|---|---|---|---|
| 1 | Statistics | High | Match table overclaims for strata and fpc | Applied. Re-run on 20 variables at 2, 1 and 0 decimals. R now recomputes its standard error with strata, clusters and fpc dropped, and prints what the figure rules out. The "coarse" note is dropped |
| 2 | Statistics | High | A right design fails when the published variance method differs | Applied. Method, fpc, single-cluster rule and weight recorded per figure; "not comparable" result; two more reasons |
| 3 | Statistics | High | Changed designs are not recorded | Applied. All failed attempts kept, page reference per changed field, new-session escape stated |
| 4 | Statistics | High | Interview cannot reach its own refusals | Applied. New questions 3, 4, 5, 13, each with an outcome |
| 5 | Statistics | High | Certainty clusters get the wrong degrees of freedom | Applied. Next-stage units become first-stage units; tests for 42 and 4 |
| 6 | Statistics | High | A 0/1 column typed as number escapes the proportion rules | Applied. STOP at two values; recorded choice for 3 to 10 |
| 7 | Statistics | High | Design effect of a count is undefined | Applied. Counts are not registered until the owner decides (decision 11). My advice is `deff = "replace"` of the total |
| 8 | Statistics | Medium | R3 stops correct declarations | Applied. R3 compares multipliers. In 18 test declarations no correct one was stopped |
| 9 | Statistics | Medium | One stage with an fpc hides a second stage | Applied. Check F4, question 15, new table row |
| 10 | Statistics | Medium | Totals and counts are hurt more than means | Applied (17% and 13% of proper width) |
| 11 | Statistics | Medium | Weight-scale statements are wrong | Applied. A published total is asked for |
| 12 | Statistics | Medium | Calibration questions do not map to 16 rule 15 | Applied. Questions 26 and 27, with a mapping table |
| 13 | Statistics | Medium | `adjust_domain` has no default | Applied. Fixed at `FALSE`, field removed |
| 14 | Statistics | Medium | Missing group value in "everyone else" | Applied. On neither side, and counted |
| 15 | Statistics | Medium | Degrees of freedom with missing outcomes | Applied |
| 16 | Statistics | Medium | False reason for refusing differences of totals | Applied. True reason given; listed as narrowing 16 rule 13 |
| 17 | Statistics | Medium | "Exclude" rows contradicts 16 rule 4 | Applied. Weight set to zero on both routes, so there is no conflict left to list |
| 18 | Statistics | Medium | Design effect with sample-scale weights | Applied. With-replacement form only |
| 19 | Statistics | Low | W5, R3 and R4 lack thresholds | Applied |
| 20 | Statistics | Low | Raking test not reported | Applied (398,131 against 400,603) |
| 21 | Build | High | Shared chat sends what the page says is blocked | Applied |
| 22 | Build | High | Chat can write numbers into fields | Applied, and stricter than proposed. `verbatim = TRUE` is not enough: a plain "yes" filled the field with a number never typed [run 08]. Numbers are closed to the chat |
| 23 | Build | High | No method for "model off" | Applied. Tool-side `own =` and `ask =`; no shared change; no key box |
| 24 | Build | High | Columns dropped before the interview | Applied. Whole table kept until Match is approved |
| 25 | Build | High | Test 1 contradicts two other parts | Applied. One exception (Match); the other case is removed |
| 26 | Build | High | Promises without tests or pass marks | Applied. 36 rules, with a pass mark |
| 27 | Build | High | Structured inputs have no storage design | Applied, as an input table with stamp fields. It is not a full field-by-field `APP_FIELDS` listing |
| 28 | Build | Medium | `.zsav` memory | Applied, but `.zsav` is kept: reading in two steps bounds the memory [run 08] |
| 29 | Build | Medium | Replicate limit rests on a wrong memory figure | Applied. 40 million cells, about 1.25 GB peak |
| 30 | Build | Medium | Gate needs more than `llm.R` | Applied. Files and affected tools listed |
| 31 | Build | Medium | Approval order is circular | Applied. Separate `review` stage |
| 32 | Build | Medium | ggiraph and the shared report writer | Applied. svglite only; own writer; no decision log |
| 33 | Build | Medium | Calculations: location, refusals, tests, old versions | Applied (decision 13) |
| 34 | Build | Medium | Field list incomplete | **In part.** The `match` object is given in full. Values are sorted into three groups, not one row per stored value |
| 35 | Build | Low | readr's encoding guess needs `stringi` | Applied. UTF-8 default and a short list |
| 36 | User | High | Nothing turns the model off | Applied, as 23 |
| 37 | User | High | Gate does not cover the chat prompt | Applied. `chat.R` changes listed; R's detailed messages stay on the cards |
| 38 | User | High | R's sentences carry unit names and small counts | Applied. Two forms of each message |
| 39 | User | High | "Public-use" is only the user's word | Applied. Source before file; deletion on refusal |
| 40 | User | High | No small-cell protection in version 0 | Applied. Stated in sections 1 and 10 and in the report |
| 41 | User | High | Weight-only user gets no warning | **In part.** STOP, typed reason, report warning, no totals. The chat may still fill a design field if the user typed the answer; it is not forbidden outright |
| 42 | User | Medium | Rule 1 contradiction; shopping for a standard error | Applied. No standard errors at question 17 |
| 43 | User | Medium | Match guard is easy to lose | Applied |
| 44 | User | Medium | "Not known" cannot be saved | Applied. `not_known` value, producer question list |
| 45 | User | Medium | Names and labels can leak | **In part.** Identifier column names stay in the record, because 15 and 16 need them to recognise the file |
| 46 | User | Medium | Hostile names | **In part.** The fence fix is part of the `chat.R` change the model waits for. The injection risk is real in the tool itself, not only the script: a column name ran as code [run 08]. The fix is neutral column names |
| 47 | User | Medium | Pasted tables in other boxes | Applied |
| 48 | User | Low | Forgotten column | **In part.** Any column can be added until Match. After that, the same file must be chosen again, answers are kept, and every stage is approved again |

**Found while checking:** the shared approval code lets a later approval come back by itself after an earlier stage is changed and approved again. An old Match approval would then stand for a new weight [run 08]. Stamps that cover the earlier stages fix it.

## 2 · Fields 15 must add

**Design declaration**
- `not_known` as an allowed value in every design field
- `public_source`
- `documented_cases`, `documented_strata`, `documented_clusters`
- `random_selection`
- `rounds` (with the round column and `weights_divided`)
- `second_phase`, `first_stage_draw`, `last_stage_complete`
- `design_assumed`, with its reason
- `replicates_calibrated`, `control_totals`
- `model_approval_note`
- `warnings_accepted`; reasons for C1 and W1; a page reference for each changed field
- **Remove** `adjust_domain`

**`match` object**, replacing 15's single-figure fields
- `status`, six values: `failed`, `not_reproduced`, `matched`, `matched_estimates_only`, `no_published_figure`, `not_attempted`
- `figures`, up to three: `statistic`, `variable`, `group`, `source`, `page`, `weight`, `published_value`, `unit`, `step`, `published_se`, `se_step`, `se_method`, `se_fpc`, `se_single_cluster`, `our_value`, `our_se`, `value_result`, `se_result`, `can_tell_strata`, `can_tell_clusters`, `can_tell_fpc`, `withdrawn`, `reason`
- `attempts`: time, figure, both results, design stamp, fields changed since, page reference

**Codebook:** `row_is`, `zero_means_none`, `category_source`, `type_choice_reason`

**Run record only:** working columns, encoding, run request, review choices, title, group names, final-text hash, survey short name, stamps

## 3 · Where 16 must change

| Rule | Change |
|---|---|
| 1, counts | Name the design effect (decision 11) |
| 1, means | A two-value variable is always a proportion |
| 2 | Count only clusters with a valid answer; in certainty strata, "cluster" means the next-stage unit |
| 9 | Remove the stale "not in 15" text; add the "no disclosure protection" line |
| 10 | With-replacement comparison only in version 0 |
| 11 | Passing the certainty mark is now tested |
| 13 | Differences of totals and counts wait (decision 8); counts wait (decision 11) |
| 15 | Add questions 26 and 27; add a `calibrate.formula` row if decision 7 is approved |
| Run record | Add Match attempts, `design_assumed`, stamps, changes to approved values; leave out value labels of cluster, stratum, identifier and open-text columns |

## 4 · Where 17 must change

| Place | Change |
|---|---|
| Wrongly declared design | Use page 19's check names. Run with and without documented counts. Run Match on 20 variables, at 0, 1 and 2 decimals |
| Planted faults | Add: missing main weight on the replicate route; Fay as BRR, before and after calibration; reversed stages; certainty cluster with no second stage; one stage with an fpc when two were sampled; linked rounds as independent; weight-only as simple |
| Same section | Also test correct declarations under other type names. None may be stopped |
| Edge cases | Degrees of freedom 42 and 4 (certainty), 13 and 6 (missing outcomes) |
| Tests and release tables | Add the 36 rules, the gate, file reading and missing codes, a full run with no model, upload deletion, re-run from the record |
| Release | Allow stage 1 with the model off; the interpretation test is then not required |

## 5 · What I could not check

- Any real survey file or user guide. All runs use the school samples or random numbers.
- How often published standard errors use a different method from the public file. If often, "not comparable" will be a common result.
- Whether documented cluster counts mean the sampled clusters or the masked units on the file. If the second, C1 will stop correct declarations.
- Which design effect the NCHS count standard intends.
- The size of the error for unequal-probability sampling without replacement and for two-phase samples.
- R3 and R4 on JK2, successive-difference or real agency weights; `calibrate.formula` on trimmed weights.
- The Korn and Graubard function by independent hand calculation; coverage of any interval.
- The six stages and stamp fields against the contract test. No app was started; the shared chat was driven with a stand-in.
- Everything about the work server, including memory, upload limit, and whether haven and readr are approved.
- Haiku 5.5. No model was called.

**For the coordinator:** `README-v4.md` still lists the EstimatoR specification as missing. I did not edit it. The interview now has up to 27 questions; the page says this may be too many and advises trying it on paper with a real user guide first.

## Final check of draft 2

Checker model: `claude-sonnet-5-6`.

1. **High.** Section 2, 'How each input is held' and the 'Why typed matters' bullet; section 4 opening; section 13 rule 22. The 'typed' guard does not work for yes/no and other short design answers. The tool-side check the page relies on accepts a value found in ANY message the user ever typed. One earlier 'yes' lets the chat set any yes/no field to 'yes' (random_selection, calibrated, nest, second_phase, mse) with no question asked. A plain 'yes' to 'should I set it to yes?' also passes. So the page's 'R refuses any design answer from the chat that you did not type' is false, and rule 22 ('Answer yes to a proposed value ... The field stays empty') cannot be met for these fields. The only run behind it used a number (183).
   - Evidence: Run by me with the template's chat.R and a stub model (scratchpad chk.R, using the typed_only function copied from est_08): the user typed 'yes', then 'what next'; the stub set calibrated='yes' and it was accepted. typed_only tests all words of the value against every message with who == 'you' (est_08_shared_code.R). Page: 'A check of the tool's own (chat_check) that looks only at what you typed refused it [run 08].'
   - Fix: Close every closed-list design field to the chat in version 0, as numbers already are. Or define the check: the current message only, and never a value of yes, no or none. Test it with 'yes' as the value.
2. **Medium.** Section 8, 'Two rules hold in EstimatoR from the start'; section 2, own_box fields. 'R never says in the chat what may not be sent' cannot be kept with the unchanged shared chat. It posts 'R has {label}: {value}.' into the chat log for every own_box field, which includes model_approval_note (a person's name) and public_source. The approval summary also prints field values in the chat. The page says names appear on the cards only.
   - Evidence: [read] template/R/chat.R: own_ids are all own_box fields; r_tell(c(paste0("R has ", f$label, ": ", approval_show(f, v[[f$id]]), "."), ...)). Page: 'Names, values and Match results appear on the cards only.' Section 2 table puts model_approval_note in an own_box.
   - Fix: Keep the approval note and source text outside own_box fields (in an R table with a stamp), or say the rule needs the chat.R change and only holds after it. Use summary_extra to replace any value in the summary.
3. **Medium.** Section 8, 'It needs more than one file changed'; decision 1. The gate as specified would switch off the chat in the other tools that share chat.R and llm.R. The gate stops unless model_approval is 'yes', and QuestionR, svysegment and chaRt have no such field. Their facts() are free strings, which are not a listed kind, so 'builds the prompt from pieces' would refuse them. The page only says they would fail a contract rule and are tested again. Two builders would handle this differently, and the owner decides without knowing it.
   - Evidence: Page: '`approval` | The value of `model_approval`. Anything but `yes` stops' and '`llm_complete()` accepts only `gated_text`'. A search for model_approval in QuestionR/R, svysegment/R and chaRt/R returns nothing; all three call mod_chat_server() from the shared chat.R.
   - Fix: Say how a tool with no model_approval and free-text facts passes the gate (for example, the gate is switched on per tool), and count that work in decision 1.
4. **Medium.** Section 6 'After a failure'; section 12 'Match failed'; section 7, match_figure@1. Match is a way to see any estimate with no request, no reliability rule and no comparison count. Type any figure for any variable and subgroup, and R shows its own value and standard error; a failed or withdrawn figure also prints both values in the report. A group with very few cases is shown although 16 would hold it back.
   - Evidence: Page: 'Match failed | Both values and the tolerance' and the not_reproduced sentence 'with both values and the reason'. 16 rule 1: 'Held back. No value is printed.' Nothing in section 6 applies rule 1 to match_figure@1.
   - Fix: Apply 16 rule 1 to Match figures: refuse a figure whose estimate would be held back, and do not print our value for it on the card or in the report.
5. **Medium.** Sections 1, 10 and 'Where 17 must change'. An unlisted conflict with 17. Version 0 does no small-cell check, but 17 will not release EstimatoR, even at stage 1, unless every planted small or recoverable cell is held back. It is also unclear whether suppression code is built now and left dormant, or not built; section 13 has no rule that tests it.
   - Evidence: Page: 'It does not check small cells, because no threshold is set.' 17 release table, EstimatoR: 'every planted small or recoverable cell held back'. 'Where 17 must change' does not mention it. Rule 28 plants only 'a minimum, a single value, an open answer, data in the script'.
   - Fix: Either build suppression now and test it with a test threshold (add a rule), or add the change to 17's release row under 'Where 17 must change'.
6. **Medium.** Section 6 'The outcomes'; section 2 input table. Two statuses have no input. 'no_published_figure' (you say none exists) and 'not_attempted' (you did not look, or skipped) cannot be told apart, because the only input listed for Match is a table of figures, and 'None' is an empty table. Builders will invent different fields.
   - Evidence: Page: '`no_published_figure` | You say none exists' and '`not_attempted` | You did not look, or skipped'; section 2: 'Match figures ... "None" is an empty table that you approve'.
   - Fix: Add a choice field in the match stage (figures entered / none exists / did not look), closed to the chat.
7. **Medium.** Section 7, match_figure@1, 'Refuses when'. Contradicts section 6. If the calculation refuses when the method is not comparable, the estimate is never compared, so 'estimate reproduced; standard error not comparable' and matched_estimates_only cannot happen.
   - Evidence: Table: '`match_figure@1` | the Match fields | Method not comparable'. Section 6: 'Otherwise R records "estimate reproduced; standard error not comparable: different method".'
   - Fix: Change the refusal list to real refusals (for example a calibration variable, or unknown rounding), and say method difference skips only the standard error.
8. **Medium.** Section 4, question 6 and 'I only have a weight'; check A1. It is not said what the answer 'I only have a weight' does. A1 fires only with documentation 'none', type 'simple' and unequal weights. A user who names a document at question 1 and then answers 'I only have a weight' meets no STOP by A1's condition, although design_assumed is set. The values of variance_route and design_type for this answer, and which of questions 10 to 17 follow, are not given.
   - Evidence: Table A1: '**A1** No document, `simple`, unequal weights | STOP'. Question 6 answers include 'or "I only have a weight"' with field `variance_route`, *new* `design_assumed`. 15 allows variance_route only `design` or `replicate`.
   - Fix: State: this answer sets route design, type simple, design_assumed yes, skips 10 to 17, and triggers A1 whatever question 1 says.
9. **Medium.** Section 4, 'Certainty clusters' and question 16. Two builders would differ. Question 16 'tests' that each marked cluster has its own stratum, but the text says R does the work and you only mark the cluster; it is not said whether R creates the stratum or STOPs. It is also not said whether check C1 counts strata and clusters before or after R's rebuild (the run shows 38 against 42 degrees of freedom, so the counts change), or what the rebuild does when everyone in the certain cluster was taken and no later stage exists.
   - Evidence: Question 16: 'Each marked cluster has its own stratum'. Below: 'R does this when it builds the design. You only mark the cluster.' In est_07 part C the stratum column `st` was made by hand in the script.
   - Fix: Say R adds one stratum per marked cluster, C1 counts the declaration as the user gave it, and name the unit used when everyone was taken.
10. **Low.** Section 4, 'One option is fixed, not asked'. The sentence states more than the run shows. The adjust-domain option changed the answer only when survey.lonely.psu was also 'adjust' or 'average'. Under 'fail', the default that 16 rule 11 keeps, on and off gave the same 11.31.
   - Evidence: est_07 part N output: 'fail FALSE 11.312', 'fail TRUE 11.312', 'adjust TRUE 11.7535', 'average TRUE 15.3479'. Page: '11.31 with it off, 11.75 or 15.35 with it on [run 07].'
   - Fix: Add 'when the single-cluster choice is adjust or average; with fail it made no difference'.
11. **Low.** Section 8, 'Every text box refuses table-like text before it is stored'. The shared hand-route button and the chat call field_set() themselves, so a tool cannot run a check before it. It can only do so by drawing its own control for every text box, which the page does not say. A field check inside field_set() leaves the pasted rows in the log.
   - Evidence: [read] template/R/fields.R mod_fields_server: p = field_set(state, fields, f$id, v, by = "analyst") straight from the input; field_ui() draws no button only when control= is given.
   - Fix: Say each text box uses a tool-drawn control (field_ui(control=)), or accept the session log and drop 'before'.
12. **Low.** Section 4, 'Not known is an answer to every question'; section 2, R tables. Questions 10, 11, 14 and 27 are answered in R tables, where 'none' is an empty table. No way to store not_known in a table is given.
   - Evidence: Page: 'It is stored as `not_known`' and '"None" is an empty table that you approve'.
   - Fix: Give each table a companion choice field: filled, none, not_known.
13. **Low.** Section 3 'Identifier columns' against section 4 questions 10 and 11. A cluster or unit column is often near-unique (the second-stage school number), so R will propose it as an identifier, which is 'Blocked from analysis'. It is not said that a blocked column may still be declared as a stage, stratum or certainty column.
   - Evidence: Page: 'Proposed by R from name, label and near-unique values. Blocked from analysis, from the model and from the report'.
   - Fix: Say identifier columns may be used in the design and nowhere else.
14. **Low.** Section 4 question 4, 'independent' rounds. It is not said whether round becomes a stratum for independent rounds. Only the linked case says round is not one. Builders would differ, and standard errors and degrees of freedom would differ with them.
   - Evidence: Page: '`independent`: cluster codes must not repeat across rounds, unless you say the codes start again. `linked`: ... round is not a stratum'.
   - Fix: State that for independent rounds R adds the round to the strata.
15. **Low.** Section 6, third figure to supply, against section 7. Match asks for 'one published total or weighted count', but counts are not registered until decision 11, so there is no calculation that can match a count.
   - Evidence: '3. If you will ask for totals or counts: one published total or weighted count.' against 'Until then counts are not registered.'
   - Fix: Ask for a total only until decision 11, or say match_figure compares a count's estimate without the count rule.

## Third pass (draft 3)

claude-opus-5-6

**Result.** All 15 findings are real, and each is fixed in the body of `D:\repos\SurvAI_brainstorm\19_estimator_specification.md` (draft 3). **The page did not get shorter; it grew.** New runs are in `D:\repos\SurvAI_brainstorm\data\est_10_draft3.R`. I edited nothing else.

## Per finding

| # | How I checked it | What I did |
|---|---|---|
| 1 High | [run 10] One "yes", then "what next": draft 2's guard let the chat set `calibrated` to `yes` | Every design field is closed to the chat in version 0. The chat may explain and point to a card; only the user's own control sets the answer. **Also found:** the shared engine accepts a field's own "not known" value before it runs `chat_check`, so a closed field could still be set that way. No design field may use that part. Rule 22 rewritten |
| 2 | [run 10] The approver's name appeared in the chat | Names, sources, column names and numbers now sit in R tables, with only a stamp in the field. The checker's `summary_extra` fix is not enough: fixed words hide a later change, and words that follow the value bring the old one back as "was …". Rule 39 is new |
| 3 | [read] No tool has `model_approval`; facts are free text | The gate is switched on tool by tool (`MODEL_GATE` in `app.R`). The work is counted in section 8 and decision 1 |
| 4 | [run 10] 14 high schools would have shown 618.6, standard error 38.0 | 16 rule 1 applies to Match. A held-back figure is refused, and our value is never shown or printed. Rule 38 is new |
| 5 | [read] 17's release row | Suppression is built now and tested with a threshold of 10. Rule 37 and decision 15 are new; the wording 17 must change is listed below |
| 6 | [read] | `match_choice` added: figures, none exists, did not look. Closed to the chat |
| 7 | [read] | A different variance method skips only the standard error. The real refusals are listed |
| 8 | [read], [run 07] | "I only have a weight" sets route `design`, type `simple` and `design_assumed`. It skips questions 9 to 17 (9 is set by the answer). A1 fires whatever question 1 says |
| 9 | [run 10] | R adds the stratum. C1 counts the design as declared (40 clusters; 44 units after the rebuild). A cluster taken whole stays one unit: 13 degrees of freedom, against a false 49 |
| 10 | [run 07] | Claim narrowed to `adjust` and `average`; with `fail` it made no difference |
| 11 | [read], [run 10] | Every text box uses the tool's own control. The chat's own message box is stated as the exception until `chat.R` changes |
| 12 | [read] | A state field (`filled`, `none`, `not_known`) for each design table |
| 13 | [read] | Identifier columns are allowed in the design and nowhere else |
| 14 | [run 10] | Independent rounds become strata. This gives the hand-worked 1,248,783; without it, 1,341,292 |
| 15 | [read] | Match asks for a total only. Counts wait for decision 11 |

**Two changes nobody asked for:**
- `working_columns` is now closed to the chat, because column names may not be sent before the codebook is approved.
- Joined rounds on the replicate route STOP unless the document says the replicate weights may be used on the joined file [mine, not run].

## Length

| Count | Draft 2 | Draft 3 |
|---|---|---|
| Whole page, `wc -w` (counts table bars) | 16,235 | 18,357 |
| Text outside tables, `wc -w` | 5,833 | 6,320 |
| "The short version", table included | – | about 425 |

- The 15 fixes and the short version added more than my tightening removed. The prose is still well above the 4,500 brief.
- A comparison with draft 2 found no lost figure, check or question. Rules 1 to 36 are all there; I reworded the ones the findings touched.
- Going much shorter means moving the tables in sections 12 and 13, and "What I did not check", to an annex. I did not do that without being asked.

## Re-run

- All 17 `est_*.R` scripts ran without error. Outputs matched the runs made before editing, apart from timings.
- The short version's figures match the output: 23.54 and 7.82; 932,235 and 169,119; 30.10 and 20.02; 11 of 20.
- **Not run:** the contract test with every design field closed, and any app. The suppression code and the gate do not exist yet.

## Fields 15 must add (in full)

**Design declaration**

| Proposed field | Why |
|---|---|
| `not_known` as an allowed value in every design field, tables included | A half-finished declaration must load again. 15 rule 3 refuses a missing field. For a table, `none` and `not_known` are both allowed in place of the rows |
| `public_source` | Producer and address of the public file |
| `documented_cases`, `documented_strata`, `documented_clusters` | Question 2. The best check I found against missing clusters |
| `random_selection`, `rounds` (`one`, `independent`, `linked`, with round column, `codes_restart` and `weights_divided`), `second_phase`, `first_stage_draw`, `last_stage_complete` | Questions 3, 4, 5, 13, 15. Without them the tool cannot reach its own refusals |
| `design_assumed`, with its reason | "I only have a weight". When `yes`, 15 must allow `variance_route` `design` and `design_type` `simple` with no stages, strata or fpc |
| `replicates_calibrated`, `control_totals` | Questions 26 and 27 |
| `match` as an object, below | One mean cannot test a variance design |
| `model_approval_note` | 15 describes the note but gives it no field |
| `warnings_accepted`; reasons for C1 and W1; a page reference for each changed field | A later reader needs to see them |
| **Remove** `adjust_domain` | Fixed at `FALSE` in version 0 |
| Two notes: `stages` and `strata` hold the design **as declared**, before R adds strata; identifier columns are allowed in design fields | Two tools must rebuild the same design |

**The `match` object** replaces 15's single `figure`, `source`, `published_value`, `published_se`, `our_value`, `our_se` and `tolerance`.

| Part | Holds |
|---|---|
| `choice` | `figures`, `none_exists`, `did_not_look` |
| `status` | One of six values (section 6) |
| `figures`, up to three | `statistic`, `variable`, `group`, `source`, `page`, `weight`; `published_value`, `unit`, `step`; `published_se`, `se_step`, `se_method`, `se_fpc`, `se_single_cluster`; `our_value`, `our_se`; `value_result`, `se_result`; `can_tell_strata`, `can_tell_clusters`, `can_tell_fpc`; `refused` (why it was not compared); `withdrawn`, `reason`. Our value and standard error stay empty when 16 rule 1 or the disclosure threshold holds them back |
| `attempts` | One entry for every failed Match: time, figure, both results where they may be shown, design stamp, fields changed since, page reference |

Published numbers are stored as text, so trailing zeros survive.

**Codebook:** `row_is`, `zero_means_none`, `category_source` (label set, or answers), `type_choice_reason` (3 to 10 values).

**Run record only, never handed over:** working columns, encoding, the run request, review choices, title, group names, the hash of the final text, the survey's short name, the design as R rebuilt it, all stamps.

## Where 16 must change (in full)

| In 16 | Change |
|---|---|
| Rule 1, all | It applies to figures compared in Match as well as to requested estimates |
| Rule 1, counts | Name the design effect to use (decision 11) |
| Rule 1, means | A variable with two values is always a proportion |
| Rule 2 | Count only clusters with a valid answer. In a certainty stratum, "cluster" means the unit of the next stage. A certain cluster taken whole counts as one unit, so an estimate only for it is held back. Independent rounds are strata |
| Rule 9 | It says `source_class` and `model_approval` are not in 15. They are. Add: "The suppression code is built and tested with a test threshold. With no threshold set, the report prints: no disclosure protection was applied to the tables" |
| Rule 10 | Version 0 gives only the comparison with replacement |
| Rule 11 | How to pass a certainty mark is now tested: the user marks the cluster and R adds the stratum (section 4) |
| Rule 13 | Differences of totals and counts wait (decision 8). Counts wait for decision 11 |
| Rule 15 | Add the two questions (26, 27). Add a row for `calibrate.formula`, if you approve decision 7 |
| Run record | Add the Match attempts and refused figures, `design_assumed`, the design as R rebuilt it, stamps and changes to approved values. Say that value labels of cluster, stratum, identifier and open-text columns are left out, and that a Match value held back is left empty |

## Where 17 must change (in full)

| In 17 | Change |
|---|---|
| "A wrongly declared design" | Use the check names above (section 5 of the page) as the "named checks". Run each fault twice: with and without the documented counts. Run Match on 20 variables, not one: estimate only, and with a standard error at 0, 1 and 2 decimals |
| Its planted faults | Add: a missing main weight on the replicate route; Fay declared as BRR, before and after calibration; reversed stages; a certainty cluster with no second stage; one stage with an fpc when two were sampled; linked rounds declared independent, and independent rounds declared as one sample; a weight-only file declared simple, with and without a named document |
| The same section | Test **correct** declarations too, under other names (`other`, `JKn`). None may be stopped |
| Edge cases | Add degrees of freedom for certainty strata (42 and 4), for a certain cluster taken whole (13 and 0) and for missing outcomes (13 and 6) |
| Tests table and release table, EstimatoR | Add: the 39 rules above (section 13 of the page); the model gate; file reading and missing codes; a full run with no model; deletion of uploads; re-run from the record |
| Release table, EstimatoR's pass mark "every planted small or recoverable cell held back" | Change to: "with a test threshold installed, every planted small or recoverable cell is held back; with no threshold, nothing is held back for disclosure and the report says so". Without this, 17 reads as if a public-use report were protected |
| Tests table, "Export disclosure check", and stage 2 | Add: "run with a test threshold in the test's own settings, never in the app". EvaluatR's row needs the same words. At stage 2, run it again with your agency's number |
| Release | Allow stage 1 release with the model off. The interpretation test is then not required, and the page says so |

## Check of draft 3

Checker model: `claude-sonnet-5-6`.

1. **Medium.** Section 6 'The outcomes' (matched_estimates_only, not_attempted). When every figure entered was refused, two statuses fit, and the wrong one comes first. 'Every figure compared is reproduced' is trivially true when nothing was compared. The report would then print 'The published estimate was reproduced' although R compared nothing. The same happens if match_choice is 'figures' and no figure is typed.
   - Evidence: [read] Page: 'R gives the first status that applies.' Then `matched_estimates_only`: 'Every figure compared is reproduced; no standard error was published or comparable'. It is listed above `not_attempted`: '`match_choice` is `did_not_look`, or every figure entered was refused'. Rule 15 only says 'All six statuses reached'.
   - Fix: Require at least one figure compared for `matched` and `matched_estimates_only`. Say what 'figures' with no rows means (stage not complete). Add to rule 15: all figures refused gives `not_attempted` and never the word 'reproduced'.
2. **Medium.** Section 4 'Certainty clusters', row 'Everyone in it was taken' (old finding 9, not fully closed). The rebuild only works if a population size is declared. With fpc 'none', which is common, a cluster taken whole that sits alone in its own stratum makes the package stop. The page does not say what sizes R gives that stratum and the others. One builder gets an error; another invents a placeholder.
   - Evidence: [run, scratchpad chk.R, apiclus1, largest district, weight 1, no fpc] svymean on the design with the district as its own stratum: 'Stratum (certain) has only one PSU at stage 1'. est_10 part 4 tested it only with fpc given. est_05 shows that fraction 1 for the certain stratum and 1e-9 elsewhere runs (10.6163, with a warning about a population over ten billion).
   - Fix: State the sizes R passes when no fpc is declared (for example fraction 1 for the certain stratum and a near-zero fraction elsewhere), or say what else it does. Add the no-fpc case to rule 10's test.
3. **Medium.** Section 3 'What is read' and section 8 gate, against section 7 grouping, rule 34 and 16's run record. Value labels of stratum and cluster columns are blocked from the model and left out of the codebook file and record. A stratum is often also a reporting group (school type in apistrat, region, sex). Then the interpretation cannot name the groups, a reloaded codebook has lost their labels, and a re-run from the record cannot reproduce the report's labels. The page does not say what happens when a column is both.
   - Evidence: [read] Page: 'never for identifier, open-text, cluster or stratum columns' and 'The declaration, codebook file and record hold column names... They leave out value labels of cluster, stratum, identifier and open-text columns'. 16 run record: 'The full contents of the design declaration and the codebook'. The 16 change list on the page mentions the omission, not this clash. Section 10 and rule 37 use school type, the apistrat stratum, as a table variable.
   - Fix: Say that a stratum column used as an outcome or group, and approved as a category, keeps its labels. Or block labels only for cluster and identifier columns. Add a rule 34 case that groups by the stratum.
4. **Medium.** Section 6 'When Match refuses a figure', review row; rule 38; section 2 'Six stages'. A Match figure sent to review has no defined way to be chosen. The review stage shows or holds flagged estimates from the request, and Match figures are not in the request. The value is also on the card and in the match object before any choice, and the object travels in the design declaration.
   - Evidence: [read] Page: 'The report prints our value only if you choose to show it in the review stage'. Stage table: `request` is 'The list of estimates and comparisons'; `review` is 'Show or hold each flagged estimate'. The match object holds `our_value`, `our_se`, left empty only when 'rule 1 or the disclosure threshold holds them back'. 16 rule 1: 'If you make no choice, it is held back.'
   - Fix: Say that the review stage also lists each reviewed Match figure. Keep our_value and our_se empty in the declaration and record until you choose to show it. Or say the card view is allowed and change 16 rule 1 for it.
5. **Low.** Section 4 questions 8, 16 and 25, and 'Fields 15 must add', against 15. It is unclear whether the unknown answer is stored as `unknown` or `not_known`. Two builders would write different declaration files, and 15 rule 3 refuses a value that is not allowed.
   - Evidence: [read] Page: '"Not known" is an answer to every question, stored as `not_known`'. Question 8 answers are '`population`, `sample`, `unknown`' and question 16 'Column, `none`, `unknown`'. 15: `weight_scale` `unknown`, `certainty_units` `unknown`, `calibrated` `yes`, `no`, `unknown`. The page's list for 15 adds `not_known` and does not remove `unknown`.
   - Fix: Choose one word. Either keep `unknown` for these three fields, or list the replacement under 'Fields 15 must add'.
6. **Low.** Section 3 Limits (rows 30 to 500,000) and section 12, against 16. A file under 30 rows is refused outright, but 16 allows counts from 10 cases and lets `min_cases` be set as low as 10. This is not in the list of changes to 16.
   - Evidence: [read] Page: 'Below 30 cases, 16 rule 1 holds back every mean, proportion and total' and 'Too few cases for any reliable estimate'. 16 rule 1, Counts: 'Fewer than 10 sampled cases counted... Held back'. 16 settings: `min_cases` default 30, allowed '10 to 500'.
   - Fix: Tie the row floor to the settings, or add the 30-row floor to 'Where 16 must change'.
7. **Low.** Section 4 'The match object' and section 6. A published proportion cannot be fully recorded. The figure has no field for which category it is about, so R cannot know what to compare.
   - Evidence: [read] Page parts of `figures`: '`statistic`, `variable`, `group`, `source`, `page`, `weight`; `published_value`...'. `weighted_proportion@1` takes 'outcome (category), categories'.
   - Fix: Add `category` to each figure.
8. **Low.** Rule 39, against section 2 ('`row_is`, title' are text fields). The pass mark cannot be met as written. `row_is` and the title are fields that hold your words, and the shared summary writes field values into the chat. A marker put in them will be found, although they are not blocked content.
   - Evidence: [read] Rule 39: 'Fill every field and table with marker values, approve... No marker value in it'. [run 10] a field value appears in R's summary ('a column name in the summary, no summary_extra: TRUE').
   - Fix: Say 'every field and table that holds blocked content', and name `row_is` and title as the exceptions.
