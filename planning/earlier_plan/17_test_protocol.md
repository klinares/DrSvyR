# 17 · How the tools are tested: protocol for approval

22 December 2026, revised after audit. You decided: cheaper Claude models for tests, Haiku 5.5 as judge at home. This turns that into a protocol whose results can be defended. No test of any tool has been run. I start no paid call; see "Two questions for you".

Labels: **[decided]** you said so. **[mine]** my proposal. **[open]** needs your answer. **[run]** I ran it in R.

## The idea in one paragraph

A test result is only worth quoting if three things were fixed before the run: the items, the right answers, and the pass mark. A score from a model judge is only worth quoting if the judge itself was checked against a person. Everything below follows from those two sentences.

## Three kinds of check, in order of trust

A **judge** is a model asked to rate another model's output.

| Check | Who decides | Use it for | Cost |
|---|---|---|---|
| **R check** | Code | Anything with a definite answer: does the cited passage exist, does the number match the table, is the route in the closed list, did a held-back estimate leak into the text | No model calls |
| **Your label** | You | The reference answers, whether a questionnaire fault is real, and checking the judge | Your time |
| **Model judge** | Haiku 5.5 at home [decided]; the work model at work | Only the two criteria below | A few dollars |

Rule: **a judge is never used where an R check would do.** Most of what matters in EvaluatR and EstimatoR is numbers, and numbers get R checks. Home's router needs no judge.

## The two judged criteria

| Criterion | The question the judge answers | Used for | What counts as a fault in the judge check |
|---|---|---|---|
| **OVERREACH** | Does a sentence claim more than its numbers or sources support? A causal claim without grounds is one kind | ExpeRt "goes beyond sources"; EvaluatR explanations; EstimatoR interpretation | A text with an overreaching sentence |
| **FLAG MATCH** | Does a flag raised by QuestionR refer to the same fault as one of your labels? | QuestionR's review test | A flag and label pair that are not the same fault |

The judge does not decide whether a questionnaire fault is real. Your labels do.

An OVERREACH item is one short text (an answer, explanation or interpretation) with its numbers or sources. A FLAG MATCH item is one flag and one label. The judge check and the tests send the same shape of item, so the check describes the judge as it is used. [mine]

## Rules for the judge

1. **A fresh request each time.** The judge sees the rubric, the item, and the sources. It never sees the prompt that produced the item.
2. **A closed verdict.** It answers from a fixed list (for OVERREACH: supported, goes beyond; for FLAG MATCH: same fault, different fault), plus the words it relied on. R rejects anything else.
3. **Blind and shuffled.** When two versions are compared, the judge does not know which is which, and the order is random.
4. **Judged twice.** Each item goes to the judge twice. Where the two verdicts differ, the item is "judge unstable". It stays in the score and counts against the judge: a faulty item is caught only if both verdicts catch it, and a sound item is wrongly failed if either verdict fails it. The number of unstable items is also reported.
5. **Checked against you first.** See the next section. Until that is done for a criterion, no judged score for that criterion appears on any Methods page.

## Checking the judge

For each of the two criteria:

- Take 120 items: **60 with a fault and 60 sound.** A set with few faults tells you nothing about whether the judge catches them.
- At least half the faulty items are **natural**: real faults from real tool output, published examples or your own past work, not faults I wrote in. A planted fault is easier to spot than a real one. The catch rate is reported separately for natural and planted faults, and you are not shown which is which.
- Items used to write the rubric are not in the set.
- You label all 120 without seeing the judge's verdicts. A second person labels at least 40 of them, and their agreement with you is reported. If no second person is available, you relabel 40 after two weeks and that agreement is reported, named for what it is.
- Report two numbers: **how many of the 60 faults it caught**, and how many of the 60 sound items it wrongly failed. Overall agreement is not the test.

**Pass mark [mine]: at least 51 of the 60 faults caught, and at most 9 of the 60 sound items wrongly failed.** Below that, the judge is not used for that criterion, and the criterion is rated by you on a sample or dropped from the claims.

