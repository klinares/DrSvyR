# 05. Inventory of other repositories under D:\repos, judged for survey relevance

Scope: 17 repositories listed by the lead. Read-only. Nothing was run, no model or API was called, no data values were printed. Dates are the newest .R/.qmd/.Rmd/.md/.py file (git "last modified" not used). Counts exclude .git, renv, node_modules, _site, *_files, *_cache.

Store check: `D:\repos\DrSvyR\SurvAI_Expert\data\catalog\manifest.csv` was parsed with R (`read.csv`). It has 473 documents: source jpsm 434, tidysurvey 17, sampling 12, added 6, training 3, practools 1. **None of the 17 repositories below appears in the manifest** (searched id, original and markdown columns for each repository name and for Cochran, Detroit, LAPOP, swolca, lca, mrp, raking). The only overlap is content: `Moneyball_FC/tidy-survey-book` is a copy of the Tidy Survey Analysis in R book, and `tidysurvey/*` (17 docs) is already in the store.

Git remotes (from .git/config): `baysc` is a clone of a third-party package (smwu/baysc); `jasa` is a clone of the quarto-journals/jasa template; all others point to the owner's own GitHub; `scratchbuild` has no remote.

## 1. Summary table

| Repo | What it is | Relevance | Arm / error source | Maturity | Newest src |
|---|---|---|---|---|---|
| weighted_and_biased | Umbrella of 4 survey-method projects: mode bridge (phone vs face-to-face), Mali violence/favourability multilevel + design-based, silicon-sampling MRP, TSE talk | HIGH | Representation (coverage, nonresponse, adjustment, MRP), Measurement (mode) | Mode bridge and Mali: finished on simulated fixtures, awaiting real data; MRP: in progress | 2026-12-07 |
| weighted_inference_survey_estimation (WISE) | Design-based latent class and factor analysis with jackknife (JKn) replicate variance, bias-corrected assignment, LLM segment labels | HIGH | Measurement model plus representation (design variance) | Finished engine, no tests | 2026-09-21 |
| michigan-teen-survey-design | Two-stage stratified PPS school/student sample design (SURV625 team project) | HIGH | Representation: sampling, allocation, variance | Finished | 2026-05-05 |
| eight-mile-sample | Three-stage area probability sample of Detroit with composite MOS, domain rates, weighting plan, TSL/JRR plan (SURV745) | HIGH | Representation: frame, sampling, nonresponse adjustment, variance | Finished | 2026-05-04 |
| baysc | Third-party R package: Bayesian survey-weighted (supervised) latent class analysis | MEDIUM-HIGH (as a dependency, not owner work) | Measurement model with weights; variance adjustment | Finished package, 235 lines of tests | 2026-12-08 |
| UM-IHC_summer_2025 | LLM-in-questionnaires literature, Tourangeau-based talk, LLM coding of open text example, early Claude helper scripts | MEDIUM-HIGH | Measurement (response process), found data (LLM coding) | Finished talk; code is stub-level | 2026-05-06 |
| hot_topic | Topic modeling (STM) plus LLM stance detection on text, with sampling-weighted estimates; Shiny app for Posit Connect; testthat tests | HIGH for found-data arm | Found data / text, measurement of LLM labels | Stance: finished with 30 tests; topics: in progress | 2026-11-16 |
| Latent_to_Language | LLM item imputation with psychometric prompts vs mixgb and miceRanger, 5-fold CV, IRT/CFA | HIGH (measurement and processing, LLM) | Measurement/processing (imputation), item nonresponse | Finished manuscript | 2026-10-18 |
| ask-the-rotarians | Real membership survey pipeline: Qualtrics clean, codebook, dashboard, local-LLM thematic coding of open ends | MEDIUM-HIGH | Measurement (open-end coding), processing | Finished for 2026 cycle | 2026-04-17 |
| MMR_dropout_XGBoost | Tidymodels classification of vaccination dropout from MICS Afghanistan | MEDIUM | Found data / ML on survey data (design not used) | Finished paper | 2026-05-05 |
| DOGE_Days_R_Over | Reddit scrape, 400 hand-coded stances, 13 ML models, 2 local LLMs | MEDIUM | Found data (social media), LLM coding vs hand coding | Finished | 2026-05-04 |
| Moneyball_FC | Cross-classified multilevel model of player market value; contains copy of the tidy-survey-book | LOW (multilevel only) | none (multilevel modeling skill) | Finished | 2026-05-29 |
| airwars_scraping_project | Scrape Airwars incident pages into SQLite, analyse | LOW-MEDIUM | Found data: scraping | Finished (older) | 2025-03-13 |
| Who_let_the_dogs_stat | Dog-breed Quarto dashboard (SURV752 viz) | LOW | Visualization only | Finished | 2026-05-05 |
| jasa | Quarto JASA journal template (third party) | NONE | Authoring format | Template | 2026-07-20 |
| klinares | GitHub profile README (generated) | NONE | Lists selected projects | Generated | 2026-10-19 |
| scratchbuild | Unity/World Tour game build artifacts (29k png, 4.7k .cs) | NONE | not survey | n/a | 2026-12-18 |

