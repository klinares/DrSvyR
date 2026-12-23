# 13 · SurvAI_EvaluatR: measuring survey quality from data

> **Citation check, 22 December 2026.** Every citation here was checked on the web; see [17_citation_check.md](17_citation_check.md). Four were wrong and are corrected in that file's table: Kim et al. 2019 is in *Social Science Computer Review*; Shlomo, Skinner and Schouten 2012 is in *Journal of Statistical Planning and Inference* 142(1); Wolter 1986 is in *JASA*; Wagner 2012 is in *Public Opinion Quarterly* 76(3). Thirteen books and named methods were not confirmed. Where this file and the check disagree, the check wins.


Research and design note, 21 December 2026. Written by an Opus 5.5 research agent. No model was called, nothing was paid for, and no file outside this one was created or changed. Scratch R scripts used for the checks lived in the session scratchpad only.

## How to read this note

Every substantive statement carries a label.

| Label | Meaning |
|---|---|
| **[C]** | Consensus in the survey methodology literature. The standard source is named. |
| **[Ct]** | Contested, or a convention that serious authors reject or qualify. |
| **[I]** | My own inference or design judgement. Not tested. |
| **[V]** | Verified on this machine: the function exists in the installed package (R 4.6.1), or the number was reproduced by running R. |
| **[NV]** | Not verified. Includes everything said about a package that is not installed here. |

Citations come from memory unless noted, and I give author, year and outlet. Two were checked by web search on 21 December 2026: the AAPOR Standard Definitions are in their 10th edition (2023), with a Response Rate Calculator V5.1 (April 2023), and Schouten, Cobben and Bethlehem (2009) appeared in *Survey Methodology* 35(1): 101–113. Page numbers are not given anywhere. Before any of this goes into a skill file or an indicator card, check each formula against the source, not against this note.

### What I verified, and how

1. **Function existence.** I checked each function named below with `getNamespaceExports()` in the installed packages: survey 4.5, srvyr 1.3.1, PracTools 1.7.5, psych 2.6.5, semTools 0.5.9, lavaan 0.7.2, irr 0.85, lme4 2.0.6, performance 0.18.2, mice 3.19.0, mitools 2.7, mitml 0.4.5, VIM 7.0.0, mirt 1.47, poLCA 1.6.0.2, vcd 1.4.14, laeken 0.5.3, sampling 2.11, nlme 3.1.169, survival, and base stats.
2. **Names that do NOT exist and must not be used:**
   - `semTools::measurementInvariance()` and `semTools::longInvariance()` are gone from 0.5.9. Use `measEq.syntax()`.
   - `semTools::runMI()` and `lavaan.mi()` are gone, moved to a separate package.
   - `PracTools::clus2FixedCost` does not exist.
   - `psych::kappa` does not exist. Use `cohen.kappa()`.
   - `survey::MIcombine` is not in survey. It is in mitools.
   - In lavaan 0.7.2, `cfa()` takes **`sampling_weights`** (snake case) as a formal argument, and the user guidance must say so.
3. **Packages that are NOT installed here, so nothing is claimed about their functions:** careless, responsePatterns, naniar, RISQ or any R-indicator package, lavaan.survey, MBESS, sqpr (the SQP client), nonprobsvy, svrep, convey, EValue, sensemakr, simex, mecor, cobalt, WeightIt, DescTools, irrCAC, Lambda4, misty, multilevel, ICC, rptR.
4. **Known-answer checks I ran.** Each reproduced to machine precision:

| Check | Result |
|---|---|
| Index of inconsistency from a reinterview 2×2 (a=120, b=30, c=20, d=830) | I = 0.2016129 by hand and by code; `irr::kappa2` = 0.7983871 = 1 − I (an exact identity for 2×2 tables) |
| Kish weighting effect, w = 50×1, 30×2, 20×4 | n·Σw²/(Σw)² = 1.357341 = `PracTools::deffK` |
| Cronbach alpha, 5 items, n = 300, equal weights | `survey::svycralpha` = `psych::alpha` raw = hand formula = 0.8598798 |
| McDonald omega from a population covariance with loadings .8/.7/.6/.5 | (Σλ)²/((Σλ)²+Σθ) = 0.7494457 = `semTools::compRelSEM` on `lavaan::cfa`; alpha on the same matrix is 0.7420547, lower because the items are not tau-equivalent |
| Intra-interviewer correlation, balanced 40 interviewers × 25 cases | ANOVA estimator = `lme4::lmer` REML share = 0.0532229; interviewer deff = 2.277 |
| R-indicator, two equal groups with propensities 0.2 and 0.8 | R = 1 − 2(0.3) = 0.4 |
| Deterministic nonresponse bias identity (n = 1000) | ȳ_r − ȳ = (m/n)(ȳ_r − ȳ_m) = 3.864483 both ways |
| Fraction of missing information (`mice::nhanes`, m = 20) | λ by hand = `pool()$lambda` = 0.3129595; RIV = 0.4555182 both ways |
| Whipple index | 100 on uniform ages 23–62; 500 when every age is heaped on 0 or 5 |
| AAPOR toy dispositions (I=400, P=50, R=200, NC=150, O=20, UH=100, UO=80, e=0.6) | RR1 0.400, RR2 0.450, RR3 0.431 |
| Rogan–Gladen corrected prevalence (observed 0.30, Se 0.90, Sp 0.95) | 0.2941 |

Some of these are simulations whose "known answer" is an algebraic identity or a population-matrix recovery. They certify the arithmetic. They do not certify the estimator's statistical properties.

**Not verified:**
- Whether any of these packages, beyond survey, is on the work Connect approved list.
- Whether the work `survey` version matches 4.5.
- Any claim about the RISQ code or SQP.

---

## 1. The organising idea: indicators are gated by the data design, not by the error source

[I] What a methodologist can compute depends far more on **which data exist** than on which error source is of interest. Most "bias" quantities need a second source of truth, and a single survey file cannot supply it. So EvaluatR should be organised around a **data-design ladder**. The user declares which rungs they have, and the tool switches indicators on or off from that declaration.

| Code | Data design | Typical content | Unlocks |
|---|---|---|---|
| **D0** | Respondent file + codebook | Responses, final weights, design variables, missing-value codes, skip universes, grid and scale definitions | Item nonresponse, consistency checks, internal reliability, factor structure and invariance, response-style indices, heaping, weight variation, deff |
| **D1** | D0 + respondent paradata | Timestamps per page or item, device, interviewer id, breakoff point, call records | Speeding, breakoff curves, interviewer intraclass correlation (confounded unless D4), level-of-effort comparisons |
| **D2** | Gross sample file | Every sampled unit with final disposition, base weight, and frame or auxiliary variables for respondents **and** nonrespondents | AAPOR outcome rates, weighted response rates, R-indicators, respondent-versus-nonrespondent comparisons, FMI (with imputation) |
| **D3** | Independent replicate measurement | Reinterview or test-retest of a subsample under the same essential conditions | Simple response variance, gross difference rate, index of inconsistency, test-retest reliability |
| **D4** | Interpenetrated assignment | Cases randomly assigned to interviewers (or coders) within pools | Interviewer (coder) variance that is not confounded with area or composition |
| **D5** | Gold standard or record check | Linked administrative or validated records for a subsample, with consent flags | Response bias, sensitivity and specificity, net difference rate |
| **D6** | Embedded randomised experiment | Split ballot: random assignment of wording, order or mode | Wording and order effects; mode *system* effects (selection + measurement) |
| **D7** | MTMM design | ≥3 traits × ≥3 methods, often split-ballot MTMM | Reliability, validity and method coefficients per question |
| **D8** | External benchmarks or control totals | Census or ACS totals, another high-quality survey, with their own SEs | Coverage ratios, benchmark comparisons, balance on variables not used in calibration |
| **D9** | Processing files | Pre- and post-edit values, imputation flags, a double-coded subsample, keying verification, a clerical review of linkage | Edit and imputation rates, coder reliability, keying and linkage error rates |

[I] The declaration of these rungs is the single most important control in EvaluatR. It plays the role the design declaration plays in EstimatoR: correct code on an undeclared or falsely declared data design gives a confident wrong quality statement.

---

## 2. Indicators by error source

The error sources follow the Total Error Framework list (Amaya, Biemer and Kinyon 2020, *JSSAM* 8(1), as recorded in file 07), plus adjustment as the user asked, and the classic total survey error framing (Groves et al. 2009, *Survey Methodology*, 2nd ed.; Biemer and Lyberg 2003, *Introduction to Survey Quality*; Biemer 2010, *POQ* 74(5)).

Each entry gives:
- **Est.**: the estimand and its formula
- **Design**: the minimum data design it needs
- **Single file?**: whether an ordinary cross-section with paradata can support it, and its limits
- **R**: the functions to use, with their status
- **KAT**: a known-answer test that could certify it
- **Misuse / refuse**: how it is misused, and what the tool must refuse or caveat

