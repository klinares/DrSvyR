# The map: tools, themes, skills, packages, reviews, sources

**Draft of 23 December 2026, revised after two faculty reviews, awaiting Kevin's approval.** The overnight build went ahead on it; anything here can still change.
Marks: *(built)* exists today, *(tonight)* being built, *(later)* not started. Placement is judgement, except the package versions and passage counts, which were checked.

## 1. Tools against themes

| Theme (tree branch) | Surv_expeRt | Surv_questionR | Surv_estimatoR | Home |
|---|---|---|---|---|
| **Total survey error** (the centre) | Frames every answer | Measurement side | Representation side: what the estimate does not cover | Organises the cards |
| Applied sample design | Answers | - | Reads strata, clusters, weights and fpc from the documents | - |
| Survey statistics | Answers | - | Mean and proportion *(tonight)*; calibration, replicates, differences *(later)* | - |
| Social-science measurement | Answers | Core: attitude, behaviour and sensitive items | Item wording as a caution *(later)* | - |
| Data science and survey ML | Answers | - | *(later)*: with the survey cautions on weights and clusters | - |
| Newer frameworks (linkage, found data, disclosure) | Answers; the thinnest shelf | - | Disclosure rules in the gate | - |

A passage may sit under several themes. Themes reuse the labels already in the store.

## 2. What each tool runs on

| | Surv_expeRt | Surv_questionR | Surv_estimatoR | Home |
|---|---|---|---|---|
| **State** | *(built)* as SurvAI_Expert; moves to the new store *(later)* | *(built)* as QuestionR; harness *(later)* | First slice *(tonight)* | *(later)* |
| **Skills** (btw folder format) | Search by theme; explain with an example | Attitudinal, behavioural and sensitive items; response process | Decide the variance estimator; explain, then ask; review bias against variance; explain a margin of error *(tonight)* | none |
| **Means** | ellmer, btw | ellmer, btw | ellmer, btw, commons in trusted-only mode | none |
| **R packages** | the store's own search | *(later)* | survey, haven, yaml, ggplot2; srvyr, PracTools, tidymodels when a skill needs them | static site from README.md |
| **Who computes** | R scores retrieval | R counts flags | R computes every number | - |

## 3. Review standards

Postdoc (Sonnet) drafts, faculty (Opus) reviews, R calls the reviewer so that it cannot be skipped. Gemma 4 can give a second-family read at work.

| Faculty review | Question it asks | Applies to |
|---|---|---|
| **Bias against variance** (always on) | What does this choice do to bias, what to variance, and is the stated margin of error honest? | Every estimate; design advice in ExpeRt; question changes that trade one for the other |
| Sample design and variance estimation | Do strata, first-stage clusters, weights and fpc agree with the technical report? | EstimatoR. Tonight the bias-variance reviewer covers this too |
| Measurement | Can respondents understand, recall, judge and report this honestly? | QuestionR |
| Evidence | Does the cited passage support the claim? | ExpeRt, and the cited reasons in EstimatoR |
| R's own checks (no model) | Do the counts agree with the document, is the declaration free of faults, are published figures reproduced, is a group too small or too uncertain to show? | EstimatoR, before and after the faculty |

A reviewer's approval does not prove a design. If the document gives no counts and no figure is published, no check in the tool can find a missing cluster variable, and the report says so.

## 4. Source materials

| Material | Feeds | Where it is |
|---|---|---|
| Course lectures, labs, assignments (434 documents) | All themes; most of statistics, ML and measurement | the store |
| PracTools textbook, tidysurvey and sampling books (30 documents) | Sample design, weighting, variance. Agents read them; users see the reference only | the store |
| Added readings (6), training slides (3) | AI in survey work, newer frameworks | the store |
| Specification 19, report rules 16 | EstimatoR's checks, Match and report | git history (removed 30 December 2026) |
| Crosswalk 18, quality indicators 20 | QuestionR with EstimatoR, later | git history (removed 30 December 2026) |
| Test protocol 17 | All tests | git history (removed 30 December 2026) |
| NHANES 2015-2016 course extract, with 18 published percentages and standard errors | EstimatoR's first test survey: a wrong design gives a wrong standard error there, sometimes too small and sometimes too large | outside the repository; figures from NCHS Data Brief 290 |
| School samples `survey::api`, with the full population | EstimatoR's second test, and the clearest case of a standard error that is far too small when clusters are left out. Population values are known; interval coverage is not yet tested | the survey package |

## 5. Order

Store, then EstimatoR's first slice, then its tests, then your review. ExpeRt, QuestionR and Home wait for that review. Surv_designR stays benched.
