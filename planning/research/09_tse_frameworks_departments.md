# 09 - TSE frameworks, found-data extensions, and how real survey programs are organized

Date: 2026-12-21. Web research by one of several parallel researchers.

Status labels used throughout:
- **V** = verified today from a page or search result I actually saw (abstract, publisher/catalog page, or university page).
- **M** = from memory, not verified today.
- **N** = not confirmed (tried, could not fetch or contradictory).

Tool limits today: several publisher and university pages returned 403/404/503 (src.isr.umich.edu, surveydatascience.isr.umich.edu, isr.umich.edu, UMD academic catalog program page, O'Reilly chapter for Biemer and Amaya). The TED-On PDF was fetched but could not be text-extracted (no pdf library available), so its error list is **N**. Journal full texts are paywalled; I relied on abstracts, catalog records and search snippets.

---

## 1. The TSE framework (canonical sources)

### 1.1 Groves et al., Survey Methodology (Wiley)
- Groves, R. M., Fowler, F. J., Couper, M. P., Lepkowski, J. M., Singer, E., and Tourangeau, R. (2004; 2nd ed. 2009). *Survey Methodology.* Hoboken, NJ: Wiley. **M** for edition years and authors; not re-verified today. 2nd ed. ISBN and DOI left blank.
- The "survey lifecycle from a quality perspective" figure has two parallel strands. Component names below are **M** (not re-checked against the book today); please verify against the book before putting them in a store file.
  - Measurement strand: Construct -> Measurement -> Response -> Edited response. Quality concepts linking them: validity (construct to measurement), measurement error (measurement to response), processing error (response to edited response).
  - Representation strand: Target population -> Sampling frame -> Sample -> Respondents -> Postsurvey adjustments. Linking errors: coverage error (population to frame), sampling error (frame to sample), nonresponse error (sample to respondents), adjustment error (respondents to adjusted data).
  - The two strands meet at the "Survey statistic".

### 1.2 Groves and Lyberg (2010)
- Groves, R. M., and Lyberg, L. (2010). Total survey error: Past, present, and future. *Public Opinion Quarterly*, 74(5), 849-879. **V** (OUP page at academic.oup.com/poq/article/74/5/849/1817502 found; volume, issue, start page seen). DOI believed 10.1093/poq/nfq065 - **M, not verified**; leave blank if unchecked. End page 879 **M**.
- Content (abstract level, V): TSE describes statistical properties of survey estimates, incorporating many error sources. Historical-development detail beyond the abstract is **M** (Deming's 1944 list, Hansen/Hurwitz/Bershad, Kish, the Groves 1989 treatment, the later quality-framework turn).

### 1.3 Biemer (2010) and Biemer and Lyberg (2003)
- Biemer, P. P. (2010). Total survey error: Design, implementation, and evaluation. *Public Opinion Quarterly*, 74(5), 817-848. **M** (same special issue as 1.2, which is V; Biemer pages not seen today).
- Biemer, P. P., and Lyberg, L. E. (2003). *Introduction to Survey Quality.* Wiley. **M**. Error list (**M**): specification error, frame error (omissions, duplications, erroneous inclusions), nonresponse error (unit and item), measurement error (respondent, interviewer, instrument, mode), data processing error (editing, coding, data entry), plus sampling error as a variance component.

### 1.4 Weisberg (2005)
- Weisberg, H. F. (2005). *The Total Survey Error Approach: A Guide to the New Science of Survey Research.* Chicago: University of Chicago Press. **M**, not verified today. Typology (**M**): respondent selection issues (sampling, coverage, nonresponse), response accuracy issues (respondent, interviewer, mode), survey administration issues (postsurvey, mode, comparability across surveys/time/countries).

### 1.5 Biemer et al. (eds.) (2017)
- Biemer, P. P., de Leeuw, E., Eckman, S., Edwards, B., Kreuter, F., Lyberg, L. E., Tucker, N. C., and West, B. T. (eds.) (2017). *Total Survey Error in Practice.* Hoboken, NJ: Wiley. **V** that the book exists with ISBN-13 9781119041672 in the O'Reilly record (chapter 1 "The Roots and Evolution of the Total Survey Error Concept"; chapter 2 is Hsieh and Murphy). Editor list is **M**.

### 1.6 Total Survey Quality dimensions
- Statistical-agency quality frameworks (Eurostat European Statistics Code of Practice / ESS quality dimensions; Statistics Canada; US federal) use: accuracy, relevance, timeliness, accessibility, coherence, comparability (some add punctuality, clarity, interpretability, credibility). **M**, not verified today. Citing authority: use the Eurostat ESS Quality Assurance Framework page when you need a link; not fetched today.
- Why it matters for the hierarchy: TSE is about accuracy only; a "quality" supervisor role covering timeliness, relevance, cost and comparability sits above the error-source specialists (Biemer 2010 frames TSE as cost-quality trade-off, **M**).

---

## 2. Extensions to found data, big data, data science

| Source | Status | What it contributes |
|---|---|---|
| Japec, L., Kreuter, F., Berg, M., Biemer, P., Decker, P., Lampe, C., Lane, J., O'Neil, C., Usher, A. (2015). Big Data in survey research: AAPOR Task Force report. *POQ* 79(4), 839-880. DOI 10.1093/poq/nfv039 | **V** (catalog records) | Big Data defined by volume, variety, velocity and organic creation; paradigm shift; warns volume does not compensate for other deficiencies; recommends standards. Includes "total error" thinking at the level of recommendations; the detailed error lists inside are **N**. |
| Amaya, A., Biemer, P., Kinyon, D. (2020). Total error in a big data world: Adapting the TSE framework to big data. *J. Survey Statistics and Methodology* 8(1), 89-119. DOI 10.1093/jssam/smz056 | **V** (RTI listing) | Total Error Framework (TEF): aims to be inclusive of many Big Data types, comprehensive, and unified so big-data errors compare with survey errors. The named error components: **N** from abstract. From memory (**M**): data generation errors (missing/incomplete, specification, ... ), data filtering/extraction/transformation errors, analysis errors, with measurement, representation and processing-type errors in each stage. Do not cite component names until checked. |
| Biemer, P., and Amaya, A. (2020?). "Total error frameworks for found data" and "...for hybrid estimation" | **V** that a chapter "Total Error Frameworks for Found Data" exists in *Big Data Meets Survey Science* (Wiley, ch. 4) and an RTI item "Total error frameworks for hybrid estimation applications" exists. Year, editors, pages blank. | Found data becomes "found" when used for an analytic purpose. Hybrid (integrated survey + found data) estimates. |
| Sen, I., Flock, F., Weller, K., Weiss, B., Wagner, C. (2021). A total error framework for digital traces of human behavior on online platforms (TED-On). *POQ* 85(S1), 399-422. | **V** for authors, venue, volume, pages (search/GESIS record); arXiv:1907.08228 | Inspired by TSE; synthesizes errors for digital-trace studies and adds error types specific to digital traces, giving a shared vocabulary for diagnosing and documenting. Individual error names: **N** (PDF could not be read). Follow-up: Total Error Sheets for Datasets (TES-D), arXiv 2306.14219 (**V** exists; details not read). |
| Hsieh, Y. P., and Murphy, J. (2017). Total Twitter error: Decomposing public opinion measurement on Twitter from a total survey error perspective. In Biemer et al. (eds.), *Total Survey Error in Practice*, pp. 23-46. Wiley. | **V** | Three exhaustive, mutually exclusive error sources: query error, coverage error, interpretation error. |
| Zhang, L.-C. (2012). Topics of statistical theory for register-based statistics and data integration. *Statistica Neerlandica* 66(1), 41-63 | **M**, not verified (the "two-phase life cycle" paper; title/pages from memory) | Two-phase life cycle: phase 1 from source data to integrated micro-data (e.g., linkage, relevance, coverage errors of administrative sources), phase 2 from micro-data to statistic. |
| Meng, X.-L. (2018). Statistical paradises and paradoxes in big data (I): Law of large populations, big data paradox, and the 2016 US presidential election. *Annals of Applied Statistics* 12(2), 685-726. DOI 10.1214/18-AOAS1161SF | **V** | Data defect correlation; shows population inferences from big data are undermined without data-quality accounting ("Big Data Paradox"). |
| Elliott, M. R., and Valliant, R. (2017). Inference for nonprobability samples. *Statistical Science* 32(2), 249-264. DOI 10.1214/16-STS598 | **V** (Project Euclid) | Model-based inference needed for nonprobability samples; quasi-randomization and superpopulation modelling. |

### 2.1 ML and LLM errors in survey pipelines
The literature is **thin and contested**; I found no accepted total-error framework for LLM-augmented surveys.
- Argyle, L. P., et al. (2023). Out of one, many: Using language models to simulate human samples. *Political Analysis* (Feb 2023). **V** (Cambridge page); introduces "silicon samples"; reports algorithmic bias that is fine-grained and demographically correlated. Volume/pages blank.
- Bisbee, J., et al. (2024). Synthetic replacements for human survey data? The perils of large language models. *Political Analysis* 32, 401-416. **V**. Aggregate means look similar to ANES, but regression conclusions often differ, and replication fails.
- Later 2025-2026 studies (arXiv) report conditional, item-specific validity and sensitivity to elicitation wording. **V** only at search-snippet level; do not cite individually without reading.
- LLM-assisted coding error as a processing-error source: no verified framework found (**N**). Treat it as processing error plus a model-misclassification term (see taxonomy).

---

## 3. Harmonized taxonomy (SYNTHESIS - my proposal, not from the literature)

Mappings to source frameworks use the **M** component names from section 1 unless marked V.

### Arm A: REPRESENTATION (who is in the data)
| Error source | One-sentence definition | Source framework | Appears elsewhere as |
|---|---|---|---|
| Coverage | Target population units missing, duplicated or ineligible in the frame | Groves et al. lifecycle; Biemer-Lyberg "frame error" | Hsieh-Murphy "coverage error" (V); TED-On platform/population coverage (name N); Zhang phase-1 coverage of sources (M) |
| Sampling | Variation and bias from observing a subset by a selection mechanism | Groves et al.; Biemer-Lyberg | Selection bias of found data (Meng defect correlation, V) |
| Unit nonresponse | Sampled units do not respond, differently from respondents | Groves et al. | Self-selection in nonprobability samples (Elliott-Valliant, V) |
| Adjustment / weighting | Error introduced or left by postsurvey adjustment, calibration, imputation of units | Groves et al. "adjustment error" | Quasi-randomization (Elliott-Valliant, V) |
| Selection / inclusion in found data | Mechanism that determines which units generate records (platform users, active accounts) | TEF/TED-On (names N) | Coverage + nonresponse analog |

### Arm B: MEASUREMENT (what is recorded about each unit)
| Error source | Definition | Source | Elsewhere as |
|---|---|---|---|
| Specification / validity | Measured concept differs from intended construct | Groves et al. validity; Biemer-Lyberg specification | Hsieh-Murphy interpretation error (partial, V); Total Survey Quality "relevance" |
| Measurement (respondent, interviewer, instrument) | Response departs from true value | Groves et al.; Biemer-Lyberg | Platform measurement error in TED-On (M) |
| Item nonresponse | Missing answers within responding units | Biemer-Lyberg | Imputation error (see cross-cutting) |
| Mode effects | Differences in answers due to channel | Weisberg; Biemer-Lyberg | Platform affordance effects (TED-On, M) |
| Processing | Editing, coding, data entry errors | Groves et al.; Biemer-Lyberg | LLM coding error (proposed); data transformation errors in TEF (M) |

### Arm C: FOUND DATA / DATA SCIENCE
| Error source | Definition | Source | Elsewhere as |
|---|---|---|---|
| Query / extraction | Retrieval rules (keywords, API) capture a distorted subset | Hsieh-Murphy query error (V) | Filtering/extraction error in TEF (M) |
| Interpretation / classification | Algorithmic or human labelling of unstructured content mismatches the concept | Hsieh-Murphy (V) | Processing error; ML misclassification |
| Data generation / provenance | How platform or process created the records, including bots, duplicates, platform change | TEF, TED-On (names N) | Frame error analog |
| Integration / linkage | False matches and missed links across sources | Zhang phase 1 (M) | Hybrid-estimate error (Biemer-Amaya, V) |
| Data defect correlation | Association between being recorded and the outcome | Meng 2018 (V) | Nonresponse/selection bias |
| Model / analytic | Error from model misspecification and inference choices | Elliott-Valliant (V), Zhang phase 2 (M) | Estimation error |
| Synthetic-respondent / generative | Bias and non-replicability when LLM output stands in for respondents | Bisbee et al. (V); Argyle et al. (V) | Proposed new row; no accepted framework |

### Cross-cutting (not owned by one arm)
Mode; adjustment/weighting; processing; modelling and analytic error; comparability (across time, mode, country: Weisberg V-M); documentation/provenance; cost and timeliness (Total Survey Quality). Suggest these be owned by "service" roles or by the supervisor, with arm faculty consulted.

### Awkward places for a three-arm split
1. **Adjustment/weighting** corrects representation but is an estimation step also needed for measurement-error correction and for found data; the lifecycle places it only in representation.
2. **Processing error** sits on the measurement strand in Groves et al. but is the central error of found-data pipelines (extraction, classification).
3. **Mode effects** are measurement, but mode also drives who responds (representation); Weisberg treats mode as a separate administration issue.
4. **Interpretation error** (Hsieh-Murphy) is measurement-like (construct mismatch) but lives in found data.
5. **Model/analytic error** has no home in the classic lifecycle; Zhang, Meng and Elliott-Valliant put it in the inferential stage.
6. **Found data blurs the arm boundary itself**: coverage and measurement cannot be separated when the analyst does not control collection (TEF aims to unify; details N).
7. **Specification/validity** is "relevance" for statistical agencies, a quality dimension rather than an error.

---

## 4. How real programs are organized

### 4.1 JPSM (Maryland) - official pages
- **V** (jpsm.umd.edu program-overview page): offers Ph.D. in survey methodology, M.S. in survey and data science, certificate and citation programs, and short courses. Full-time and part-time students, many online classes. Faculty come from the University of Maryland, the University of Michigan and Westat. Research highlights listed: measuring economic activity, mobile survey design, complex social/biomedical data, statistical methodology for large complex databases. (JPSM is a partnership of UMD, Michigan and Westat; the Wikipedia/search records also say so.)
- **V** (jpsm.umd.edu masters page): MS has three tracks: Statistical Science, Social and Psychological Science, Data Science; 46 credit hours; general core 31 credits; track core 12 (social), 12 (statistics), 9 (data science). Internship recommended, not required (page wording ambiguous).
- Core courses listed (V): SURV621 Fundamentals of Data Collection 1; SURV622 Fundamentals of Data Collection 2; SURV615 Statistical Modeling and Machine Learning 1; SURV616 Statistical Modeling and Machine Learning 2; SURV617 Applications of Statistical Modeling; SURV720 Total Survey Error and Quality 1; SURV721 Total Survey Error and Quality 2 (curriculum update noted effective Spring 2028); SURV727 Fundamentals of Data Display and Computing; SURV740 Fundamentals of Inference; SURV745 Practical Tools for Study Design and Inference; SURV772 Survey Design Seminar.
- Other courses seen (V): SURV410 Intro to Probability; SURV420 Intro to Statistics; SURV440 Sampling Theory; SURV625 Applied Sampling; SURV630 Questionnaire Design (and Evaluation); SURV632 Cognition, Communication and Survey Measurement; SURV613 Machine Learning for Social Science; SURV701 Analysis of Complex Sample Survey Data; SURV742 Inference from Complex Surveys; SURV400 Fundamentals of Survey and Data Science; SURV627 Experimental Design for Surveys (fall 2025 offering); SURV611 Review of Statistical Concepts; SURV656 Web-based Methodology; SURV699 special topics (e.g., Psychology of Survey Response, Cross-cultural survey research). Track-to-course assignment: N (page garbled). Full authoritative list: academiccatalog.umd.edu/graduate/courses/surv/ (not fetched; 503 on the program page).
- PhD concentrations: search record says statistical and social science concentrations at first enrollment in 2000 (V, secondary source); a current data science PhD track: N.
- Note for the store: the interesting match with this design is SURV720/721 "Total Survey Error and Quality", which is the course that would underpin the TSE faculty.

### 4.2 Michigan - official pages
- **V** (search snippets of university pages): Michigan Program in Survey and Data Science (MPSDS; formerly Michigan Program in Survey Methodology) offers MS and PhD in Survey and Data Science, housed in the Rackham Graduate School and based at ISR; PhD fully funded for four years. ISR has 300+ research scientists in 20+ disciplines; SRC is one of ISR's centers. Summer Institute in Survey Research Techniques: founded 1948, noncredit short courses.
- Internal structure of SRC (survey methodology program as research unit, Survey Research Operations, sampling/statistical design groups): **N** - pages returned 403. From memory (**M**): SRC has units for sampling, survey operations (field, telephone), and methodology research, with a Survey Methodology program sharing faculty with the degree program.

### 4.3 Roles and supervision
Documented (V) only to the extent above: students, faculty, short courses, internships, fully funded PhD. Everything below is **general academic practice (M, not documented on pages read)**:
- Faculty/PIs own projects and funding; research scientists run studies; postdocs specialize and mentor; graduate research assistants do the work.
- Supervision: advisor, qualifying/comprehensive exams, dissertation committee, proposal and defense; design reviews and statistical review before fielding; IRB approval of human-subjects protocols; peer review of papers; replication/reproducibility packages; survey operations quality control (interviewer monitoring, pretest, cognitive testing).
- Mapping implication: the AI hierarchy needs explicit gates (design review, statistical review, "IRB" analog for data governance, replication check) as distinct from the error-source roles.

---

## 5. Core texts per error source (existence checks)

Status: **M** for all unless noted; I did not run a verification search for these. Latest edition years are from memory and must be checked before citing.

| Area | Texts | Notes |
|---|---|---|
| Sampling | Lohr, *Sampling: Design and Analysis* (3rd ed. 2021, CRC) ; Kish, *Survey Sampling* (1965, Wiley); Cochran, *Sampling Techniques* (3rd ed. 1977, Wiley); Sarndal, Swensson, Wretman, *Model Assisted Survey Sampling* (1992, Springer); Valliant, Dever, Kreuter, *Practical Tools for Designing and Weighting Survey Samples* (2nd ed. 2018, Springer) | Valliant et al. 2nd ed. companion material is open; not verified |
| Nonresponse | Groves and Couper, *Nonresponse in Household Interview Surveys* (1998, Wiley); Little and Rubin, *Statistical Analysis with Missing Data* (3rd ed. 2019, Wiley) | |
| Measurement | Tourangeau, Rips, Rasinski, *The Psychology of Survey Response* (2000, Cambridge); Saris and Gallhofer, *Design, Evaluation and Analysis of Questionnaires for Survey Research* (2nd ed. 2014, Wiley); Fowler, *Improving Survey Questions* (1995) / *Survey Research Methods* (5th ed. 2014, Sage) | |
| Questionnaire | Dillman, Smyth, Christian, *Internet, Phone, Mail, and Mixed-Mode Surveys: The Tailored Design Method* (4th ed. 2014, Wiley) | |
| Weighting | Valliant, Dever, Kreuter (above); Valliant and Dever, *Survey Weights: A Step-by-Step Guide to Calculation* (2018, Stata Press) | |
| Small area | Rao and Molina, *Small Area Estimation* (2nd ed. 2015, Wiley) | |
| Complex survey analysis | Lumley, *Complex Surveys: A Guide to Analysis Using R* (2010, Wiley) | R link to the lead's package list |
| Data science for social science | Foster, Ghani, Jarmin, Kreuter, Lane (eds.), *Big Data and Social Science* (2nd ed. 2021, CRC), open online at textbook.coleridgeinitiative.org (**M** URL); Salganik, *Bit by Bit* (2018, Princeton), open online at bitbybitbook.com (**M** URL) | |
| TSE | Groves et al. 2009; Biemer and Lyberg 2003; Biemer et al. 2017 (section 1) | |

---

## Reference list with verification status

1. Groves, Fowler, Couper, Lepkowski, Singer, Tourangeau (2004; 2009). Survey Methodology. Wiley. - M
2. Groves and Lyberg (2010). POQ 74(5):849-879. - V (volume/issue/start page); DOI M
3. Biemer (2010). POQ 74(5):817-848. - M
4. Biemer and Lyberg (2003). Introduction to Survey Quality. Wiley. - M
5. Weisberg (2005). The Total Survey Error Approach. U Chicago Press. - M
6. Biemer et al. (eds.) (2017). Total Survey Error in Practice. Wiley. ISBN 9781119041672. - V (existence, ISBN, TOC)
7. Japec et al. (2015). POQ 79(4):839-880. doi:10.1093/poq/nfv039. - V
8. Amaya, Biemer, Kinyon (2020). JSSAM 8(1):89-119. doi:10.1093/jssam/smz056. - V (citation); component names N
9. Biemer and Amaya, Total error frameworks for found data, in Big Data Meets Survey Science (Wiley), ch. 4. - V (existence); year/pages blank
10. Sen, Flock, Weller, Weiss, Wagner (2021). POQ 85(S1):399-422; arXiv:1907.08228. - V; error list N
11. Hsieh and Murphy (2017). In Biemer et al., pp. 23-46. - V
12. Zhang (2012). Statistica Neerlandica 66(1):41-63 (title from memory). - M
13. Meng (2018). AoAS 12(2):685-726. doi:10.1214/18-AOAS1161SF. - V
14. Elliott and Valliant (2017). Statistical Science 32(2):249-264. doi:10.1214/16-STS598. - V
15. Argyle et al. (2023). Political Analysis. - V (existence); pages blank
16. Bisbee et al. (2024). Political Analysis 32:401-416. - V
17. UMD JPSM program overview and masters pages (jpsm.umd.edu). - V
18. Michigan MPSDS and Summer Institute (search results of university pages). - V at snippet level
19. Textbooks in section 5. - M

## Final lists

**Verified today:** items 2 (partly), 6, 7, 8 (citation), 9 (existence), 10 (citation), 11, 13, 14, 15, 16, 17 (MS tracks, credits, core course list, named courses), 18 (program identity, degrees, funding, Summer Institute founding 1948).

**From memory (not verified today):** lifecycle component names; Biemer 2010 pages; Biemer-Lyberg and Weisberg typologies; Total Survey Quality dimensions; Zhang 2012; all textbooks and editions; SRC internal structure; all general academic supervision practices.

**Not confirmed:** TEF and TED-On error component names; Michigan SRC unit structure; track-to-course assignment at JPSM; current PhD concentrations; Groves-Lyberg DOI; any accepted LLM total-error framework (appears not to exist yet).