### 2.1 Coverage

**C1. Coverage ratio by cell**
- **Est.** CR_c = Σ_{i∈s, c} d_i / N_c, the base-weighted estimate of the population in cell c over an independent control total. [C] This is the standard frame-coverage diagnostic (Lessler and Kalsbeek 1992, *Nonsampling Error in Surveys*; Census Bureau CPS coverage ratios).
- **Design.** D2 (base weights for all sampled units, or at least respondents' base weights before nonresponse adjustment) plus D8.
- **Single file?** Only if base weights are shipped separately from final weights. On final calibrated weights CR = 1 by construction.
- **R.** `survey::svytotal` [V] on a design built with base weights; then divide.
- **KAT.** A synthetic frame with known omitted units by cell. CR must equal the retained share exactly in expectation, and exactly for a census of the frame.
- **Misuse / refuse.** Refuse on calibrated weights. Caveat that control totals carry their own error and definitional differences [C]. Caveat that CR mixes coverage and eligibility misclassification when based on respondents. CR ≈ 1 is not "no coverage bias" [C].

**C2. Coverage bias of a mean**
- **Est.** B_cov = (N_nc/N)(Ȳ_c − Ȳ_nc) [C] (Groves et al. 2009; SURV720 and 721 core equations).
- **Design.** Requires Ȳ_nc, the mean among the noncovered: an external source such as the ACS for households without internet, plus D8.
- **Single file?** No. It is not identifiable from the survey alone.
- **R.** Arithmetic. The SE needs both sources' SEs.
- **KAT.** A synthetic population with a known noncovered subgroup.
- **Misuse / refuse.** Refuse unless the user declares the external mean, its source and its SE. Label the result "coverage bias under the assumption that the external source measures the same construct the same way".

**C3. Frame and row-error rates**
- **Est.** Duplicates, erroneous inclusions (ineligibles on the frame), and unknown eligibility, as shares of the sample [C] (row errors in Biemer's "Data quality and inference errors" chapter, file 07).
- **Design.** D2 with disposition codes, plus a linkage key for duplicates.
- **Single file?** Partially: duplicates among respondents only.
- **R.** Base R counts.
- **KAT.** Constructed sample files.
- **Misuse / refuse.** Duplicates found by fuzzy matching are themselves an estimate. Report the matching rule.

**C4. Dual-system (capture–recapture) population estimate**
- **Est.** Lincoln–Petersen N̂ = n₁n₂/m, or Chapman (n₁+1)(n₂+1)/(m+1) − 1 [C] (Wolter 1986, *Journal of the American Statistical Association*; SURV622 heading "Capture–recapture").
- **Design.** Two independent lists plus linkage (D8 + D9).
- **Single file?** No.
- **R.** Arithmetic.
- **KAT.** Textbook numeric examples.
- **Misuse / refuse.** Caveat the independence and homogeneity assumptions. Linkage error biases N̂ directly [C]. Out of v0.

### 2.2 Sampling

[I] EvaluatR must **not** reimplement sampling variance. It calls EstimatoR's registered calculations, so a standard error has one implementation and one test.

**S1. Standard error, CV, CI and degrees of freedom of a key estimate**
- **Est.** v(θ̂) under the declared design. CV = SE/θ̂. df = PSUs − strata for a strata-and-PSU declaration [C] (Wolter 2007, *Introduction to Variance Estimation*; Heeringa, West and Berglund 2017, *Applied Survey Data Analysis*, 2nd ed.).
- **Design.** D0 with a correct design declaration.
- **Single file?** Yes, if design variables or replicate weights are shipped.
- **R.** `survey::svymean`, `svytotal`, `SE`, `cv`, `confint`, `degf`, `svyciprop` [V].
- **KAT.** The sketch v2 hand-worked stratified results (file 04).
- **Misuse / refuse.** The same refusals as EstimatoR: singleton strata, negative weights, subsetting before estimation.

**S2. Design effect, deft and effective sample size**
- **Est.** deff = v_design(θ̂)/v_SRS(θ̂) and n_eff = n/deff [C] (Kish 1965, *Survey Sampling*).
- **Design.** D0.
- **Single file?** Yes.
- **R.** `svymean(..., deff = TRUE)` [V: `deff` is a formal argument of `svymean.survey.design2`] and `survey::deff` [V].
- **KAT.** SRS data gives deff ≈ 1 (exactly 1 with no fpc). The sketch's stratified example against the hand-worked SRS variance.
- **Misuse / refuse.** deff is a property of **an estimate**, not of the survey [C]. Refuse a "survey deff" summary unless it is labelled as the average over named estimates. Caveat which SRS reference is used (with or without replacement, and whether the weights are included).

**S3. Decomposing the design effect**
- **Est.**
  - Kish weighting effect 1 + CV²_w [C].
  - Approximate deff ≈ (1 + CV²_w)(1 + (b̄ − 1)ρ) [Ct]. Kish's approximation assumes weights unrelated to y. A model-based justification is in Gabler, Häder and Lahiri 1999, *Survey Methodology*.
  - Spencer, Henry and Chen–Rust variants.
  - roh back-calculated from deff.
- **Design.** D0. Cluster sizes need PSU ids.
- **Single file?** Yes.
- **R.** `PracTools::deffK`, `deffH`, `deffS`, `deffCR` [V].
- **KAT.** deffK verified above. deffCR against the Chen and Rust published example, or the PracTools help examples [NV].
- **Misuse / refuse.** deffK reports the *cost of unequal weights* and is not a variance estimate. When weights come from disproportionate allocation, deffK > 1 overall can be ~1 within strata (the sketch showed 1.19 against 1.00), so it must be reported overall and within strata, as EstimatoR already does.

### 2.3 Nonresponse (unit and item)

**N1. AAPOR outcome rates**
- **Est.** RR1 = I / [(I+P) + (R+NC+O) + (UH+UO)]. RR2 counts partials as respondents. RR3 and RR4 multiply the unknowns by e, the estimated eligible share. RR5 and RR6 assume no eligible unknowns. COOP1–4, REF1–3 and CON1–3 follow the same families [C] (AAPOR Standard Definitions, 10th ed., 2023; SURV720 and 621 headings "AAPOR Response Rates (RR1–RR4)" and "RR1–RR6"). Also:
  - weighted response rates using base weights for unequal-probability designs [C];
  - cumulative rates across stages, such as panel recruitment × wave [C].
- **Design.** D2: a final disposition for **every sampled case**, mapped to AAPOR codes.
- **Single file?** No. A respondent-only public file cannot yield a response rate. The tool can only quote the producer's documented rate.
- **R.** Base R. No package needed.
- **KAT.** The AAPOR Response Rate Calculator V5.1 spreadsheet: enter its example dispositions and reproduce every rate, plus the toy table above.
- **Misuse / refuse.**
  1. A response rate is not a measure of nonresponse bias. Across studies the response rate predicts bias weakly [C] (Groves 2006, *POQ* 70(5); Groves and Peytcheva 2008, *POQ* 72(2)).
  2. Refuse RR3 and RR4 unless the method for e is declared (proportional allocation, or a model) [C, AAPOR].
  3. The edition must be stamped. The 10th edition changed definitions, and webinar material refers to frame types [NV in detail].
  4. Refuse to call the AAPOR rate of a non-probability opt-in panel a response rate. AAPOR treats participation rates separately [C].

**N2. Respondent versus nonrespondent (or full sample) comparison on auxiliaries**
- **Est.**
  - Deterministic bias of the respondent mean of an auxiliary x: B(x̄_r) = x̄_r − x̄_n = (m/n)(x̄_r − x̄_m) [C] (Groves et al. 2009; SURV721 "Deterministic nonresponse bias"; identity [V]).
  - Stochastic view: B ≈ Cov(ρ, y)/ρ̄ [C] (Bethlehem 1988, *JOS*; Groves 2006).
  - Report base-weighted, as relative bias and as a standardised difference.
- **Design.** D2.
- **Single file?** No.
- **R.** `survey::svymean` on a gross-sample design with a respondent indicator, or `svyby` [V].
- **KAT.** The identity above.
- **Misuse / refuse.** This is bias **on x**, not on y. The tool must say "this shows how respondents differ on frame variables. It shows the survey estimates are biased only to the extent those estimates are correlated with these variables" [C, Groves 2006]. Never relabel this as "nonresponse bias of the survey".

**N3. R-indicator, CV of response propensities, partial R-indicators**
- **Est.**
  - R(ρ) = 1 − 2·S(ρ), where S is the (design-weighted) SD of response propensities estimated from auxiliaries X. CV(ρ) = S(ρ)/ρ̄ [C] (Schouten, Cobben and Bethlehem 2009, *Survey Methodology* 35(1)).
  - Unconditional and conditional partial R-indicators, by variable and category [C] (Schouten, Shlomo and Skinner 2011, *JOS* 27(2)).
  - Maximal absolute bias under the propensity model ≈ S(ρ)·S(y)/ρ̄ = (1 − R)·S(y)/(2ρ̄) [C in the R-indicator literature; formula from memory, NV against the article].
- **Design.** D2: X for respondents and nonrespondents. Population-level variants using only population tables exist [NV].
- **Single file?** No.
- **R.** No R-indicator package is installed [NV for RISQ code, which is not on CRAN]. Implement with `stats::glm` (or `survey::svyglm` [V]) plus a weighted SD. My hand version ran [V].
- **KAT.** Two equal groups at 0.2 and 0.8 give R = 0.4 exactly [V]. A constant propensity gives R = 1. A simulation with a known propensity function recovers population R as n grows.
- **Misuse / refuse.**
  1. R depends on the choice of X. R-indicators from different X sets or different surveys are not comparable [C].
  2. R̂ is biased downward in small samples, because sampling noise inflates S(ρ̂). The published bias adjustment should be used, with its SE [C] (Shlomo, Skinner and Schouten 2012, *Journal of Statistical Planning and Inference* 142(1)).
  3. A high R says nothing about variables not in X.
  4. Refuse "the survey is representative".

**N4. Fraction of missing information (FMI) as a nonresponse indicator**
- **Est.** λ = (1 + 1/M)B/T. The df-adjusted γ is also reported [C] (Rubin 1987; Wagner 2010, *POQ* 74(2); Wagner 2012, *Public Opinion Quarterly* 76(3)).
- **Design.** D2 plus a declared imputation model of y given frame data and paradata for all sampled units. It is FMI for an estimate, not for a survey.
- **Single file?** For item-missingness FMI, yes (D0). For unit nonresponse, no.
- **R.** `mice::mice`, `mice::pool` (returns `lambda`, `fmi`, `riv`) [V], `mitools::MIcombine` [V].
- **KAT.** λ hand equals `pool()` [V]. A simulated MCAR case where the expected FMI ≈ the missing share for a mean.
- **Misuse / refuse.** FMI is valid only under MAR given the imputation model, and it depends on that model [C]. Wagner proposed it as one of several indicators, not as a bias measure. Refuse when imputation flags are absent.

**N5. Level of effort and continuum of resistance**
- **Est.** Estimates by number of contact attempts, early versus late responders, or converted refusals.
- **Design.** D1 call records.
- **Single file?** Yes, if call counts are shipped.
- **R.** `survey::svyby` [V].
- **KAT.** A constructed file.
- **Misuse / refuse.** The assumption that late responders resemble nonrespondents is **contested** and often fails [Ct] (Lin and Schaeffer 1995, *POQ*; Groves et al. 2009). Report it as descriptive, never as a bias estimate.

**N6. Proxy pattern-mixture or SMUB sensitivity range**
- **Est.** The range of the bias of ȳ_r over φ ∈ [0, 1] (degree of non-ignorability), using the strength of the proxy for y built from auxiliaries [C as published method] (Andridge and Little 2011, *JOS*; Little, West, Boonstra and Hu 2020, *JSSAM*).
- **Design.** D2 or D8 auxiliary means for the full sample or population, plus a y–X relationship among respondents.
- **Single file?** Only with external auxiliary totals.
- **R.** No package verified [NV]. It would have to be implemented and tested against the published worked examples.
- **Misuse / refuse.** The output is a range under an assumption, not an estimate. v1 at the earliest.

**N7. Item nonresponse rate per item**
- **Est.** INR_j = (eligible for j and missing, refused or DK) / (eligible for j). Report weighted and unweighted, with DK and refusal separated [C] (Groves et al. 2009; de Leeuw, Hox and Huisman 2003, *JOS*).
- **Design.** D0 plus a codebook giving missing codes and **skip universes**.
- **Single file?** Yes. This is the bread-and-butter indicator.
- **R.** Base R. `survey::svymean` on an indicator for the weighted rate. `mice::md.pattern` and `VIM::aggr` for patterns [V].
- **KAT.** A constructed file with a skip pattern.
- **Misuse / refuse.** Legitimate skips counted as missing, and codes such as −9 read as values [C], are the commonest errors. The tool must refuse to compute without a declared missing-code map and skip universe. MCAR tests cannot establish MAR [C]; Little's test is NV here (naniar is not installed).

**N8. Breakoff**
- **Est.** Breakoff rate, and the survival of respondents over item or page position, with a hazard by page [C] (Peytchev 2009, *POQ*).
- **Design.** D1 (last page reached), including breakoffs, so the file must contain partials.
- **Single file?** Only if partials are retained. Many public files drop them.
- **R.** `survival::survfit` [V].
- **KAT.** A constructed file with known breakoff pages.
- **Misuse / refuse.** A breakoff peak at a page tells you where people left, not why: content, length or a technical fault.

### 2.4 Adjustment and weighting

**W1. Weight distribution by stage**
- **Est.** Min, max, max/min, CV, Kish 1 + CV², and n_eff, for the base, nonresponse-adjusted and calibrated weights separately, overall and by stratum or domain. Also the distribution of adjustment factors at each stage [C] (Kish 1992, *JOS* 8(2); Valliant, Dever and Kreuter 2018, *Practical Tools for Designing and Weighting Survey Samples*, 2nd ed.; SURV745 "Bounding and trimming weights").
- **Design.** D0 for the final weight. Stage attribution needs the weight components (often D2 or in-house files only).
- **Single file?** Final weights only. The stages cannot be separated.
- **R.** `PracTools::deffK` [V], base R, `survey::trimWeights` [V] for what-if trimming.
- **KAT.** deffK verified above.
- **Misuse / refuse.** A large deffK is a cost, not an error. It may buy bias reduction. Refuse to label a weight "extreme" without saying the rule used (for example, a median + k·IQR convention [Ct]).

**W2. Change in the estimate due to each adjustment stage**
- **Est.** Δ = θ̂_final − θ̂_base, with SE from a replicate design in which both weights are replicated together [I, standard practice in nonresponse bias analyses per OMB guidance; NV for the specific guidance].
- **Design.** Weight components.
- **Single file?** Rarely.
- **R.** `survey::svrepdesign` / `as.svrepdesign`, `withReplicates`, `svycontrast` [V].
- **KAT.** When the adjustment is constant, Δ = 0 and SE = 0.
- **Misuse / refuse.** Δ equals the bias removed **only** under MAR given the adjustment variables [C] (Little and Vartivarian 2005, *Survey Methodology*). The tool says "the estimate moved by Δ when we adjusted for X", never "bias corrected by Δ".

**W3. Balance after weighting**
- **Est.** Weighted distribution of variables **not used in calibration**, compared with benchmarks (D8), as relative differences with combined SEs.
- **Design.** D8.
- **Single file?** Only with external benchmarks.
- **R.** `survey::svymean` [V]. `sampling::checkcalibration` [V] and `survey::calibrate` [V] diagnostics only confirm the calibration constraints.
- **KAT.** A calibrated variable must match its control total to tolerance. That is a test of the code, and the tool reports it as such.
- **Misuse / refuse.** Showing balance on the calibration variables as evidence of quality is circular [C]. The tool must split the table into "constraints met (by construction)" and "independent checks". Benchmark differences confound coverage, nonresponse, measurement, mode and definitions [C].

**W4. Adjustment-cell and propensity-model diagnostics**
- **Est.**
  - Cell sizes, response rates and adjustment factors per cell, and sparse cells.
  - Propensity model overlap.
  - For propensity classes, the within-class balance [C] (Valliant et al. 2018; SURV701 and 745).
- **Design.** D2.
- **Single file?** No.
- **R.** `survey::sparseCells`, `survey::nonresponse`, `survey::neighbours` [V: exported; I have not run them]; `PracTools::pclass` [V].
- **KAT.** A constructed gross sample with known cells.
- **Misuse / refuse.** AUC or pseudo-R² of the response model is not a quality score. A model that predicts response well but is unrelated to y adds variance without reducing bias [C] (Little and Vartivarian 2005).

**W5. Imputation as an adjustment**
- **Est.** Imputation rate per item and FMI per key estimate (N4).
- **Design.** D9 imputation flags.
- **Single file?** Only if flags ship.
- **R.** Base R, `mice::pool` [V].
- **KAT.** As N4.
- **Misuse / refuse.** A single-imputed file analysed as complete data understates SEs [C] (Rubin 1987). Refuse to report SEs as complete without a caveat when flags show single imputation.

### 2.5 Specification and validity

**V1. Specification error proper**
- **Est.** The gap between the concept the analyst intends and the concept the question measures [C] (Biemer 2010; Amaya et al. 2020).
- **Design.** Not estimable from response data. It needs expert review, cognitive testing or a criterion.
- **Single file?** No.
- **R.** None.
- **Misuse / refuse.** This belongs to QuestionR (before fielding) and ExpeRt. EvaluatR records "not assessed from data" every time and never infers validity from a reliability number.

**V2. Internal structure: CFA fit and loadings**
- **Est.** Model fit (χ², CFI, TLI, RMSEA, SRMR), loadings and residual correlations [C] (Brown 2015, *Confirmatory Factor Analysis for Applied Research*).
- **Design.** D0 with multi-item scales.
- **Single file?** Yes.
- **R.** `lavaan::cfa`, `fitMeasures`, `modindices`, `lavInspect` [V]; `cfa(..., sampling_weights = "w", cluster = "psu")` [V: both are formal arguments in 0.7.2]. lavaan.survey is not installed [NV].
- **KAT.** Fit to a population covariance generated from known loadings, which recovers them exactly. My omega check did this [V].
- **Misuse / refuse.** The fit cut-offs (CFI ≥ .95, RMSEA ≤ .06, Hu and Bentler 1999) are conventions, contested and model-dependent [Ct]. Show them as conventions with their source.

**V3. Measurement invariance and DIF across groups, modes or languages**
- **Est.** A sequence of configural, metric and scalar (plus strict) models compared with likelihood-ratio tests and fit change [C as procedure: Meredith 1993, *Psychometrika*; Vandenberg and Lance 2000, *ORM*; Davidov et al. 2014, *Annual Review of Sociology*]. ΔCFI ≤ .01 (Chen 2007) is a convention [Ct]. Approximate or alignment invariance is an alternative [Ct]. DIF can also be tested in IRT.
- **Design.** D0 with a group variable. Cross-mode comparison also needs D6, or the groups differ by selection.
- **Single file?** Yes, for groups present in the file.
- **R.** `semTools::measEq.syntax` [V], `lavaan::cfa(group =, group.equal =)` [V], `lavaan::lavTestLRT` [V], `mirt::multipleGroup`, `mirt::DIF` [V]. **Not** `semTools::measurementInvariance` (absent [V]).
- **KAT.** Data simulated from two groups with identical parameters must not reject at more than the nominal rate over repeated runs. One shifted intercept must be found by the partial-invariance search. This is a simulation certificate, not an exact one.
- **Misuse / refuse.** With large n every invariance test rejects [C]. Testing many groups and items invites forking paths [Ct]. Non-invariance across *modes* in a non-randomised mixed-mode file is not a mode measurement effect (see M9). v1, not v0, because each run needs several modelling decisions the closed list must fix.

**V4. Construct validity evidence**
- **Est.** Convergent and discriminant evidence: AVE, HTMT, and correlations with declared criterion variables [Ct for the HTMT thresholds; Henseler, Ringle and Sarstedt 2015].
- **Design.** D0 for internal evidence. A criterion needs a declared external or criterion variable.
- **Single file?** Partially.
- **R.** `semTools::AVE`, `semTools::htmt`, `semTools::discriminantValidity` [V].
- **KAT.** Population-matrix recovery.
- **Misuse / refuse.** Shared method variance inflates convergent correlations [C] (Podsakoff et al. 2003, *JAP*). Validity cannot be certified from one instrument alone.

### 2.6 Measurement

#### 2.6.a From an ordinary file (D0 or D1). These are indicators of *risk*, not estimates of error.

**M1. Internal-consistency reliability: alpha, and omega beside it**
- **Est.**
  - α = k/(k − 1)·(1 − Σσ²_j / σ²_X).
  - ω = (Σλ)² / ((Σλ)² + Σθ) [C] (McDonald 1999, *Test Theory*).
  - The tool always shows both.
- **Design.** D0.
- **Single file?** Yes.
- **R.** `survey::svycralpha` (design-weighted) [V], `psych::alpha` [V], `psych::omega` (EFA-based, needs GPArotation, installed) [V], `semTools::compRelSEM` (CFA-based) [V]. Ordinal versions: `psych::polychoric` [V], or `compRelSEM` with ordered indicators.
- **KAT.** α hand = svycralpha = psych [V]. ω hand = compRelSEM [V].
- **Misuse / refuse.**
  - α is a lower bound only under uncorrelated errors. Correlated errors, such as acquiescence or a common method, inflate it [C] (Sijtsma 2009, *Psychometrika*; McNeish 2018, *Psychological Methods*).
  - High α is not validity [C].
  - α ≥ .70 is a convention [Ct] (often misattributed to Nunnally).
  - α is a property of scores in this sample, not of the instrument.
  - Refuse "reliable instrument".

**M2. Straightlining and nondifferentiation**
- **Est.**
  - Share of respondents giving identical answers to all items in a grid of k ≥ 3 items (strict).
  - Within-grid SD of each respondent's answers.
  - Probability of differentiation (attribution to Mulligan unconfirmed; needs a source or should be dropped) P_d = 1 − Σ p_v², where p_v is the share of the respondent's grid answers at value v.
  - Longest identical string [C as a family of indicators; the comparison of indicators is in Kim, Dykema, Stevenson, Black and Moberg 2019, *Social Science Computer Review*; Krosnick 1991 satisficing theory].
- **Design.** D0 plus a codebook that defines the grids and reverse-keyed items.
- **Single file?** Yes.
- **R.** Base R. careless and responsePatterns are not installed [NV].
- **KAT.** Hand-built rows: all equal → P_d = 0, SD = 0. Alternating 1/5 → known P_d.
- **Misuse / refuse.**
  - Straightlining on a grid with no reverse-keyed items can be a valid answer [C].
  - Flags are not grounds for deletion. Deleting flagged cases is a post-hoc selection that can create bias [I, consistent with Greszki et al. 2015].
  - The tool reports flag rates and estimates with and without flagged cases, side by side. It never deletes.

**M3. Speeding**
- **Est.** Page- or item-level time relative to the page median: a flag below a fraction, for example 30–50% of the median. Alternatively a reading-speed threshold, such as words per second, or a speeder index summed over pages [Ct: thresholds vary; Greszki, Meyer and Schoen 2015, *POQ*; Zhang and Conrad 2014, *Survey Research Methods*].
- **Design.** D1 timestamps per page. A total duration alone is weak.
- **Single file?** Yes, with page timestamps.
- **R.** Base R.
- **KAT.** Constructed times.
- **Misuse / refuse.**
  - Device and mode differ in speed. Thresholds must be within device or mode [I].
  - Long durations (interrupted sessions) need trimming before any median [C as practice].
  - Clock and timezone errors in paradata are a processing error in the indicator itself.
  - Same rule as M2: report, do not delete.

**M4. Response styles: acquiescence (ARS), disacquiescence, extreme (ERS), midpoint (MRS), net acquiescence**
- **Est.** Proportions of agree, extreme or midpoint answers across a set of heterogeneous items with low inter-item correlation, or in balanced scales; acquiescence as agreement with logically opposite pairs [C as definitions: Baumgartner and Steenkamp 2001, *JMR*; Van Vaerenbergh and Thomas 2013, *IJPOR*].
- **Design.** D0 plus a declared item set that meets the heterogeneity or balance condition.
- **Single file?** Yes, if the questionnaire contains such items. Many do not.
- **R.** Base R. A latent-variable version, a random-intercept CFA, uses `lavaan::cfa` [V].
- **KAT.** Constructed rows.
- **Misuse / refuse.** Separating style from substance is **contested** [Ct]. Comparing style indices across cultures and languages also confounds translation [C]. The tool refuses to compute the index on a content-homogeneous scale, where agreement is substance.

**M5. Heaping and rounding of numeric reports**
- **Est.**
  - Terminal-digit distribution against the expected distribution.
  - Whipple's index W = 100·Σ_{23–62, ending 0 or 5} / (⅕·Σ_{23–62}); 100 means no heaping, 500 means total heaping [C in demography; V numerically].
  - Myers' blended index.
  - Share of values at round numbers for hours, income or durations [C as a phenomenon: Huttenlocher, Hedges and Bradburn 1990; Heitjan and Rubin 1991, *Annals of Statistics*, on coarsened data; SURV632 heading "Response mapping: rounding and visual analog scales"].
- **Design.** D0.
- **Single file?** Yes.
- **R.** Base R.
- **KAT.** Whipple 100 and 500 [V].
- **Misuse / refuse.** Last digits of skewed or bounded variables are not uniform even without heaping [I]. Heaping signals coarsening. Its effect on a mean may be small, while its effect on quantiles and change scores can be large [C, Heitjan and Rubin]. Never call heaping "bias" without a model.

**M6. Interviewer intraclass correlation (no interpenetration)**
- **Est.**
  - ρ_int = σ²_int / (σ²_int + σ²_e) from a random-intercept model, or the ANOVA estimator (MSB − MSW)/(MSB + (m − 1)MSW).
  - Interviewer deff = 1 + (m̄ − 1)ρ_int [C] (Kish 1962, *JASA*; Groves 2004, *Survey Errors and Survey Costs*; West and Blom 2017, *JSSAM*; SURV720 and 617 headings).
- **Design.** D1 interviewer ids. **Interpenetration (D4) is needed to identify interviewer effects.**
- **Single file?** Computable, but **confounded** with area, the interviewer's caseload composition, and nonresponse error variance [C] (West and Olson 2010, *POQ*, "How much of interviewer variance is really nonresponse error variance?"; O'Muircheartaigh and Campanelli 1998, *JRSS A*, on cross-classified interviewer × area designs).
- **R.** `lme4::lmer`, `lme4::glmer`, `VarCorr` [V]; `performance::icc` [V]; `nlme::lme` [V].
- **KAT.** Balanced ANOVA = REML [V]. A simulation with known σ²_int recovers it.
- **Misuse / refuse.**
  - Label it "between-interviewer variance (not separated from area or caseload differences)" unless D4 is declared.
  - Survey weights are ignored by `lmer`. Say "model-based, design ignored", or use a pseudo-likelihood approach (not in v0).
  - **Never rank or name interviewers.** EBLUPs are shrunken, noisy and personnel-sensitive [I].
  - Interviewer-level tables do not go to the model.

#### 2.6.b Needing a special data design (D3 to D7)

**M7. Simple response variance, gross difference rate, index of inconsistency (reinterview, D3)**
- **Est.** For a binary item, with the 2×2 table of original by reinterview response (a, b, c, d):
  - GDR = (b + c)/n
  - SRV̂ = GDR/2
  - I = GDR / (p₁q₂ + p₂q₁)
  - and for 2×2 tables, Cohen's κ = 1 − I (identity [V]).
  - The L-fold index exists for polytomous items [C] (Hansen, Hurwitz and Bershad 1961, *Bulletin ISI*; Biemer and Lyberg 2003; Census Bureau reinterview practice).
  - Continuous items: the test-retest ICC.
- **Design.** D3: an **independent** replicate under the same essential survey conditions.
- **Single file?** No.
- **R.** Base R; `irr::kappa2` [V]; `psych::ICC`, `psych::testRetest`, `irr::icc` [V].
- **KAT.** The 2×2 above [V].
- **Misuse / refuse.**
  - Recall of the first answer biases I downward. True change between trials biases it upward [C].
  - A **reconciled** reinterview estimates response *bias*, not variance. The tool asks which kind it is and refuses to mix them [C].
  - Conventions such as I < 20 "low" and > 50 "high" are Census conventions [Ct].

**M8. Response bias against a record check or gold standard (D5)**
- **Est.**
  - Mean error B = E(y_survey − y_record) over linked cases.
  - For binary items: sensitivity, specificity and the net difference rate p_survey − p_record.
  - Misclassification-adjusted prevalence (Rogan–Gladen) when Se and Sp are known [C] (Biemer and Lyberg 2003; Groves et al. 2009; SURV622 "Decomposition of bias in linked survey/administrative data").
- **Design.** D5, with the consent and linkage flags.
- **Single file?** No.
- **R.** `survey::svymean` on the difference [V]; base R.
- **KAT.** A constructed linked file. Rogan–Gladen arithmetic [V].
- **Misuse / refuse.**
  - Records have their own error and definitions [C].
  - Linkage consent is selective, so bias among consenters may not generalise [C] (Sakshaug and Kreuter 2012, *Survey Research Methods*).
  - The tool says "relative to the record source" every time, and refuses "true value" language.

**M9. Mode effects (D6, or assumptions)**
- **Est.** With random assignment to mode arms: the difference in estimates is a **mode-system effect** = differential selection + differential measurement. Isolating the measurement part needs additional assumptions or designs, such as re-interviewing nonrespondents, MI-based approaches or instrumental approaches [C] (de Leeuw 2005, *JOS*; Jäckle, Roberts and Lynn 2010, *International Statistical Review*; Vannieuwenhuyze, Loosveldt and Molenberghs 2010, outlet NV; SURV621 "Mode effects and selection effects").
- **Design.** D6. In a non-randomised mixed-mode file, any mode comparison is confounded by self-selection.
- **Single file?** Computable as a description only.
- **R.** `survey::svyby` plus `svycontrast` [V]; `svyglm` with covariates [V] for adjusted comparisons.
- **KAT.** A simulated randomised design with a known shift.
- **Misuse / refuse.** Without D6, the label is "difference between mode groups, not a mode effect". With D6, the label is "mode-system effect". "Measurement effect" is used only if the user declares the identifying assumption, and the tool repeats it.

**M10. Split-ballot wording and order experiments (D6)**
- **Est.** The difference in estimates between randomly assigned forms, with design-based SE [C] (Schuman and Presser 1981; SURV632 "Response mapping: unordered scales and response-order effects").
- **Design.** D6.
- **Single file?** Only if the experiment is embedded.
- **R.** `svyby`, `svycontrast`, `svychisq` [V].
- **KAT.** Simulated.
- **Misuse / refuse.** Without randomisation, order effects are not identifiable. Multiple items need a multiplicity control (`stats::p.adjust` [V]).

**M11. MTMM: reliability, validity and method effects per question (D7)**
- **Est.** In the true-score MTMM model: reliability r², validity v², method effect m² = 1 − v², quality q² = r²v² [C] (Campbell and Fiske 1959; Saris and Andrews 1991; Saris and Gallhofer 2007/2014, *Design, Evaluation, and Analysis of Questionnaires for Survey Research*; split-ballot MTMM: Saris, Satorra and Coenders 2004, *Sociological Methodology*).
- **Design.** D7.
- **Single file?** No.
- **R.** `lavaan::cfa` with an MTMM specification [V for lavaan]. The SQP prediction service has no verified R route [NV].
- **KAT.** A population covariance generated from known r and v must be recovered exactly.
- **Misuse / refuse.**
  - Identification problems and improper solutions are common in MTMM [C].
  - Split-ballot designs give each respondent only two methods.
  - SQP *predictions* are not MTMM *estimates* for this survey.
  - v1 or later.

**M12. Latent class models for misclassification without a gold standard**
- **Est.** Error rates P(observed | latent) from ≥3 indicators, or 2 with a grouping, under local independence [Ct for identifiability and local dependence] (Biemer 2011, *Latent Class Analysis of Survey Error*).
- **Design.** Repeated indicators of the same construct (D3-like, or a designed redundancy).
- **Single file?** Sometimes, if the questionnaire has redundant items.
- **R.** `poLCA::poLCA` [V].
- **KAT.** Simulated data with known error rates, recovered approximately.
- **Misuse / refuse.** Conclusions are sensitive to local dependence and label switching. Out of v0.

**M13. Interviewer variance under interpenetration (D4)**
- **Est.** As M6, now identified [C] (Kish 1962; Mahalanobis 1946 on interpenetration).
- **Design.** D4, randomisation within pools declared and checked: the tool tests that interviewer assignment is unrelated to frame variables within pools.
- **Single file?** No.
- **R.** As M6. A cross-classified `lmer` for interviewer × area [V].
- **KAT.** As M6.
- **Misuse / refuse.** Nonresponse differences across interviewers still contaminate it (West and Olson 2010) [C].

### 2.7 Processing

**P1. Coder reliability and coder variance**
- **Est.** Cohen κ, Fleiss κ and Krippendorff α on a double-coded subsample, plus the coder ρ and coder deff, analogous to interviewers [C] (Biemer and Lyberg 2003; Krippendorff 2004; SURV632 "Coding quality: reliability, validity, coder rules, and clustering").
- **Design.** D9: an independent double-coded subsample.
- **Single file?** No.
- **R.** `irr::kappa2`, `kappam.fleiss`, `kripp.alpha`, `agree` [V]; `psych::cohen.kappa` [V].
- **KAT.** Published worked examples, such as the irr help data [NV for the exact values]. The 2×2 identity [V].
- **Misuse / refuse.** κ depends on prevalence [C] (Feinstein and Cicchetti 1990). Agreement is not accuracy. Refuse when the second coding was not independent (reconciliation).

**P2. Automated (ML or LLM) coding quality**
- **Est.** Confusion matrix against a human-coded validation sample: per-class sensitivity, specificity and precision, plus the misclassification-adjusted prevalence [C] (SURV622 "Classification metrics and the confusion matrix").
- **Design.** D9 validation sample.
- **Single file?** No.
- **R.** Base R table; `irr` [V].
- **KAT.** A constructed confusion matrix.
- **Misuse / refuse.** Validation-sample error rates transfer only if the sample is a probability sample of the coded items [I].

**P3. Edit, imputation and keying rates**
- **Est.** Share of values changed by edits, imputed, or keyed wrongly (from a verification sample) [C] (de Waal, Pannekoek and Scholtus 2011, *Handbook of Statistical Data Editing and Imputation*).
- **Design.** D9: pre- and post-edit files, or flags.
- **Single file?** Only with flags.
- **R.** Base R.
- **KAT.** Constructed.
- **Misuse / refuse.** Refuse when flags are absent. A low edit rate is not low error.

**P4. Consistency-rule violations**
- **Est.** Count and rate of violations of declared rules: range, routing and skip logic, and logical relations such as age against marital status [C].
- **Design.** D0 plus declared rules.
- **Single file?** Yes.
- **R.** Base R. The validate package is not checked [NV].
- **KAT.** A constructed file with planted violations.
- **Misuse / refuse.** Rules are user-supplied. The tool reports rule ids, not a verdict.

**P5. Record linkage error**
- **Est.** False match and missed match rates from a clerical review sample [C] (Fellegi and Sunter 1969, *JASA*; SURV622 headings).
- **Design.** D9.
- **Single file?** No.
- **R.** Base R.
- **Misuse / refuse.** Out of v0.

### 2.8 Modelling and estimation (and analytic)

**E1. Estimator sensitivity**
- **Est.** The difference between estimators of the same parameter (HT, calibrated, GREG or model-assisted, trimmed against untrimmed), with replicate SEs for the difference [C as practice] (Särndal, Swensson and Wretman 1992, *Model Assisted Survey Sampling*; Lumley 2010, *Complex Surveys*).
- **Design.** D0 plus the weight variants.
- **Single file?** Partly.
- **R.** `survey::calibrate`, `trimWeights`, `svrepdesign`, `withReplicates` [V].
- **KAT.** Identical weights give a difference of 0.
- **Misuse / refuse.** The difference is not the bias of either estimator.

**E2. Variance-method sensitivity**
- **Est.** TSL against replicate SEs, and df under each [C] (Wolter 2007).
- **Design.** D0.
- **Single file?** Yes.
- **R.** `as.svrepdesign` [V].
- **KAT.** The sketch v2: TSL equals JK1 on its example.
- **Misuse / refuse.** Agreement does not validate the declaration.

**E3. MNAR sensitivity (delta adjustment, tipping point)**
- **Est.** The estimate as a function of a shift δ applied to imputed values; the δ at which a conclusion changes [C as method] (van Buuren 2018, *Flexible Imputation of Missing Data*, 2nd ed.).
- **Design.** D0 plus an imputation model.
- **Single file?** Yes.
- **R.** `mice::mice(..., post = )` [V: `post` is a formal argument], `pool` [V].
- **KAT.** δ = 0 reproduces the MAR result.
- **Misuse / refuse.** δ is a user assumption. The tool shows a curve, not a corrected estimate. v1.

**E4. Analytic error checks**
- **Est.** Belongs to EstimatoR: domain analysis on the full design, design-adjusted tests, and the df used.
- **Misuse / refuse.** EvaluatR only reports whether the record shows these were followed [I].

---

## A. EvaluatR version 0

### Principle

[I] Version 0 is a **quality profile**, not a quality score. It is a set of registered indicators, each computed only when the declared data design supports it, each with a fixed interpretation card. It should need **no new packages beyond survey and base stats** on Connect, with lme4, psych and irr as optional modules if they are already approved. That minimises the approval problem.

### Required and optional inputs

| Input | Required? | Notes |
|---|---|---|
| Respondent file | Required | Columns only as declared |
| `design.yaml` | Required | **The same file EstimatoR uses**: weights, strata, PSU, fpc or replicate weights |
| `codebook.yaml` | Required | Missing-value map, skip universes per item, grid definitions, reverse-keyed items, scale ids, numeric items eligible for heaping checks |
| `datadesign.yaml` | Required | Which rungs D0 to D9 are present, with attestations. For example: "reinterview independent: yes/no"; "interviewers randomly assigned within pools: yes/no, pool variable"; "dispositions are AAPOR-coded: edition"; "e method" |
| Gross sample file | Optional (D2) | Dispositions, base weights, auxiliaries |
| Paradata file | Optional (D1) | Page timestamps, interviewer id, device, last page |
| Double-coded subsample, reinterview file | Optional (D9, D3) | |
| Benchmarks or control totals | Optional (D8) | With source and SE |

### Indicators in v0

| Area | v0 indicator | Needs |
|---|---|---|
| Unit nonresponse | AAPOR RR1–RR4, COOP, REF, CON; weighted RR; cumulative RR across declared stages | D2 |
| Unit nonresponse | Respondent-versus-sample comparison on auxiliaries (N2); R-indicator with bias adjustment and CV; unconditional partial R-indicators (N3) | D2 |
| Item nonresponse | Skip-aware item nonresponse, weighted and unweighted, DK and refusal split (N7); breakoff curve (N8) | D0 / D1 |
| Weighting | Weight distribution and deffK, overall and within strata, by stage if components exist (W1); balance on **non-calibration** benchmarks (W3) | D0 / D8 |
| Sampling | deff, deft, n_eff, CV for the user's key estimates, **called from EstimatoR's registered calculation** (S1, S2) | D0 |
| Coverage | Coverage ratios by cell, on base weights only (C1) | D2 + D8 |
| Measurement risk | Straightlining (strict share, plus one of P_d or within-grid SD) (M2); speeding at page level within device (M3); heaping and Whipple (M5); alpha and omega side by side (M1) | D0 / D1 |
| Interviewers | ρ_int and interviewer deff with the confounding label (M6); unconfounded only if D4 is attested | D1 |
| Reinterview | GDR, SRV, index of inconsistency, κ (M7), only if D3 is attested as independent | D3 |
| Processing | Consistency-rule violations (P4); coder κ and Krippendorff α (P1) if D9 | D0 / D9 |

### Explicitly out of scope for v0

- MTMM and SQP
- Latent class error models
- Measurement invariance and DIF (v1, once the modelling choices are fixed in the closed list)
- Mode-effect decomposition
- Record-check bias (v1; simple, but consent and linkage handling need design)
- PPM / SMUB
- FMI for unit nonresponse (v1; needs an imputation model in the closed list)
- MNAR tipping points
- Capture–recapture
- Linkage error
- Nonprobability samples and pseudo-weights
- Any total-error or MSE summary
- Any single quality score
- Any ranking of interviewers or coders
- Any deletion of "low-quality" respondents

### The flow

```
1 DECLARE   design.yaml (shared with EstimatoR), codebook.yaml,
            datadesign.yaml (rungs D0-D9 + attestations).
                 │
2 CHECK     R validates each declaration: dispositions map to AAPOR
            codes; auxiliaries are present for nonrespondents; skip
            universes reference real items; the reinterview id links;
            the interviewer pool variable exists; for D4, assignment
            is tested against frame variables within pools.
                 │
3 GATE      An eligibility matrix: each indicator is AVAILABLE,
            AVAILABLE WITH CAVEAT, or REFUSED (with the missing rung
            named). Shown to the user before anything is computed.
                 │
4 PROVE     Where possible, reproduce one published figure: the
            producer's documented response rate, or a documented
            weighted total. Same idea as EstimatoR step 3.
                 │
5 COMPUTE   Registered R indicators only. Small cells suppressed.
            Interviewer- and coder-level rows never leave R.
                 │
6 EXPLAIN   The model receives the result table plus the indicator
            card: estimand, data design used, allowed sentences,
            forbidden claims, the conventions and their sources.
            R checks the text for forbidden phrases ("representative",
            "unbiased", "valid instrument", "mode effect" without D6,
            "nonresponse bias" from N2/N3) and for unknown numbers.
                 │
7 RECORD    Declaration ids, data ids, indicator versions, arguments,
            R code, the eligibility matrix, and the refusals.
```

Call budget [I]: one explanation call per indicator group, plus one supervisor call for the whole profile. That is roughly 4 to 8 calls a run, inside the 300-per-4-hours cap. Every computation runs in one blocking R process with no background jobs. For a 20k-respondent file the heaviest v0 item is the R-indicator glm, which takes seconds [I, not timed].

### Known-answer certification in v0

Every v0 indicator has an exact known-answer test of the kind in "What I verified", plus a refusal test: the indicator must refuse when its rung is undeclared. The AAPOR rates must reproduce the AAPOR calculator's example. Interviewer ρ must equal the ANOVA estimator on a balanced file.

---

## B. The honest limits

1. **What is not identifiable from the survey alone** [C] (Groves et al. 2009; Biemer and Lyberg 2003):
   - Nonresponse bias on y: only bias on auxiliaries, and bounds or ranges under models.
   - Coverage bias: there are no data on the noncovered.
   - Response bias: no truth.
   - Specification error.
   - Mode measurement effects in non-randomised designs.
   - Interviewer effects without interpenetration (identified only up to confounding).
   - Simple response variance without replication.

   Everything a single file yields for measurement (M1 to M6) is an indicator of *risk* or *consistency*, not an estimate of error.
2. **Total-error summaries.** MSE(θ̂) = Var(θ̂) + (Σ_k B_k)², with covariance terms between components [C]. Four problems:
   - The components come from different subsamples and designs, often from other surveys, and their covariances are almost never estimable.
   - Biases are usually bounds or ranges, not points.
   - An estimated squared bias is itself biased upward: E(B̂²) = B² + Var(B̂). A naive MSE overstates bias unless that term is subtracted, and it can then go negative [C as algebra; the correction is standard in MSE estimation].
   - Every MSE is **specific to one estimate**.

   The tool may show an MSE only for a named estimate, with the components it contains listed, and with the excluded components named as "not estimated". It does not do this in v0.
3. **Why a single quality score is indefensible:**
   - Quality is multidimensional: fitness for use covers relevance, accuracy, timeliness, accessibility, interpretability and coherence [C] (Brackstone 1999, *Survey Methodology*; SURV621 heading "Dimensions of data quality (Brackstone)").
   - Accuracy is estimate-specific [C].
   - The components are on incommensurable scales, and some are unidentified [C].
   - Any weighting of components is arbitrary [I].
   - A score invites optimising the score, for example raising RR at the cost of bias (Groves and Peytcheva 2008) [C for the RR–bias disconnect; I for the gaming argument].
   - Traffic lights inherit all of this and hide it.
4. **What the tool says when the design cannot support an estimate.** A fixed template [I]: "This file does not contain [named rung]. Without it, [indicator] cannot be estimated, because [one-line reason]. What this file can show instead is [nearest available indicator, with its own limit]. To estimate it you would need [design], for example [one concrete design]." It is recorded as a refusal in the run record, so absence of an indicator is visible, not silent.

---

## C. EvaluatR versus EstimatoR

### Recommendation

[I] **Separate apps, one shared declaration layer.**

- **Share:** `design.yaml`, its CHECK and PROVE steps (one module, one test suite), the registered sampling-variance calculations, the indicator and method cards, the run record format, and the tag scheme (Computed, Cited, Unverified).
- **EvaluatR adds:** `codebook.yaml` and `datadesign.yaml`, and EstimatoR can read them (for example, to caveat an estimate whose items have a high item nonresponse rate).
- **Hand-off:** EvaluatR's profile id can be attached to an EstimatoR report as a "data quality" section. EstimatoR can link to EvaluatR from any estimate ("check the quality of the inputs to this number").

### Why

- The jobs differ. EstimatoR answers "what is the value of θ and how precise?". EvaluatR answers "how much can any θ from this file be trusted, and in which respects?".
- The inputs differ: gross sample, paradata, reinterview, double-coding.
- The failure modes differ. EstimatoR's is a wrong declaration. EvaluatR's is an over-claimed interpretation, such as "bias" from an indicator of risk.
- The users differ: analysts on one side, survey managers and methodologists on the other.
- EvaluatR handles personnel-sensitive interviewer data, which should not sit in an analyst's estimation app.
- DrSvyR's three-pages-per-tool rule and the one-blocking-process limit both favour small apps.

### The argument against, stated fairly

- Users will need both in one sitting: weighting diagnostics directly change which estimates to trust.
- Two apps means the declaration can drift between them if it is ever copied rather than referenced.
- The boundary is fuzzy: deff, weight variation and FMI belong to both.
- One app with two modes avoids a second deployment and a second approval request.

**My answer:** the drift risk is controlled by a shared file with a content hash recorded in both apps' run records, and the fuzziness by the rule "EvaluatR owns diagnostics, EstimatoR shows only the per-estimate subset". If the Connect administrators charge per app, or approvals are per app, a single app with two modes is acceptable provided the modes do not share a model conversation, and interviewer-level data never load in estimation mode.

---

## D. Coursework grounding

The source was the h2, h3 and h4 headings of `*_reference.html` in each folder under `D:\repos\klinares.github.io\courses`. I read headings only, never course text. Page content may cover more than the headings show.

| Indicator family | Courses whose headings ground it |
|---|---|
| TSE and MSE framing, bias against variance | SURV720 ("Mean Squared Error and the Bias–Variance Split", "Decomposing Mean Squared Error"), SURV721, SURV621, SURV625, SURV626, SURV670 |
| AAPOR rates, dispositions, eligibility, weighted and cumulative rates (N1) | SURV720 ("AAPOR Response Rates (RR1–RR4)"), SURV621 ("RR1–RR6", "Weighted unit response rates", "Cumulative (overall) response rate"), SURV745 ("Outcome rates, disposition codes, and eligibility", "Adjustment for unknown eligibility") |
| Nonresponse bias, deterministic and stochastic (N2), MI and FMI (N4, W5, E3) | SURV721 ("Deterministic nonresponse bias", "Stochastic (response-propensity) nonresponse bias", "MCAR, MAR, MNAR", "MICE"), SURV720, SURV701, SURV625 |
| Coverage bias and ratios (C1, C2), capture–recapture (C4) | SURV720 ("Coverage Bias", "Coverage and Nonresponse Bias from Subgroup Means"), SURV621, SURV622 ("Capture–recapture") |
| Weighting, calibration, trimming, cells and propensity (W1–W4) | SURV745, SURV701, SURV720 ("Raking", "Nonresponse Weighting by Adjustment Class"), SURV740 ("Raking and generalized regression", IPW, propensity balance), SURV621 |
| Design effect, roh, effective n (S2, S3) | SURV701 ("Design-effect decomposition"), SURV625, SURV626 ("unequal weighting effect"), SURV745 ("Measure of homogeneity") |
| Reliability and validity, true score model (M1, V4) | SURV720 ("Classical True Score Model", "Reliability", "Validity–Reliability Relationship", "Attenuation in Regression"), SURV670, SURV622 ("Evaluating measurement quality") |
| CFA, invariance, LCA (V2, V3, M12) | SURV617 ("Multiple Group Analysis (MGA) and Measurement Invariance", "Latent Class Analysis", "SEM/LCA under Complex Samples"), SURV721 ("Psychometric measurement models (IRT, CFA, LCA)"), SURV632 ("Reporting heterogeneity and measurement invariance") |
| Interviewer variance (M6, M13) | SURV720 ("Interviewer Variance and Intraclass Correlation", "Design Effect (Interviewers and Coders)"), SURV617 ("Interviewer-Effects Unconditional Model and Intra-Interviewer Correlation"), SURV621, SURV622 |
| Response process, satisficing, response styles, rounding, order effects (M2–M5, M10) | SURV632 (four-stage model, "Survey satisficing", "rounding and visual analog scales", "response styles", "response-order effects", "social desirability"), SURV621, SURV720 ("Respondent Factors and Satisficing") |
| Mode effects (M9) | SURV621 ("Mode effects and selection effects"), SURV740 (potential outcomes, for the causal framing) |
| Coding and processing (P1, P2, P5) | SURV632 ("Coding quality: reliability, validity, coder rules, and clustering"), SURV720 ("Processing Error", "Coding Open Responses and AI/NLP"), SURV622 (Fellegi–Sunter, confusion matrix), SURV613, SURV751, SURV617 (classification metrics) |
| Paradata (D1) | SURV622 ("Paradata") |
| Record check and linkage (M8) | SURV622 ("Decomposition of bias in linked survey/administrative data", "Consent (linkage) bias") |
| Visualisation of the profile | SURV752 (Cleveland and McGill ranking, small multiples, dot charts, bullet graph), SURV727 |

**Gaps.** No course heading mentions any of the following, so the literature must ground them: R-indicators, MTMM or SQP, straightlining, speeding or response times, acquiescence, reinterview or the index of inconsistency, kappa or Krippendorff, fraction of missing information, breakoff, or heaping indices such as Whipple. ExpeRt's abstain list should include these unless the store has passages on them [I].

---

## E. Blind spots and indefensible claims, each with a control

| # | Blind spot or indefensible claim | Control |
|---|---|---|
| 1 | Presenting a response rate as a quality or bias measure | The RR card carries a fixed sentence citing Groves and Peytcheva 2008. "Bias" is a forbidden word next to RR. RR is never colour-coded |
| 2 | Calling respondent–sample differences on auxiliaries "nonresponse bias of the survey" | N2 and N3 output is labelled "differences on frame variables". The R text check blocks "nonresponse bias" unless a declared y-level method (v1) ran |
| 3 | Interviewer ρ from a non-interpenetrated design called an "interviewer effect" | Label set by `datadesign.yaml`: without the D4 attestation and the within-pool balance check, the only allowed label is "between-interviewer variance, confounded with area and caseload" |
| 4 | Ranking, naming or flagging individual interviewers or coders | No per-interviewer output in v0. Interviewer-level rows never reach the model. A test fails if they do |
| 5 | Alpha read as reliability or validity of the instrument; acquiescence inflating alpha | Alpha is always shown beside omega, with the card's caveat. "Reliable instrument" and "valid" are forbidden phrases. Alpha is shown with the ARS index where available |
| 6 | Deleting straightliners or speeders to "clean" the data | The tool never deletes. It shows estimates with and without flagged cases, and the threshold used |
| 7 | Literature conventions presented as standards (α ≥ .70, CFI ≥ .95, ΔCFI ≤ .01, RR targets, I < 20) | Every threshold on a card carries a "convention" tag and its source. The model may not say "meets the standard" |
| 8 | Balance on calibration variables offered as evidence of good weighting | The W3 table is split into "constraints (by construction)" and "independent checks". The model sees only the second as evidence |
| 9 | Group differences in a mixed-mode file called mode effects | Without D6 the label is "difference between mode groups". With D6 it is "mode-system effect". The measurement-only label needs a declared assumption, repeated in the text |
| 10 | Comparing R-indicators across surveys or waves with different auxiliaries or sample sizes | R is reported with its auxiliary set, n, bias-adjusted value and SE. A comparison is refused unless the auxiliary sets match |
| 11 | A single quality score, grade or traffic light | Not implemented. The closed list contains no aggregating calculation. A test asks for one and expects a refusal |
| 12 | Indicators that ignore the design (unweighted rates, `lmer` without weights, lavaan without clustering) passed off as population statements | Each card states "design-based", "weighted descriptive" or "model-based, design ignored". Weighted and unweighted versions are shown where they differ |
| 13 | Forking paths: hundreds of items, groups and interviewers tested, and the extremes reported | The indicator set is fixed in the declaration before the run. The tool reports all results, not the selected ones, and applies `p.adjust` (FDR) where tests are made |
| 14 | Treating a record source as truth; ignoring linkage consent selection | The M8 card says "relative to [source]". It reports consent and link rates and a consenter–nonconsenter comparison on available variables |
| 15 | A reconciled or remembered reinterview treated as independent | `datadesign.yaml` attestation of independence and reinterview type. A reconciled reinterview routes to bias, never to SRV or I |
| 16 | Errors in the indicator itself: bad paradata clocks, missing codes read as values, skip logic ignored | CHECK refuses without a missing-code map and skip universes. Paradata sanity checks (negative durations, gaps, timezones) run before speeding |
| 17 | Estimate-specific quantities (deff, FMI, bias) generalised to "the survey" | Each is reported per named estimate. Summaries are labelled "average over these k estimates" |
| 18 | Model explanation overreach ("the data are of high quality", "representative") | Closed vocabulary of interpretations per card, a forbidden-phrase check in R, `unknown_numbers()` after its tightening (file 04), and a supervisor call that sees the card and the table |
| 19 | Disclosure through quality tables: small cells, interviewer caseloads, rare-category heaping | Same suppression rules as EstimatoR, with interviewer- and coder-level tables suppressed from export |
| 20 | Assuming the work environment can run these packages | v0 is built on survey and base stats. lme4, psych, irr and lavaan are optional modules that switch on only if `requireNamespace()` succeeds and the package is on the approved list |

---

## Sources named here (standard references, cited from memory unless marked)

- AAPOR (2023). *Standard Definitions: Final Dispositions of Case Codes and Outcome Rates for Surveys*, 10th ed. [edition checked by web search]
- Amaya, A., Biemer, P. P. and Kinyon, D. (2020). Total error in a big data world. *JSSAM* 8(1): 89–119.
- Andridge, R. R. and Little, R. J. A. (2011). Proxy pattern-mixture analysis for survey nonresponse. *JOS* 27(2).
- Baumgartner, H. and Steenkamp, J.-B. E. M. (2001). Response styles in marketing research. *JMR* 38(2).
- Bethlehem, J. (1988). Reduction of nonresponse bias through regression estimation. *JOS* 4(3).
- Biemer, P. P. (2010). Total survey error: design, implementation, and evaluation. *POQ* 74(5).
- Biemer, P. P. (2011). *Latent Class Analysis of Survey Error*. Wiley.
- Biemer, P. P. and Lyberg, L. E. (2003). *Introduction to Survey Quality*. Wiley.
- Brackstone, G. (1999). Managing data quality in a statistical agency. *Survey Methodology* 25(2).
- Campbell, D. T. and Fiske, D. W. (1959). Convergent and discriminant validation by the multitrait-multimethod matrix. *Psychological Bulletin* 56(2).
- Davidov, E., Meuleman, B., Cieciuch, J., Schmidt, P. and Billiet, J. (2014). Measurement equivalence in cross-national research. *Annual Review of Sociology* 40.
- de Leeuw, E. D. (2005). To mix or not to mix data collection modes in surveys. *JOS* 21(2).
- Gabler, S., Häder, S. and Lahiri, P. (1999). A model based justification of Kish's formula for design effects for weighting and clustering. *Survey Methodology* 25(1).
- Greszki, R., Meyer, M. and Schoen, H. (2015). Exploring the effects of removing "too fast" responses and respondents from web surveys. *POQ* 79(2).
- Groves, R. M. (2006). Nonresponse rates and nonresponse bias in household surveys. *POQ* 70(5).
- Groves, R. M. and Peytcheva, E. (2008). The impact of nonresponse rates on nonresponse bias. *POQ* 72(2).
- Groves, R. M., Fowler, F. J., Couper, M. P., Lepkowski, J. M., Singer, E. and Tourangeau, R. (2009). *Survey Methodology*, 2nd ed. Wiley.
- Hansen, M. H., Hurwitz, W. N. and Bershad, M. A. (1961). Measurement errors in censuses and surveys. *Bulletin of the ISI* 38(2).
- Heitjan, D. F. and Rubin, D. B. (1991). Ignorability and coarse data. *Annals of Statistics* 19(4).
- Jäckle, A., Roberts, C. and Lynn, P. (2010). Assessing the effect of data collection mode on measurement. *International Statistical Review* 78(1).
- Kim, Y., Dykema, J., Stevenson, J., Black, P. and Moberg, D. P. (2019). Straightlining: overview of measurement, comparison of indicators, and effects in mail–web mixed-mode surveys. *Social Science Computer Review*, DOI 10.1177/0894439317752406 (volume and pages not confirmed).
- Kish, L. (1962). Studies of interviewer variance for attitudinal variables. *JASA* 57.
- Kish, L. (1992). Weighting for unequal Pi. *JOS* 8(2).
- Little, R. J. A. and Vartivarian, S. (2005). Does weighting for nonresponse increase the variance of survey means? *Survey Methodology* 31(2).
- Little, R. J. A., West, B. T., Boonstra, P. S. and Hu, J. (2020). Measures of the degree of departure from ignorable sample selection. *JSSAM* 8(5).
- McNeish, D. (2018). Thanks coefficient alpha, we'll take it from here. *Psychological Methods* 23(3).
- O'Muircheartaigh, C. and Campanelli, P. (1998). The relative impact of interviewer effects and sample design effects on survey precision. *JRSS A* 161(1).
- Peytchev, A. (2009). Survey breakoff. *POQ* 73(1).
- Sakshaug, J. W. and Kreuter, F. (2012). Assessing the magnitude of non-consent biases in linked survey and administrative data. *Survey Research Methods* 6(2).
- Saris, W. E. and Gallhofer, I. N. (2014). *Design, Evaluation, and Analysis of Questionnaires for Survey Research*, 2nd ed. Wiley.
- Saris, W. E., Satorra, A. and Coenders, G. (2004). A new approach to evaluating the quality of measurement instruments: the split-ballot MTMM design. *Sociological Methodology* 34.
- Schouten, B., Cobben, F. and Bethlehem, J. (2009). Indicators for the representativeness of survey response. *Survey Methodology* 35(1): 101–113. [checked by web search]
- Schouten, B., Shlomo, N. and Skinner, C. (2011). Indicators for monitoring and improving representativeness of response. *JOS* 27(2).
- Shlomo, N., Skinner, C. and Schouten, B. (2012). Estimation of an indicator of the representativeness of survey response. *Journal of Statistical Planning and Inference* 142(1). [outlet from memory; NV]
- Sijtsma, K. (2009). On the use, the misuse, and the very limited usefulness of Cronbach's alpha. *Psychometrika* 74(1).
- Vannieuwenhuyze, J., Loosveldt, G. and Molenberghs, G. (2010). A method for evaluating mode effects in mixed-mode surveys. *POQ* 74(5). [outlet from memory; NV]
- Wagner, J. (2010). The fraction of missing information as a tool for monitoring the quality of survey data. *POQ* 74(2).
- West, B. T. and Blom, A. G. (2017). Explaining interviewer effects: a research synthesis. *JSSAM* 5(2).
- West, B. T. and Olson, K. (2010). How much of interviewer variance is really nonresponse error variance? *POQ* 74(5).
- Wolter, K. M. (2007). *Introduction to Variance Estimation*, 2nd ed. Springer.

Web sources used for the two checks: [AAPOR Standard Definitions 10th edition PDF](https://aapor.org/wp-content/uploads/2023/05/Standards-Definitions-10th-edition.pdf), [AAPOR Response Rates Calculator page](https://aapor.org/response-rates/), [Schouten, Cobben and Bethlehem 2009, Statistics Canada](https://www150.statcan.gc.ca/n1/en/pub/12-001-x/2009001/article/10887-eng.pdf).
