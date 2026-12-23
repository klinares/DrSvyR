# 03 Coursework inventory and arm mapping

Scope: read-only inventory of (1) `D:\repos\klinares.github.io\courses`, (2) `D:\repos\UMD_JPSM_coursework`, (3) the store manifest `D:\repos\DrSvyR\SurvAI_Expert\data\catalog\manifest.csv`. Machine-readable table: `D:\repos\SurvAI_brainstorm\data\course_inventory.csv`.

Method notes: the 18 `*_reference.html` files were parsed with Python's html parser (headings h1-h3, paragraphs, `<pre>` code blocks). R packages come only from `library()`, `require()` and `pkg::` inside code blocks plus the page's own "R Packages & Functions" headings. The manifest was read with Python `csv`. "Store docs" = rows in manifest.csv (473). Keyword counts below are rough (regex hits on the converted markdown of each store doc, not topic labels).

## 1. The 18 courses (the "19th" folder in courses/ is `images`, not a course)

All 18 reference pages have the same skeleton: Table of contents, Course Overview, Key Concepts & Theories, Core Equations, R Packages & Functions, Worked Examples, Visual Reference, Glossary. Each is 2.0-2.1 MB (large because of embedded assets), 34k-72k characters of visible text, 1-33 code blocks. Course titles are taken from README.md of UMD_JPSM_coursework (they agree with coursework.qmd).

Folder note: `design_seminar_SURV670` is transcript course SURV 772 per the README; the page itself says SURVMETH 670. Store and CSV use SURV670.

| Code | Title | Term (README) | Primary arm | Secondary arms | Store docs | Ref page bytes |
|---|---|---|---|---|---|---|
| SURV615 | Statistical Methods and ML I | Fall 2024 | cross-cutting (stat foundations) | found data/DS | 55 | 2,072,399 |
| SURV621 | Fundamentals of Data Collection I | Fall 2024 | cross-cutting (TSE overview) | representation, measurement, found data | 16 | 2,011,829 |
| SURV632 | Cognition, Communication, Survey Measurement | Fall 2024 | measurement | none | 16 | 2,009,396 |
| SURV727 | Fundamentals of Computing and Data Display | Fall 2024 | found data/DS | measurement (text coding) | 46 | 2,044,641 |
| SURV613 | Machine Learning for Social Science | Spring 2025 | found data/DS | none | 62 | 2,083,411 |
| SURV616 | Statistical Methods and ML II | Spring 2025 | cross-cutting (stat foundations) | found data/DS, measurement | 27 | 2,050,893 |
| SURV622 | Fundamentals of Data Collection II | Spring 2025 | found data/DS | measurement, representation | 19 | 2,068,024 |
| SURV625 | Applied Sampling | Spring 2025 | representation | measurement (light) | 20 | 2,047,093 |
| SURV617 | Applications of Statistical Modeling | Fall 2025 | cross-cutting (modelling) | measurement, representation | 23 | 2,061,400 |
| SURV626 | Sampling I | Fall 2025 | representation | none | 17 | 2,022,823 |
| SURV720 | Total Survey Error and Data Quality I | Fall 2025 | cross-cutting (TSE) | measurement, representation, found data | 16 | 2,011,518 |
| SURV740 | Fundamentals of Inference | Fall 2025 | representation | causal inference (cross-cutting), found data | 25 | 2,079,093 |
| SURV752 | Introduction to Data Visualization | Fall 2025 | found data/DS | measurement (communication) | 10 | 2,013,659 |
| SURV701 | Analysis of Complex Sample Survey Data | Spring 2026 | representation | measurement (missing data) | 28 | 2,074,749 |
| SURV721 | Total Survey Error and Data Quality II | Spring 2026 | cross-cutting (TSE workshop) | measurement, representation, found data | 6 | 2,001,424 |
| SURV745 | Practical Tools for Study Design and Inference | Spring 2026 | representation | cross-cutting (power, rates) | 34 | 2,033,266 |
| SURV751 | Intro to ML and Big Data | Spring 2026 | found data/DS | representation | 5 | 2,005,338 |
| SURV670 (SURV 772) | Survey Design Seminar | Spring 2026 | cross-cutting (consulting, validity, ethics) | representation, measurement | 9 | 2,042,595 |

Arm assignments are my judgement ("inferred") from the page headings and overviews; the owner's own site groups the courses differently (Design / Measure / Model / Deliver, see section 6).

### Per-course profiles

Each profile: headings-based topics, content kinds, packages in code (from code blocks), other items in the web folder.

**SURV615 Stat Methods and ML I** (98 headings; 24 code blocks). Linear-model theory and regression: inference vs prediction, OLS and assumptions, DAGs and counterfactual basics, diagnostics (leverage, influence), collinearity, GAMs, model selection, MLE, ANOVA/random effects, bootstrap and cross-validation. Notes, formulas and R worked examples (multiple regression, F-tests, GAM, bootstrap). Packages: faraway, MASS, ISLR2, car, sandwich, olsrr, mgcv, leaps, boot, lme4. Web folder: 17 pdf + 1 html.

