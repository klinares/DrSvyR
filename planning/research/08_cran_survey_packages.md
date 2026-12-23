# CRAN and R survey packages: verified landscape (web research H1)

## 1. Sources and dates
- Research date: 2026-12-21. Everything below was fetched that day.
- CRAN Task View "Official Statistics & Survey Statistics", page shows version 2025-03-11 (https://cran.r-project.org/view=OfficialStatistics). Note it is about 21 months old, so newer packages (for example surveydown, weightflow) are partly absent from it.
- CRAN Task View "Missing Data", last updated 2026-10-12 (https://cran.r-project.org/view=MissingData).
- CRAN Task View "Psychometric Models and Methods", last updated 2026-09-08 (https://cran.r-project.org/view=Psychometrics).
- Causal Inference, Mixed Models and Bayesian task views were NOT read in full (time); MatchIt, WeightIt, cobalt, rstanarm, brms, lme4 are included from other evidence and verified on CRAN only.
- Version and date per package: fetched from each package's CRAN DESCRIPTION file (https://cran.r-project.org/web/packages/<pkg>/DESCRIPTION), the same data as its CRAN page. Dates are "Date/Publication". The purpose column is the CRAN Title. Function names in section 4 come from each package's CRAN reference manual (https://cran.r-project.org/web/packages/<pkg>/refman/<pkg>.html), usage blocks.
- Non-CRAN status: checked CRAN source archive (https://cran.r-project.org/src/contrib/Archive/<pkg>/) and, for three packages, the project pages.
- Caveat: arm and task assignment is mine (single arm per package; many packages serve several tasks). The task-view column comes from the task view texts I read.

## 2. Counts

Total rows in CSV: 269 (254 on CRAN, 15 not on CRAN today).

| arm | packages |
|---|---|
| representation | 116 |
| found_data | 21 |
| measurement | 79 |
| cross_cutting | 53 |

## 3. Packages by task
Columns: package, CRAN version (date), task-view membership, CRAN title. Rows with version `-` are not on CRAN (see notes in the CSV).

### cross_cutting: data access and labelled data (28)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| BIFIEsurvey | 3.8.0 (2026-01-10) | OfficialStat;MissData | Tools for Survey Statistics in Educational Assessment |
| blaise | 1.3.11 (2023-12-08) | OfficialStat | Read and Write FWF Files in the 'Blaise' Format |
| cancensus | 0.6.3 (2026-11-25) | OfficialStat | Access, Retrieve, and Work with Canadian Census Data and Geography |
| censusapi | 0.10.0 (2026-05-13) | OfficialStat | Retrieve Data from the Census APIs |
| codebook | 0.10.1 (2026-03-03) |  | Automatic Codebooks from Metadata Encoded in Dataset Attributes |
| datadigest | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| DHS.rates | 0.9.2 (2024-01-11) | OfficialStat | Calculates Demographic Indicators |
| EdSurvey | 4.0.7 (2024-06-27) | OfficialStat | Analysis of NCES Education Survey and Assessment Data |
| eurostat | 4.1.1 (2026-09-24) | OfficialStat | Tools for Eurostat Open Data |
| expss | 0.11.7 (2025-10-15) |  | Tables, Labels and Some Useful Functions from Spreadsheets and 'SPSS' Statistics |
| foreign | 0.8-92 (2026-10-17) |  | Read Data Stored by 'Minitab', 'S', 'SAS', 'SPSS', 'Stata', 'Systat', 'Weka', 'dBase', ... |
| haven | 2.6.1 (2026-12-19) |  | Import and Export 'SPSS', 'Stata' and 'SAS' Files |
| ipumsr | 0.10.0 (2026-03-13) | OfficialStat | An R Interface for Downloading, Reading, and Handling IPUMS Data |
| labelled | 2.16.1 (2026-08-20) |  | Manipulating Labelled Data |
| labelr | 0.1.9 (2024-09-08) |  | Label Data Frames, Variables, and Values |
| memisc | 0.99.31.8.3 (2025-04-14) | OfficialStat | Management of Survey Data and Presentation of Analysis Results |
| OECD | 0.2.5 (2021-12-01) | OfficialStat | Search and Extract Data from the OECD |
| prevR | 5.0.0 (2023-05-15) | OfficialStat | Estimating Regional Trends of a Prevalence from a DHS and Similar Surveys |
| pxweb | 0.19.2 (2026-09-06) | OfficialStat | R Interface to PXWEB APIs |
| RALSA | 1.7.4 (2026-12-21) | OfficialStat | R Analyzer for Large-Scale Assessments |
| rdhs | 0.8.1 (2023-11-21) | OfficialStat | API Client and Dataset Management for the Demographic and Health Survey (DHS) Data |
| readstata13 | 0.11.0 (2025-04-25) |  | Import 'Stata' Data Files |
| rsdmx | 0.6-5 (2025-02-27) | OfficialStat | Tools for Reading SDMX Data and Metadata |
| sjlabelled | 1.2.0 (2022-04-10) |  | Labelled Data Utility Functions |
| sjmisc | 2.8.11 (2025-07-30) |  | Data and Variable Transformation Functions |
| sjPlot | 2.9.0 (2025-07-10) |  | Data Visualization for Statistics in Social Science |
| wbstats | 1.2 (2026-08-28) | OfficialStat | Programmatic Access to Data and Statistics from the World Bank API |
| WDI | 2.8.0 (2026-08-20) | OfficialStat | World Development Indicators and Other World Bank Data |

### cross_cutting: indicators and tables (4)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| ineq | 0.2-13 (2014-07-21) | OfficialStat | Measuring Inequality, Concentration, and Poverty |
| micEconIndex | 0.1-8 (2022-06-21) | OfficialStat | Price and Quantity Indices |
| piar | 0.11.0 (2026-10-12) | OfficialStat | Price Index Aggregation |
| wINEQ | 1.2.3 (2026-10-13) | OfficialStat | Inequality Measures for Weighted Data |

### cross_cutting: reporting and graphics (8)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| emmeans | 2.0.5 (2026-11-23) |  | Estimated Marginal Means, aka Least-Squares Means |
| flextable | 0.10.5 (2026-11-19) |  | Functions for Tabular Reporting |
| ggplot2 | 4.0.5 (2026-12-03) |  | Create Elegant Data Visualisations Using the Grammar of Graphics |
| ggsurvey | 1.0.0 (2022-05-04) |  | Simplifying 'ggplot2' for Survey Data |
| marginaleffects | 1.0.0 (2026-09-03) |  | Predictions, Comparisons, Slopes, Marginal Means, and Hypothesis Tests |
| margins | 0.3.28 (2024-07-31) |  | Marginal Effects for Model Objects |
| modelsummary | 2.6.0 (2026-02-13) |  | Summary Tables and Plots for Statistical Models and Data: Beautiful, Customizable, and Publication-Ready |
| tmap | 4.4-1 (2026-06-26) |  | Thematic Maps |

### cross_cutting: text and LLM tooling (13)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| chattr | 0.3.1 (2025-08-18) |  | Interact with Large Language Models in 'RStudio' |
| ellmer | 0.5.2 (2026-11-10) |  | Chat with Large Language Models |
| gptstudio | 0.4.0 (2024-05-21) |  | Use Large Language Models Directly in your Development Environment |
| mall | 0.2.0 (2025-08-18) |  | Run Multiple Large Language Model Predictions Against a Table, or Vectors |
| ollamar | 1.2.2 (2025-01-08) |  | 'Ollama' Language Models |
| quanteda | 4.5.1 (2026-10-21) |  | Quantitative Analysis of Textual Data |
| stm | 1.3.10 (2026-11-12) |  | Estimation of the Structural Topic Model |
| text2vec | 0.6.6 (2025-12-01) |  | Modern Text Mining Framework for R |
| textrecipes | 1.2.1 (2026-12-09) |  | Extra 'Recipes' for Text Processing |
| tidyllm | 0.8.0 (2026-11-16) |  | Tidy Integration of Large Language Models |
| tidytext | 0.4.3 (2025-07-25) |  | Text Mining using 'dplyr', 'ggplot2', and Other Tidy Tools |
| tm | 0.7-20 (2026-09-30) |  | Text Mining Package |
| topicmodels | 0.2-17 (2024-08-14) |  | Topic Models |

### found_data: nonprobability and data integration (21)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| BART | 2.9.10 (2026-01-24) |  | Bayesian Additive Regression Trees |
| CBPS | 0.24 (2025-12-01) |  | Covariate Balancing Propensity Score |
| clevr | 0.1.2 (2023-09-16) | OfficialStat | Clustering and Link Prediction Evaluation in R |
| dbarts | 0.9-34 (2026-08-21) |  | Discrete Bayesian Additive Regression Trees Sampler |
| fastLink | 0.6.1 (2023-11-17) | OfficialStat | Fast Probabilistic Record Linkage with Missing Data |
| fuzzyjoin | 0.1.8 (2026-02-20) | OfficialStat | Join Tables Together on Inexact Matching |
| ipw | 1.3.2 (2026-11-01) | MissData | Estimate Inverse Probability Weights |
| mase | 0.1.5.2 (2024-01-17) |  | Model-Assisted Survey Estimators |
| Matching | 4.10-15 (2024-10-14) |  | Multivariate and Propensity Score Matching with Balance Optimization |
| MatchIt | 4.8.2 (2026-11-01) | OfficialStat | Nonparametric Preprocessing for Parametric Causal Inference |
| MatchThem | 1.2.1 (2024-04-02) | OfficialStat | Matching and Weighting Multiply Imputed Datasets |
| NonProbEst | 0.2.4 (2020-06-03) | OfficialStat | Estimation in Nonprobability Sampling |
| nonprobsvy | 0.3.0 (2026-09-23) | OfficialStat | Inference Based on Non-Probability Samples |
| optmatch | 0.10.8 (2024-09-19) |  | Functions for Optimal Matching |
| PPRL | 0.3.9 (2025-12-02) | OfficialStat | Privacy Preserving Record Linkage |
| reclin2 | 0.6.0 (2025-09-06) | OfficialStat | Record Linkage Toolkit |
| RecordLinkage | 0.4-12.6 (2026-01-25) | OfficialStat | Record Linkage Functions for Linking and Deduplicating Data Sets |
| representr | 0.1.6 (2026-01-29) | OfficialStat | Create Representative Records After Entity Resolution |
| singleRcapture | 1.1.0 (2026-05-13) | OfficialStat | Single-Source Capture-Recapture Models |
| StatMatch | 1.4.3 (2025-01-08) | OfficialStat;MissData | Statistical Matching or Data Fusion |
| stringdist | 0.9.17 (2026-01-16) | OfficialStat | Approximate String Matching, Fuzzy Text Search, and String Distance Functions |

### measurement: data collection and paradata (11)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| formr | 1.1.0 (2026-06-16) |  | Companion R Package for the 'formr' Survey Framework |
| odkr | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| qualtRics | 3.3.0 (2026-06-25) |  | Download 'Qualtrics' Survey Data |
| redcapAPI | 2.12.0 (2026-03-23) |  | Interface to 'REDCap' |
| REDCapR | 1.7.0 (2026-08-20) |  | Interaction Between R and REDCap |
| rsurveycto | 0.2.6 (2026-04-09) |  | Interact with Data on 'SurveyCTO' |
| ruODK | - (not on CRAN) |  | see source |
| shinysurveys | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| surveydata | 0.2.8 (2026-01-17) |  | Tools to Work with Survey Data |
| surveydown | 1.6.0 (2026-12-21) |  | Markdown-Based Programmable Surveys Using 'Quarto' and 'shiny' |
| userfriendlyscience | - (not on CRAN) |  | (not verified from CRAN title; archived package) |

### measurement: disclosure control and synthetic data (12)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| diffpriv | - (not on CRAN) | OfficialStat | (not verified from CRAN title; archived package) |
| DSI | 1.8.0 (2025-11-03) | OfficialStat | 'DataSHIELD' Interface |
| easySdcTable | 1.1.2 (2025-08-18) | OfficialStat | Easy Interface to the Statistical Disclosure Control Package 'sdcTable' Extended with Own Implementation of 'GaussSuppression' |
| GaussSuppression | 1.3.4 (2026-11-30) | OfficialStat | Tabular Data Suppression using Gaussian Elimination |
| sdcHierarchies | 0.24.0 (2026-12-09) | OfficialStat | Create and (Interactively) Modify Nested Hierarchies |
| sdcMicro | 5.8.2 (2026-06-12) | OfficialStat | Statistical Disclosure Control Methods for Anonymization of Data and Risk Estimation |
| sdcSpatial | 0.6.1 (2025-03-15) | OfficialStat | Statistical Disclosure Control for Spatial Data |
| sdcTable | 0.34.1 (2026-11-12) | OfficialStat | Methods for Statistical Disclosure Control in Tabular Data |
| simPop | 2.1.3 (2024-01-08) | OfficialStat | Simulation of Complex Synthetic Data Information |
| SmallCountRounding | 1.2.7 (2026-11-17) | OfficialStat | Small Count Rounding of Tabular Data |
| SSBtools | 1.9.1 (2026-12-04) | OfficialStat | Algorithms and Tools for Tabular Statistics and Hierarchical Computations |
| synthpop | 1.9-3 (2026-09-10) | OfficialStat | Generating Synthetic Versions of Sensitive Microdata for Statistical Disclosure Control |

### measurement: processing and editing (10)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| deducorrect | 1.3.7 (2015-07-15) | OfficialStat | Deductive Correction, Deductive Imputation, and Deterministic Correction |
| deductive | 1.0.1 (2025-02-06) | OfficialStat | Data Correction and Imputation Using Deductive Methods |
| dlookr | 0.6.5 (2025-08-31) |  | Tools for Data Diagnosis, Exploration, Transformation |
| editrules | 2.9.6 (2025-11-28) | OfficialStat | Parsing, Applying, and Manipulating Data Cleaning Rules |
| errorlocate | 1.1.2 (2025-07-23) | OfficialStat | Locate Errors with Validation Rules |
| extremevalues | 2.4.1 (2024-12-17) | OfficialStat | Univariate Outlier Detection |
| rspa | 0.2.8 (2022-12-22) | OfficialStat | Adapt Numerical Records to Fit (in)Equality Restrictions |
| univOutl | 0.6.0 (2026-11-25) | OfficialStat | Detection of Univariate Outliers |
| validate | 1.1.7 (2025-12-10) | OfficialStat | Data Validation Infrastructure |
| validatetools | 0.6.1 (2025-07-11) | OfficialStat | Checking and Simplifying Validation Rule Sets |

### measurement: psychometrics and latent variables (35)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| BayesLCA | 1.9 (2020-05-06) | Psychom | Bayesian Latent Class Analysis |
| blavaan | 0.6-1 (2026-08-22) | Psychom | Bayesian Latent Variable Analysis |
| careless | 1.2.2 (2023-10-01) |  | Procedures for Computing Indices of Careless Responding |
| CDM | 8.3-14 (2025-07-13) | Psychom | Cognitive Diagnosis Modeling |
| CTT | 2.3.4 (2026-02-10) | Psychom | Classical Test Theory Functions |
| difR | 6.1.0 (2025-11-29) |  | Collection of Methods to Detect Dichotomous, Polytomous, and Continuous Differential Item Functioning (DIF) |
| EFAutilities | 2.1.3 (2023-05-26) | Psychom | Utility Functions for Exploratory Factor Analysis |
| eRm | 1.0-10 (2025-05-27) | Psychom | Extended Rasch Modeling |
| flexmix | 2.3-21 (2026-08-25) | Psychom | Flexible Mixture Modeling |
| GDINA | 2.13.2 (2026-10-05) | Psychom | The Generalized DINA Model Framework |
| GPArotation | 2026.8-2 (2026-08-22) | Psychom | Gradient Projection Factor Rotation |
| ICC | 2.4.0 (2022-05-20) | Psychom | Facilitating Estimation of the Intraclass Correlation Coefficient |
| lavaan | 0.7-4 (2026-12-05) | Psychom | Latent Variable Analysis |
| lavaan.survey | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| lordif | 0.4.2 (2025-01-09) |  | Logistic Ordinal Regression Differential Item Functioning using IRT |
| ltm | 1.2-0 (2022-02-18) | Psychom | Latent Trait Models under IRT |
| mclust | 6.1.4 (2026-11-18) |  | Gaussian Mixture Modelling for Model-Based Clustering, Classification, and Density Estimation |
| mirt | 1.49 (2026-12-13) | Psychom | Multidimensional Item Response Theory |
| mokken | 3.1.2 (2024-06-18) | Psychom | Conducts Mokken Scale Analysis |
| MplusAutomation | 1.4 (2026-11-17) |  | An R Package for Facilitating Large-Scale Latent Variable Analyses in Mplus |
| nFactors | 2.4.1.2 (2025-06-19) | Psychom | Parallel Analysis and Other Non Graphical Solutions to the Cattell Scree Test |
| nlme | 3.1-173 (2026-12-08) |  | Linear and Nonlinear Mixed Effects Models |
| OpenMx | 2.23.3 Config/roxygen2/version: 8.1.2 (2026-12-03) | Psychom | Extended Structural Equation Modelling |
| ordinal | 2026.7-26 (2026-07-27) |  | Regression Models for Ordinal Data |
| paran | 1.5.6 (2026-07-09) | Psychom | Horn's Test of Principal Components/Factors |
| PCMRS | 0.1-6 (2026-09-07) | Psychom | Model Response Styles in Partial Credit Models |
| poLCA | 1.6.0.2 (2026-02-11) | Psychom | Polytomous Variable Latent Class Analysis |
| psy | 1.2 (2022-04-21) | Psychom | Various Procedures Used in Psychometrics |
| psych | 2.6.9 (2026-09-30) | Psychom | Procedures for Psychological, Psychometric, and Personality Research |
| randomLCA | 1.1-5 (2026-10-08) | Psychom | Random Effects Latent Class Analysis |
| semPlot | 1.2.0 (2026-07-17) |  | Path Diagrams and Visual Analysis of Various SEM Packages' Output |
| semTools | 0.5-10 (2026-10-07) | Psychom | Useful Tools for Structural Equation Modeling |
| sirt | 4.2-133 (2025-09-27) | Psychom | Supplementary Item Response Theory Models |
| TAM | 4.3-25 (2025-08-28) | Psychom | Test Analysis Modules |
| tidyLPA | 2.0.3 (2026-12-14) | Psychom | Easily Carry Out Latent Profile Analysis (LPA) Using Open-Source or Commercial Software |

### measurement: questionnaire design experiments conjoint (11)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| cjoint | 2.1.3 (2026-05-19) |  | AMCE Estimator for Conjoint Experiments |
| conjoint | 1.42 (2025-06-09) |  | An Implementation of Conjoint Analysis Method |
| cregg | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| DeclareDesign | 2.0.0 (2026-10-25) |  | A Tidyverse-First Research Design Declaration and Diagnosis Tool |
| estimatr | 2.1.0 (2026-12-04) |  | Fast Estimators for Design-Based Inference |
| list | 9.2.6 (2024-01-10) |  | Statistical Methods for the Item Count Technique and List Experiment |
| quantification | 0.2.0 (2016-11-12) | OfficialStat | Quantification of Qualitative Survey Data |
| randomizr | 2.0.1 (2026-08-27) |  | Easy-to-Use Tools for Common Forms of Random Assignment and Sampling |
| rdd | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| RRreg | 0.7.6 (2025-07-22) |  | Correlation and Regression Analyses for Randomized Response Data |
| RRTCS | 0.0.4 (2021-04-21) |  | Randomized Response Techniques for Complex Surveys |

### representation: estimation and variance (33)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| calibrate | 1.7.7 (2020-06-19) |  | Calibration of Scatterplot and Biplot Axes |
| collapse | 2.1.9 (2026-11-08) | OfficialStat | Advanced and Fast Data Transformation |
| convey | 1.0.1 (2024-10-16) | OfficialStat | Income Concentration Analysis with Complex Survey Samples |
| ggstats | 0.14.0 (2026-09-02) |  | Extension to 'ggplot2' for Plotting Stats |
| gt | 1.4.0 (2026-10-15) |  | Easily Create Presentation-Ready Display Tables |
| gtsummary | 2.7.0 (2026-11-28) |  | Presentation-Ready Data Summary and Analytic Result Tables |
| gustave | 1.0.1 (2026-09-05) | OfficialStat | A User-Oriented Statistical Toolkit for Analytical Variance Estimation |
| Hmisc | 5.3-2 (2026-12-04) |  | Harrell Miscellaneous |
| ipfp | 1.0.2 (2022-05-05) |  | Fast Implementation of the Iterative Proportional Fitting Procedure in C |
| jtools | 2.3.2 (2026-11-06) |  | Analysis and Presentation of Social Scientific Data |
| lme4 | 2.1-0 (2026-10-23) |  | Linear Mixed-Effects Models using 'Eigen' and S4 |
| mitools | 2.7 (2026-08-31) | MissData | Tools for Multiple Imputation of Missing Data |
| pewmethods | - (not on CRAN) |  | see source |
| questionr | 0.8.2 (2026-01-21) |  | Functions to Make Surveys Processing Easier |
| rakeR | 0.2.1 (2017-10-10) |  | Easy Spatial Microsimulation (Raking) in R |
| robsurvey | 0.7-3 (2026-02-05) | OfficialStat | Robust Survey Statistics Estimation |
| rpms | 0.5.1 (2021-06-25) | OfficialStat | Recursive Partitioning for Modeling Survey Data |
| SAEforest | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| saeME | 1.3.1 (2023-08-21) |  | Small Area Estimation with Measurement Error |
| sjstats | 0.19.1 (2025-06-13) |  | Collection of Convenient Functions for Common Statistical Computations |
| srvyr | 1.3.1 (2026-02-02) | OfficialStat | 'dplyr'-Like Syntax for Summary Statistics of Survey Data |
| surveybootstrap | 0.0.3 (2023-01-09) | OfficialStat | Bootstrap with Survey Data |
| surveyCV | 0.2.0 (2022-03-15) |  | Cross Validation Based on Survey Design |
| svydiags | 0.7 (2024-11-08) |  | Regression Model Diagnostics for Survey Data |
| svylme | 1.5-1 (2024-02-06) |  | Linear Mixed Models for Complex Survey Data |
| svyPVpack | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| svyROC | 1.2.0 (2026-10-22) |  | Estimation of the ROC Curve and the AUC for Complex Survey Data |
| svyVGAM | 1.3 (2026-01-16) |  | Design-Based Inference in Vector Generalised Linear Models |
| tableone | 0.13.2 (2022-04-15) |  | Create 'Table 1' to Describe Baseline Characteristics with or without Propensity Score Weights |
| tidycensus | 2.0.0 (2026-10-19) |  | Load US Census Boundary and Attribute Data as 'tidyverse' and 'sf'-Ready Data Frames |
| vardpoor | 0.21.0 (2026-01-29) | OfficialStat | Variance Estimation for Sample Surveys by the Ultimate Cluster Method |
| weights | 1.1.2 (2025-06-18) | OfficialStat | Weighting and Weighted Statistics |
| WeMix | 4.0.3 (2023-11-03) |  | Weighted Mixed-Effects Models Using Multilevel Pseudo Maximum Likelihood Estimation |

### representation: nonresponse and missing data (29)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| Amelia | 1.8.3 (2024-11-08) | MissData | A Program for Missing Data |
| BaylorEdPsych | - (not on CRAN) |  | (not verified from CRAN title; archived package) |
| bootImpute | 1.3.0 (2025-12-15) | MissData | Bootstrap Inference for Multiple Imputation |
| brms | 2.24.1 (2026-12-09) |  | Bayesian Regression Models using 'Stan' |
| cmdstanr | - (not on CRAN) |  | see source |
| eatRep | 0.15.3 (2026-02-01) | MissData | Educational Assessment Tools for Replication Methods |
| FHDI | 1.4.1 (2020-09-22) | MissData | Fractional Hot Deck and Fully Efficient Fractional Imputation |
| hot.deck | 1.2 (2021-08-17) | MissData | Multiple Hot Deck Imputation |
| isni | 1.3 (2021-08-23) | MissData | Index of Local Sensitivity to Nonignorability |
| jomo | 2.7-6 (2023-04-15) | MissData | Multilevel Joint Modelling Multiple Imputation |
| mi | 1.3.3 (2026-11-25) | MissData | Missing Data Imputation and Model Checking |
| mice | 3.20.0 (2026-11-30) | MissData | Multivariate Imputation by Chained Equations |
| miceadds | 3.21-8 (2026-12-01) | MissData | Some Additional Multiple Imputation Functions, Especially for 'mice' |
| miceFast | 0.9.2 (2026-12-01) | MissData | Fast Imputations Using 'Rcpp' and 'Armadillo' |
| miceRanger | 1.5.0 (2021-09-06) | MissData | Multiple Imputation by Chained Equations with Random Forests |
| missForest | 1.6.1 (2025-10-26) |  | Nonparametric Missing Value Imputation using Random Forest |
| missMDA | 1.23 (2026-09-17) | MissData | Handling Missing Values with Multivariate Data Analysis |
| missMethods | 0.4.0 (2022-09-16) |  | Methods for Missing Data |
| mitml | 0.4-5 (2023-03-08) | MissData | Tools for Multiple Imputation in Multilevel Modeling |
| naniar | 1.1.0 (2024-03-05) |  | Data Structures, Summaries, and Visualisations for Missing Data |
| nawtilus | 0.1.4 (2020-07-23) |  | Navigated Weighting for the Inverse Probability Weighting |
| norm | 1.0-11.1 (2023-06-18) |  | Analysis of Multivariate Normal Datasets with Missing Values |
| rMIDAS | - (not on CRAN) | MissData | (not verified from CRAN title; archived package) |
| rrapply | 1.2.8 (2025-11-25) |  | Revisiting Base Rapply |
| rstanarm | 2.32.2 (2025-09-30) |  | Bayesian Applied Regression Modeling via Stan |
| simputation | 0.2.9 (2024-12-16) | OfficialStat | Simple Imputation |
| smcfcs | 2.1.0 (2026-12-04) | MissData | Multiple Imputation of Covariates by Substantive Model Compatible Fully Conditional Specification |
| ui | 1.0.1 (2026-06-25) | MissData | Uncertainty Intervals and Sensitivity Analysis for Missing Data |
| VIM | 7.5.1 (2026-12-10) | OfficialStat;MissData | Visualization and Imputation of Missing Values |

### representation: sample design and selection (20)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| BalancedSampling | 2.1.1 (2024-11-18) | OfficialStat | Balanced and Spatially Balanced Sampling |
| MBHdesign | 2.3.22 (2026-09-11) | OfficialStat | Spatial Designs for Ecological and Environmental Surveys |
| pps | 1.0 (2021-01-17) | OfficialStat | PPS Sampling |
| PracTools | 1.8 (2026-11-05) | OfficialStat | Designing and Weighting Survey Samples |
| prnsamplr | 1.1.0 (2025-04-17) | OfficialStat | Permanent Random Number Sampling |
| pwr | 1.3-0 (2020-03-17) |  | Basic Functions for Power Analysis |
| R2BEAT | 1.0.5 (2023-05-25) | OfficialStat | Multistage Sampling Allocation and Sample Selection |
| sampler | 0.2.4 (2019-09-15) |  | Sample Design, Drawing & Data Analysis Using Data Frames |
| samplesize4surveys | 4.1.1 (2020-01-17) |  | Sample Size Calculations for Complex Surveys |
| sampling | 2.11 (2025-07-10) | OfficialStat | Survey Sampling |
| samplingbook | 1.2.4 (2021-04-02) | OfficialStat | Survey Sampling Procedures |
| SamplingStrata | 1.6 (2026-11-27) | OfficialStat | Optimal Stratification of Sampling Frames for Multipurpose Sampling Surveys |
| samplingVarEst | 1.6 (2026-10-25) | OfficialStat | Sampling Variance Estimation |
| SDaA | 0.1-5 (2022-04-11) | OfficialStat | Sampling: Design and Analysis |
| sps | 0.7.0 (2026-08-31) | OfficialStat | Sequential Poisson Sampling |
| spsurvey | 5.7.0 (2026-08-29) | OfficialStat | Spatial Sampling Design and Analysis |
| stratification | 2.2-7 (2022-04-06) | OfficialStat | Univariate Stratification of Survey Populations |
| surveyplanning | 4.1 (2026-10-05) | OfficialStat | Survey Planning Tools |
| TeachingSampling | 4.1.1 (2020-04-21) |  | Selection of Samples and Parameter Estimation in Finite Population |
| WeightedCluster | 2.0 (2025-12-10) |  | Clustering of Weighted Data |

### representation: small area estimation and MRP (14)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| bayesplot | 1.17.0 (2026-11-20) |  | Plotting for Bayesian Models |
| emdi | 2.2.3 (2025-08-23) | OfficialStat | Estimating and Mapping Disaggregated Indicators |
| hbsae | 1.2 (2022-03-05) | OfficialStat | Hierarchical Bayesian Small Area Estimation |
| JoSAE | 0.3.0 (2018-05-06) | OfficialStat | Unit-Level and Area-Level Small Area Estimation |
| mcmcsae | 0.8.2 (2026-10-17) |  | Markov Chain Monte Carlo Small Area Estimation |
| mind | 1.1.0 (2022-10-27) | OfficialStat | Multivariate Model Based Inference for Domains |
| rsae | 0.3 (2024-02-06) | OfficialStat | Robust Small Area Estimation |
| sae | 1.4 (2026-11-04) | OfficialStat | Small Area Estimation |
| sae2 | 1.2-2 (2025-08-26) |  | Small Area Estimation: Time-Series Models |
| saeRobust | 0.5.0 (2024-03-15) |  | Robust Small Area Estimation |
| saeSim | 0.13.0 (2026-01-26) | OfficialStat | Simulation Tools for Small Area Estimation |
| SAEval | 1.0.0 (2023-03-22) | OfficialStat | Small Area Estimation Evaluation |
| SUMMER | 2.0.0 (2025-01-07) | OfficialStat | Small-Area-Estimation Unit/Area Models and Methods for Estimation in R |
| tidybayes | 3.0.7 (2024-09-15) |  | Tidy Data and 'Geoms' for Bayesian Models |

### representation: weighting and calibration (20)
| package | version (date) | task view | purpose (CRAN title) |
|---|---|---|---|
| anesrake | 0.80 (2018-04-28) | OfficialStat | ANES Raking Implementation |
| CalibrateSSB | 1.4.0 (2026-05-21) | OfficialStat | Weighting and Estimation for Panel Data with Non-Response |
| cobalt | 5.1.0 (2026-11-24) | MissData | Covariate Balance Tables and Plots |
| ebal | 0.2.1 (2026-04-29) |  | Entropy Reweighting to Create Balanced Samples |
| Frames2 | 0.2.1 (2015-12-12) | OfficialStat | Estimation in Dual Frame Surveys |
| GECal | 0.1.7 (2025-07-24) | OfficialStat | Generalized Entropy Calibration |
| icarus | 0.3.4 (2026-10-21) | OfficialStat | Calibrates and Reweights Units in Samples |
| inca | 0.1.0 (2025-05-28) | OfficialStat | Integer Calibration |
| ipfr | 1.0.2 (2020-04-01) |  | List Balancing for Reweighting and Population Synthesis |
| jointCalib | 0.1.0 (2026-04-02) | OfficialStat | A Joint Calibration of Totals and Quantiles |
| laeken | 0.5.3 (2024-01-25) | OfficialStat | Estimation of Indicators on Social Exclusion and Poverty |
| mipfp | 3.2.3 (2026-08-22) | OfficialStat | Multidimensional Iterative Proportional Fitting and Alternative Models |
| optweight | 2.0.1 (2026-03-19) |  | Optimization-Based Stable Balancing Weights |
| PSweight | 2.1.2 (2025-07-22) |  | Propensity Score Weighting for Causal Inference with Observational Studies and Randomized Trials |
| sbw | 1.2 (2025-10-17) |  | Stable Balancing Weights for Causal Inference and Missing Data |
| survey | 4.5 (2026-02-24) | OfficialStat | Analysis of Complex Survey Samples |
| surveysd | 2.0.3 (2026-06-11) | OfficialStat | Survey Standard Error Estimation for Cumulated Estimates and their Differences in Complex Panel Designs |
| svrep | 0.9.2 (2026-10-11) | OfficialStat | Tools for Creating, Updating, and Analyzing Survey Replicate Weights |
| weightflow | 1.3.1 (2026-10-16) | OfficialStat | Weighting Probability and Non-Probability Survey Samples with Recipe-Aware Replicate Variances |
| WeightIt | 2.2.0 (2026-11-23) |  | Weighting for Covariate Balance in Observational Studies |
## 4. Core packages for a design-based survey analyst (notes)
Function names were read from each CRAN reference manual's usage blocks; cautions are mine and flagged as advice, not verified facts, unless quoted from the manual.

- **survey** (survey 4.5, 2026-02-24). Design-based analysis of complex samples (the base of the R survey ecosystem). Variances by linearisation or replicate weights. Key functions: svydesign, svrepdesign / as.svrepdesign, svymean, svytotal, svyby, svyglm, svyquantile, svytable, svyciprop, postStratify, rake, calibrate, trimWeights, withReplicates, svyfactanal, svycralpha. Caution: Everything hangs on a correct design object (strata, clusters, fpc, weights); a wrong object gives silently wrong standard errors. The package homepage still shows version 3.29 while CRAN has 4.5, so use CRAN docs.
- **srvyr** (srvyr 1.3.1, 2026-02-02). dplyr-style verbs over survey design objects. Key functions: as_survey_design, as_survey_rep, as_survey_twophase, survey_mean, survey_total, survey_prop, survey_median, survey_quantile, survey_ratio, cascade, summarise. Caution: A wrapper: all variance logic stays in survey. Check survey_median / survey_old_median differences before reporting.
- **svrep** (svrep 0.9.2, 2026-10-11). Create, adjust and analyse replicate weights; calibration and nonresponse adjustment applied to replicate designs. Key functions: as_bootstrap_design, as_gen_boot_design, as_fays_gen_rep_design, as_random_group_jackknife_design, calibrate_to_estimate, calibrate_to_sample, redistribute_weights, summarize_rep_weights, svyby_repwts, compress_design. Caution: Newer package (0.9.x), still evolving. Choose the replication method to match the sample design, not for convenience.
- **PracTools** (PracTools 1.8, 2026-11-05). Companion to the Valliant, Dever, Kreuter book: sample size, design effects, variance components, weighting-class tools. Key functions: nProp, nCont, nPPS, nDomain, BW2stagePPS, BW3stagePPS, deffK, deffCR, strAlloc, clusOpt2, pclass, NRadjClass, gammaFit. Caution: Functions follow textbook formulas; inputs (variance components, design effect assumptions) drive answers.
- **sampling** (sampling 2.11, 2025-07-10). Classic selection algorithms and calibration. Key functions: strata, cluster, mstage, inclusionprobabilities, UPsystematic, UPbrewer, UPtille, samplecube, balancedstratification, calib, HTestimator, varHT, regest. Caution: Wide but old-style interface (matrix inputs). Not tidy; document seeds.
- **BalancedSampling** (BalancedSampling 2.1.1, 2024-11-18). Balanced and spatially balanced sampling. Key functions: cube, cubestratified, lpm1, lpm2, lcube, scps, hlpm2, sb. Caution: Selection only. Estimation after selection needs survey or sampling.
- **SamplingStrata** (SamplingStrata 1.6, 2026-11-27). Optimal stratification and allocation under precision constraints (multivariate, multidomain). Key functions: buildFrameDF, buildStrataDF, optimStrata, optimizeStrata, KmeansSolution, selectSample, evalSolution, bethel. Caution: Requires a sampling frame with auxiliary variables correlated with targets; results depend on the optimiser settings.
- **R2BEAT** (R2BEAT 1.0.5, 2023-05-25). Multivariate optimal allocation for one- and two-stage designs. Key functions: beat.cv, sensitivity_min_SSU, sens_names, build_dummy_variables, plot_sens. Caution: Narrow scope (allocation). Smaller user base than the packages above.
- **surveysd** (surveysd 2.0.3, 2026-06-11). Calibration by iterative proportional fitting, bootstrap weights and standard errors for rotating panels. Key functions: ipf, draw.bootstrap, recalib, calc.stError, rescaled.bootstrap, kishFactor. Caution: Designed for EU-SILC style rotating panels; check fit to a different design.
- **laeken / convey** (laeken 0.5.3, 2024-01-25; convey 1.0.1, 2024-10-16). Indicators of income and poverty with design-aware variance (convey adds svy* functions on survey objects). Key functions: laeken: gini, arpr, qsr, calibWeights, weightedMedian; convey: convey_prep, svygini, svyarpr, svyqsr, svyfgt. Caution: Domain-specific (inequality), but the convey pattern shows how to extend survey objects.
- **mice** (mice 3.20.0, 2026-11-30). Multiple imputation by chained equations. Key functions: mice, complete, with, pool, mice.impute.pmm, md.pattern, ampute, futuremice, make.predictorMatrix. Caution: Imputation model must include design variables (strata, cluster, weights proxies); pooling survey estimates needs survey-aware analysis, see mitools.
- **mitools** (mitools 2.7, 2026-08-31). Combine estimates from multiply imputed datasets (works with survey design objects). Key functions: imputationList, MIcombine, MIextract, withPV. Caution: Small, stable; use with survey::svydesign built on an imputationList.
- **VIM** (VIM 7.5.1, 2026-12-10). Imputation (kNN, hot deck, regression, robust) and visualisation of missingness. Key functions: aggr, marginplot, matrixplot, kNN, hotdeck, irmi, regressionImp, rangerImpute. Caution: Mostly single imputation; not a substitute for proper multiple imputation in inference.
- **StatMatch** (StatMatch 1.4.3, 2025-01-08). Statistical matching and data fusion of two sources, hot deck and bounds. Key functions: NND.hotdeck, RANDwNND.hotdeck, mixed.mtc, comb.samples, create.fused, harmonize.x, Frechet.bounds.cat, gower.dist. Caution: Matching rests on conditional independence given the matching variables; check Frechet bounds.
- **fastLink** (fastLink 0.6.1, 2023-11-17). Probabilistic (Fellegi-Sunter) record linkage for large files with missing data. Key functions: fastLink, getMatches, blockData, dedupeMatches, clusterMatch, confusion, aggregateEM. Caution: Blocking choices strongly affect results; evaluate linkage error.
- **reclin2** (reclin2 0.6.0, 2025-09-06). Probabilistic record linkage and deduplication, tidy-ish pipeline. Key functions: pair_blocking, compare_pairs, problink_em, predict, select_threshold, select_n_to_m, link, deduplicate_equivalence. Caution: Needs manual threshold decisions; no built-in linkage-error propagation.
- **nonprobsvy** (nonprobsvy 0.3.0, 2026-09-23). Inference for nonprobability samples using a reference probability sample (IPW, mass imputation, doubly robust). Key functions: nonprob, control_inf, control_out, control_sel, method_glm, method_nn, method_pmm, check_balance, pop_size. Caution: Version 0.3.0 (pre-1.0): API may change. Needs a probability reference sample with the same covariates.
- **sae** (sae 1.4, 2026-11-04). Area-level and unit-level small area estimation (Fay-Herriot, EBLUP, EBP). Key functions: direct, eblupFH, mseFH, eblupSFH, pbmseSFH, eblupBHF, pbmseBHF, ssd, pssynt. Caution: Standard references-based tool; requires design-based direct estimates and variances as inputs for area-level models.
- **emdi** (emdi 2.2.3, 2025-08-23). Direct, EBP and Fay-Herriot estimation of disaggregated indicators with maps and diagnostics. Key functions: ebp, fh, direct, compare_pred, compare_plot, map_plot, data_transformation, estimators. Caution: Unit-level EBP assumes population covariate microdata; transformations matter.
- **hbsae** (hbsae 1.2, 2022-03-05). Hierarchical Bayes / REML small area estimation. Key functions: fSAE, fSAE.Area, fSAE.Unit, fSurvReg, EST, RMSE, CVarea. Caution: Small, with smaller documentation base than sae and emdi.
- **lavaan** (lavaan 0.7-4, 2026-12-05). Structural equation modelling and CFA. Key functions: cfa, sem, growth, fitMeasures, lavInspect, lavTest, lavPredict. Caution: Check the lavaan documentation on handling of sampling weights and clustered data before using on complex samples; the old lavaan.survey bridge is archived.
- **mirt** (mirt 1.49, 2026-12-13). Unidimensional and multidimensional IRT, multiple-group models and DIF. Key functions: mirt, multipleGroup, bfactor, mixedmirt, fscores, itemfit, DIF, M2. Caution: IRT standard errors assume simple random responses; weights and clustering are not the focus.
- **psych** (psych 2.6.9, 2026-09-30). Exploratory factor analysis, reliability and scale scoring. Key functions: fa, fa.parallel, omega, alpha, principal, scoreItems, VSS. Caution: Not design-aware; use weighted correlation matrices with care. Very large package.
- **semTools** (semTools 0.5-10, 2026-10-07). Add-ons for SEM: measurement invariance, reliability, missing-data workflows. Key functions: measEq.syntax, permuteMeasEq, compareFit, reliability, compRelSEM, plausibleValues, partialInvariance. Caution: Depends on lavaan versions; some functions are being deprecated and replaced.
- **poLCA** (poLCA 1.6.0.2, 2026-02-11). Latent class analysis for polytomous indicators. Key functions: poLCA, poLCA.entropy, poLCA.posterior, poLCA.predcell, poLCA.simdata. Caution: No weights support is claimed here: verify in the manual before use on weighted samples.
- **WeMix** (WeMix 4.0.3, 2023-11-03). Weighted multilevel mixed-effects models (pseudo maximum likelihood). Key functions: mix, waldTest. Caution: Needs level-specific weights; modest feature set.
- **svyVGAM** (svyVGAM 1.3, 2026-01-16). Design-based inference for vector GLMs (extends survey). Key functions: svy_vglm. Caution: Small package; last published 2026-01.
- **gustave** (gustave 1.0.1, 2026-09-05). Analytical variance estimation toolkit. Key functions: define_variance_wrapper, qvar, res_cal, varSYG, varDT, var_srs, ratio, total. Caution: Requires you to define the wrapper for the design; steeper learning curve.
- **sdcMicro** (sdcMicro 5.8.2, 2026-06-12). Statistical disclosure control for microdata. Key functions: createSdcObj, freqCalc, kAnon, localSuppression, microaggregation, addNoise, measure_risk, ldiversity. Caution: Anonymisation reduces utility; run risk and utility checks. New LLM helper functions appear in the manual index; treat them as experimental.
- **synthpop** (synthpop 1.9-3, 2026-09-10). Synthetic data generation and utility checks. Key functions: syn, syn.cart, syn.rf, compare, multi.compare, disclosure, utility.gen, sdc. Caution: Synthetic data do not guarantee disclosure safety; assess utility and risk.
- **validate / errorlocate** (validate 1.1.7, 2025-12-10; errorlocate 1.1.2, 2025-07-23). Rule-based data validation (validate) and Fellegi-Holt error localisation (errorlocate). Key functions: validate: validator, confront, check_that, violating, summary; errorlocate: locate_errors, replace_errors. Caution: Rules must be written by subject experts; error localisation is automatic only for the rules supplied.
- **haven / labelled** (haven 2.6.1, 2026-12-19; labelled 2.16.1, 2026-08-20). Read and write SPSS, Stata, SAS files; manage value and variable labels. Key functions: haven: read_sav, read_dta, read_sas, as_factor, zap_labels; labelled: var_label, val_labels, set_value_labels, look_for, to_factor. Caution: Labelled vectors can break in modelling code; convert deliberately (as_factor) before analysis.
- **qualtRics / REDCapR / formr** (qualtRics 3.3.0, 2026-06-25; REDCapR 1.7.0, 2026-08-20; formr 1.1.0, 2026-06-16). Survey platform access. Key functions: qualtRics: all_surveys, fetch_survey, read_survey, survey_questions; REDCapR: redcap_read, redcap_metadata_read, redcap_write; formr: formr_connect, formr_results, formr_api_* family. Caution: Tokens and credentials are required; keep them out of code (use environment variables).

Not repeated in the list above but verified on CRAN and worth a mention: WeightIt and cobalt (propensity/balance weighting), mase (model-assisted estimators), rstanarm and brms (Bayesian multilevel regression, usual route for MRP), ellmer (LLM chat interface, 0.5.2 at fetch time), mall and tidyllm (LLM calls over text), eatRep and BIFIEsurvey (replicate weights with multiply imputed data and plausible values; BIFIEsurvey includes BIFIE.lavaan.survey), spsurvey (spatially balanced design and analysis), FHDI (fractional hot deck).

## 5. Companion books and free texts (verified today)
- Lumley, *Complex Surveys: A Guide to Analysis Using R* (Wiley). Source: the survey package homepage, https://r-survey.r-forge.r-project.org/survey/ . Page lists the book and related resources (sqlsurvey experimental package, SDaA, ASDA-style scripts from Damico on GitHub).
- Zimmer, Powell, Velasquez, *Exploring Complex Survey Data Analysis Using R: A Tidy Introduction with {srvyr} and {survey}* (CRC Press, Nov 2024). Free online: https://tidy-survey-r.github.io/tidy-survey-book/ . Uses srvyr and survey.
- Valliant, Dever, Kreuter, *Practical Tools for Designing and Weighting Survey Samples*, 2nd ed., Springer 2018, DOI 10.1007/978-3-319-93632-1 (publisher listing found by search; the Springer page itself redirected to a login and was not read). Its companion is the PracTools package, whose CRAN description cites the same DOI (verified).
- Lohr, *Sampling: Design and Analysis*, 3rd ed.: data and functions in CRAN package SDAResources 0.1.1 (2021-10-22); the older SDaA 0.1-5 (2022-04-11) covers the 1999 edition. R companion: Lu and Lohr, *R Companion for Sampling: Design and Analysis* (Routledge/CRC), listing https://www.routledge.com/9781032135946 and companion PDF page https://www.math.unm.edu/~luyan/rbook/rbook.html (found by search, not fetched).

## 6. Unverified list (not in the main table)
These names came from my first recall of survey-related packages and were NOT found on CRAN or in the CRAN archive today. Treat as non-existent until shown otherwise; do not cite in skills.
SamplingUtil, autumn, survey.weights, srvyrexploR, svyglm (a function in survey, not a package), poststratify, gregg, MIAnalyze, GPCM, survey.experiment, surveymonkey, koboextractr, surveytoolbox.
Also: sqlsurvey (named on the survey homepage as an experimental package) is not on CRAN today; not otherwise verified.

## 7. Verified but not on CRAN today
- Archived on CRAN (source tarballs still in the archive): lavaan.survey, cregg, shinysurveys, rMIDAS, diffpriv, SAEforest, odkr, rdd, userfriendlyscience, datadigest, svyPVpack, BaylorEdPsych. Two of these (rMIDAS, diffpriv) are labelled archived in the task view texts.
- Elsewhere: cmdstanr (Stan R-universe, https://mc-stan.org/cmdstanr/), ruODK (rOpenSci R-universe / GitHub, https://github.com/ropensci/ruODK), pewmethods (GitHub, https://github.com/pewresearch/pewmethods; survey weighting and recoding helpers from a polling organisation; the page did not mention CRAN). A GitHub page for lavaan.survey that I guessed returned 404, so its current home is unverified.

## 8. Gaps: survey tasks with weak R support
- Paradata, responsive and adaptive design: no mature dedicated CRAN package surfaced in the task views or my package checks; analysis is typically done with general tools (lme4, survey, tidyverse) plus platform APIs.
- Interviewer effects and cognitive pretesting: no dedicated survey-specific package found; mixed models (lme4, in the list) is the usual route. Cognitive interview coding has no R tool I could verify.
- Measurement models on complex samples: the Psychometrics task view lists no packages for complex survey support, and lavaan.survey is archived; weighted multilevel IRT or SEM needs care.
- Careless responding and response styles: careless (1.2.2, 2023) and PCMRS exist; nothing listed in the task view under careless responding.
- Nonprobability inference: young, fast-moving (nonprobsvy 0.3.0, NonProbEst); expect API changes.
- Coding of open-ended and occupational responses: no verified CRAN package; LLM interfaces (ellmer, mall, tidyllm) are general, not survey-specific.
- MRP: no dedicated CRAN package was verified in this pass (users rely on rstanarm/brms/lme4). Not claimed as absent beyond that.
- Not exhaustive: Causal Inference, Mixed Models and Bayesian task views were not read in full.
