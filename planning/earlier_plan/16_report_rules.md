# 16 · EstimatoR report: the rules, drafted

22 December 2026, revised after audit and again to match [19](19_estimator_specification.md). [10](10_estimator_report.md) listed ten reporting rules that had to be written before a first version. This is the draft, with six more that the list missed. Nothing here is built. These are **defaults**. Your work skill can replace the ones listed under "Settings your work skill must supply", and only those. The report records which rule set was used.

| Label | Meaning |
|---|---|
| **[run]** | Run in R 4.6.1, survey package 4.5, on the public school samples that ship with it. Every such figure was run again for the revision after the audit, by a worker, in `data/fix_16_checks.R` |
| **[run, 19]** | Taken from [19](19_estimator_specification.md), which ran it and names the script. Not run again for this page |
| **[read]** | Taken from the source document by one worker and confirmed by a second. I have not read it myself |
| **[mine]** | My recommendation, or local practice. No outside standard is claimed |

## Why defaults at all

A report on several variables makes dozens of small choices: which interval, how many decimals, when a cell is too thin to show. If those are left to the model's wording or to package defaults, two reports from the same data will disagree, and nobody will know why. Each choice below is made once, by R, and printed in the report's "How this was made" table.

## The rules

### 1 · When an estimate is shown, reviewed or held back

There are three outcomes.

- **Shown.**
- **Review.** R stops at the estimate and shows you the reason. You choose to show it or hold it back, and the choice is recorded. If you make no choice, it is held back.
- **Held back.** No value is printed. The cell gives the reason.

A held-back or reviewed estimate always carries its reason in a note under the table. A held-back estimate is never sent to the model, so the interpretation cannot mention it.

**Match figures too.** This rule covers the figures compared in Match ([19](19_estimator_specification.md) section 6), as well as the estimates you ask for.

- If our estimate would be held back by this rule, for having no degrees of freedom (rule 2), or by the disclosure threshold (rule 9), Match refuses the figure. It gives the reason, never our value or standard error.
- If it would go to review, Match compares it, and the card may show you our value with the review note before you choose. Until you choose to show it, our value stays out of the report, the declaration and the run record.

#### Proportions

These rows follow the United States National Center for Health Statistics (NCHS) *Data Presentation Standards for Proportions*, Series 2, No. 175, August 2017: the table on page 2, the text on pages 3 to 5, and the flowchart on page 7 [read].

Two sample sizes are used. The **actual** size, n, is the unweighted number of cases in the group. The **effective** size is the number of cases a simple random sample would need to be equally precise: p(1 − p) divided by the estimated variance of p. If the effective size comes out larger than n, n is used in its place (page 3) [read].

R applies the rows in order and stops at the first that decides.

| Step | Condition | Outcome | Note printed |
|---|---|---|---|
| 1 | n below 30, or effective size below 30 | Held back | "too few cases" |
| 2 | 95% interval at least 30 points wide | Held back | "interval too wide" |
| 3 | Interval wider than 5 points and under 30, and wider than 130% of the estimate. Not applied at exactly 0% or 100% | Held back | "too uncertain for its size" |
| 4 | None, or all, of the sampled cases have the characteristic | Review | "none observed among n sampled cases", or "all" |
| 5 | Fewer than 8 degrees of freedom | Review | "few clusters: the standard error is itself uncertain" |
| 6 | Anything else | Shown | |

Steps 4 and 5 can both apply. Then both notes are printed.

**The complement.** The complement of 5% is 95%. Both have the same interval width in points, so the smaller share can fail step 3 while the larger one passes. The larger one is then shown, with the note "the complement of this figure may be unreliable" [read]. For example, 5% with an interval of 1.8% to 10.7% is held back, and 95% with 89.3% to 98.2% is shown with the note [run, invented inputs].

**My choice at 0% and 100%.** The standard can be read two ways. Its text on page 3 sends an estimate of 0% to review if it passes the interval-width and degrees-of-freedom tests. Its flowchart on page 7 puts the 130% test first [read]. At 0% the interval is infinitely wide relative to the estimate. Under the flowchart, 0 out of 30 up to 0 out of 71 would always be held back, while 30 out of 30 would pass [run]. I follow the text, so both ends are treated alike. This is one reading of the standard, not the only one.

**What "review" means here.** At the agency, a clearance official decides, or a large report may hold back every flagged estimate automatically [read]. In this tool the reviewer is you. The setting `review_action` can switch to holding back all of them.

#### Counts

NCHS has a separate standard for rates and counts: Series 2, No. 200, March 2023, revised June 2023 [read]. I recommend adopting it for estimated counts of people or things. My earlier rule, a flag when the relative standard error passed 30%, is the older practice. The relative standard error is the standard error divided by the estimate.

**Counts wait until you decide which design effect to use** (awaits decision 11 in 19). Until then no count is computed, either on request or in Match. The rule below is what will apply.