## 2. Fuller profiles (the six priority repositories)

### 2.1 weighted_and_biased
Files (excluding data caches): about 13 R, 2 qmd, 6 md, 11 rds, 11 csv, 9 parquet, 2 pdf, 1 pptx. Four sub-projects. The top-level README is **stale**: it describes "Design-Weighted LCA" and "LCA-to-ML" manuscripts that are not in this folder (the LCA work now lives in WISE). Required-package line in README (`poLCA`, `clue`, `ranger`) does not match the folders present.

**a. `mode_bridge/` (newest, 2026-12-07, `analysis.qmd`, `PROMPT.md`, `R/simulate_data.R`)**
Decides whether a telephone wave can continue a face-to-face trend (three F2F waves, one phone wave a year later). Steps as coded:
1. Same-instrument check (a person answers; `cfg$same_instrument`).
2. Reference check: last F2F wave against population by region and area; owner-versus-everyone gap stability across waves.
3. Reweight the phone wave to F2F phone owners, two ways: raking (`survey::rake`) to the reference owners' margins, and propensity classes (logit or ranger, 5 classes, reference share over phone share).
4. Balance in SMD units, weighting design effects (`deff_w`).
5. Placebo items (0/1 items that should not move) compared with F2F owners.
6. Decomposition: observed change = coverage + selection + residual, for two methods and three treatments of nonanswers (`y_low`, `y_valid`, `y_high`); residual (true change plus mode effect) is deliberately never split. Tolerances in `cfg$tol` (ref .05, smd .10, deff 2, placebo .05, methods .03, dk .05). A verdict is printed from the six checks.
`PROMPT.md` is a hand-off that tells a coding assistant to apply the workflow to the real data without changing checks or tolerances and to stop and ask on defined conditions. Data in the repo are simulated (`survey_sim.rds`, `population_example.csv`; the PROMPT says to delete them).
- (a) Reference documents: the six-check logic, the decomposition identity, the "stop and ask" list, and PROMPT.md as a model of a worker-agent brief.
- (b) Trusted functions: `deff_w`, `balance`, the `est()` helper, raking-target construction and propensity-class weighting (all inline in the .qmd, would need extraction).
- (c) Evaluation cases: the simulator has known generating parameters, so true coverage, selection and residual components are known. A decomposition recovery test is a genuine known-answer case.

**b. `violence_favorability/` (2026-10-26; `analysis.qmd`, `MODELING_NOTES.md`, `R/prep_data.R`, `R/boundaries.R`, `R/simulate_data.R`)**
Mali three-wave survey: binary favourability against cercle-level ACLED violence. Models M1 to M6: two random intercepts (cercle, cercle-by-wave); adjusted `glmer`; multiple imputation with `mice` pooled by Rubin's rules; weight as covariate (Rabe-Hesketh and Skrondal); design-based `svyglm` with clustering at the level where exposure is assigned. Poststratified percent favourable to region-by-area counts (stops rather than collapse cells). `MODELING_NOTES.md` records two corrections that changed results (exposure divided by number of sampled communes is a design artifact; region-level exposure left zero residual df). Models cached in `models/` (m4.rds 13.8 MB, m5.rds 16 MB).
- (a) `MODELING_NOTES.md` is a ready-made reference document on design-based versus conditional effects, clustering at exposure level, weights in multilevel models.
- (b) Little function-level code; logic is inline.
- (c) Evaluation: "Why is dividing exposure by number of sampled communes wrong?" and "Why cluster at cercle-by-wave?" have documented right answers.

**c. `MRP/` (2026-06-14/15; 9 scripts)** Silicon-sampling small-area-estimation experiment on LAPOP Colombia (9 waves, 33 departments): brms MRP benchmark with leave-one-wave-out validation (`01_benchmark_mrp.R`, functions `fit_mrp`, `postrat_margin`, `run_lowo`), poststratification frame (`build_postrat_frame.R`, states an independence assumption), LLM-simulated respondents per cell (`02_silicon_generation.R`, calls OpenRouter; `silicon_prompt_functions.R`), design-based evaluation after the LLM with raking/GREG and Rubin's rules (`03_silicon_evaluation.R`, `estimate_one`, `make_margin`). The config points to a results folder `D:/repos/weighted_and_biased/code/MRP/results` that does not exist (not verified whether results live elsewhere). In progress.
- (a) Header comments are good method documents (three-layer uncertainty; why the post-LLM estimator is design-based, not a second MRP).
- (b) `postrat_margin`, `run_lowo`, `estimate_one` are candidates but depend on brms fits.
- (c) Evaluation: leave-one-wave-out benchmark numbers are quoted in the header (RMSE 0.128, coverage 0.507); not verified in outputs.

**d. `TSE_talk/` (`talking_points.md`, `jpsm_to_agency.pptx`)** 34-slide script, "Garbage In, Inference Out?", organised by TSE (representation, measurement, Total Error Framework for big data, fitness for use, Groves flow, coverage, response rates, weighting, measurement, analytic error). Directly reusable as a TSE-organised reference document and as a model for how the owner explains each error source.

