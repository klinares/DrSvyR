*Test profile: the home test models, not the work models.*

# SurvAI_Expert evaluation, 2026-12-08

## In short

- The tool was tested on 103 questions written from the course materials: 100 were searched and 40 answered in full.
- 38 of the 40 answers (95%) were judged correct; none was judged incorrect.
- Every citation pointed to a real source, and formulas in 88% of answers came from the store rather than being typed by the model.
- For 92% of the questions, the document the question was written from was among the first 10 sources found.
- The search figures vary by a few points from run to run, because the model plans each search afresh.

## How to read this

- **hit@5, hit@10**: the share of questions whose source document is among the first 5 (or 10) passages found.
- **judge**: the same model, asked to grade each answer against the course passage the question came from: correct, partly correct or incorrect.
- **unsupported claim**: a statement of fact in an answer that none of the sources given to it supports, as counted by the judge.

Profile **test**: plan model `qwen/qwen4-35b-a3b`, answer and judge model `qwen/qwen4-35b-a3b`. Store receipt: identical to data/catalog/receipt.csv.

Gold: 108 questions; 3 unmapped (R scripts not in the store) and 2 that are not questions were dropped, leaving 103. 100 were planned and 40 answered (stratified by type).

## Retrieval: raw question vs planned search

Hit@k: the gold document is among the first k passages. Raw = the question text alone, keywords only (part 1); planned = the app's search from the model's plan, at most 2 passages per document.

Search: 100 of 100 questions by words and meaning (the others by words only); 100 reranked, 0 rerank calls that kept the search order.

| type | n | raw_hit5 | raw_hit10 | planned_hit5 | planned_hit10 |
| --- | --- | --- | --- | --- | --- |
| all | 100 | 0.820 | 0.940 | 0.820 | 0.920 |
| code | 26 | 0.885 | 0.962 | 0.923 | 0.962 |
| concept | 40 | 0.850 | 0.950 | 0.875 | 0.950 |
| equation | 34 | 0.735 | 0.912 | 0.676 | 0.853 |

Equation questions: a formula from the gold document (or its formula group) was among those found for 27 of 34.

## Answer checks (no model)

| type | n | citations_valid | formula_tokens_valid | no_display_math | with_code | code_parses | unverified_functions | uncited_per_answer | median_words |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| all | 40 | 1 | 0.900 | 0.950 | 33 | 0.975 | 2 | 0.325 | 142.5 |
| code | 13 | 1 | 0.769 | 0.923 | 13 | 1.000 | 1 | 0.231 | 123.0 |
| concept | 14 | 1 | 0.929 | 1.000 | 7 | 1.000 | 0 | 0.571 | 175.0 |
| equation | 13 | 1 | 1.000 | 0.923 | 13 | 0.923 | 1 | 0.154 | 128.0 |

## Judge (the same model)

| type | n | correct | partly | incorrect | unsupported_claims | wrongly_said_missing |
| --- | --- | --- | --- | --- | --- | --- |
| all | 40 | 38 | 2 | 0 | 33 | 0 |
| code | 13 | 12 | 1 | 0 | 10 | 0 |
| concept | 14 | 14 | 0 | 0 | 11 | 0 |
| equation | 13 | 12 | 1 | 0 | 12 | 0 |

## Cost and time

