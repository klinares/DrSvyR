# 05 · R packages

One list of every R package that is either about survey research or named in your coursework: [data/r_packages_compiled.csv](data/r_packages_compiled.csv), 561 rows.

## How the list was built

Two sources, joined on package name.

| Source | What it is | Who made it |
|---|---|---|
| Landscape review | Survey-methods packages from the CRAN task views and survey package ecosystem, each given an arm and a task | A Sonnet 5.5 research agent with web access. Report: [research/08](research/08_cran_survey_packages.md) |
| Census | Every package named in your own files | I ran it. Report: [research/04](research/04_r_package_census.md). Scripts: `data/scan_r_packages.R` and `data/compile_r_packages.R` |

The census read 384 source files (190 coursework, 92 in DrSvyR tools, 102 in your other projects), the code blocks of your 18 course reference pages, and the package column of the SurvAI catalog. It records package names and counts. It copies no code, text or data.

Columns worth knowing:

- `group` puts each package in one of five bins (table below).
- `arm` and `task_or_role` say what it is for. Arm and task come from the landscape review. Role is my own grouping of general-purpose packages.
- `n_courses` and `courses` say where you met it.
- `cran_status` and `installed_here` say whether it can be installed today and whether this machine has it.
- `top_functions` lists the functions you called with `pkg::fn()`.

## The headline numbers

| Group | Packages |
|---|---:|
| Survey methods, used in your coursework | 45 |
| Survey methods, used only in your tools or projects | 5 |
| Survey methods, not used yet | 219 |
| General purpose, used in your coursework | 212 |
| General purpose, used only in your tools or projects | 80 |
| **Total** | **561** |

Three findings matter for the department.

**1. Your survey toolkit is small and concentrated.** Of 269 survey-methods packages, your coursework names 45, and the core is about a dozen: survey, srvyr, PracTools, sampling, SDAResources, mice, lavaan, psych, poLCA, RecordLinkage, Matching, brms. That is good news for grounding. A doctoral-student skill can be tied to functions you were actually taught, in packages you have installed.

**2. Whole task areas have no package in your coursework.**

| Arm | Task | Packages in the landscape | Named in coursework |
|---|---|---:|---:|
| Representation | Estimation and variance | 34 | 11 |
| Representation | Nonresponse and missing data | 26 | 5 |
| Representation | Sample design and selection | 21 | 4 |
| Representation | Small area estimation and MRP | 16 | 4 |
| Representation | Weighting and calibration | 19 | **0** |
| Measurement | Psychometrics and latent variables | 35 | 7 |
| Measurement | Data collection and paradata | 11 | **0** |
| Measurement | Disclosure control and synthetic data | 12 | **0** |
| Measurement | Processing and editing | 10 | **0** |
| Measurement | Questionnaire experiments and conjoint | 11 | **0** |
| Found data | Nonprobability and data integration | 21 | 4 |
| Cross-cutting | Data access and labelled data | 28 | 5 |
| Cross-cutting | Text and language-model tooling | 13 | 4 |
| Cross-cutting | Reporting and graphics | 8 | 1 |
| Cross-cutting | Indicators and tables | 4 | **0** |

The weighting zero needs care. You were taught weighting with the survey package's own functions (`rake`, `calibrate`, `postStratify`, `trimWeights`), so the skill is there. What is missing is the dedicated tooling, above all svrep for replicate weights.

The four measurement zeros match the thin shelves in the store. The measurement arm has ideas and very little to run.

**3. The general-purpose packages are mostly machine learning.** 47 of the 212 are machine learning, followed by graphics (30) and regression (28). SURV613 alone names 68 packages and SURV727 names 59. This is the "statistics core" that makes the third arm look large.

## Your survey-methods toolkit

The 45 packages your coursework names, plus the 5 that appear only in your tools and projects (marked +).