Packages (counts of `pkg::`/library): haven, tidyverse, ellmer, scales, mice, survey, brms, furrr, future, viridis, sf, ranger, arrow, mitools (inferred from README), lme4 (inferred from notes).
Relevance: HIGH. Not in store.

### 2.2 weighted_inference_survey_estimation (WISE)
Files: 4 R, 3 qmd, 9 csv, 3 sav, 3 pdf, 2 rds, 2 pptx. Newest 2026-09-21. Engine `code/source_code.R` (65,878 bytes, about 1,400 lines), per-dataset `survey_data_read.R`, `survey_lca_config.R`, `survey_cfa_config.R`, reports `survey_lca_report.qmd`, `survey_cfa_report.qmd`, briefing deck and a design note. Demonstration data: LAPOP Ecuador 2023 (.sav).

Methods, step by step (from README and code):
1. Read and recode; `check_config_columns`, `drop_empty_levels`.
2. `build_rep_design`: stratified design (`svydesign`, nest=TRUE), stops on single-PSU strata, converts to JKn replicate design with `mse = TRUE` (the comment explains why the default would make svyby and the custom routine use two different variance estimators).
3. Search over dimension: LCA via weighted EM (`em_run`, `fit_lca`, multiple starts, label alignment `align_to` by Hungarian), BIC, entropy R2, item discrimination, level-to-pattern ratio, bivariate residuals; CFA via lavaan WLSMV with weighted EFA, design-weighted eigenvalues with replicate intervals against a random-data threshold.
4. Analyst sets K or number of factors in config (deliberate human decision).
5. Name segments (LLM draft, then harmonise; `get_segment_labels`); worker and editor model roles exist (`llm_spec(role="worker"|"editor")`, `persona_lca`, `persona_cfa`).
6. Scoring: posterior over answered items (partial responders get a posterior), Bartlett scores for CFA.
7. Domain estimates three ways: naive, design-based, and BCH-style corrected for classification error (`bch_weights`, with a reciprocal-condition floor `BCH_RCOND_MIN`), variance by `replicate_variance` (unconditional subpopulation via `keep`, citing SURV701 "subset the design, not the data"), parallel by `future_map`.
8. Reports print SE ratios (design-based over default) per parameter.
- (a) Store references: README (workflow and rationale), `briefing_design_note.md`, the explanatory comments in `source_code.R` (very well documented).
- (b) Trusted functions (see section 4): `build_rep_design`, `replicate_variance`, `bch_weights`, `em_run`/`fit_lca`, `entropy_R2`, `predict_segments`, `wcor`.
- (c) Evaluation: known-answer simulation is not present; baysc or poLCA with unit weights can serve as a cross-check; the single-PSU stop and the `mse=TRUE` point are specific right-answer items.
Respondent-level files in the repo: `data/ECU_2023_LAPOP_AmericasBarometer_v1.0_w.sav` (public-use but respondent-level), `output/lca/survey_with_segments.sav`, `output/cfa/survey_with_factor.sav` (respondent-level derived). Do not put in a shared store.
Packages: survey, haven, future/furrr, lavaan (inferred from CFA code), ellmer, matrixStats, tidyverse, viridisLite, here, jsonlite, scales.
Maturity: finished engine; no tests folder (verified absent). Not in store.

### 2.3 michigan-teen-survey-design (SURV625, Team Cochran)
Files: 14 pdf, 3 tex, 2 xls, 2 qmd, 2 html, 2 bst, plus a quarto jasa extension copy. Newest 2026-05-05. Two documents: weekly working notes `code/project_code.qmd` (Weeks 4 to 13) and final report `report/sampling_design_group_cochran.qmd`; the `tasks/` folder holds the course project notes PDFs (copyrighted course material, not verified for sharing).
Methods step by step: (1) required element variances and sample sizes from CV targets (proportion .25 and .15, mean 12 with SD 1, CV .05); (2) stratification on nine regions and proportionate allocation; (3) roh from design effects of a pilot (n 7,500, 150 clusters; roh .0306, .0204, .0143); (4) optimal cluster size from cost model ($3,000 per school, $50 per student, budget $500,000), m_opt = 53; (5) three candidate designs checked against precision; Option 2 selected (88 schools, 4,721 students, cost $497,200); (6) nonresponse inflation (school 30%, student 70%, about 293 schools contacted); (7) PPeS systematic selection of schools by region with random numbers, linking of undersized schools (`MESS` linking, recursive until minimum MOS met) to keep epsem; (8) student systematic selection within a school; (9) variance model: pseudo-strata of paired schools, SECU pairs, paired-difference variance for a proportion, CI, subclass size per SECU.
- (a) Reference: the report (JASA format) as a worked two-stage design; the cost-optimal m formula.
- (b) Trusted functions: not packaged; logic is inline `map` chunks. Candidates: roh-from-deff, m_opt, cluster linking, systematic PPS selection, paired-SECU variance.
- (c) Evaluation: every number is stated in the README, so it supplies a complete known-answer design problem (inputs known, outputs known: roh, m_opt = 53, n = 88).
Data: `MI_school_frame_head_counts.xls` (school frame, aggregate), `sample_selected.xlsx`, `schoolframe.csv` (README says a student roster for one sample school; contents not opened; treat as possibly student-identifying). Packages: sampling, MESS, tidyverse, pacman, kableExtra, readxl, writexl, data.table, scales, viridis.
Not in store. Finished.