**SURV616 Stat Methods and ML II** (80; 25). Categorical data, 2x2 tables, odds ratio vs relative risk, epidemiologic measures, logistic regression and GLM, clustering (K-means, elbow), neural networks, survival (Kaplan-Meier), multivariate normal, principal components, factor analysis. Packages: tidyverse, epiR, DescTools, lmtest, jtools, arm, survival, nnet, psych, tidymodels, ConfusionTableR. Web folder: 36 pdf + 1 html.

**SURV617 Applications of Statistical Modeling** (80; 20). Multilevel/mixed models, marginal models and GEE, longitudinal covariance structures, survey weights in multilevel models, SEM/CFA, measurement invariance (multiple-group), latent class analysis, trees and random forests. Worked examples: growth model (lmer), GEE vs multilevel, CFA/SEM (lavaan). Packages: lme4, lmerTest, nlme, geepack, survey, svylme, lavaan, semTools, semPlot, poLCA, partykit, randomForest, rms. Web folder: 39 pdf, 1 zip, 1 html.

**SURV613 ML for Social Science** (116; 33). Supervised learning workflow, bias-variance, regularization (ridge, lasso, elastic net, group lasso), CART/CTREE/MOB, bagging, random forests, boosting (AdaBoost, GBM, XGBoost), tuning, neural nets, interpretation (importance, PDP, ICE, ALE, surrogates), stacking, class imbalance, bias and fairness. Packages: tidymodels, glmnet, gglasso, rpart, partykit, ranger, randomForest, gbm, xgboost, caret, caretEnsemble, SuperLearner, DALEX, iml, vip, pdp, pROC, boot. Web folder: 50 pdf + 1 html.

**SURV621 Fundamentals of Data Collection I** (61; 11). The TSE framework walked component by component: coverage, sampling, nonresponse, adjustment error, validity, measurement, processing; found data; weighting/raking; four-stage response model; satisficing; standardized vs conversational interviewing; interviewer effects; survey mode and mode vs selection effects; cognitive interviewing; questionnaire and web design. Worked examples: RDD coverage bias, AAPOR response rate, establishment nonresponse weighting, interviewer deff, cognitive probe protocol, critique of a mode comparison. Packages: tidyverse, ggthemes, ggpubr, viridis only. Web folder: 72 pdf, 2 docx, 4 files without extension, 1 html (largest web folder).

**SURV622 Fundamentals of Data Collection II** (84; 18). Paradata, EMA and passive measurement, record linkage (deterministic, Fellegi-Sunter probabilistic, blocking, Soundex, string comparators, capture-recapture, consent bias), privacy and disclosure (differential privacy, SDC), web scraping and APIs, supervised ML and fairness, bag-of-words, TF-IDF, word2vec, transformers/LLMs, stance detection, validity and power, evaluating measurement quality. Packages: RecordLinkage, tidyverse, janitor, furrr, rvest, stringr, tm, word2vec, uwot, plotly, censusapi. Web folder: 36 pdf + 1 html.

**SURV625 Applied Sampling** (85; 14). SRS, stratification and allocation, ratio and regression estimation, domains, poststratification, clusters, ICC/roh, systematic, PPS/PPeS, unequal probabilities, variance estimation, nonresponse weighting adjustments, imputation. Worked examples are numerical with `survey` cross-checks. Packages: survey, sampling, SDAResources, tidyverse, readxl. Web folder: 13 pdf + 1 html.

**SURV626 Sampling I** (61; 15). Finite-population design-based inference, SRS, stratification, systematic, single and two-stage clusters, unequal-size clusters with ratio estimation and Taylor linearization, PPS/PPeS, deff, UWE, measurability, frame and coverage (one heading). Packages: tidyverse, PracTools, MESS, gt, kableExtra, readxl. Web folder: 9 pdf + 1 html.

**SURV745 Practical Tools** (75; 17). Sample size and power (including simulation), mathematical programming for allocation, outcome rates and eligibility, multistage and area sampling, the full weighting chain (design weights, unknown eligibility, nonresponse cells and propensity, classification trees for cells, poststratification, raking, GREG, trimming), pseudo-weights for nonprobability samples. Packages: PracTools, survey, sampling, nloptr, tidymodels, rpart, tidycensus, sf, paramtest, furrr, ggmap. Web folder: 11 pdf + 1 html.

**SURV701 Analysis of Complex Sample Survey Data** (82; 17). Design effects, strata/clusters/SECUs, weighting (three components), nonresponse classes, poststratification, TSL and replication (JRR, BRR) variance, df, subpopulation analysis, Rao-Scott tests, design-based linear and logistic regression, missing data and imputation. The course taught Stata, SAS and R; the page uses R. Packages: survey, haven, mice, VIM, tidyverse, viridis. Web folder: 12 pdf + 1 html.

**SURV740 Fundamentals of Inference** (91; 17). Causal inference (potential outcomes, DAGs, IPW, matching, propensity scores, MSM, principal stratification, IV), then design-based vs model-based vs model-assisted inference, Horvitz-Thompson, calibrated Bayes, raking/GREG, non-probability samples and selection bias, doubly robust estimators. Packages: dagitty, ggdag, Matching, ipw, survey, sandwich, tableone, MCMCglmm, brms. Web folder: 19 pdf, 7 `.R` files (only course with R scripts on the web side), 1 html.