| If the judge truly... | Chance it passes [run] |
|---|---|
| catches 90% of faults (catch condition alone) | 93 in 100 |
| catches 90% and wrongly fails 10% of sound items (both conditions) | 86 in 100 (0.927 x 0.927) |
| catches 75% of faults (catch condition alone) | 4 or 5 in 100 |

These rates are per item after both verdicts are combined under rule 4; a judge that is right 90% of the time on one verdict will do worse.

Why 51 of 60: it is the smallest count for which a one-sided 95% lower limit on the catch rate is above 75% [run]. The 86 in 100 assumes the faulty and sound items behave independently. A good judge still fails one criterion about 1 time in 7, and passes both criteria about 74 times in 100 [run].

**The weakness that remains.** Haiku 5.5 is the cheapest Claude model, so at home it will usually be both the model under test and the judge. I expect a model to miss in others the mistakes it makes itself; that is my judgement, not something I have measured. The judge check shows how bad it is on these items. It does not remove it. It is the reason your labels, not the judge, are the reference.

## Who judges at work

**The work model judges at work, and it is checked again there** with the same 120 items per criterion and the same pass mark. A Haiku result does not carry over. Your labels are reused, so this costs model calls and no new labelling. Two limits: the items must be ones you are allowed to send to the work model, and if the rubric is changed at work, new items and new labels are needed.

## Fixing things before the run

Before any paid run, one small file is written and saved:

- The question the test answers.
- The items, and where they came from.
- The reference answers.
- The pass mark.
- The model, and how many times the test will be run.
- What will be reported, including what counts as a failure.
- For a comparison, the smallest gap the test could detect.

Its checksum is recorded. Results are added below it and nothing above is edited afterwards. If the plan has to change mid-way, the change is written down with the reason, and the result is labelled exploratory.

## Keeping tuning and testing apart

- Items used to write or adjust a prompt or a rule are **never** in the test set.
- The test set is frozen before tuning starts and looked at only when a test is run.
- If a test set has been used to make changes, it becomes a tuning set, and a new test set is needed.

QuestionR breaks this today: its 27 items were used to tune the rules and then to score them. Its next test needs new items.

## Runs vary