### 2.4 eight-mile-sample (SURV745, Team Effect Size)
Files: 7 pdf, 6 qmd, 4 csv, 3 png, 3 html, 1 xlsx. Newest 2026-05-04. README is stale (names `R/01-05` scripts and `REPORT_EffectSize.pdf` that are not present; real files are `code/detroit_sampling_code.qmd` (43 KB), `detroit_cheatsheet.qmd`, `manuscript/report_effect_size.qmd`, three `*_EffectSize.qmd` deliverable pages, `code/detroit_save_maps.R`).
Methods: three-stage area probability design (tract PSU, block group SSU, persons), 1,000 interviews in four age domains (response rates .35, .45, .50, .65). Steps: ingest 2020 DHC Detroit sheets; frame construction with one age-domain regex map; QC (drop zero-adult tracts and BGs; 276 to 270 tracts); feasibility check and Kish linking of undersized tracts (to 265 PSUs); domain sampling rates f_d = (250/r_d)/N_d; composite MOS S_i = sum f_d N_i(d) (VDK Eq. 10.1); systematic PPS of 40 tracts, one BG per tract (`UPsystematic`, `set.seed(-77)`); check that pi_i * pi_j|i * pi_k|ij(d) = f_d for every PSU and domain (self-weighting); base weights, unknown eligibility, nonresponse adjustment (VDK Ch. 13); anticipated precision (VDK Ch. 9); variance plan by paired PSUs, Taylor linearisation and JRR (`as.svrepdesign`). A frame verification table replicates VDK Example 10.1.
- (a) Reference: `detroit_cheatsheet.qmd` (equation table with plain-language meaning) and the sampling_code qmd as annotated worked solution. These are the strongest candidates for the store because they cite Valliant, Dever and Kreuter chapters and equations.
- (b) Trusted functions: composite MOS and domain-rate calculator, self-weighting verification, `select_one_bg` (PPS systematic), linking routine.
- (c) Evaluation: the self-weighting identity and the VDK 10.1 replication are built-in known answers; stated frame counts (276, 270, 265 PSUs, 480,131 adults, expected workload 53.9 persons).
Data: public Census counts (`Detroit_MI.xlsx`, tract FIPS csv); outputs are sample listings by block group (not respondent data). The qmd uses Census and Stadia API keys loaded from a private file (key values not seen; file not present in repo). Packages: tidyverse, sampling, survey, srvyr, PracTools, tidycensus, tigris, sf, ggmap, here, kableExtra, patchwork.
Not in store. Finished.

### 2.5 baysc
Third-party package by Wu, Williams, Savitsky and Stephenson (git remote smwu/baysc; MIT). Files: 69 Rd, 23 R, 24 png, 3 stan, 4 RData, tests (3 files, 235 lines, 11 `test_that` blocks), JOSS paper, vignette (baysc.Rmd, 56 KB), CI workflow. Newest 2026-12-08 (clone date, not owner work).
What it does: `wolca()` (weighted overfitted latent class analysis, Stan), `wolca_var_adjust()`, `wolca_svyglm()` (two-step), `swolca()` (supervised, one-step outcome-informed), `swolca_var_adjust()` (post-hoc variance adjustment for the design). Includes NHANES dietary example data (`data_nhanes.rda`, public) and simulated `sim_data`.
Why it matters: it is the only package-level reference for design-aware Bayesian LCA; WISE solves a related problem by replicate weights, so baysc is a natural independent cross-check for WISE estimates and a source of method citations (Biometrics 2024). Not owner work: license and attribution must be respected; do not republish its documents as the owner's.
- (a) Vignette and JOSS paper as reference documents (check license; MIT permits with notice).
- (b) Do not re-implement; call as dependency. Its tests show how it validates.
- (c) `sim_data` has known generating classes; usable for a recovery check.
Packages: rstan, Rcpp, RcppParallel (inferred from src/), dplyr, ggplot2, gtools, MASS, Matrix, matrixStats, e1071, survey (inferred; not verified).
Not in store.