| Arm | Task | Packages | Courses |
|---|---|---|---|
| Representation | Sample design and selection | PracTools, sampling, SDAResources, pps | SURV625, 626, 745 |
| Representation | Estimation and variance | survey, srvyr, svylme, jtools, lme4, tidycensus, tableone, gt, gtsummary, Hmisc, srvyrexploR, mitools+ | SURV617, 625, 701, 721, 740, 745 |
| Representation | Nonresponse and missing data | mice, VIM, miceRanger, mixgb, naniar | SURV701, 721 |
| Representation | Small area estimation and MRP | brms, rstanarm, bayesplot, tidybayes | SURV721, 740 |
| Measurement | Psychometrics and latent variables | lavaan, lavaan.survey, semTools, semPlot, psych, poLCA, nlme, mirt+ | SURV616, 617 |
| Found data | Nonprobability and integration | Matching, ipw, MatchIt, RecordLinkage | SURV622, 740 |
| Cross-cutting | Data access and labelled data | haven, foreign, labelled, sjlabelled, censusapi | SURV617, 622, 701, 727, 752 |
| Cross-cutting | Text and language models | quanteda, tidytext, tm, topicmodels, ellmer+, ollamar+, stm+ | SURV622, 727 |
| Cross-cutting | Graphics | ggplot2 | 12 courses |

"Coursework" here means your course files, the course reference pages, and the store. The store includes the private textbook and added readings, which is the only place pps, MatchIt and rstanarm appear.

I filed the four Bayesian packages under MRP because that is their main survey use. Your courses may have used them for something else. The store has only 5 passages on MRP.

## Function names I checked

Before any skill file names a function, the name should be checked against the installed package. I did that for the four core packages on this machine (R 4.6.1).

| Package | Version | Functions confirmed as exported |
|---|---|---|
| survey | 4.5 | `svydesign`, `svrepdesign`, `as.svrepdesign`, `svymean`, `svytotal`, `svyratio`, `svyby`, `svyquantile`, `svyglm`, `svycontrast`, `svyciprop`, `svychisq`, `svyttest`, `rake`, `calibrate`, `postStratify`, `trimWeights`, `withReplicates`, `degf`, `deff`, `SE`, `regTermTest`, `svytable`, `twophase` |
| srvyr | 1.3.1 | `as_survey_design`, `as_survey_rep`, `survey_mean`, `survey_total`, `survey_prop`, `survey_ratio`, `survey_quantile`, `survey_median`, `survey_count`, `cascade`, `interact` |
| PracTools | 1.7.5 | `nCont`, `nProp`, `nContMoe`, `nPropMoe`, `nDep2sam`, `nProp2sam`, `nDomain`, `nLogOdds`, `nWilson`, `strAlloc`, `clusOpt2`, `clusOpt3`, `clusOpt2fixedPSU`, `deff`, `deffK`, `deffH`, `deffCR`, `deffS`, `BW2stagePPS`, `BW2stageSRS`, `BW3stagePPS`, `gammaFit`, `gamEst`, `NRadjClass`, `pclass`, `NRFUopt`, `wtdvar`, `CVcalc2`, `CVcalc3` |
| sampling | 2.11 | `strata`, `cluster`, `mstage`, `srswor`, `UPsystematic`, `UPbrewer`, `inclusionprobabilities`, `calib`, `HTestimator`, `getdata` |

Two names that came up in the research do not exist and must not go into a skill file: `survey::subset.survey.design` is not exported (use `subset()` on a design object), and `sampling::balancedcube` does not exist.

This check is a small picture of why the department needs R-run checks. Two plausible function names were wrong, and only running code found them.

## Packages worth a look, by gap

Not recommendations to install. Each one fills a gap named above. Titles are CRAN's own. None is installed on this machine.