**SURV632 Cognition, Communication, and Survey Measurement** (53; 1 code block). Theory course (the page says it is not a questionnaire-design course): measurement error and true value, four-stage response model, CASM, comprehension and conversational maxims, standardized vs conversational interviewing, memory (telescoping, seam effect), estimation heuristics, context effects, response mapping and scales, social desirability, coding open responses, technology-mediated responding, satisficing, cross-cultural/TRAPD, measurement invariance. Almost no code (ggplot2, tibble). Web folder: 40 pdf + 1 html.

**SURV720 Total Survey Error and Data Quality I** (62; 12). Population cascade, MSE and bias-variance split, fitness for use, cost-error tradeoffs, coverage and frame types, nonresponse theories and response rates, responsive design, weighting and calibration, imputation assumptions, true-score and method-effect models, reliability and validity, interviewer variance and ICC, satisficing, questionnaire effects, processing error, coding with AI/NLP, disclosure avoidance, analytic error, TSE for found/big data. Packages: tidyverse, dplyr, tidyr, ggplot2, scales, knitr. Web folder: 33 pdf + 1 html.

**SURV721 Total Survey Error and Data Quality II** (51; 12). A research-workshop course: formulate a methodological study, nonresponse bias models, MCAR/MAR/MNAR, MICE, psychometric models (IRT, CFA, LCA), LLM "silicon sampling" and the Latent-to-Language prompt framework, accuracy vs distributional fidelity, journal-paper structure. Packages: mice, miceRanger, mixgb, xgboost, brms, survey, glue. Web folder: 3 pdf + 1 html (thinnest web folder).

**SURV670 Survey Design Seminar** (73; 12). Consulting process, research design and validity, causality criteria, TSE (brief), allocation and cost, RFP response and SWOT, budgeting and GANTT, ethics/IRB/data security, AI and LLM use. Packages: tidyverse, knitr, scales, ganttrify, viridisLite. Web folder: 16 pdf + 1 html.

**SURV727 Computing and Data Display** (80; 31). Reproducible research, Git, tidy data, dplyr, APIs, scraping, regex, text pipeline (tokenization, TF-IDF, LDA, sentiment, embeddings, text classification), SQL, K-means, hierarchical clustering, PCA, grammar of graphics, big-data tools. Most package-rich page after SURV613. Packages: rvest, robotstxt, tidycensus, censusapi, gtrendsR, tidytext, quanteda, topicmodels, spacyr, DBI, dbplyr, bigrquery, data.table, factoextra, caret, haven. Web folder: 21 pdf + 1 html.

**SURV751 Intro to ML and Big Data** (49; 15). Big data terms and the "Vs", total error framework for big data, inference vs prediction, spurious correlation, K-means, KNN, CART, random forests, validation. Packages: tidymodels, tidyclust, class, rpart, randomForest, rattle, vip, caret. Web folder: 6 pdf + 1 html. (Page notes lectures say "SVY 751", assignments "SURV751".)

**SURV752 Data Visualization** (57; 21). Graphical perception, pre-attentive processing, Gestalt, Tufte and Few, comparison and sorting, bar/dot/line trade-offs, small multiples, slope graphs, sparklines, bullet graphs, scatterplot variants, Datasaurus. Packages: ggplot2, patchwork, ggthemes, viridis, scales, gt, plotly, ggrepel, corrr, jtools, CGPfunctions, ggspark, bulletchartr, gapminder. Web folder: 7 pdf + 1 html.

### Web folder contents (klinares.github.io/courses)

Every course folder is the reference html + `syllabus.pdf` + `lectures/` and (for most) `readings/` PDFs. File counts by extension: SURV621 79 files (72 pdf, 2 docx, 4 extensionless), SURV613 51 (50 pdf), SURV617 41 (39 pdf, 1 zip), SURV632 41 (40 pdf), SURV622 37, SURV616 37, SURV720 34, SURV740 27 (19 pdf, 7 R), SURV727 22, SURV615 18, SURV670 17, SURV625 14, SURV701 13, SURV745 12, SURV626 10, SURV752 8, SURV751 7, SURV721 4. Everything else is pdf. No data sets or notebooks on the web side.

## 2. UMD_JPSM_coursework

README.md: states the repo holds code, assignments and project material from the MS in Survey and Data Science (UMD JPSM with Michigan), lists 18 courses in the order taken (Fall 2024 to Spring 2026), says each folder typically has syllabus.pdf, homework, notes, final projects and public data, and says some assignment solutions are intentionally short or omitted. Grounded in the TSE framework per its "About the program" paragraph.

Per course (file counts exclude .git; includes converted `.md` companions):