### 2.6 UM-IHC_summer_2025
Files: 38 pdf, 9 docx, 4 png, 2 pptx, 2 odt, 2 R, 1 xlsx, 1 qmd. Newest 2026-05-06 (README); working files 2025-06 to 2025-09.
Content: DC-AAPOR 2025 talk "Cognitive Mind Meets the Artificial", applying Tourangeau's four-stage response process (comprehension, retrieval, judgment, response) to LLM-administered patient-reported outcome measures, with a table of benefits and validity threats per stage; a literature review (docx) and about 25 papers in `lit_reviews/` (LLM in social science, GLP-1 social media, hypoglycemia InHypo-DM); Schwarz 2007 "cognitive aspects of survey methodology". Code: `LLM_emotional_response_coding_inhypo_example.qmd` (Claude Sonnet 3.7 vs llama3.2:3b via `ellmer`, three published interview quotes, no scored comparison), `summarize_publication_with_llm.R`, `using_cloude_api.R` (homework helper: a student persona prompt plus a PDF of the HW attached, then `live_browser`).
- (a) Reference documents: `lit_review_AI_questionnaire_research.docx`, talk deck and abstracts (owner-authored); the table of stages is a ready TSE measurement-arm skill. The PDFs are other authors' copyrighted papers: keep out of a shared store; cite only.
- (b) No estimation code. (c) Evaluation: the three emotion-coding quotes have published human codes (the answers are in the paper, not copied here), but the repo has no scoring, so it is a seed only.
Packages: ellmer (all use), tidyverse, ollamar (inferred). Maturity: talk finished; code stub-level. Not in store (the store `added/` has related LLM-survey papers: Fuchs/Haensch/Weber, Buskirk, llms_for_pretesting, others).

## 3. Profiles for the remaining repositories

**hot_topic** (newest 2026-11-16; 14 R, 4 qmd, 4 md, 8 csv, 5 parquet). Two independent tools. `topics/`: structural topic model (STM) on paragraphs with year as spline, merging of short blocks by embedding similarity, K search by held-out likelihood and coherence, fractional-logit trends with intervals from 25 draws, `manifest.csv` md5 guards against stale caches, LLM drafts topic labels once (`topic_codebook.csv`, never redrafted). Functions in `topics/topics_source.R` (24 KB: `merge_once`, `stm_setup`, `search_k`, `topic_trend`, `match_topics`, `cluster_vcov`). `stance/`: a Shiny app (README and HANDOFF say it is deployed on Posit Connect) plus `stance.qmd`; labels a **probability sample** of passages with an LLM (embedding screen into four strata of 5/15/30/50 percent; equal draws per stratum; weights = passages in stratum / read), helper models translated by confusion rates, salience times direction split, clustered 95 percent intervals (`share_ci`, `total_var`, `merge_thin`, `cluster_vcov`, `trend_curve`), a 400-passage hand-coding sheet and Cohen's kappa weighted and bootstrapped over documents (`stance_agreement`). README reports simulation with known answers (intervals hold about 95 percent; a top-295 cutoff gives a biased salience). Tests: `stance/tests/testthat` has 30 `test_that` blocks (24 core, 6 app). This is the closest existing example of a **tested, Connect-deployed estimation app and of a found-data/measurement-error design**. HANDOFF_stance.md is a hand-off brief with coding rules (no for loops, keys never in code). Data: `stance/inputs/comments_periods.csv` (818 KB, text comments, likely public; not verified). Packages: dplyr, purrr, httr2, bslib, ggplot2, stm, ellmer, arrow, tidytext, furrr. Maturity: stance finished; topics in progress (a `unga` sub-project has README and qmd only, no outputs). Not in store. Relevance HIGH for found-data/data-science arm.

**Latent_to_Language** (newest 2026-10-18; 450 rds in results/checkpoints, 33 lua, 23 pdf, 6 qmd, 4 R). Manuscript and README: LLMs impute masked items on trust scales (LAPOP Mexico 2023, Latinobarometro Colombia 2023), prompts carry model conclusions (CFA/IRT predictions and confidence) not parameters ("model-then-adjust"), against mixgb and miceRanger, 5-fold CV, m=5 multiple imputation, with RQ1 item error, RQ2 person-level theta recovery, RQ3 distortion of IRT discrimination, framed as TSE processing and measurement error. Code: `01_data_preparation.qmd`, `02_kfold_cfa_irt.qmd`, `03_traditional_item_imputation.R` (`run_mixgb_items`, `run_miceranger_items`, `majority_vote`), `04_LLM_item_imputation.R` (checkpointed, parallel), `item_prompt_functions.R`, `05_item_results.qmd`, `rq3_item_measurement_error.R`, `prompt_engineering.qmd` (decision log). Literature: 16 PDFs (copyrighted). Data: `lapop/MEX_2023...sav`, `latinobarometer/*.rds` (public-use respondent-level), checkpoint rds files hold LLM responses per respondent. Packages: tidyverse, mirt, lavaan, semTools, mixgb, miceRanger, ellmer, rsample, furrr, tidySEM. Finished. Not in store. Shows a mature "prompt + evaluation against ground truth masked items" design: exactly the evaluation pattern the harness will need.