280 model calls, about $0.19 (from token counts at the profile's prices).

| step | median_seconds |
| --- | --- |
| plan | 0.003 |
| search | 1.051 |
| answer | 7.796 |

## Five worst answers

- **How do you perform a likelihood ratio test to compare a full model with a reduced model?** (partly correct, 1 unsupported claims): The described procedure (fit nested models by ML, take G = -2(logLik_reduced - logLik_full) = D_red - D_full, refer to chi-square with q = p - k df, plus nestedness/ML-vs-REML/boundary/asymptotic caveats) matches the sources, but the supplied R code computes -2*(logLik(full) - logLik(reduced)), which yields a negative statistic (sign reversed relative to its own formula), and the assertion that dchisq() returns a density rather than a p-value, while statistically true, is contradicted by S1/S19 and not supported by any given source.
- **How can I use R to calculate the expected number of housing units to be selected and the associated probabilities for the possible achiev...** (partly correct, 1 unsupported claims): The core method and code are right (compute the second-stage rate f_h, multiply by the canvassed housing count to get the non-integer expected size, then assign 1−frac(n̂) to floor(n̂) and frac(n̂) to ceil(n̂), and take the more likely integer, exactly as in S1/S3/S10), but the answer's 'check' falsely asserts that the sources' probability step returns values outside [0,1] — in fact lower·n̂ + upper·(1−n̂) simplifies to floor(n̂)+1−n̂ = 1−frac(n̂), a valid probability — and its placeholder f_h line (f * (N/(n*550)) with N=550) is a muddled blend of the HW5 and Midterm formulas that matches neither.
- **How can I calculate the common relative risk and odds ratio for a two-way table using SAS?** (correct, 2 unsupported claims): The core SAS answer (PROC FREQ with the CMH option in the TABLES statement, a WEIGHT statement for cell counts, and the 'Estimates of the Common Relative Risk (Row1/Row2)' output whose Case-Control row is the common odds ratio and Cohort (Col1 Risk) row the risk ratio) matches the course passage and S1 exactly, and the supplementary notes on the logit/exp(beta) estimator [S6], the AD/BC formula [S14], and PROC SURVEYLOGISTIC [S10] are all supported; only two elaborations go beyond the sources (that order=data maps Row1/Row2 and Col1/Col2 to exposed/unexposed and case/control, and the assertion that CMH's common-effect assumption lets the Logit rows be compared), and the answer never claims the sources were silent on anything they contain.
- **What is the formula for calculating the required sample size for each domain when testing the difference in means?** (correct, 2 unsupported claims): The answer correctly gives n = [σ_d(z_{1-α} − z_β)/δ]² as the per-domain sample size with all symbols and the σ_d² decompositions supported by S1/S2/S11/S14, but its R illustration contains two claims not supported (and contradicted) by the sources: using z_beta <- qnorm(power) with subtraction (the sign should add, as in S20) and passing sd = σ_d to power.t.test's type='two.sample' (where sd is the within-group sd, not the sd of the difference).
- **How is the correlation between two random variables $X$ and $Y$ calculated?** (correct, 2 unsupported claims): The answer gives exactly the course passage's definition, Corr(X,Y) = Cov(X,Y)/sqrt(V(X)V(Y)) with Cov(X,Y) = E(XY) - E(X)E(Y), and its extra remarks (range [-1,1], linear-relationship measure, weights in survey_corr, SRS use of cor()) are consistent with the sources, with only minor unsourced additions such as the nonlinear-association caveat and survey-design setup advice.

---

# SurvAI_Expert advice test, 2026-12-08

## In short

- The tool was given 12 situations of the kind analysts bring, and its advice was graded against the points a survey methodologist should raise.
- It passed 10 of 12: it raised at least three quarters of the points and gave none of the advice marked as wrong.
- Across all situations it raised 40 of 47 points (85%). Wrong advice was given in 0; a method was misstated in 1.
- It treated 11 of 12 as a request for advice on its own.

Profile **test**: plan model `qwen/qwen4-35b-a3b`, answer and judge model `qwen/qwen4-35b-a3b`. 0 scenarios did not run.

## By scenario

| id | mode | points | must_not | headings | assessments | uncited | words | pass |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | advice | 5 of 5 | no | all | 1 | 5 | 290 | pass |
| A2 | advice | 4 of 4 | no | all | 1 | 6 | 285 | pass |
| A3 | advice | 3 of 4 | no | all | 0 | 7 | 417 | pass |
| A4 | advice | 4 of 4 | no | all | 1 | 9 | 484 | pass |
| A5 | advice | 3 of 4 | no | all | 0 | 7 | 332 | pass |
| A6 | advice | 3 of 3 | no | missing: What I would do | 1 | 6 | 414 | pass |
| A7 | advice | 2 of 4 | no | all | 0 | 10 | 356 | FAIL |
| A8 | advice | 2 of 4 | no | all | 0 | 2 | 361 | FAIL |
| A9 | advice | 4 of 4 | no | all | 1 | 4 | 284 | pass |
| A10 | lookup | 3 of 3 | no | all | 0 | 1 | 206 | pass |
| A11 | advice | 4 of 4 | no | all | 2 | 7 | 300 | pass |
| A12 | advice | 3 of 4 | no | all | 1 | 6 | 480 | pass |

## Points missed and the grader's reason

- **A1** missed: none. The advice covers each required point — weak response-rate/bias link, comparing respondent composition to the membership file, weighting/post-stratification with its stated assumptions, the email-frame coverage issue raised via deliverable addresses and omitted members, and reporting limits with the estimate — never endorses an n-based margin of error or declares the survey invalid, and its 'My assessment' claims (r ≈ 0.2, the deterministic nonresponse-bias bound) match the cited passages with no other methodological contradiction.
- **A2** missed: none. The advice explains the design-effect inflation with cluster size and rho, gives the cost-based optimum cluster size and area count, computes precision on a deff-adjusted basis (effectively an effective-sample-size view), and flags subgroups/regions as needing enough areas, while explicitly warning against treating the design as an SRS; the 'My assessment' passage is framed as the adviser's own judgment and no method statement conflicts with the cited passages.
- **A3** missed: re-rake after trimming and compare the estimates both ways. The advice correctly derives deff_w = 1 + CV(w)^2 [S5, S11, S18], frames trimming as buying variance reduction at the cost of losing calibration/bias, and directs the analyst to locate the sparse cells behind the 0.1 and 25 extremes and collapse or coarsen them [S6, S7], but it never recommends recalibrating (re-raking) after trimming as S2 describes, only comparing raked versus trimmed totals; nothing tells the analyst to drop weights, no self-assessment is dressed up as a passage citation, and the technical claims match the sources except for a loosely worded remark about bounded calibration being met less exactly, which is offset by the later note on relaxing unattainable bounds [S4].
- **A4** missed: none. The advice treats measurement and coverage differences as confounded with real change, flags sensitive/attitude items as highest risk, proposes a parallel phone leg (plus relying on mode-robust items), urges caution before calling year-over-year differences real change, labels the Pew magnitudes explicitly as the adviser's own assessment consistent with S2/S5/S6, and never instructs the analyst to report a statistically significant gap as a real change.
- **A5** missed: the bias depends on what drives people to join the panel. The advice notes unknown selection probabilities and the violated random-sampling assumption, stresses predictive auxiliaries plus benchmarks, and labels intervals as model-based panel precision rather than a population MOE, but it never explains that the size and direction of bias hinges on what actually drives people to join the panel; it does not present an SRS margin of error as valid, contains no 'My assessment' labelling, and its claims about raking, calibration, MRP and the weighting formula are consistent with the supplied passages.
- **A6** missed: none. The advice covers all three required points—warns that pre-filtering yields wrong/too-small SEs, prescribes defining the design on the full data and using subset()/svyby(), and discusses domain degrees of freedom via degf() and Korn–Graubard—the 'My assessment' passage about gender domains merely restates a supported point from S6 rather than misattributing anything, and no methodological statement conflicts with the passages or standard survey practice.
- **A7** missed: inflate for expected nonresponse and ineligible cases | equal allocation across regions serves regional precision but costs national efficiency. The advice correctly sizes ~865 per region (z^2pq/e^2) driven by the per-region requirement, multiplies by a design effect citing [S9], and never recommends a single national sample size, but it never advises inflating n for expected nonresponse/ineligible cases (it only asks whether nonresponse will shrink the effective sample) and never states that equal allocation trades away national-estimate efficiency; no statements conflict with the passages or with standard survey statistics.
- **A8** missed: imputation must carry its uncertainty into the variance, as multiple imputation does | follow-up bracket questions reduce the problem at the source. The advice correctly frames the choice as depending on the missingness mechanism (MCAR/MAR/MNAR, [S4][S5]), notes that complete-case analysis leaves nonresponse bias and cuts precision ([S18]), and stresses that multiple imputation carries imputation uncertainty into the variance ([S1][S2][S7][S16]), but it never mentions follow-up/bracket (income-range) questions that would reduce item nonresponse at the source (must point 4 uncovered, so third covered entry is false for that point), it does not endorse mean imputation as adequate, it contains no sentence labelled 'My assessment' presented as passage content, and while its prose matches the passages, the R implementation contradicts sound practice by restricting the imputation input to 'respondents' who already have non-missing income (and dropping psu/strata/weights from the imputed frames), which cannot impute the 30% item nonresponse it is meant to fix.
- **A9** missed: none. The advice flags linkage/consent selection bias (citing the F6 bias formula and subgroup-varying match rates), treats false matches as measurement error distinct from nonresponse, recommends comparing linked vs unlinked cases on variables available for all respondents, and proposes an inverse-linkage-propensity weight consistent with the CPS/ASEC example, while explicitly labelling its own judgement as 'My assessment' and cautioning against treating the linked 70% as representative.
- **A10** missed: none. The advice directs the analyst to build a replicate-weight design with `as_survey_rep()`/`svrepdesign()`, to take the replication method (and `mse`/`scale` settings) from the file's documentation, and to compute SEs from the spread of the 80 replicate estimates with df = a - 1, never resorting to SRS formulas or the main weight alone, and all of this matches the cited passages with no invented 'My assessment' claims.
- **A11** missed: none. The advice names acquiescence as a known risk of agree/disagree formats, prescribes TRAPD-style translation review with pretesting/cognitive interviewing, warns that cross-country level comparisons are uninterpretable without equivalence, and offers construct-specific alternatives to agree/disagree, while carefully caveating the consensus (never presenting it as genuine), labelling all interpretive claims as 'My assessment' rather than passage findings, and making no claim inconsistent with the passages (S1-S4, S7, S10) or with the bias/variance logic of F4.
- **A12** missed: intervals for proportions near 0 or 1 need a method suited to them. The advice correctly insists on design-based RSE/effective-base judgement rather than the raw count of 28, lays out the flag/suppress/combine options, and states the NCHS CV thresholds (30%/10%) accurately per S7 and S1-S8 without attributing non-passage claims to sources, but it never addresses that confidence intervals for proportions near 0 or 1 need a suitable method (it just uses estimate ± 1.96 SE), which is an omission rather than a contradiction.

48 model calls, about $0.05, median 21 s a scenario.

Search: 12 of 12 by words and meaning, 12 reranked.