| Folder | Files | Notable items |
|---|---|---|
| Data_visualization_SURV752 | 38 | 15 pdf, 8 R scripts (exemplary solutions, labs), 3 csv (datasaurus, football), 4 qmd |
| Fund_Infe_SURV740 | 136 | 41 pdf, 9 R, 9 qmd, 19 RData + rdb/rdx cache from HW5, rhc.csv/.sav, nhanes RData, Hernan-Robins "What If" R code under readings |
| Fund_data_collection_SURV622 | 64 | 40 pdf, 3 csv (admin and survey linkage data, tweets), LLM_demo, 1 Rmd, 1 qmd, record_linkage folder |
| ML_social_science_SURV613 | 135 | 63 pdf, 12 Rmd, 6 R, 5 qmd, 2 .data files |
| PracTools_SURV745 | 85 | 36 pdf, 13 qmd, 5 csv (COVID, GSS, NHIS paradata), 4 Excel Solver workbooks, a Shiny solver script |
| applications_stats_modeling_SURV617 | 103 | 47 pdf, 7 .dta, 4 RData, 2 .rda, 2 .sav, 2 .sas7bdat, ESS Belgium, HRS, NESARC, autism data |
| applied_sampling_SURV625 | 47 | 22 pdf, 8 qmd, 3 xlsx, 1 R |
| cog_comm_surv_measurement_SURV632 | 60 | 44 pdf, 16 md (pdf only otherwise: no code) |
| complex_sample_data_SURV701 | 72 | 29 pdf, 7 qmd, 4 SAS/Stata data, 3 csv, 2 docx, NHANES and FEBS files |
| design_seminar_SURV670 | 48 | 23 pdf, 8 docx, 3 odt, 4 xlsx (budget, GANTT), Project/rfp folder |
| fund_comp_data_display_SURV727 | 288 | 32 pdf, 15 html, 17 Rmd, 9 qmd, 7 R, 1 py, 166 `.dat` files (a Spark/Derby `metastore_db` under code/ - junk, not course content) |
| fund_data_coll_1_SURV621 | 109 | 77 pdf, 5 docx, 4 odt, 1 R, 1 csv |
| intro_ML_big_data_SURV751 | 25 | 11 pdf, 3 qmd, 4 xlsx, 1 xls, 1 csv, 2 RData |
| sampling_1_SURV626 | 45 | 18 pdf, 9 qmd, 4 xls, 2 xlsx, 3 csv |
| stat_mod_ML_1_SURV615 | 164 | 92 pdf, 15 Rmd, 10 qmd, 7 csv, 2 html, lab figure folders |
| stat_mod_ML_2_SURV616 | 131 | 45 pdf, 17 R, 7 qmd, 9 csv, a quarto project with jasa extension |
| total_survey_error_II_SURV721 | 28 | 8 pdf, 7 png, 4 odt, 2 docx, 1 pptx (project, proposal presentation) |
| total_survey_error_SURV720 | 56 | 37 pdf, 3 qmd, 1 xlsx (rim weighting), 1 html |
| practical_tools_textbook | 19 | 19 markdown chapters (ch01-ch19) of the SURV745 textbook on sample design, power, mathematical programming, area sampling, weighting, calibration, variance estimation, multiphase designs, nonprobability sampling, process control. Copyrighted: not quoted. |
| images | 1 | one png |

Each lecture/reading/syllabus PDF has a `.md` neighbour whose first line is "converted from X.pdf by convert_pdfs.R", i.e. the `.md` files are derived, not hand-written (verified on two files). `lecture_notes.md` / `reading_notes.md` / `*notes.md` at course roots are the owner's own notes, also converted from pdf.

### equation_catalog.csv

1.3 MB, 3,103 data rows, 7 columns: `origin` (relative path of source file, 227 distinct), `course` (SURV code, or `BOOK` for the textbook), `page` (page number when source is a PDF, blank for qmd), `name` (equation name), `description` (one-sentence plain-language gloss), `symbols` (symbol glossary as one string), `latex` (the formula). Rows are keyed by (origin, page, name); there is no id column. Rows per course: BOOK 604, SURV740 387, SURV616 391, SURV701 359, SURV745 288, SURV626 275, SURV625 233, SURV615 220, SURV613 103, SURV617 98, SURV720 46, SURV621 54, SURV622 28, SURV727 6, SURV752 5, SURV632 3, SURV670 3; SURV751 and SURV721 have none. Examples:

1. `applications_stats_modeling_SURV617/assignments/hw1.qmd`, SURV617, name "Linear growth curve multilevel model", two-level random-intercept/slope model for systolic blood pressure, latex `\begin{align*} Level 1 ...`.
2. `total_survey_error_SURV720/reading_notes.pdf`, p.10, "Basic nonresponse bias model": Bias = (M/N)(Ybar_r - Ybar_m).
3. A BOOK row from the textbook (604 rows, identified only by course = BOOK).

Quality flag (verified in the sample): symbols fields contain control characters (`\x08eta` where `\beta` lost its backslash because `\b` was interpreted as a backspace). Treat symbols text as needing repair before agents use it.

## 3. The store manifest

Columns (13): `id` (e.g. `jpsm/<folder>/<subfolder>/<name>`), `source`, `course`, `doc_type`, `pages`, `characters`, `equations`, `code_blocks`, `problems`, `usd` (conversion cost), `sha256`, `original` (path relative to the UMD repo, or the book file), `markdown` (store markdown path). 473 documents, 10.4 M characters, 31,026 equations counted.

By source: jpsm 434, tidysurvey 17, sampling 12, added 6, training 3, practools 1. Originals of the 434 jpsm docs are 295 pdf, 93 qmd, 46 Rmd.