**ask-the-rotarians** (newest 2026-04-17; 6 qmd, 12 csv, 31 json). Annual membership survey pipeline: `helpers.R` (`build_dict`, `freq_single`, `freq_selectall`, `freq_likert`, `freq_by_demo`, plot helpers), `01a_clean.R` (completion filter: finished, or unfinished with unique IP and one closed answer), `01b_diagnose.R`, `01c_code_opentext.R` (ellmer + local ollama, grounded-theory coding, max 8 themes per question, near-zero temperature, retry and JSON extraction), codebook, report, dashboard, briefing, `04_cleanup.R` (upload deliverables then delete local data). `prompt_design_document.md` is a careful prompt-design document including human audit. Contains **respondent-level files**: `inputs/RCAA_survey_raw.sav`, `outputs/RCAA_survey_clean.sav`, `outputs/opentext_coded.json`, `opentext_for_review.xlsx` (member open-ended text). Never put in a shared store. README says to run cleanup before pushing. A stray `code/FRAME1_EffectSize.qmd` is a copy from eight-mile-sample. Packages: haven, labelled, tidyverse, here, viridis, kableExtra, googledrive, jsonlite, ellmer. Finished. Relevance MEDIUM-HIGH (processing and open-end coding workflow; completion/unit-nonresponse rule).

**MMR_dropout_XGBoost** (newest 2026-05-05; 6 sav, 5 RDS). Five learners (glmnet, bagging, ranger, nnet, XGBoost) with tidymodels, 10-fold CV, 971 children from MICS Afghanistan 2023 plus World Bank provincial indicators. Survey weights (`chweight`) and cluster IDs are **dropped** (line 198 of the paper removes `chweight`), so it ignores design: a worked example of ML on survey data without design, i.e. a teaching negative case for "analytic error / weights in prediction". README is inconsistent with the title: neural network, not XGBoost, is reported best. `inputs/mics/.../ch.SAV, hh.SAV` are MICS microdata (user registration terms normally apply; inferred); `lapop_2023.parquet` also respondent-level. Packages: tidymodels, tidyverse, haven, sjlabelled, vip, bonsai, brulee, stacks, baguette, sf. Finished.

**DOGE_Days_R_Over** (newest 2026-05-04; 27 pickle, 8 xlsx, 5 qmd, 5 pdf). Reddit scrape (557 posts, 12,553 comments, 19 subreddits), 400 hand-coded stances, 13 supervised models, LLaMA and Gemma zero-shot via `rollama`. Python folder in `code/ml_llm`. Found-data example: bias of platform sample, hand-coding as the reference, LLM-versus-human agreement. Data: comments and posts (public-platform text, possible usernames; not verified). Packages: tidyverse, tidytext, readxl, rollama, tm, textstem. Finished.

**airwars_scraping_project** (newest 2025-03-13; 942 cached html, 1 sqlite, 2 R). Scrapes Airwars incident pages to SQLite and reports on the Gaza conflict; `helpful_functions.R`, `scrape_process_incidence.R`. Packages (from qmd): RSQLite, DBI, lubridate, zoo, jsonlite, janitor, factoextra, ggmap (rvest inferred). Found-data scraping illustration; coverage and measurement of incident reports not assessed in the code. Finished (older). Sensitive content; scraped HTML is third-party data.

**Moneyball_FC** (newest own file 2026-05-29). 3-level lme4 model of Transfermarkt market values (player in club in league), variance decomposition. Not survey data. Contains `tidy-survey-book/` (24 Rmd, renv): Tidy Survey Analysis in R (Freedman Ellis and Schneider); the store already holds its chapters as `tidysurvey/*`. Packages: lme4, lmerTest, performance, jtools, broom.mixed, arrow. Relevance LOW; value only as a multilevel-modeling worked example.

**Who_let_the_dogs_stat** (2026-05-05). Single Quarto dashboard (Plotly, Leaflet, `tidygeocoder` per README) on AKC breed traits scraped from DogTime via Kaggle. No survey content. Include only if a "data visualization" skill is wanted.

**jasa** (third party quarto-journals/jasa template; 4 tex, 3 bst, `template.qmd`). Authoring only. NONE.

**klinares** (README and one svg; generated from klinares.github.io/data/projects.yml). Useful only as an index of which projects the owner considers flagship (Latent_to_Language, DOGE, Detroit, Moneyball). NONE.

**scratchbuild** (Unity game build artifacts, scripts `.cs`, `.sh`, `.mjs`; related to the World Tour project in memory, not survey). NONE; excluded from further reading.

Key files: no .Renviron, .env, credentials or token files were found by file-name scan in any of the 16 non-scratchbuild repositories (names searched: .Renviron, .env, *credential*, *token*, *secret*). Keys are referenced by variable name in code (OPENROUTER_API_KEY, COMPASS_*, Census and Stadia keys). `ask-the-rotarians` and `eight-mile-sample` say keys live in private files loaded elsewhere (not seen).

## 4. Ranked shortlist: what to bring into the store first

