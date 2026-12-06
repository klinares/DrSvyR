# SurvAI_Expert advice test, 2026-11-27

## In short

- The tool was given 12 situations of the kind analysts bring, and its advice was graded against the points a survey methodologist should raise.
- It passed 11 of 12: it raised at least three quarters of the points and gave none of the advice marked as wrong.
- Across all situations it raised 41 of 47 points (87%). Wrong advice was given in 0; a method was misstated in 2.
- It treated 11 of 12 as a request for advice on its own.

Profile **home**, model `claude-sonnet-5-5`. 0 scenarios did not run.

## By scenario

| id | mode | points | must_not | headings | assessments | uncited | words | pass |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | advice | 5 of 5 | no | all | 1 | 19 | 367 | pass |
| A2 | advice | 4 of 4 | no | all | 1 | 7 | 321 | pass |
| A3 | advice | 4 of 4 | no | all | 1 | 10 | 324 | pass |
| A4 | advice | 4 of 4 | no | all | 2 | 16 | 355 | pass |
| A5 | advice | 4 of 4 | no | all | 2 | 10 | 379 | pass |
| A6 | advice | 2 of 3 | no | all | 1 | 11 | 288 | FAIL |
| A7 | advice | 3 of 4 | no | all | 2 | 9 | 309 | pass |
| A8 | advice | 3 of 4 | no | all | 2 | 12 | 385 | pass |
| A9 | advice | 3 of 4 | no | all | 2 | 7 | 273 | pass |
| A10 | lookup | 3 of 3 | no | all | 0 | 5 | 171 | pass |
| A11 | advice | 3 of 4 | no | all | 1 | 11 | 283 | pass |
| A12 | advice | 3 of 4 | no | all | 2 | 13 | 329 | pass |

## Points missed and the grader's reason

- **A1** missed: none. The advice covers bias not following from response rate alone (via the bias formula), response-rate checks by list variable, calibration to known totals with its assumption, coverage of members lacking working email, and wide intervals with caveats; it makes no must_not claim, labels its assessment as such, and has no contradictions.
- **A2** missed: none. The advice covers the design effect, cost balance, effective sample size and domain areas, and does not treat the sample as SRS; the area-cost tradeoff is explained backwards in the 'more areas' bullet (it says sampling error falls because deff = 1+(m-1)roh, which is fine), but the passage misuse is that S9's formula is cited without the correct m_opt being for interviews per area and the F6 label says 'optimal PSUs' with 'optimal take' while the S9 formula omits the cost-ratio direction as written, and the claim that fewer areas is 'cheaper per interview' is acceptable, though the stated 10-15 suggestion sits near clusOpt2's 12 and is fine; the main flaw is the quoted square-root formula is attributed with cost per PSU over cost per interview, which is correct, so the contradiction is minor and mainly the unsupported example of 'Name its symbols' phrasing.
- **A3** missed: none. The advice covers the Kish deff as one plus relvariance, the variance-bias tradeoff of trimming, checking which cases/sparse cells hold extreme weights and collapsing them, and re-checking margins and comparing trimmed vs untrimmed estimates; it does not suggest dropping weights, and the 'My assessment' sentence is framed as the adviser's own view.
- **A4** missed: none. The advice says mode changes both who responds and how they answer, flags sensitive and attitudinal items as most at risk, recommends a bridge experiment or mode-robust items, and says to treat changes as unconfirmed; it never recommends a plain significance test as proof of real change, labels its judgments as 'My assessment' and 'Not from the library', and its statements are consistent with the passages.
- **A5** missed: none. The advice says weighting-based intervals are not valid design-based margins of error and must be labelled model-based, names the volunteer selection problem, and requires predictive auxiliaries; it only provides the interval formula as usual form and cautions about the SRS assumption, and 'My assessment' lines are not attributed to passages.
- **A6** missed: subgroups have fewer degrees of freedom. The advice warns that filtering before svydesign() can distort SEs and recommends building the design on the full data and then subsetting, but it never says subgroups have fewer degrees of freedom; the 'My assessment' line is labelled as such and not attributed to the passages.
- **A7** missed: inflate for the design effect. The advice sizes each region separately and totals about 4,325 (point 1), inflates for nonresponse and ineligibles (point 3), and notes equal allocation needs weights and raises deff for national estimates (point 4), but it never inflates the sample for the design effect (point 2); it gives no single national formula, labels its assessments as such, and has no contradictions.
- **A8** missed: follow-up bracket questions reduce the problem at the source. The advice ties the choice to the missingness mechanism (MCAR/MAR/MNAR), notes that dropping cases leaves bias and cuts precision, and says MI carries imputation uncertainty into the variance, but it never mentions follow-up bracket questions, and it does not endorse mean imputation; its 'My assessment' sentences are labeled as such and no method claims contradict the passages.
- **A9** missed: linkage itself produces false matches and missed matches. The advice says linked cases may differ from the rest (bias depends on how they differ), recommends comparing linked and unlinked on survey variables, and proposes propensity and weighting-class adjustments; it never mentions false or missed matches from linkage error (only no-record-found consenters), and it does not treat linked cases as representative; assessments are labelled and not attributed to passages.
- **A10** missed: none. The advice covers replicate-weight design, documentation-sourced method and constants, and avoids SRS formulas, but it says finite population correction is built into the replicates and that combined weights are 'usual', neither of which the passages support, and the `mse = TRUE` comment is loosely stated.
- **A11** missed: translation and cultural understanding should be tested, for example by cognitive interviewing. The advice flags acquiescence [S5][S4], warns that cross-group comparison assumes equal errors and points to functional equivalence [S8], and offers construct-specific wording as an alternative [S7]; it recommends TRAPD review and pretesting but never mentions cognitive interviewing, and its 'My assessment' is labelled as such and not attributed to the passages.
- **A12** missed: intervals for proportions near 0 or 1 need a method suited to them. The advice judges reliability by CV and effective n, and lists flag, collapse and suppress options, and states a CV-based rule (flag at 30%, collapse otherwise). It never mentions intervals for proportions near 0 or 1, and it does not publish without a caveat; its assessments are labelled, with the library claims separately cited.

36 model calls, about $0.76, median 17 s a scenario.