By doc type: lecture 249, assignment 111, lab 74, book 29 (tidysurvey 17 + sampling 12), reading 6 (all `added`), slides 3 (training), textbook 1 (practools).

Documents per course code (lecture/assignment/lab):

| Course | Total | Lecture | Assignment | Lab |
|---|---|---|---|---|
| SURV613 | 62 | 45 | 5 | 12 |
| SURV615 | 55 | 16 | 19 | 20 |
| SURV727 | 46 | 16 | 9 | 21 |
| SURV745 | 34 | 11 | 13 | 10 |
| SURV701 | 28 | 12 | 12 | 4 |
| SURV616 | 27 | 20 | 6 | 1 |
| SURV740 | 25 | 13 | 11 | 1 |
| SURV617 | 23 | 17 | 5 | 1 |
| SURV625 | 20 | 12 | 7 | 1 |
| SURV622 | 19 | 16 | 0 | 3 |
| SURV626 | 17 | 8 | 9 | 0 |
| SURV621 | 16 | 16 | 0 | 0 |
| SURV632 | 16 | 16 | 0 | 0 |
| SURV720 | 16 | 14 | 2 | 0 |
| SURV752 | 10 | 6 | 4 | 0 |
| SURV670 | 9 | 7 | 2 | 0 |
| SURV721 | 6 | 2 | 4 | 0 |
| SURV751 | 5 | 2 | 3 | 0 |
| non-course | 39 | | | |

Non-course sources: `tidysurvey` 17 Rmd chapters (tidy survey analysis book: set-up, descriptive analysis, testing, modelling, replicate weights, missing data, NCVS and AmbarOm vignettes) with course blank; `sampling` 12 md chapters (principles of sampling, probability, sampling methods, margin of error, questionnaire design, digital data collection, data validation, seven tools, Google Form into R); `training` 3 slide decks (Quex_Design_Session1-3, a questionnaire-design training, 40.9k+24.1k+17.0k characters); `added` 6 readings, titles suggest recent LLM-in-survey papers (LLM pretesting, GPT-generated questions, unedited AI psychometric scales, AI for survey design, a FedCASIC 2025 talk, an arXiv paper); `practools` 1 (the SURV745 textbook as a single pdf, 787 pages, 1.86 M characters, the largest single document). Beside the manifest the catalog also has `private_*` csv files (private_passages 1,412 lines, private_formulas, private_code, private_furniture) that are not in manifest.csv: not examined; they appear to belong to the private/inbox side. Not verified what they contain.

Store contains no syllabus, no reading PDFs from courses (0 of 196 reading PDFs and 0 of 18 syllabi on disk are in the manifest; consistent with a deliberate exclusion of copyrighted readings, inferred).

## 4. Gaps: on disk but not in the store

Matching used the manifest `original` path against files under UMD_JPSM_coursework. Confidence: High = path simply absent from the manifest. The caveat for every row is that absence from the manifest may be deliberate.

| Gap | Where | Confidence it is a true gap |
|---|---|---|
| Syllabi (18 pdf) | every course | High absent; likely deliberate? Syllabi would give course objectives and weeks - useful for agent grounding |
| Reading PDFs (196) | SURV621 (many), 632 (28), 615, 720, 622, 740, 751, 617, 670 | High absent; probably deliberate (copyright); inferred |
| Raw R scripts: SURV616 17, SURV752 8, SURV740 9 (incl. 6 chapter R scripts from Hernan-Robins book code), SURV727 7 + 1 py, SURV613 6, SURV621 1, SURV617 1, SURV625 1, SURV745 1 (Shiny solver app), plus SURV613 R files | class_code/, class_labs/, assignments/ | High (no `.R` originals in manifest at all: only pdf, qmd, Rmd) |
| Student homework PDFs (e.g. SURV701 hw1-5 + final, SURV626 Linares HW1-6 + Final, SURV745 Assign 1-12, SURV752 hw1-4, SURV740 HW1-5, SURV625 HW1-5, SURV615 about 8 of HW2-10) | assignments/ | Medium: SURV615 assignment docs exist (19) but SURV701/626/625/740/745 pdf assignment copies are absent; the store has the .qmd versions for several, so the pdf is possibly a duplicate render |
| Exams / study guides | SURV701 midterm study guide, SURV617 midterm and study guide, SURV720 study guides (final and midterm present as 1 each), SURV625 midterm.pdf, SURV740 | Medium |
| Datasets | SURV617 (ESS Belgium, HRS, NESARC, autism in dta/sav/sas7bdat/rdata: about 20 files), SURV701 (NHANES, FEBS, ESS6), SURV740 (rhc, nhanes), SURV745 (COVID, GSS, NHIS paradata), SURV751 (FL counties, Facebook search, cpo2013), SURV622 (record-linkage admin/survey csv, tweets), SURV752, SURV616 (9 csv), SURV615 (7 csv) | High absent; datasets are outside a text store. They matter for runnable examples, not for answers |
| Office files: docx 18 (SURV670 8, SURV621 5, SURV701 2, SURV721 2), odt 12, xlsx (SURV670 budget/GANTT 4, SURV745 Solver workbooks 4, SURV625 3, SURV701 2, SURV751 4, SURV626 2), pptx 1 (SURV721 presentation) | project and calc workbooks | High; worth converting for SURV670, SURV721, SURV745 |
| Rendered html (15 in SURV727, others) | assignments, notebooks | Low priority (duplicates of Rmd/qmd already in store) |
| `.md` converted twins (about 330) | all courses | Low: these are derived from the stored PDFs; not a gap |
| SURV721: project folder (docx, odt, pptx) and readings | project/ | High; the store has only 6 docs for a course whose content is a research project (the project text is the course) |
| SURV751: 9 more pdf (HW1-3 renders, notes) plus data | assignments/data | Medium; 5 of 25 files in store |
| SURV621 and SURV632: no assignments or labs in store (0) | disk has assignment pdf/docx for 621 (cog interview, questionnaire) | Medium-High |
| SURV727: `code/` 21 docs in store but 166 `.dat` Derby files on disk are junk | | Not a gap |
| equation_catalog.csv | root of UMD repo | The catalog has rows for 15 of 18 courses; SURV751 and SURV721 have none. Whether the store's `formulas.csv` (4,705 lines) already includes it: not verified |