| Step | Condition | Outcome |
|---|---|---|
| 1 | Fewer than 10 sampled cases counted, or fewer than 10 effective cases | Held back |
| 2 | 95% interval wider than 160% of the estimate | Held back |
| 3 | Fewer than 8 degrees of freedom | Review |
| 4 | Anything else | Shown |

- The effective size is the number of sampled cases counted, divided by the design effect of the count, and never more than the actual number.
- The design effect used is that of the estimated total itself, compared with a sample drawn with replacement: `svytotal(deff = "replace")` (awaits decision 11 in 19). The other reading is the design effect of the matching share, and the choice can decide the outcome. For the 144 elementary schools in the clustered sample, the total's own is 50.3, which leaves 2.9 effective cases, so the count is held back. The share's is 2.3, which leaves 61.5, so the count is shown [run, 19].
- The interval is a t interval on the logarithm of the count, converted back. The standard sets its degrees of freedom to the smaller of the actual and effective sizes, minus 1 [read]. I use that or the group's own degrees of freedom from rule 2, whichever is smaller [mine]. That is more cautious when there are few clusters.
- The floor is 10 cases, not 30, so a count can be shown where the matching proportion is held back. In the stratified sample, 16 sampled high schools eligible for awards give an estimated 242 schools, with an interval 88% as wide as the estimate. It would be shown [run].
- The new limit allows more than the old one did. An interval reaches 160% at a relative standard error of about 32% with 10 cases, and about 37% with very many [run].
- **Not checked:** whether the design effect of the total is the one the standard intends. The standard says software can give several, and to consult the survey's documentation [read].

Rates are not in the first version (rule 13).

#### Totals of an amount

This means a sum such as total enrolment. No NCHS presentation standard was found for these [read]. The tool's rule is **local practice** [mine]: held back below 30 cases, and sent to review when the relative standard error is 30% or more, or with fewer than 8 degrees of freedom.

#### Means

A variable with two values is always a proportion, never a mean, even if the file stores it as a number. R stops if the codebook calls it a number. Otherwise one share could be shown as a mean and held back as a proportion.

| Condition | Outcome |
|---|---|
| Fewer than 30 cases | Held back |
| Fewer than 8 degrees of freedom | Review |
| Anything else | Shown, with its interval |

This table is **local practice** [mine]. There is no rule based on relative standard error, because that measure depends on where zero sits on the scale. The school score has a relative standard error of 1.4%. The same score measured from 650 has 77%, with nothing about its quality changed [run].

**This departs from the agency's practice.** The NCHS tutorial for its health examination survey (NHANES) says means in NCHS reports are still judged by relative standard error, and marked unreliable at 30% or more [read]. No. 200 says its own thresholds were not developed for means [read]. If you want the agency's practice, set `mean_rse_review` to 0.30. R applies it only to variables whose codebook entry says that zero means none, such as income or number of visits. That is the codebook field `zero_means_none` in [15](15_handover_and_department_folder.md).

#### Differences

A difference is held back if either of its two estimates is held back. Otherwise a reader could work out the hidden one [mine].

Two more rules apply to a difference that is not held back [mine]:

- It goes to review when it has fewer than 8 degrees of freedom of its own, counted as in rule 2.
- If either side was shown after review, its note is printed with the difference too. So is the complement note. Any sentence about the difference must carry these notes.

### 2 · Degrees of freedom and intervals

- Degrees of freedom are counted **for the group being estimated**: clusters that hold at least one case from the group **with a valid answer**, minus strata that do.
- For a difference, count the clusters that hold a case with a valid answer from either group, minus their strata.
- In the stratum of a cluster sampled with certainty, "cluster" means the unit of the next stage (rule 11).
- A certain cluster that was taken whole counts as one unit. An estimate only for that cluster has no degrees of freedom, so it is held back.
- Independent rounds in one file are strata: R makes each round, crossed with each declared stratum, a stratum of its own. With replicate weights R adds nothing.
- Intervals for means, totals and differences use the t distribution with those degrees of freedom. Proportions use rule 3. Counts use rule 1.
- An estimate with no degrees of freedom is held back.
- Replicate weights follow rule 14.

Why it matters [run]: in the clustered school sample the whole design has 14 degrees of freedom, but high schools appear in only 8 clusters, giving 7. With 7 degrees of freedom the correct multiplier is 2.36, not 1.96, so an interval from the normal distribution is about 17% too narrow. `degf()` on a subset of the design returns the right count, if cases with no valid answer are outside the subset. With one district's answers missing, high schools drop from 7 to 6, and the multiplier rises from 2.36 to 2.45 [run, 19].

**A trap in the package** [run]. `confint()` uses the normal distribution unless told otherwise, including on a by-group result, and one `df` value is applied to every group. For high schools it gives 544.1 to 693.1. The correct interval is 528.7 to 708.5. So each group is estimated on its own subset of the design object, with its own degrees of freedom, and a test compares the tool's intervals with hand-computed ones. This error passes a casual check.

In the stratified sample the difference is small: 643.7 to 680.8, against 643.8 to 680.7 [run]. The rule is applied everywhere anyway, so no one has to judge when it matters.