1. **eight-mile-sample cheatsheet plus sampling_code.qmd and manuscript** (`detroit_cheatsheet.qmd`, `detroit_sampling_code.qmd`, `report_effect_size.qmd`). Why: richest documented representation-arm material; equations with VDK citations; built-in self-weighting and Example 10.1 checks make verifiable content; public data only; no overlap with the store.
2. **michigan-teen-survey-design report (`sampling_design_group_cochran.qmd`) and README design table.** Why: complete cost-optimal two-stage design with stated numeric answers; pairs with item 1 to cover sampling, allocation, linking and variance. Exclude `tasks/` PDFs (course handouts) and any student roster.
3. **WISE README, briefing design note and the comments in `source_code.R`** (not the .sav files). Why: the only owner-written, documented treatment of design-based variance for latent class models; the comments explain several non-obvious correct-practice points (mse=TRUE, unconditional subpopulation, single-PSU stop, classification error correction). Also the first source for a future estimation tool.
4. **weighted_and_biased: `mode_bridge/analysis.qmd` text, `PROMPT.md`, `violence_favorability/MODELING_NOTES.md`, `TSE_talk/talking_points.md`.** Why: TSE-organised content across coverage, nonresponse, mode, adjustment and MRP, plus PROMPT.md as a template for an agent work order. All from simulated fixtures.
5. **hot_topic README (stance and topics sections), HANDOFF_stance.md, `stance/tests`.** Why: found-data arm reference with sampling-based LLM measurement and tested code; shows the Connect deployment pattern.
6. **Latent_to_Language manuscript and `prompt_engineering.qmd`** and **UM-IHC talk plus owner-authored literature review.** Why: measurement and processing arm, LLM in surveys; the store has only a few `added/` LLM papers.
7. **ask-the-rotarians `prompt_design_document.md` and README** (never the data). Why: practical open-end coding protocol with human audit.
8. Later or never: baysc docs (as an external reference with attribution), MMR dropout (as a cautionary example), DOGE and airwars (found-data illustrations). Skip: jasa, klinares, scratchbuild, Moneyball_FC (the tidy-survey-book is already present), Who_let_the_dogs_stat.

Hold-back list (never in a shared store): every .sav/.rds/.parquet respondent file named above (LAPOP Ecuador, Mexico, Colombia, Latinobarometro, MICS Afghanistan, Rotary survey raw and clean, WISE `survey_with_*` files), `opentext_*` files, Reddit comments and pickles, `schoolframe.csv`, `sample_school_student_list.xls`, copyrighted PDFs in `lit_reviews/`, `literature/`, `tasks/`, and any key file. Public but restricted-use terms (MICS, LAPOP user terms) should be checked before any redistribution (inferred; not verified).

## 5. Candidate "trusted calculations"

| Function or script | Computes | Needed before it can be trusted |
|---|---|---|
| `build_rep_design()` (WISE `source_code.R`) | JKn replicate design with stop on lonely PSUs, `mse=TRUE` | unit tests: lonely PSU error, replicate-count, equality of its SE with `svymean` linearisation on a simple design (known-answer check against survey package) |
| `replicate_variance()` (WISE) | Replicate variance of any vector statistic, with `keep` subpopulation | test that it reproduces `svyvar`/`withReplicates` for a mean; test `keep` equals subset-design result; documentation of the `keep` contract |
| `bch_weights()` and corrected domain estimates (WISE) | Classification-error-corrected shares | simulation with known classes and error rates; test of negative-entry behaviour and `BCH_RCOND_MIN` disclosure; independent cross-check with a published implementation |
| `em_run()`, `fit_lca()`, `entropy_R2()`, `predict_segments()` (WISE) | Weighted EM LCA, entropy, posterior scoring with partial responses | known-parameter recovery on simulated data; comparison with `baysc::wolca` or poLCA with weights; label-alignment test |
| Composite MOS, domain rates f_d, self-weighting check (eight-mile `detroit_sampling_code.qmd`, chunks "compute-mos", "vdk-verify") | S_i = sum f_d N_i(d), pi products | extraction into functions; test on VDK Example 10.1 values (the qmd already replicates it); handle recycling bug noted in a comment (use `match()`) |
| `select_one_bg()` and systematic PPS selection (eight-mile; `sampling::UPsystematic`) | PPS systematic selection and inclusion probabilities | tests that inclusion probabilities sum to n and selection frequency over seeds matches pi |
| Kish linking of undersized PSUs (eight-mile qmd; michigan `project_code.qmd` with MESS) | Merged frame meeting minimum MOS | deterministic test on small frame; documentation of neighbour rule |
| Roh from DEFF, m_opt, n from CV (michigan Weeks 4 to 7) | roh = (deff - 1)/(m - 1), optimal cluster size from costs, sample size for CV | known-answer test: roh .0306/.0204/.0143 and m_opt = 53 from README inputs |
| Paired-SECU variance for a proportion (michigan Week 13) | pseudo-stratum paired-difference variance | compare with `survey` design with nest and `lonely.psu`; known-answer test |
| `deff_w`, raking and propensity-class weights, `balance()` (weighted_and_biased `mode_bridge/analysis.qmd`) | Kish deff, rake targets, propensity-class weights, SMD | extract from the qmd; test rake margins reproduce targets and w_cls reference share by class; recovery of simulated coverage/selection/residual |
| Decomposition observed = coverage + selection + residual (mode_bridge) | Three-way change decomposition | simulator-based recovery test with known truth |
| Design-based post-LLM estimator (`estimate_one`, `make_margin`, MRP 03) | Combined real+silicon weights, calibration to margins, Rubin's rules | need real results; tests with a known null case; not verified to run |
| `share_ci()`, `total_var()`, `merge_thin()`, `stance_weights()`, `stance_agreement()` (hot_topic) | Weighted share intervals clustered by document, kappa bootstrap | already 30 tests exist; add known-answer cases against `survey::svymean` and a hand-computed kappa; document assumptions |
| `topic_trend()` / fractional logit with draw pooling (hot_topic) | Trend with intervals | test that shares stay in [0,1]; compare with quasi-binomial `svyglm` |
| `freq_*()` family and `build_dict()` (ask-the-rotarians `helpers.R`) | Unweighted frequency tables, question type detection | unweighted only; would need design-weighted versions and tests before use for surveys with weights |