## 5. Mapping

### 5a. Course to error source (justification from the actual headings)

Arm abbreviations: REP representation, MEAS measurement, FD found data / data science, X cross-cutting.

| Course | Error sources and skills taught | Evidence (headings) |
|---|---|---|
| SURV615 | statistical foundations: regression, inference vs prediction, model diagnostics and selection, resampling, causal basics (X); light ML (FD) | "OLS assumptions", "Model diagnostics: leverage, outliers, influence", "Resampling: bootstrap and cross-validation", "Directed Acyclic Graphs" |
| SURV616 | categorical data, GLM, clustering, neural nets, survival, factor analysis (X, FD); factor analysis touches MEAS | "Logistic regression", "Neural networks", "Kaplan-Meier", "Factor analysis" |
| SURV617 | multilevel modelling; SEM/CFA and measurement invariance (MEAS); design-based vs model-based models with weights (REP); latent class | "Multilevel (Mixed-Effects) Models", "Multiple Group Analysis and Measurement Invariance", "Survey Weights in Multilevel Models" |
| SURV613 | machine learning, prediction, interpretation, fairness (FD) | "Random forests", "XGBoost", "Bias in machine learning", "Partial dependence plots" |
| SURV621 | TSE overview; coverage, sampling, nonresponse, adjustment (REP); validity, measurement, response process, interviewer effects, mode effects, cognitive interviewing, questionnaire design, processing (MEAS); found data (FD) | "Coverage error", "Nonresponse error", "Adjustment error", "Interviewer effects", "Mode effects and selection effects", "Cognitive interviewing" |
| SURV622 | record linkage, privacy/disclosure, scraping, APIs, ML, text/LLM, paradata, quality evaluation (FD); consent bias, nonresponse reweighting (REP); evaluating measurement quality, interviewer intra-class correlation (MEAS) | "Fellegi-Sunter probabilistic linkage model", "Differential privacy", "Web scraping", "Transformers ... LLMs", "Paradata" |
| SURV625 | sampling error, variance estimation, nonresponse weighting, imputation (REP) | "Stratified sampling", "Ratio estimation", "Cluster sampling", "Weighting adjustments for nonresponse" |
| SURV626 | sampling error and design theory; coverage only at frame level (REP) | "Target population, frame, and coverage", "Unequal-sized clusters ... Taylor-series linearization" |
| SURV745 | sample size and power; allocation; unknown eligibility and nonresponse adjustment; calibration; trimming; nonprobability pseudo-weights (REP); outcome rates | "Adjustment for unknown eligibility", "Calibration: poststratification, raking, and general regression", "Nonprobability sampling and pseudo-weights" |
| SURV701 | variance estimation (TSL, JRR, BRR), domain analysis, design-based regression, imputation (REP) | "Variance estimation: Taylor Series Linearization and replication", "Subpopulation analysis", "Missing data and imputation" |
| SURV740 | causal inference; design/model-based/model-assisted inference; calibration; nonprobability selection bias (REP and X) | "Potential outcomes", "Inverse probability weighting", "Modes of inference", "Non-probability samples and selection bias" |
| SURV632 | cognition, memory, estimation, scale effects, coder variance, satisficing, cross-cultural, invariance (MEAS) | "The four-stage response-process model", "Memory for time and telescoping", "Response mapping", "Coding quality ... clustering" |
| SURV720 | all TSE sources: coverage, nonresponse, weighting, imputation, measurement models, interviewer variance, questionnaire effects, processing, disclosure, analytic error, TSE for big data | "Coverage Error Reduction", "Interviewer Effects", "Processing Error", "Disclosure Avoidance and Synthetic Data", "TSE and Found/Big Data" |
| SURV721 | nonresponse bias, imputation (MICE), psychometric models, LLM synthetic respondents (REP and MEAS and FD) | "Missing-data mechanisms: MCAR, MAR, MNAR", "Multiple Imputation by Chained Equations", "Silicon sampling", "Latent-to-Language framework" |
| SURV670 | design validity, ethics, proposals, budgeting (X) | "Design Validity: Internal and External", "Research Ethics", "Budgeting", "Use of AI and LLMs" |
| SURV727 | computing, scraping, APIs, SQL, text analysis, clustering, visualization (FD) | "Web Scraping", "Topic Modeling and LDA", "Relational Databases and SQL", "Grammar of Graphics" |
| SURV751 | big data error framework; inference vs prediction; K-means, KNN, CART, forests (FD) | "Total error framework for Big Data", "Random forests" |
| SURV752 | visualization (FD) | "Graphical Perception", "Small Multiples", "Bullet Graph" |