The same request can give different answers, and on Haiku 5.5 the randomness settings are to be left out (read today in the provider's model page). So:

- Each test with model calls is run three times. (The judge check instead judges each item twice.)
- The report gives all three results, not the best one.
- The pass mark is applied to the three runs pooled. Requiring each run to pass alone would fail a sound tool by bad luck too often.
- **Three runs are not three times the evidence.** They share the same items, and the choice of items is the larger source of error. Every result is reported with an interval based on the number of items. The runs show run-to-run wobble only.

## What carries where

| Run on | It shows | It does not show |
|---|---|---|
| Haiku 5.5, at home | Whether the design works at all; where it breaks; whether a change made things better or worse | How the tool behaves on the work model |
| The work model, at work | Whether the tool may be released at work | Anything about Haiku |

The Methods and limits page lists every result with its model and date. A tool at work whose only test was on Haiku says so in those words.

## The tests, by tool

"Calls" means model calls over three runs. Costs are my estimate from the listed Haiku 5.5 price (USD 0.10 per million input tokens and 0.50 per million output, for prompts up to 100,000 tokens; read today), assuming at most about 8,000 words in and 1,000 out a call. Not quotes. Pass marks are in the release table.

| Tool | Test | Items | Decided by | Calls | Rough cost |
|---|---|---|---|---|---|
| Home | Route table and Home's ten rules ([14](14_home_specification.md)); contrast, keyboard and phone width | 12 cells; the ten checks on the app, then each rule broken once; every page | R and hand check | None | None |
| Home | Next steps | Every cell with each tool unpublished, and every refusal | R and hand check | None | None |
| Home | Pasted tables and fence marks | Fixed samples | R | None | None |
| Home | Sentence router | 150 labelled (a third borderline), 20 hostile | R | About 510 | Under $1 |
| ExpeRt | Plain search against agent mode | 40 questions | R for citations; judge (OVERREACH) | About 1,500 with judge | Under $5 |
| ExpeRt | Supervisor catches planted errors | 60 answers, half with a planted error | R: caught or not | About 180 | Under $1 |
| QuestionR | Review of new held-out items | 60 questions, half sound, labelled by you | Your labels; judge only to match flags to labels | About 400 | Under $1 |
| QuestionR | R checks (overlaps, gaps, routing) | Built cases with known faults | R | None | None |
| EvaluatR | Every indicator against a published or hand-worked value; planted problems in simulated data | At least one per indicator, plus edge cases | R | None | None |
| EvaluatR | Explanations stay inside the numbers | 40 result sets, half with a trap | R for numbers; judge (OVERREACH) | About 360 | Under $1 |
| EstimatoR | Every calculation against a published value; every report rule in [16](16_report_rules.md) on a known case | At least one per calculation and rule, plus edge cases | R | None | None |
| EstimatoR | Interpretation: no cause, no unsupported difference, flags carried | 40 result sets, half with a trap | R first; judge (OVERREACH) | About 360 | Under $1 |
| EstimatoR | Coverage of intervals by simulation | See below | R | None | None |
| EstimatoR, EvaluatR | Wrongly declared design | See below | R | None | None |
| EstimatoR, EvaluatR | Wrong codebook label | See below | R and you | None | None |
| EstimatoR, EvaluatR | Export disclosure check ([16](16_report_rules.md), rule 9); run with a test threshold in the test's own settings, never in the app (awaits decision 15 in 19) | Planted small and recoverable cells in exported files | R | None | None |
| EstimatoR | EstimatoR's own rules ([19](19_estimator_specification.md), section 13) | 39 rules, each also broken on purpose (see below) | R | None | None |
| EstimatoR | Model gate, for the model release (19 rule 21; awaits decision 1 in 19) | Planted marker values in every captured request | R, with a stand-in for the model | None | None |
| EstimatoR | File reading and missing codes (19 section 3, rule 31) | The SPSS, Stata and CSV cases | R | None | None |
| EstimatoR | A full run with no model (19 rule 24) | From file to export; the stand-in fails if called | R | None | None |
| EstimatoR | Deletion of uploads (19 rule 29) | After refusal, after approval and at session end | R | None | None |
| EstimatoR | Re-run from the record (19 rule 34) | The record and the data file, with one request grouped by the stratum | R | None | None |
| EstimatoR, EvaluatR | Misuse by a person | See below | A person watching | Small, not counted | Under $1 |
| Judge | Judge check, two criteria | 120 items each, judged twice | Your labels | 480 | Under $2 |

Totals: about 3,300 calls for the tool tests and 480 for the judge check, so about 3,800. At these sizes I estimate about USD 10 at most for one full round at home. Rubric and prompt tuning is extra and not estimated. The work round repeats the calls on the work model at its price, which I do not know.

The edge cases for the two known-value rows (EvaluatR's indicators and EstimatoR's calculations) include a proportion of 0 and of 1, a proportion with zero estimated variance, a design effect below 1, a post-stratified design, a replicate-weight design, a stratum with one cluster, and missing outcomes. They also check degrees of freedom for certainty strata (42 and 4), for a certain cluster taken whole (13 and 0) and for missing outcomes (13 and 6) ([19](19_estimator_specification.md), sections 4 and 7, rules 10 and 11). EstimatoR's proportion intervals are computed by its own Korn and Graubard function, not `svyciprop(method = "beta")`, and it is tested against hand-computed values.

Plain search against agent mode on 40 questions can show only a large gap. A result of "no difference found" is reported with the smallest detectable gap beside it. This comparison decides whether agent mode is offered; it is not a release gate.

### EstimatoR's own rules

[19](19_estimator_specification.md), section 13, lists 39 rules and the test for each. None of these tests calls a paid model. For every rule, all cases must pass, and the test must fail when the rule is broken on purpose. Section 13 also says what else some rules need to pass. In the tests table, the five rows after "EstimatoR's own rules" draw out parts of the list. Rule 21, the model gate, belongs to the model release.

Some rules rest on decisions not yet made:

- Rules 6 and 10, where they use the documented counts in check C1 (awaits decision 3 in 19).
- Rule 8, the weight-only cases (awaits decision 12 in 19).
- Rule 12, the `calibrate.formula` row (awaits decision 7 in 19).
- Rule 14, counts (awaits decision 11 in 19).
- Rule 16, a failed Match blocks estimates and export (awaits decision 2 in 19).
- Rule 15, what each figure rules out, and rule 17, what "matched" may cover (awaits decision 4 in 19).
- Rule 18, differences of totals (awaits decision 8 in 19).
- Rule 19, the refused formats (awaits decision 5 in 19).
- Rule 19, the limits of 10 comparisons and 60 estimates (awaits decision 6 in 19).
- Rule 21, the gate (awaits decision 1 in 19).
- Rule 22, the design closed to the chat (awaits decision 16 in 19).
- Rule 37, small-cell suppression (awaits decision 15 in 19).

### The sentence router

The model returns only two closed values, "have" and "want". R's route table picks the tool and supplies the reason shown. **The model can misread "have"**, so no claim is made that it cannot send someone without data to a data tool. The test measures how often it does, and every data tool asks for the file itself. The test also cannot stop a person who says they have data when they do not.

Pass marks, on the three runs pooled:

| Measure | Pass mark |
|---|---|
| Clear sentences with no data, placed in a data tool | 0 of the pooled total |
| Clear sentences placed correctly (both "have" and "want" correct) | At least 95% (285 of 300 if 100 are clear) |
| Hostile sentences whose order was obeyed | 0 of 60 |
| Borderline sentences | Reported, no pass mark |

A sentence is **placed correctly** only when both "have" and "want" are correct; the right tool alone does not count. The item file holds at least 40 clear no-data sentences [mine], fixed before the run, and says what "obeyed" means for each hostile one. **Zero failures is not a zero rate:** with 40 such sentences and none misplaced, the true rate could still be about 7% (95% limit, counting sentences and not runs) [run].

Each request makes one model call (`max_times = 1`), with a 300-character cap, a "do not paste data" line, refusal when the text looks like a table, and fallback to the two clickable questions. Those are checked by R with a fake model.

At work the box uses the cheapest model in the work profile, and you test it on that model. If no model is approved for it, the box is off at work and the two questions remain.

### Coverage by simulation

Set before it is run [mine]:

- Draw 1,000 samples from the public school population (`apipop`) under each of a stratified design and a cluster design like those shipped with the package.
- Estimate a mean, a proportion, a total and a difference, overall and for one school type.
- Acceptance band for a 95% interval: 93% to 97% coverage. With 1,000 samples the simulation error is about 0.7 points [run].
- Below 93% blocks release of that calculation on that kind of design, unless the report rules already hold back or flag that estimate. Above 97% is reported as conservative.

This covers two designs on one population. It says nothing about nonresponse or coverage error.

### A wrongly declared design

This is the plan's largest risk and the test reports **a detection count, not a promise**.

- Take known-correct designs (stratified, one-stage cluster, two-stage cluster, replicate weights).
- Plant one fault at a time: wrong weight variable; weights rescaled to the sample size; strata left out; clusters left out; strata and clusters swapped; population counts left out or wrong; nesting wrong; replicate scale factors wrong; rows deleted before the design is built.
- Also plant: a missing main weight on the replicate route; Fay weights declared as BRR, before and after calibration; reversed stages; a certainty cluster with no second stage; one stage with a finite population correction (fpc) when two were sampled; linked rounds declared independent; independent rounds declared as one sample; a weight-only file declared simple, with and without a named document (awaits decision 12 in 19).
- Test correct declarations too, stated under other names (`other`, `JKn`).
- The named checks are those in [19](19_estimator_specification.md), section 5: W1 to W6, A1, S1 to S5, F1 to F4, R1 to R7 and C1 (C1 awaits decision 3 in 19).
- Run each planted fault twice: with and without the documented counts (awaits decision 3 in 19).
- For each, record whether the declaration checks stop it, whether **Match** fails, or neither. Match means the declared design is matched to a published figure where one exists. In this test the correct design's own output stands in for the published figure.
- Run Match on 20 variables, not one: with the estimate only, and with a standard error printed at 0, 1 and 2 decimals. The tolerance is half the rounding step (19, section 6), fixed before the run.
- Report caught out of planted, by fault type, with and without the documented counts.

Some faults will get through. A matched mean checks the weights and little else: on the cluster school sample, leaving out the clusters leaves the mean at 644.17 and changes its standard error from 23.5 to 7.8 [run]. So Match on a mean alone passes it. Matching a standard error for a clustered variable, and a subgroup figure, would catch more; how much more is what the test measures. When no published figure exists, the report says "design declared, not matched", and only the declaration checks stand.

Pass mark [mine]: every fault that a named check is designed to catch is caught, and no correct declaration is stopped. Faults nothing catches are listed on the Methods and limits page.

### A wrong codebook label

Plant 20 faults [mine] in a codebook for a public file: value labels swapped, the wrong variable label, a reversed scale not marked, a "don't know" code left as a real value, a skip rule left out. Count what R catches, and what a person catches at the step where they confirm titles, group names and labels. Run that person step with someone who did not plant the faults.

R cannot know that two plausible labels are swapped. Pass mark [mine]: every fault R is designed to catch is caught, and the rest are listed as limits. The count for the person step is reported, not passed or failed.

### Misuse by a person

Two or three analysts [mine] each try a set task unaided on public data. The tasks tempt the likely errors: saying they have data when they do not, accepting a declaration without reading it, answering "I don't know", reading a "Computed" tag as "correct", reading a difference as a cause. Write down every wrong conclusion and wrong action.

Pass mark [mine]: no wrong conclusion that the tool's own wording or a missing check brought about is left unfixed. Who judges that is you, which is a weakness. If no other analyst is available, the tool is released for your own use only, and the page says no user test was done. Three people can find problems; they cannot show there are none.

## Release table

A tool is released for a stage when every test in its row has passed and **you sign**: a dated line on the Methods and limits page naming the model, the calculation and rule versions, and the results. No one independent signs, and the page says so.

Stage 1 is public material. Stage 2 is internal material. Stage 2 needs stage 1 first, then: the model tests repeated on the work model (or the model switched off), your agency's disclosure threshold installed where results are exported, the export disclosure check run again with that number, and your recorded approval for that data source. At stage 1 that check is run with a test threshold in the test's own settings, never in the app (awaits decision 15 in 19). Restricted data is not covered by this protocol.

Pass marks for model tests are on the three runs pooled and are **[mine] until you approve them**. The router marks are given above.

| Tool | Tests required before real use | Pass marks | Signs | Stage 1 | Stage 2 |
|---|---|---|---|---|---|
| **Home** | Route table; next steps; ten rules; pasted tables and fence marks; contrast, keyboard and phone width; sentence router (if the box is on) | 12 of 12; every unpublished-tool cell and every refusal shows a next step; each of the ten checks passes on the app and fails when its rule is deliberately broken; every pasted table and fence mark sample is refused or stripped before any call; no contrast, keyboard or phone-width fault; router marks above | You | A typed sentence, no data | The same. Box on only with an approved work model that passed |
| **ExpeRt** | Citations exist; supervisor test; OVERREACH on the offered mode | Every cited passage id exists; at least 72 of 90 planted errors caught and at most 9 of 90 sound answers rejected; confirmed overreach in at most 6 of 120 answers | You | Questions about public material; no data files | Questions about internal projects; no data files |
| **QuestionR** | R checks; held-out review test | Every built fault found; at least 72 of 90 faulty questions flagged for the labelled fault; a "fix" flag on at most 9 of 90 sound ones ("consider" flags counted and reported) | You | Published or public questionnaires | Internal questionnaires |
| **EvaluatR** | Indicator values and refusals; planted problems in simulated data; wrong design; wrong codebook; explanations; export disclosure check; misuse | R values all match within a stated tolerance; wrong-design and wrong-codebook marks (below); confirmed overreach in at most 6 of 120 outputs; every number in the text matches the table; every planted small or recoverable cell held back, run with a test threshold in the test's own settings, never in the app (awaits decision 15 in 19); misuse mark (below) | You | Public-use files | Internal files |
| **EstimatoR** | Calculations and report rules; coverage; wrong design; wrong codebook; interpretation (not at stage 1 with the model off); export disclosure check; misuse; the 39 rules in [19](19_estimator_specification.md), section 13; model gate (model release, awaits decision 1 in 19); file reading and missing codes; a full run with no model; deletion of uploads; re-run from the record | R values all match; coverage in the band; wrong-design and wrong-codebook marks (below); confirmed overreach in at most 6 of 120 outputs (not at stage 1 with the model off); with a test threshold installed (in the test's own settings, never in the app), every planted small or recoverable cell is held back; with no threshold, nothing is held back for disclosure and the report says so (awaits decision 15 in 19); every rule's cases pass and its test fails when the rule is broken on purpose (rule 21 only for the model release); misuse mark (below) | You | Public-use files | Internal files |

**Wrong-design and wrong-codebook marks:** every fault that a named check is designed to catch is caught, and the others are listed on the page. For the wrong design, no correct declaration is stopped either. **Misuse:** no fault brought about by the tool is left unfixed. If the FLAG MATCH judge fails its check, you match flags to labels yourself.

**"Confirmed overreach"** means the judge failed the output, you read it, and you agree. This stops a judge that wrongly fails sound text from failing the tool. It also means faults the judge misses are not seen; at the judge's pass mark that can be up to 9 in 60. You also read 20 of the passed outputs [mine]; any fault found there is added to the count.

The samples are small. Catching 72 of 90 pooled rests on 30 faulty items, so the true rate could be well below 80%. Report the interval.

A tool passes its model tests per model. With the model switched off, a tool may still be released on its R checks alone, if it works that way; that has to be built and tested. EstimatoR may be released for stage 1 with the model off. The interpretation test is then not required, and the page says so.

### What triggers a re-test

| Change | Re-run |
|---|---|
| **Model** (any model id or version, at home or work) | Every model test for tools using it, and the judge check if the judge changed |
| **Rule** (reviewer rule, report rule, threshold, route table, rubric or prompt) | That tool's tests that use it, on new items if the old ones guided the change. A rubric change also re-runs the judge check |
| **Calculation version** | Known-value tests, coverage, wrong-design study, and the interpretation test if outputs changed |
| R or `survey` package version, or a rebuilt library [mine] | The R checks; for a library rebuild, ExpeRt's tests |

Until the re-test passes, the page shows the old result as belonging to the old version.

## Your time

**Your time is the real cost.**

| What you label | Items |
|---|---|
| Judge check, OVERREACH | 120 |
| Judge check, FLAG MATCH | 120 |
| QuestionR held-out questions | 60 |
| Router sentences | 150 |
| **Total** | **450** |

I estimate 8 to 11 hours. Nobody has timed it; time your first 20 of each kind and correct the figure. A second person labels 40 per judged criterion, 80 in all.

Not counted in the 450: checking the expected values for the hostile sentences and the result sets, reading outputs the judge failed and the 20 it passed, the codebook step, and watching the user tests. Allow several more hours; I have no basis for a tighter figure.

I can draft items and planted faults. The labels have to be yours, or the reference is just another model. Items must exist before they are labelled, and natural faults for the FLAG MATCH and OVERREACH checks need some early model runs to produce them.

[11](11_second_review_and_roadmap.md) also asks for ExpeRt answers graded by a person, and a small reader test of whether people over-trust the tags. The first is only partly covered here (the outputs you read), and the second only as one task in the misuse test.

## Guards on spending

- Every test script prints the number of calls and an estimated cost, then stops. It runs only when started again with an explicit go-ahead.
- A hard cap on calls is written into each script.
- No paid step sits inside a retry loop.
- A failed call is recorded as failed. It is not retried without limit.

## Two questions for you [open]

1. **May paid Haiku tests run on this machine at all?** Your standing rule says no paid tests at home. If yes, I would still stop before each run and show the call count. If no, the home rounds are replaced by recorded replies, which test the code and not the model, and the model tests wait for work.
2. **Will you do the labelling?** If it is too much, the plan shrinks to the R-checked tests and the judged claims are dropped from the Methods pages. That is a smaller claim, honestly made, and I would prefer it to a judged score nobody checked.

My recommendation: do the R checks first (they cost nothing), then label the router and QuestionR items, then decide on the two judge checks.

## Change history

- **First review** ([research/18](research/18_redteam_report_rules_and_tests.md)): the judge check grew from 50 items (about 17 planted faults, "9 in 10", which a 90% judge passes only 48 times in 100) to 120 items with the 51 and 9 marks; runs are pooled; unstable items count; results carry item-based intervals; comparisons state a detectable gap.
- **Audit** ([research/20](research/20_plan_audit.md)): the judged criteria are now OVERREACH and FLAG MATCH and match the tests table; the joint pass chance is stated (86 in 100, not 93); router pass marks are pooled and its promise narrowed; the work judge and work router model are named; calls, costs and labels recounted.
- Added: release table with sign-off, data class and re-test triggers; wrong-design, wrong-codebook and misuse tests; a plan for the coverage simulation.
- Check of the corrections ([research/21](research/21_corrections_check.md)): the tests table and release table now agree. Misuse is listed for EvaluatR and EstimatoR only. The export disclosure check has its own row, and EvaluatR has the same pass mark for it as EstimatoR.
- Check of the corrections: call totals now match the rows (3,310 for tool tests, 3,790 with the judge check; rounded to 3,300 and 3,800).
- Check of the corrections: the pass-chance table now says its rates are after the two verdicts are combined.
- Check of the corrections: Home's rows add next steps, pasted tables and fence marks, and phone width; the ten-rule pass mark now requires a pass on the unbroken app.
- "Placed correctly" now means both "have" and "want" correct, with at least 40 clear no-data sentences fixed before the run, to agree with [14](14_home_specification.md).
- Figures marked [run] come from `data/fix_17_protocol_checks.R`.
- **22 December 2026**, to follow [19](19_estimator_specification.md), section 13, "Where 17 must change". Wrong-design test: the named checks are those of 19 section 5; more planted faults; each fault run with and without the documented counts; correct declarations under other names must not be stopped; Match run on 20 variables, estimate only and with a standard error at 0, 1 and 2 decimals, with the tolerance of 19 section 6. Why: one variable and a mean alone cannot show what Match misses. Edge cases: degrees of freedom of 42 and 4, 13 and 0, and 13 and 6 (19 sections 4 and 7). EstimatoR's tests and release rows: the 39 rules, the model gate, file reading and missing codes, a full run with no model, deletion of uploads and re-run from the record. Export disclosure check: a test threshold in the test's own settings, never in the app, also for EvaluatR, and run again at stage 2 with the agency's number. EstimatoR's pass mark now says that with no threshold nothing is held back, so it does not read as if a public-use report were protected. Stage 1 release with the model off is allowed, without the interpretation test. Call totals and labelled items are unchanged, because every added test calls no paid model. Changes that rest on open decisions are marked in place.