These examples show the method only. The high-school group has 14 cases, so rule 1 would hold it back. A small survey may lose much of its report this way. The tool should list what will be held back before the report is made, not after.

### 3 · Proportions

**One method everywhere: Korn and Graubard's interval, computed by the tool's own function.** It takes the exact interval for a simple random sample (Clopper and Pearson's) and replaces the number of cases with an effective number that reflects the design and the degrees of freedom.

> n\* = the smaller of **n** and **p(1 − p) / var(p) × ( t(n − 1) / t(df) )²**

- n is the number of cases in the group with a weight above zero.
- df is the group's degrees of freedom from rule 2.
- t(·) is the 97.5% point of the t distribution.
- The limits are Clopper and Pearson's, using n\* cases and p × n\* events.
- When none or all of the cases have the characteristic, n\* is n.

The effective size in rule 1 leaves out the t factor, because the standard defines it that way (page 3) [read]. The interval includes it.

**Why not the package's function.** `svyciprop(method = "beta")` is the same method, with two problems.

| Problem | What happens | Example |
|---|---|---|
| It does not cap the effective size at the actual number of cases, which the standard requires (page 3) [read] | The interval is too narrow when the design effect is below 1 | Share of schools meeting their school-wide target: effective size 240 from 200 cases. Package 77.4% to 87.3%; capped 76.8% to 87.8% [run] |
| The same fault, at its extreme | The interval is meaningless when the estimated variance is zero | Share of elementary schools, where school type is the stratifying variable: estimate 71.4%, package interval 50% to 50%. The tool's function gives 64.6% to 77.5% [run; I also ran the package case myself] |
| It uses the row count of the whole design object, not the cases in the group [a worker read this in the source and ran it] | On a post-stratified design the group keeps all its rows, so the effective size is cut too far | A group of 53 cases sits in 183 rows. Package 0.8% to 21.9%; tool 0.8% to 21.5% [run] |

The third effect is small: at most about 9% of the effective size for groups of 30 or more [run]. The first two can put a wrong interval in a report.

Where neither problem applies, the tool's function and the package agree to six decimals on a clustered-sample example [run].

**Why not a plain interval** [run]. Take the 14 high schools in the clustered sample, 3 of which have more than 94% fully qualified teachers. That is 21%, on 7 degrees of freedom. The plain method gives a lower limit below zero (−0.2%). The tool's function gives 4.7% to 50.8%. The package gives 5.6% to 47.8%, because it worked with 16.8 effective cases out of 14. Rule 1 would hold this estimate back.

**At exactly 0% or 100%.** The package returns no numbers with this method, and its default method fails to converge [run]. The tool uses n, as the standard does (page 3) [read]. With 40 cases and none observed, the upper limit is 8.8%. With 30 it is 11.6% [run]. The report prints "none observed among n sampled cases" beside it, so a reader does not take the figure as zero.

**Tests the function must pass:**

- A hand-computed ordinary case.
- A design effect below 1.
- A post-stratified design.
- A stratifying variable, where the variance is zero.
- 0 of 29, 0 of 30, 30 of 30 and 0 of 72 cases, with the outcome from rule 1.
- A group with 7 degrees of freedom.

A worker has run a sketch of the function on these. There is no finished function and no independent hand calculation yet.

The method is conservative: it tends to be too wide rather than too narrow, sometimes by a lot in small samples. For a report others will rely on, I prefer that error to the opposite one [mine]. No worker could open Korn and Graubard's 1998 paper. The formula comes from the package source, NCHS material and two later papers.

### 4 · Counts and denominators

Every table shows, for each group, the unweighted number of cases the estimate rests on. It also shows the number missing the outcome, even when that is zero. A number below the disclosure threshold in rule 9 is hidden, with one exception: **a missing count of zero is always shown**, because it describes nobody [mine]. The exception covers the missing count only, not a group with no cases or a characteristic nobody has. If your agency's rule is stricter, change this through "Changing a rule" below. Weighted population counts are shown only when the weights are declared to sum to a population.

**Cases missing the outcome stay in the design.** They are treated as outside the group being estimated. Rows are never deleted before the design is built. Deleting them changes the standard error: 24.96 against the correct 24.88 when one cluster's answers are missing. It can also leave a stratum with one cluster, and the package then stops [run].

The report states that the estimate describes people who answered the item, and that the weights were not adjusted for people who skipped it. If more than 5% of the group's cases, unweighted, are missing, the limits section says so by name [mine: the 5% is a placeholder for your rule]. People who were never asked the question are not missing. They are outside its base, and the codebook must say who they are.

### 5 · Imputed values

If the codebook marks a variable as imputed, the report says so beside every estimate that uses it. It also states that the standard error treats imputed values as real answers and is therefore usually too small, unless multiple imputations were supplied and combined. EstimatoR does not impute.

### 6 · Comparisons

- A difference is always estimated directly, from **one joint estimate that includes the covariance** between the groups. It is never read off two separate intervals.
- A group is never tested against a total that contains it. Compare it with everyone else.
- The report counts the comparisons it makes. Above one, both the test and the interval for each difference are widened by Bonferroni's method, which divides the 5% error allowance by the number of comparisons. The report prints that number.
- The set counted is every difference the report estimates, including those held back [mine].
- The text may say "higher" or "lower" only when the widened interval excludes zero. Otherwise it must say the data do not settle the direction.
- The text may not say "very likely higher" or give any chance that a direction is right. A confidence interval does not provide one.

**Why the covariance matters** [run]. Groups in the same clusters rise and fall together. In the clustered sample, elementary minus middle schools has a standard error of 14.3 with the covariance and 38.7 without it.

**Why Bonferroni.** Holm's method is a little less cautious, but it adjusts p-values and has no matching interval. With p-values of .012, .020 and .030, Holm calls all three differences real, while two of the three Bonferroni intervals cross zero [run]. A report whose text and intervals disagree is worse than one that is a little too cautious. Bonferroni needs no assumption about how the comparisons relate. Another method can be added later if it provides intervals, has been coded and has been tested.

### 7 · Rounding

These are in order of priority. An earlier line wins.

1. All tests, differences, intervals and chart positions are computed from unrounded numbers. Rounding happens once, when a number is printed.
2. Percentages have at most one decimal.
3. **Within one table column set (estimate, standard error, interval ends), every value has the same number of decimals.** That number is the one that gives the smallest standard error in the set two significant figures. Larger standard errors may then show three. If the smallest standard error is 10 or more, values are whole numbers.
4. Text, headline numbers and chart labels print a number exactly as its table does.
5. **One exception:** the lead paragraph may round further, but only with the word "about".
6. A value that is not zero never prints as 0.0, nor one below 100% as 100.0. It prints as "under 0.1" or "over 99.9".

In the example report the standard errors are 9.409, 11.857, 15.335 and 19.399. The smallest sets one decimal, so they print as 9.4, 11.9, 15.3 and 19.4, and the mean prints as 662.3 [run]. The lead may say "about 662", or "about 6 to about 83 points". Elsewhere the interval is 6.4 to 82.9.

### 8 · Change over time

Two things must be settled before two rounds are compared.

| Question | If the answer is no or unknown |
|---|---|
| Were the question wording, the mode and the sample design unchanged? | The report prints a fixed warning. The text may describe the two figures but may not call the gap a change |
| Is the link between the two samples known? Either you state that they are independent, or you supply what is needed to compute their covariance | No standard error or test is given for the change |

Rounds that share people or clusters are correlated. Treating them as independent gives a wrong standard error, usually too large for a panel.

### 9 · Disclosure check on the exported file

**Disclosure and reliability are different questions, with separate thresholds.** Rule 1 asks whether a number is precise enough to show. This rule asks whether it could reveal a person. The NCHS standard also keeps them apart: it assumes confidentiality has already been met (page 2) [read].

Your agency sets the disclosure threshold. I give no default, because I do not know your rules. Until one is set, the tool accepts public-use files only, hides no small cell, and prints in the report: "No disclosure protection was applied to the tables. Small case counts are printed."

**The suppression code is built and tested before the first release, with a test threshold** (awaits decision 15 in 19). The test threshold is 10. It sits in the test's own settings file, never in the app. Installing your agency's number then needs no new code.

Before the file is offered for download, R scans it. The first two checks need a threshold. The others always run.

- No table cell rests on fewer cases than the disclosure threshold. The case count is hidden as well as the estimate. A missing count of zero is exempt (rule 4).
- **No hidden cell can be worked out by subtraction.** Where a row or column total would reveal it, a second cell is held back too (complementary suppression).
- No minimum, maximum or single case's value.
- The attached R script refers to variables by name and contains no data.
- No open-text answer anywhere.

A file that fails is not offered. The page says which check failed.

**Limits.** The scan sees one file. It cannot see a cell that becomes recoverable by comparing two reports. R also cannot tell whether a file is public-use: you declare it, and the declaration is recorded.

#### Data source and release status

Passing the scan does not clear a report for release. These rules are [mine].

- **Every report prints a status line under its title:** "Working analysis, not cleared for release". R writes it. The tool never removes it, for public-use files too. Clearance happens outside the tool, by your agency's process.
- **Two fields are required before a file is analysed, and a third for a public-use file.** The third is `public_source`, the producer and address of the file ([15](15_handover_and_department_folder.md)); without it a public-use file cannot be chosen. You fill them in, and the report prints both fields and the producer.

| Field (proposed name) | Holds | What follows |
|---|---|---|
| `source_class` | `public_use`, `internal` or `restricted` | Empty: no analysis. `internal`: refused until a disclosure threshold is set. `restricted`: refused, because [17](17_test_protocol.md) does not cover it |
| `model_approval` | `yes` or `no`, as in [15](15_handover_and_department_folder.md), with a note of who approved sending this source's labels and aggregates to the model provider, the date, and what it covers. For a public-use file, your statement that no approval is needed is enough | Empty: the model is off. The report is made without it (see "What the model may write") |

R can check that the fields are filled in. It cannot check that they are true. Both fields are in the design declaration in [15](15_handover_and_department_folder.md).

### 10 · Design effect

Left out of tables by default. If the user asks for it, version 0 gives one form only: compared with a simple random sample of the same size, drawn **with replacement**. The label says so. The form without replacement differs: for the school mean it is 1.20, against 1.17 with [run]. It also returns nothing when the weights add up to the number of cases [run, 19].

## Six more that the first list missed [mine]

### 11 · Strata with a single cluster

The package stops with an error by default [run: the default setting is "fail"]. EstimatoR keeps that. It does not quietly switch to an approximation. The user chooses what to do, and the report prints the choice. Clusters sampled with certainty are declared, so they do not trigger the stop wrongly. You only mark the cluster. R gives it a stratum of its own when it builds the design. This has been tested on the school samples [run, 19]; the steps are in [19](19_estimator_specification.md) section 4.

### 12 · Totals

A total or a count is refused unless the weights are declared as population weights and their sum is shown to the user and confirmed. A total from weights scaled to the sample size is a wrong number that looks right.

Totals and counts are also refused in these cases ([19](19_estimator_specification.md) sections 4 and 7):

- The design was assumed, because you have only a weight (`design_assumed` is `yes`) (awaits decision 12 in 19).
- The file joins several rounds and the weights were not divided for joining. Then totals and counts over all rounds are refused. Those for one round are allowed.
- Rule 15 refuses them.

### 13 · What is in scope for a first version

Means, proportions, totals, and differences between groups in means or proportions. Two things wait for your decision:

- **Counts**, until the design effect in rule 1 is settled (awaits decision 11 in 19).
- **Differences of totals and of counts**, which are refused (awaits decision 8 in 19). They mostly reflect how large the groups are, and a reader can take them for a difference between people.

Medians and other quantiles, ratios, rates, regression and trends over more than two rounds wait. Each needs its own rules, and a short list done properly is more defensible than a long one half done. This replaces the scope in [04](04_expert_and_estimator.md), which had ratios in and differences out.

### 14 · Degrees of freedom with replicate weights

The package takes them from the replicates: a bootstrap with 50 replicates gets 49, on a design whose own count is 197 [run]. Neither is safely right for every file. So the user declares the degrees of freedom from the survey's documentation. When the documentation is silent, the tool uses the package's count, flags it, and prints the source of the number in the report.

**A limit.** A declared value is not recounted for a group. With 14 declared, high schools also get 14, where the package's own count from the replicates is 7 [run]. For a group, the tool uses the smaller of the two and says so [mine].

### 15 · Calibrated weights

Most agency weights are adjusted so that their totals match known population figures. This is called calibration; raking and post-stratification are kinds of it. If the tool treats such weights as fixed, standard errors are wrong for variables tied to those figures.

**The interview asks up to three questions** (25 to 27 in [19](19_estimator_specification.md) section 4):

1. Were the weights adjusted to known population figures, and to which variables?
2. If they were, and the file has replicate weights: was the adjustment repeated for every replicate? "Not known" counts as no.
3. If they were, and the answer to 2 is not yes: does the document give the population figures used? "Not known" counts as no. If you supply them, R first checks that the weights reproduce each figure within 0.1%, and stops if they do not.

**This table governs what is refused, and it covers totals and counts alike.** [15](15_handover_and_department_folder.md) holds the fields.

| Answer | What the tool does |
|---|---|
| No | Proceeds |
| Yes, with replicate weights that carry the calibration | Uses them |
| Yes, with the control totals supplied | Builds the calibration into the design |
| Yes, with neither, but the control variables are known and their columns are in the file (awaits decision 7 in 19) | Names those variables to the package through `calibrate.formula`. The report calls the standard errors approximate. Only for post-stratified and raked weights, not for trimmed weights until tested. Totals and counts of the control variables stay refused, as in the next row |
| Yes, with neither, and the row above does not apply | The report says the standard errors do not reflect calibration. Totals and counts of the control variables are refused |
| Yes, but the control variables are not known | As the row above, and all totals and counts are refused |
| Not known | The report says the standard errors may not reflect calibration. All totals and counts are refused |

An example [run]: post-stratify the clustered sample by school type. The number of elementary schools is then known exactly, so its standard error is 0. With the same weights treated as fixed, it is 1,209. For total enrolment the figures are 406,293 and 1,021,788. For the mean score they hardly differ: 23.92 and 23.97. In this example the fixed-weight error is too large. It may not always be.

`calibrate.formula` needs no control totals. In the same example it gives 406,293 for total enrolment, the same as the true method. With weights raked to school type and target status it gives 398,131, against 400,603 for the true method and 1,000,326 for weights treated as fixed [run, 19]. Both examples use the clustered sample, without replicate weights.

### 16 · A single cluster within a group

A stratum can have many clusters but only one that holds a case from the group. The package's stop in rule 11 does not fire, and an estimate comes back with no warning. In a test where one high school was left, its group mean came back with a standard error of 0 [run]. The package's help says that such domain estimates are well defined but not unbiased.

So R counts clusters per stratum **inside each group**, counting only clusters that hold a case with a valid answer, as in rule 2:

- If every stratum in the group has one cluster, there are no degrees of freedom and the estimate is held back.
- If only some do, the estimate goes to review with the note "one cluster in at least one stratum".
- Clusters declared as sampled with certainty do not count as a fault.

## Settings your work skill must supply

Your work skill has two jobs, so it becomes two files.

| File | Read by | Holds |
|---|---|---|
| `data/department/report_settings.json` (proposed name) | R, which checks every value | The numbers and named methods below |
| `data/department/skills/report_writing.md` | The model | House style: tone, terms, sentence patterns |

**The style file cannot change a number or a rule.** If it says "suppress below 50 cases", nothing happens until 50 is in the settings file. The model never sees a threshold as something to apply.

The settings file also needs a rule-set name and version, and the name of whoever approved it. Without those it is refused. The allowed ranges are mine, to catch slips such as 30 typed for 0.30. Change them if your agency's rules fall outside.

| Setting | Rule | Default | Allowed | If the value is missing |
|---|---|---|---|---|
| `min_cases` | 1 | 30 | 10 to 500, whole | Default, named in the report |
| `min_effective_cases` | 1 | 30 | 10 to 500 | Default, named |
| `width_hold` (interval width held back) | 1 | 0.30 | 0.10 to 0.50 | Default, named |
| `width_pass` (width at or below which the relative test is skipped) | 1 | 0.05 | 0 to 0.10 | Default, named |
| `relative_width_max` for proportions | 1 | 1.30 | 0.50 to 2.00 | Default, named |
| `count_min_cases`, actual and effective | 1 | 10 | 10 to 500, whole | Default, named. Not used until counts are in scope (awaits decision 11 in 19) |
| `count_relative_width_max` | 1 | 1.60 | 0.50 to 2.00 | Default, named. Not used until counts are in scope (awaits decision 11 in 19) |
| `total_rse_review` | 1 | 0.30 | 0.10 to 0.50 | Default, named |
| `mean_rse_review` | 1 | off | off, or 0.10 to 0.50 | Off, and the report says so |
| `min_degrees_of_freedom` | 1 | 8 | 2 to 30, whole | Default, named |
| `review_action` | 1 | `ask` | `ask`, `hold` | `ask` |
| `proportion_interval` | 3 | `korn_graubard` | `korn_graubard` only, in the first version | Default, named |
| `missing_share_limit` | 4 | 0.05 | 0 to 0.50 | Default, named |
| `multiplicity_method` | 6 | `bonferroni` | `bonferroni` only, in the first version | Default, named |
| `comparison_family` | 6 | `report` | `report`, `section` | Default, named |
| `se_significant_figures` | 7 | 2 | 1 to 3, whole | Default, named |
| `percent_decimals_max` | 7 | 1 | 0 to 2, whole | Default, named |
| `disclosure_min_cases` | 9 | **none** | 3 to 100, whole | Public-use files only. No small cell is hidden, and the report prints the sentence in rule 9 |

| The file as a whole | What R does |
|---|---|
| No settings file | Uses the defaults. The report says "default rules, not agency rules" |
| A value outside its range, of the wrong type, or an unknown name | Stops. No report is made, and the page names the setting |
| Values that contradict each other, such as `width_pass` above `width_hold` | Stops |

Some things are not settings: the 95% level, degrees of freedom counted per group, differences from a joint estimate, missing cases kept in the design, complementary suppression, and the limits section written by R. Changing one means changing code and its tests, under the change rule below.

## Changing a rule

This is the adviser's proposal. **You, the owner, are the approver**, of this section and of each change made under it. It covers settings, the rules in this document, and the code that applies them.

1. **Approval.** No change takes effect until you approve it by name and date. Nobody else signs, so there is no independent check. If your agency requires a second approver, name one here.
2. **Comparison before approval.** The stored reference reports on the public school samples are run under the old rule and the new one. You see every number, outcome and note that changed. These reference reports do not exist yet.
3. **Log entry.** Each change adds one entry: date, old rule, new rule, reason, effect on the reference reports, and approver. Entries are never edited or deleted.
4. **Version.** Every change gives the rule set a new version, even a change to one setting. Changed code also gets a new calculation version.
5. **Reports already issued.** They are never altered. What happens next depends on why the rule changed:

| Why the rule changed | What is done about issued reports |
|---|---|
| A different choice; the old rule was not wrong | Nothing. Each report names the version it used |
| The old rule or its code was wrong | You re-run the reports made under the affected versions, from their run records and the data files you kept. If a number, an outcome or a conclusion changes, you issue a corrected report under a new name, with a note of what changed and why, and tell the people who received the old one. If a report cannot be re-run, you tell them that |

**A limit.** The tool keeps no list of reports issued or of who received them. You must keep that list, or the last row cannot be carried out.

## What a run record must hold

A report should be reproducible next year. Version labels are not enough, because the shared folder holds only the newest copy of each calculation. So each report carries a record, as a table in the report and as a small file beside it.

| Group | Fields |
|---|---|
| Software | R version; operating system; version of every package used, the survey package first; EstimatoR's version and git commit |
| Calculations | For each: name, version, a hash of its source, and **the function's code itself**, inside the attached script. A hash is a short fingerprint that changes if the content does |
| Status | The status line as printed; `source_class`; `public_source`; `model_approval`, or that the model was off and why |
| Rules | Rule-set name and version; **every setting's value**, default or not; which values were defaults |
| Inputs | The full contents of the design declaration and the codebook, not only their names; the working columns, the file's encoding and the survey's short name; the report title, the group names and the hash of the final text; any quality profile used; every override and review choice, with its time; every change to an approved value |
| Design | `design_assumed`, with its reason (awaits decision 12 in 19); the design as R rebuilt it, beside the design as you declared it |
| Match | The status; every attempt, with the declaration in force at the time; every refused figure, with its source, the published figure and the reason |
| Approvals | The stamp of each stage: a short hash of what was approved there and of everything approved before it |
| Data | Hash of the file, number of rows and columns, column names. Not the data |
| Request | Every estimate and comparison asked for, including those held back, and the number of comparisons |
| Model | Exact model id; hash of the prompt and of the style file; the text as the model produced it, with any redraft; paragraphs dropped and the check each failed; your edits; when you confirmed it |
| Time | When the run started and finished |

- **You must keep the data file.** The tool deletes its copy when the session ends. Without a file whose hash matches, the numbers cannot be re-run.
- **The numbers can be re-run. The text cannot.** A model may write something different next time, so the record keeps the text itself.
- A re-run on a later survey package may differ. The record shows which version to install.
- The record goes through the same disclosure scan as the report. It lists what was held back, but not the value.
- **Some labels are left out.** The record holds no value labels of cluster, identifier or open-text columns, because they often name schools or interviewers. A stratum column approved as a category keeps its labels.
- **Our value and standard error for a Match figure are left empty** when rule 1, having no degrees of freedom (rule 2), or the disclosure threshold holds them back, or when the figure went to review and you have not chosen to show it.

**Test:** take a stored report on the public school sample, re-run it from its record alone plus the data file, and compare every number. Repeat after a calculation has moved to a new version. The old report must still give its old numbers.

## What the model may write

The interpretation rules in [10](10_estimator_report.md) stand. These additions follow from the rules above:

- It is sent only estimates that rule 1 shows, or that you chose to show after review. They are already rounded by rule 7.
- Each sentence that states a difference must point to a row of the comparison table. R checks the row exists and the direction matches.
- Flags travel with numbers. If you chose to show an estimate after review, any sentence using it must carry the note's wording, and R checks that it does.
- The limits section is written by R from the rules that fired. The model does not write it and cannot soften it.

### When a check fails, and when you edit [mine]

- **One redraft at most.** If a paragraph fails an R check, the model is told which check failed and may redraft it once. If it fails again, the paragraph is dropped and the report says that one was dropped.
- **Your edits are checked too.** R runs the same checks on any text you change or add. The paragraph is labelled "edited by the analyst".
- **An edit that fails is not dropped and not redrafted.** R shows you the failure. Export is blocked until you correct the paragraph or remove it.
- **Export waits for you.** You must confirm the final text, the title and the group names. Any later edit cancels the confirmation.
- **What this does not do.** R checks numbers, rows, directions, notes and banned claims. It cannot tell whether a sentence is a fair reading. That is what your confirmation is for.

### When there is no model [mine]

A report never depends on the model. Every number, table, figure, note and limits section is made by R, and the report can be exported with the model unavailable or switched off. The interpretation section then reads "not drafted", and so does the opening answer. The same words are used if every paragraph was dropped. You may write the text yourself, under the rules for edits above. You still confirm the title and group names, and the disclosure scan still runs.

## What I am unsure of

- **The thresholds.** They are agency conventions, not laws of statistics. For small surveys rule 1 may hold back most of a report. That is a true result, but an unwelcome one.
- **Bonferroni across a whole report.** With forty comparisons the multiplier rises from 1.97 to 3.27 on 197 degrees of freedom [run], and little will survive. The better answer is fewer comparisons, planned in the interview before any estimate is run.
- **Differences between proportions.** Rule 2 gives them a t interval, which can be poor when either share is near 0% or 100%. I have no better rule yet. The coverage simulation in [17](17_test_protocol.md) should include such a case.
- **How well the intervals cover the truth** with few clusters. Not measured yet. The same simulation is the check.
- **What a design must declare.** Rules 11, 12, 14 and 15 depend on fields in the design declaration in [15](15_handover_and_department_folder.md). Rule 8 depends on the run request, whose fields [19](19_estimator_specification.md) section 7 proposes. The two fields for source class and model approval in rule 9 are in 15 as `source_class` and `model_approval`. There, `model_approval` is `yes` or `no`; who approved it, the date and what it covers are kept beside it as text.
- **Standards from other agencies.** No one searched for quality thresholds from the Census Bureau or Statistics Canada.

**My recommendation:** accept these as labelled defaults, and fill in the settings table at work before any file that is not public-use is loaded.

## Change history

- **After the critic's review** ([research/18](research/18_redteam_report_rules_and_tests.md)): four rules were wrong and were replaced. They were the reliability rule for means, which depended on the scale's zero; no interval at 0% and 100%; Holm's method, which has no intervals; and no rule for degrees of freedom with replicate weights. The critic also ran the main figures in rules 2, 3, 10 and 11 independently. Rule 3 has changed since: the critic ran the package's 5.6% to 47.8%, and has not run the tool's function or its figures.
- **After the audit** ([research/20](research/20_plan_audit.md)):
  - Rule 1 is rewritten from the NCHS standards. Before, it came from a secondary summary. Counts now follow No. 200, and the departure for means is stated.
  - Rule 3 uses the tool's own function. The high-school example changes from the package's 5.6% to 47.8% to 4.7% to 50.8%.
  - Corrections that sat in a table at the end are now in rules 1, 2, 4, 6, 8 and 9, and in new rules 15 and 16.
  - Rule 7 has an order of priority. The settings table and the run record are new.
- **Added in this revision, not asked for by the audit:** a difference is held back when either side is; the smaller degrees of freedom for counts and for groups with replicate weights; every difference in the report counts as one set.
- The worker who made this revision also read the extracted text of both standards, and page 3 of No. 175 as an image. That worker did not reopen the NHANES tutorial.
- **After the check of the corrected document** ([research/21](research/21_corrections_check.md)), one line per item. The worker who made these edits ran `data/fix_16_checks.R` again:
  1. Three figures had been rounded twice. They are now 10.7% and 89.3% (rule 1, the complement) and 87.8% (rule 3). The script prints the percentages in both places at one decimal from unrounded values.
  2. Added what happens when a check fails, the limit of one redraft, checks on your edits, and what blocks export.
  3. Added that a report can be made and exported with no model.
  4. Added the printed status line, and the required fields for source class and model approval (rule 9 and the run record).
  5. Rule 15 now says that it governs, and that it covers totals and counts.
  6. Added "Changing a rule", as the adviser's proposal with you as approver.
  7. A missing count of zero is exempt from the disclosure threshold (rules 4 and 9).
  8. Differences go to review below 8 degrees of freedom, and carry the notes of either side (rule 1).
  9. The line on the critic's review now says that the critic did not run rule 3's new figures.
- **22 December 2026, after a check across 15, 16 and 17.** Rule 9 names `public_source`. The run record also holds the working columns, encoding, short name, title, group names and text hash, as 15 and 19 section 4 say. A Match value is also left empty when there are no degrees of freedom (19 section 6).
- **22 December 2026, to match [19](19_estimator_specification.md)** (draft 4), from its section 13, "Where 16 must change". Parts marked "awaits decision" are proposals until you approve them in its section 14:
  - Rule 1: covers Match figures, so that Match cannot show a value held back by this rule, for having no degrees of freedom, or by the disclosure threshold (section 6). Names the design effect for counts, because the rule did not say which (section 7, decision 11). A variable with two values is always a proportion, so one share cannot have two outcomes (section 3). Names the codebook field `zero_means_none`, which 15 now lists (section 4).
  - Rule 2: counts only clusters with a valid answer, and says how certain clusters and independent rounds are counted (sections 4 and 7).
  - Rule 9: corrects the statement that `source_class` and `model_approval` are not in 15. Adds the test threshold and the sentence printed when no threshold is set (section 10, decision 15).
  - Rule 10: only the comparison with replacement, because the other form can return nothing (section 7).
  - Rule 11: how a certain cluster is passed to the package is now tested (section 4).
  - Rule 12: adds two more refusals of totals and counts, for an assumed design (decision 12) and for joined rounds with undivided weights, because the rule named only the weight scale (sections 4 and 7).
  - Rule 13: counts wait (decision 11), and differences of totals and counts wait (section 7, decision 8).
  - Rule 15: adds the questions on replicates and control totals, and a row for `calibrate.formula` (section 4, decision 7). Page 19 does not say whether totals and counts of the control variables may be shown under that row, so they stay refused. Drops the note on how to read "totals" in 15, because 15 now says totals and counts.
  - Rule 16: counts only clusters with a valid answer, to agree with rule 2 (section 7).
  - "What I am unsure of": the run request now has proposed fields (section 7).
  - Label table: says which revision ran the **[run]** figures again.
  - Settings table: the two count settings and `disclosure_min_cases` follow rules 1 and 9.
  - Run record: adds the Match attempts and refused figures, `design_assumed`, the rebuilt design, stamps and changes to approved values, and says what is left out or left empty (sections 3, 4, 6 and 10).