### 5b. Error source to courses and store coverage

Store doc counts are loose keyword-hit counts over the 473 converted markdown files (a doc counts if it mentions the terms at least once; includes books, so they overstate depth). Course list = courses where the headings show it as a taught topic.

REPRESENTATION

| Error source / skill | Courses (headings) | Course docs hit (keyword) | Depth |
|---|---|---|---|
| Coverage (frames, coverage bias, undercoverage) | 720, 621, 626 (one heading), 745 | 76 | thin on headings: 720 has 3 headings (Coverage Error, Sampling Frame Types, Coverage Error Reduction), 621 one, 626 one |
| Sampling (SRS, strat, cluster, PPS, allocation) | 625, 626, 745, 701, 740 | 185 | strong |
| Variance estimation | 701, 625, 626, 740 | in the 185 | strong (TSL, JRR, BRR) |
| Nonresponse (rates, theories, bias) | 720, 621, 745, 701, 625, 721, 740 | 102 | solid |
| Weighting, calibration, raking, poststratification | 745, 701, 740, 720, 625, 621 | 55 | strong in 745 |
| Imputation and missing data | 701, 721, 720, 625, 617, tidysurvey book | 64 | solid |
| Nonprobability samples | 745 (pseudo-weights), 740, 621 | 28 | thin |
| Small area estimation | none by heading | 6 | absent |
| Multilevel / SEM models for complex data | 617 | 33 | one course |
| Causal inference | 740, 615, 622 | 63 | solid in 740 |

MEASUREMENT

| Error source / skill | Courses | Course docs hit | Depth |
|---|---|---|---|
| Cognitive process, response process, satisficing | 632, 621, 720 | 103 | strong (632 is theory only) |
| Questionnaire design, cognitive interviewing | 621, 720, 632 (theory), training slides (store), sampling book | 43 | moderate; no lab or assignment text from 621 in store |
| Mode effects, web/self-administered, mixed mode | 621, 632 (technology-mediated), 720 | 47 | thin: one course supplies it |
| Interviewer effects | 621, 720 (ICC, deff), 632 (conversational interviewing), 622 (intra-interviewer corr.) | 76 | moderate; no stand-alone interviewing course |
| Validity, reliability, measurement models | 720, 632, 617 (SEM, invariance), 621, 670 | 92 | solid |
| Processing: coding, editing, disclosure | 720, 632 (coder variance), 622 (disclosure), 721 | 55 | thin on editing; coding and disclosure OK |
| Psychometric (IRT, LCA) | 617, 721 | few | thin |

FOUND DATA / DATA SCIENCE

| Skill | Courses | Course docs hit | Depth |
|---|---|---|---|
| Machine learning | 613 (62 docs), 615, 616, 751, 617 | 78 | strong |
| Text analysis / LLMs | 727, 622, 721, `added` readings | 58 | moderate |
| Web scraping, APIs, SQL, big-data tools | 727, 622 | 57 | moderate |
| Record linkage | 622 only | 17 | thin (about 9 docs in one course) |
| Big/found data error framework, paradata | 751, 720, 622, 621 | 66 | moderate; 751 has 5 docs |
| Visualization | 752, 727, 615 | 85 | strong |
| Computing and reproducibility (R, Git, Quarto) | 727, tidysurvey book | many | strong |
| Disclosure / privacy | 622, 720 | small | thin |

CROSS-CUTTING: TSE overview (720, 721, 621, 670, 751), statistical foundations (615, 616, 617), inference theory (740), consulting, ethics and research design (670).

## 6. Thin areas (agents grounded only on this store would be weak)

Ranked by how little coursework backs them (headings plus store hit counts):

1. **Small area estimation**: no heading in any course; 6 keyword-hit docs. Effectively absent.
2. **Record linkage**: one course (622), 17 hit docs, one worked example; practitioners would also need privacy-preserving linkage and linked-data error (only mentioned).
3. **Nonprobability samples**: 28 hit docs; real content is one SURV745 heading (pseudo-weights), one 740 heading and the AAPOR task-force reading on disk (not in store). A representation expert on nonprobability inference would be shaky.
4. **Coverage error**: concentrated in SURV720 (3 headings) and SURV621; no frame-construction, address-based sampling, RDD or multiple-frame content in any course heading (inferred from headings; not verified in text).
5. **Mode effects**: 47 hit docs, but taught as sections inside 621/632/720, no course devoted to it; no mixed-mode estimation methods.
6. **Interviewer effects and field operations**: 76 hits but no interviewing course; field data collection, CATI/CAPI, paradata-driven responsive design only appear as headings in 720/622.
7. **Processing error (editing, coding, data cleaning)**: coding of open responses (632, 720) and disclosure (622, 720) only; editing and processing pipelines are barely taught.
8. **Psychometrics (IRT, factor models)**: 617 (CFA/invariance) and 721 (Bayesian IRT); no dedicated content.
9. **Longitudinal surveys and panel attrition**: appears as a single module topic in 622 and 617 (growth models) and 616 (attrition bias).
10. **Cross-cultural / 3MC**: only inside 632 (TRAPD, invariance).
11. **Data science depth**: record linkage, privacy, LLMs are thin; deep learning beyond a neural-network heading is absent; modern LLM material lives only in the 6 `added` readings plus 721.
12. Nobody covers the representation-measurement overlap areas outside SURV720/721/621: e.g. weighting for measurement error, mode adjustment.