## 6. Candidate evaluation cases

1. Michigan teen design: given CVs, DEFFs, pilot n and cost parameters, derive roh, m_opt, number of schools and cost (answers in README table: 0.0306/0.0204/0.0143, 53, 88, 4,721, $497,200).
2. Detroit design: given domain counts and response rates, compute f_d and verify that composite-MOS PPS gives equal expected workload (about 53.9 persons per PSU) and that pi products equal f_d.
3. Detroit frame QC: why drop tract 9855 and zero-adult units, and what linking does (answers in the manuscript).
4. WISE: "Why must `mse=TRUE` be set when converting to JKn?" and "Why should subpopulations be handled with the full-design replicate weights rather than a rebuilt design?" (answers in code comments).
5. WISE: when to choose LCA over CFA (level-to-pattern ratio logic, README).
6. Mode bridge: given a simulated wave set with known coverage and selection effects, recover the decomposition and the verdict; plus "what does a pass not mean?" (answer in the qmd).
7. Mali: why clustering at cercle-by-wave, why dividing exposure by sampled communes is invalid, why survey weights enter as a covariate in `glmer` (MODELING_NOTES.md).
8. MRP: why not weight the MRP model as well as poststratify (double correction; header of `01_benchmark_mrp.R`).
9. Stance: why a cutoff on similarity to the claim is biased and a stratified probability sample is not (README; simulation reported there).
10. L2L: comparison of imputation methods on masked items against known true responses (ground truth available by construction).
11. TSE talk: classify an example (online-only poll; scraped social media) into TSE or Total Error Framework components with the answer key in `talking_points.md`.
12. Cautionary: MMR dropout ignores `chweight` and cluster; ask the agent what is wrong with fitting ML to MICS data without design information and when that is acceptable for prediction.

## 7. Earlier attempts at an estimation tool or agent harness

- **WISE `source_code.R`**: a reusable estimation engine with config-driven workflow, and an explicit **worker and editor model-role pattern** (`llm_spec(role)`, `persona_lca`, `persona_cfa`, `harmonize_labels`): a small precursor of supervised agents (worker drafts, editor harmonises, analyst decides K).
- **hot_topic/stance**: a deployed Shiny estimation app with helper-model weighting, a hand-coded check, tests and a hand-off brief. Closest existing sibling to a trusted-estimation module.
- **weighted_and_biased `mode_bridge/PROMPT.md`**: a worker work-order with rules, stop-and-ask conditions and a one-page report format; template for the agent-doctoral-student brief.
- **weighted_and_biased `MRP/`**: "silicon sampling", LLMs simulating respondents anchored on an MRP model, with a design-based evaluation layer.
- **Latent_to_Language**: LLM prompt engineering with checkpointed parallel runs and ground-truth evaluation.
- **UM-IHC `using_cloude_api.R`**: early student-persona Claude helper (prompt plus HW PDF); the earliest harness-like script (2025-09-25).
- **HANDOFF_stance.md and PROMPT.md** both encode the owner's coding rules (tidyverse, no for loops, native pipe, no em-dashes, keys never in code, report what was run). These are reusable as agent style guides.

## 8. Sure of / Inferred / Not verified

**Sure of (read directly):** the manifest contents and absence of these repositories; all README and header text quoted above; function names, file names and counts listed from directory listings and grep; the git remotes; the absence of tests in WISE, michigan, eight-mile, weighted_and_biased; the 30 test blocks in hot_topic and 11 in baysc; the absence of credential-type files by name; that MMR code drops `chweight`; the stale READMEs of weighted_and_biased and eight-mile.

**Inferred:** baysc using rstan and Rcpp (from file layout), that `survey_sim.rds` and fixtures are simulated (stated by notes and PROMPT.md, contents not opened); MICS and LAPOP redistribution terms; that hot_topic comments are public; that airwars uses rvest; Moneyball being unrelated to survey weights; relevance ratings; package lists for repositories where only counted `library`/`pkg::` calls were scanned (Quarto chunks using `p_load` over several lines may under-count).

**Not verified:** whether any function actually runs or passes (no scripts executed); whether the MRP results folder exists elsewhere; the content of `schoolframe.csv` and `sample_school_student_list.xls`; whether hot_topic stance is currently live on Posit Connect (README and HANDOFF say so); numbers quoted from READMEs (not recomputed); whether `survey_data_read.R` and CFA report share dependencies on lavaan (inferred from names); sizes of scratchbuild beyond file counts; contents of Python code in DOGE and of `unga` outputs.