| Gap | Package | CRAN title |
|---|---|---|
| Replicate weights for EstimatoR | svrep | Tools for Creating, Updating, and Analyzing Survey Replicate Weights |
| Survey model diagnostics | svydiags | Regression Model Diagnostics for Survey Data |
| Design-aware cross-validation | surveyCV | Cross Validation Based on Survey Design |
| Small area estimation | sae | Small Area Estimation |
| | emdi | Estimating and Mapping Disaggregated Indicators |
| Nonprobability samples | nonprobsvy | Inference Based on Non-Probability Samples |
| | weightflow | Weighting Probability and Non-Probability Survey Samples with Recipe-Aware Replicate Variances |
| Dual frames | Frames2 | Estimation in Dual Frame Surveys |
| Record linkage | reclin2 | Record Linkage Toolkit |
| | fastLink | Fast Probabilistic Record Linkage with Missing Data |
| Disclosure control | sdcMicro | Statistical Disclosure Control Methods for Anonymization of Data and Risk Estimation |
| | synthpop | Generating Synthetic Versions of Sensitive Microdata for Statistical Disclosure Control |
| Editing | validate | Data Validation Infrastructure |
| | errorlocate | Locate Errors with Validation Rules |
| Careless responding | careless | Procedures for Computing Indices of Careless Responding |
| Item bias | lordif | Logistic Ordinal Regression Differential Item Functioning using IRT |
| Sample size | samplesize4surveys | Sample Size Calculations for Complex Surveys |
| Stratification | SamplingStrata | Optimal Stratification of Sampling Frames for Multipurpose Sampling Surveys |

Their vignettes are also a way to stock a thin shelf: they are openly licensed with the package, they explain the method, and they come with code that runs. Check each licence before adding one to the store.

## The agent packages

All four are on CRAN as of 21 December 2026. None is installed here.

| Package | CRAN version | CRAN title | On this machine |
|---|---|---|---|
| btw | 1.5.1 | A Toolkit for Connecting R and Large Language Models | Source checkout at `D:\repos\BTW` |
| commons | 0.2.1 | AI Agents for Data Analysis | Source checkout at `D:\repos\commons` |
| vitals | 0.4.1 | Large Language Model Evaluation | Not present |
| mcptools | 1.0.3 | Model Context Protocol Servers and Clients | Not present |
| ellmer | home has 0.4.2 | Chat with Large Language Models | Installed. commons needs 0.5.1 or later |
| shinychat | home has 0.4.0 | | Installed. commons needs 0.5.1 or later |

Being on CRAN makes them installable at home. It does not put them on your work list of approved packages, and it does not settle the DrSvyR norm against new packages. That is decision 7 in the [README](README.md).

One of them is ruled out at work whatever you decide: commons imports `duckdb` and `ragnar`, and your notes say work Connect cannot install `duckdb`. btw's file formats need no package, and vitals would only run in tests. See [04_expert_and_estimator.md](04_expert_and_estimator.md).

## Housekeeping the census turned up

- **Nine packages you used are no longer on CRAN:** vip, RSocrata, DMwR, ggdark, CGPfunctions, fastAdaboost and lavaan.survey in coursework, plus SASxport and ggmosaic in projects. Code in the store that loads them will not run from a clean install. A build step that runs the store's code blocks would flag these automatically.
- **Five were never on CRAN,** so they come from GitHub or another source: mlforsocialscience, bulletchartr, ganttrify, xgboostExplainer and srvyrexploR. The last one is the data package for the tidy survey book and appears in 11 store code blocks.
- **One name I could not match:** `gtleExtra` in SURV740. Probably a typo for gtExtras, which is on CRAN. That is my guess.
- **PracTools is misspelt twice:** `Practools` in SURV701 and `pracTools` in SURV745. R is case sensitive, so those lines fail as written.
- **Coursework uses parallel code.** furrr appears in 4 courses and parallel in 3. DrSvyR forbids both. Skill files generated from coursework must not carry that pattern into a tool.
- **Coursework installs packages on the fly.** pacman appears in 13 courses. That is not allowed on Connect, so generated code should use `library()`.

## Limits

- The census counts files that name a package, not how heavily the package is used.
- The store's code blocks are the same coursework in another form. Do not add the store column to the coursework column.
- "Not used yet" is not "should use". Most of the 219 are narrow tools.
- Arm and task labels were assigned by a research agent, one label per package. I removed three packages that were misfiled (calibrate, rrapply, collapse) and changed four labels. The rest I did not review one by one.
- A few general-purpose rows have no role because I did not recognise the package well enough to label it: bruceR, paramtest, verification, priceR.
