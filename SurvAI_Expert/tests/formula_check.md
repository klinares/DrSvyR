# Blind check of the formula questions, 2026-12-07

For each of the 35 formula questions, the first 5 passages of keyword search (a) and of hybrid + rerank (d) were graded by `openai/gpt-6.2-sol`, which was not told how they were found: could the question be answered from them? The rule was fixed in `tests/formula_check.R` before the first grade.

## Result

| search | yes | partly | no | mean_score |
| --- | --- | --- | --- | --- |
| a. keyword | 34 | 1 | 0 | 0.986 |
| d. hybrid + rerank | 35 | 0 | 0 | 1.000 |

d better on 1 questions, worse on 0, the same on 34 (two-sided sign test p = 1.00). 0 question(s) without both grades.

Controls: 7 of 10 graded "no", so the grader is NOT trusted.

**By the rule, hybrid + rerank is not judged on formula questions.**

## Against the search test

| questions where the search test says | n | d better | same | d worse |
| --- | --- | --- | --- | --- |
| d lost the document from the first 5 | 7 | 0 | 7 | 0 |
| d gained it | 5 | 1 | 4 | 0 |
| both found it | 18 | 0 | 18 | 0 |
| neither found it | 5 | 0 | 5 | 0 |

## By question

| question | a: document in first 5 | d: document in first 5 | a grade | d grade |
| --- | --- | --- | --- | --- |
| What is the formula for calculating the sample size $n$ required to achieve a target re... | yes | yes | yes | yes |
| How do I calculate the required sample size $n$ for a simple random sample to achieve a... | yes | no | yes | yes |
| How is the test statistic for a Likelihood Ratio Test calculated when comparing two nes... | yes | yes | yes | yes |
| How do you calculate the required subsample size $m$ for each cluster to achieve an eps... | yes | yes | yes | yes |
| How are the slope and intercept coefficients calculated for a simple linear regression? | no | yes | yes | yes |
| What is the formula for the relative variance of the estimated total of a proportion wh... | no | yes | yes | yes |
| What are the null and alternative hypotheses used when testing whether multiple regress... | yes | yes | yes | yes |
| How is the design effect calculated for an estimated proportion, and how is it used to ... | yes | no | yes | yes |
| How is the design effect used to calculate the intra-cluster correlation (ICC), also kn... | yes | no | yes | yes |
| What is the formula for the expected total number of sample units in PSU $i$ when summi... | yes | yes | yes | yes |
| What is the formula for calculating the TSL variance when there are multiple PSUs per s... | yes | yes | yes | yes |
| How is the nonresponse adjusted weight calculated when using the estimated propensity s... | yes | yes | yes | yes |
| How is the t-statistic calculated when testing whether a specific regression coefficien... | yes | yes | yes | yes |
| What is the formula for calculating the stratified differential item functioning ($DIF_... | yes | yes | yes | yes |
| How do you calculate the chi-square and the likelihood ratio test ($G^2$) statistics fo... | yes | yes | yes | yes |
| How is the variance inflation factor (VIF) calculated to assess multicollinearity? | yes | yes | yes | yes |
| How is the attributable risk for the population estimated in a prospective study? | yes | no | yes | yes |
| What is the formula for the relative variance of the estimated total of a proportion wh... | no | no | yes | yes |
| What is the formula for the bootstrap variance estimator in the Rao-Wu bootstrap? | yes | yes | yes | yes |
| How is the restriction on the relative change between input weights and calibrated weig... | yes | yes | yes | yes |
| What is the combined model equation for systolic blood pressure (SBP) that accounts for... | yes | yes | yes | yes |
| What is the formula for calculating the sample mean? | no | no | yes | yes |
| How is coverage bias calculated in the context of representation errors? | no | yes | partly | yes |
| What is the formula used to calculate the complier average causal effect (CACE)? | yes | no | yes | yes |
| What is the formula for the partial Wald F-test used to determine if a subset of coeffi... | yes | no | yes | yes |
| How is the overall population mean calculated for a stratified sample based on departme... | yes | yes | yes | yes |
| What is the formula for estimating the variance of the sample mean using the Jackknife ... | yes | yes | yes | yes |
| What is the formula used to calculate a weighted mean? | yes | no | yes | yes |
| How do you calculate the relative risk of responding and the corresponding 95% confiden... | yes | yes | yes | yes |
| How do you perform a likelihood ratio test to compare a full model with a reduced model? | no | yes | yes | yes |
| How do you calculate the design effect (deff) and the intra-cluster correlation coeffic... | no | yes | yes | yes |
| What is the formula for the design effect in stratified sampling? | no | no | yes | yes |
| How is the variance of the population mean calculated in a stratified sampling design? | no | no | yes | yes |
| What is the formula for calculating the required sample size $n_1$ when the variances o... | no | no | yes | yes |
| What is the formula for calculating weights using propensity score subclassification? | yes | yes | yes | yes |

78 calls, about $0.41.

## Note added after the result (written by hand, not part of the rule)

- The rule's verdict stands: the grader missed the control bar (7 of 10 "no", 9 needed).
- The three controls it did not reject had passages from a closely related question, because each
  control took the passages of the next formula question in the list: sample size for two groups
  given to stratified variance (partly), stratified design effect given to design effect and roh
  (yes), sample size for a mean given to sample size for a domain total (partly). The design of the
  controls was at fault, at least in part.
- Ten more controls, chosen after seeing that, with passages found for a non-formula question from
  another course: 8 "no", 2 "partly", 0 "yes" (10 calls, $0.04). The two "partly" were passages on
  the same broad subject that did not give the formula.
- Both searches are near the top of the scale (34 and 35 of 35 "yes"), so this check could not have
  shown much difference between them. It looks at 5 passages, not at their order, with one grader,
  and not at any written answer.