Coverage imbalance by arm (store docs by primary arm): representation 124 (625, 626, 745, 701, 740), measurement 16 (632 only), found data/DS 142 (613, 727, 622, 751, 752), cross-cutting 152 (615, 616, 617, 621, 720, 721, 670). The measurement arm is the thinnest arm in document mass, even after crediting 621, 720 and 617.

Owner's own grouping on coursework.qmd (verified): Design = 626, 625, 745, 670 (listed as SURV 772), 701; Measure = 621, 622, 632, 720, 721; Model = 740, 615, 616, 617, 613, 751; Deliver = 727, 752. This differs from the three-arm TSE split in the brief; for example 622 is "Measure" on the site but I put it under found data because its content is record linkage, scraping, text and ML.

## 7. R packages seen in course code

Union of library()/require()/pkg:: in code blocks across the 18 pages, by theme (from `all.json`; counts of courses in parentheses where more than 1):
- Survey design and weighting: survey (7: 617, 625, 701, 721, 740, 745 and others), sampling (625, 745), PracTools (626, 745), SDAResources, svylme, MESS, ipw
- Missing data: mice (701, 721), VIM, miceRanger, mixgb
- Models: lme4, lmerTest, nlme, geepack, lavaan, semTools, semPlot, poLCA, mgcv, car, sandwich, lmtest, survival, epiR, DescTools, MASS, ISLR2, faraway, leaps, olsrr, rms, brms, MCMCglmm, arm, psych
- Causal: Matching, ipw, dagitty, ggdag, tableone
- ML: tidymodels, tidyclust, caret, caretEnsemble, glmnet, gglasso, rpart, rpart.plot, rattle, partykit, randomForest, ranger, gbm, xgboost, xgboostExplainer, SuperLearner, nnet, class, vip, pdp, iml, DALEX, pROC, boot
- Linkage, text and web: RecordLinkage, janitor, stringr, tm, word2vec, uwot, tidytext, quanteda, topicmodels, spacyr, rvest, robotstxt, censusapi, tidycensus, gtrendsR, DBI, dbplyr, bigrquery, data.table
- Visualization and reporting: tidyverse (14 of 18 pages), ggplot2, patchwork, ggthemes, ggpubr, viridis, scales, gt, kableExtra, knitr, plotly, ggrepel, corrr, jtools, CGPfunctions, ggspark, bulletchartr, gapminder, ganttrify
- Optimization and simulation: nloptr, paramtest, furrr
- Geo: sf, ggmap, tidycensus
- Import: haven, readxl, readr

Packages mentioned in text only (not in code), from the "R Packages & Functions" headings: fastAdaboost, mboost, DMwR (SMOTE), neuralnet, NeuralNetTools, sparklyr, doParallel, datasauRus, pacman. The store's `tidysurvey` book is the main source of srvyr/tidysurvey-style code but I did not extract its package list. Not verified: packages used only in raw R scripts that are not in the store.

## 8. Sure of / Inferred / Not verified

Sure of (checked directly)
- 18 courses with 18 reference pages, sizes, titles, headings and package lists as above; the 19th folder is `images`.
- Course titles and terms from README.md; coursework.qmd groups (Design/Measure/Model/Deliver).
- Manifest: 473 rows, 13 columns, per-course and per-type counts, non-course sources, originals only pdf/qmd/Rmd.
- No syllabi or reading PDFs in the store; no `.R`, `.py`, datasets or Office files in the store.
- equation_catalog.csv: 3,103 rows, 7 columns, per-course counts, backspace-corrupted `\beta` in symbols.
- `.md` neighbours in UMD repo are converted from PDF by convert_pdfs.R.

Inferred
- Primary and secondary arm assignments, and the thin-area rankings (my judgement from headings and rough keyword counts).
- That the absence of readings/syllabi is deliberate (copyright).
- That student homework pdfs are duplicates of qmd/Rmd already stored.
- That private_* catalog files belong to a private/inbox side.
- Keyword hit counts overstate depth (books included; short regexes such as "interviewer" or "LLM" match incidental mentions).

Not verified
- Contents of the practical_tools_textbook chapters beyond their file names (not read, per copyright rule).
- The contents of `private_*` catalog files and `data/store`, `data/extra`, `data/build` beyond directory listings.
- Whether equation_catalog.csv rows have been merged into the store's formulas.csv.
- Whether coverage, mode and record-linkage topics are deeper in lecture text than the headings suggest.
- Whether the 6 `added` readings are actually LLM-survey papers (titles only).
- Quality of OCR/conversion for scanned PDFs.
