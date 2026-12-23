# 10 · Red-team review (raw)

Independent critic, 21 December 2026. Read-only, apart from this file. No model was called. Free local R (survey 4.5, R 4.6.1) was used to check numbers and package behaviour; the scripts were kept in a scratch folder.
VERIFIED = I read the file or ran the code named. OPINION = my judgement. "Cannot check" = I had no way to confirm it.

## 1. Factual errors and unsupported claims

**Call arithmetic**

1. README "Three faculty, six postdocs and twelve students is 21 model calls". VERIFIED: 3+6+12 = 21, and 300/21 = 14.3, so "14 questions per window" is right. But the tree comes from research/07 line 238 (3 faculty × 2 postdocs × 2 students). It is not the plan's own roster, which has 15 postdocs (data/department_roster.csv, 16 rows including CH). It also leaves out the chair: 22 calls gives 13.6 per window. So the plan argues against a hierarchy it never proposed. OPINION: if students are R functions, as 02 itself recommends, a literal chair → 3 faculty → 6 postdocs tree costs 10 calls. That is inside the plan's own Level 2 range (8–14), and the cost argument against real supervision goes away.
2. 02 "Level 1 … 3 to 5 calls … about 75 per window". VERIFIED arithmetic: 300/5 = 60, 300/4 = 75, 300/3 = 100. But "Level 1 is your current default pipeline" is false at work. `MODEL_PROFILES$work` sets `retrieval = "agent"` (SurvAI_Expert/app.R line 72), and agent mode makes up to 14 calls (`agent_max_calls()`, R/ui.R line 188). WORK_GUIDE line 88 says the manager is "not called by default", so the repo itself is inconsistent. As deployed at work, a Level 1 question with a reviewer is up to 15 calls, which is 20 questions per window, not 75.
3. 02 "Level 2 … 8 to 14 … about 25". VERIFIED: the range gives 21 to 37.5. "About 25" is inside it but not a midpoint (the midpoint, 11 calls, gives 27). Fine as a rough figure.
4. None of the per-window numbers count embeddings or JSON retries. WORK_GUIDE line 92 says to treat embedding requests as counting until Kevin rules otherwise. Every search makes one, and the work profile uses `json = "prompt"`, which adds one retry per bad reply. VERIFIED. All the questions-per-window figures are therefore upper bounds.
5. 01 blind spot 2: "agent mode on Sonnet 5.5 at about $0.085 per question for up to 14 calls". VERIFIED against research/01 (model_compare): $0.0849, with a mean of 1.9 searches, so about 8 calls on average, not 14. In that test one model played every role. Do not use it as the cost of the work mix (Gemma, Opus and Sonnet).
6. Not stated anywhere: whether 300 is per user or shared. VERIFIED: the app enforces `CALLS_PER_WINDOW` per session (research/01 §5, app.R line 137). WORK_LAUNCH lines 141–144 say that with a server key "every visitor spends that key". If decision 1 is "the team", and the 300 belongs to one key, then 14 or 75 questions per window is for the whole team.

**Roster** (VERIFIED against data/department_roster.csv)

7. Every passage, formula and code-block count in the 02 table matches the CSV, and the 105 scope rows match specialist_topic_scopes.csv. One framing problem: "Formulas" and "R code blocks" are `formulas_all` and `r_code_blocks_all`, which include the private textbook, while "Public passages" is public only. R2 has 453 private passages against 1,075 public, and R4 185 against 353, so the depth that drives "hire first" is partly material the plan says may never be quoted.
8. 03 "none 6,503, 73%". VERIFIED: 6,503/8,803 = 73.9%. It rounds to 74%. Trivial.
9. 01 table "Postdoc (about 15)" against 02 "sixteen specialists counting the chair". Consistent. The 21-call tree is not consistent with either (item 1).

**SurvAI_Expert claims**

10. "The plan step already names the error sources … which is a router." VERIFIED: `error_sources` is in `plan_schema()` (R/pipeline.R lines 117–142). But it routes nothing. It is pasted into the answer prompt as text (line 341), and plan.md line 15 says it is filled "for advice" only. It also uses the 12 tse values, which cannot separate R2 from R5 (both "sampling") or M2 from M3 (both "measurement"). No value maps to D3, D4 or D6 except a loose "analytic" or "algorithmic". The specialist scopes are built from topics (03), so the router and the shelves speak different vocabularies.
11. Agent mode, `agent_gather()` and `agent_validate()`: VERIFIED (R/agent.R lines 60 and 258). `check_answer()`: VERIFIED (R/render.R line 23). It only annotates. Per research/01 §2 it "never blocks or retries". Every check in 02 is meant to be a gate, so the gate behaviour is new work, not "half the machinery".
12. `unknown_numbers()` in R/llm.R: VERIFIED that it exists (line 288). SurvAI_Expert never calls it; only QuestionR, chaRt and svysegment do (grep). It is also weak. The pattern `-?[0-9]+([.][0-9]+)?` splits "4,721" into 4 and 721. Any number within half a unit of any number in the evidence passes, so small integers and common values like 95 or 0.05 pass almost always when the evidence is long passages. "Already does the first half" overstates it.
13. tests/eval.R modes: VERIFIED. It exists (`MODES_N` 100, `MODES_ANSWER` 40, `MODES_MAX_CALLS` 270) and `tests/mode_compare.md` is absent.
14. "No tool calling at work": VERIFIED as what the notes say (R/agent.R line 2, agentic_search_prompt.md line 39). Whether it is still true, cannot check.

**btw and commons** (VERIFIED in D:\repos\commons\pkg-r\DESCRIPTION and R/)

15. The 04 obstacle list for commons leaves out the decisive one. commons hard-imports `duckdb (>= 1.5.4.2)` and `ragnar`, plus `callr` and `processx`. agentic_search_prompt.md line 25 says "The work Posit Connect server cannot install the `duckdb` package", and research/01 §7 says ragnar was rejected. So commons cannot be installed on work Connect at all, in any mode and with or without tool calling. `data_source()` also loads data frames into in-process DuckDB, which would put respondent data in DuckDB.
16. "A measure can be run directly from R with no model". VERIFIED: `measure = function(name, arguments = list())` in R/commons.R line 282. Windows "unsafe fallback": VERIFIED (R/sandbox.R). Installed versions on this machine: ellmer 0.4.2 and shinychat 0.4.0, VERIFIED. 01 says commons "needs newer ellmer and shinychat than this machine has", which is correct.
17. btw: research/02 is careful and marks nesting as *inferred*. The plan's statement that btw subagent sessions are "shared by every Shiny session in the process" matters little here, because Connect is set to 1 connection per process (WORK_LAUNCH line 146).
18. 02 "the Total Error Framework's eight components" and README "I read both papers' lists directly". Cannot check. research/09 marks the TEF and TED-On component names as N (not confirmed), and no list appears anywhere in the folder. "Biemer's row, column and cell errors" has no citation. Write the lists into a file, with page numbers, or drop the count.
19. 04 "Long reviews run as a background job". This conflicts with DrSvyR rule 3. research/01 §7 says ExtendedTask is not used because it needs mirai. Under the current rules no background job is possible.

**Survey statistics in 04** (VERIFIED by running survey 4.5 unless marked)

20. "Weights present and positive … A missing weight silently drops a case." False for `svydesign()`. With an NA weight it stops with "missing values in weights and na_weights='fail'". A zero weight is accepted. "Positive" also wrongly rejects legitimate zero weights; svysegment's own `design_checks()` says so (data.R line 334).
21. "Degrees of freedom are PSUs minus strata" is listed as a *check*. It is a computation, and it is the linearization rule only. For replicate designs `degf()` is based on the replicate matrix rank. Domain df for rare domains is contested (OPINION: Korn and Graubard argue for counting only the PSUs that contain domain cases; I did not re-check the reference). With 2 PSUs in each of 3 strata, `degf()` = 3 (VERIFIED), so this matters.
22. "At least two PSUs in every stratum. Stop and ask." Reasonable, but it does not separate certainty (self-representing) PSUs, which are legitimate, from design defects. It also says nothing about lonely PSUs *within a domain*, where most real cases occur (survey options `survey.lonely.psu` and `survey.adjust.domain.lonely`: OPINION, from knowledge of the package, not re-read today).
23. "Proportions near 0 or 1: use `svyciprop`." Incomplete. With zero events, `svyciprop(method = "logit")` returns a degenerate interval with a non-convergence warning, and `method = "beta"` returns NaN (VERIFIED, api00 > 900, 0 cases). With 4 cases the logit interval is 0.011 to 0.073, against a Wald interval of 0.001 to 0.056. That is fine, but a rule for zero and complete cells is still needed.
24. "Domains are estimated on the full design" (West, Berglund and Heeringa 2008) is consensus and correct. I did not check the citation details online.
25. EstimatoR v0 defers replicate weights to "Later". The owner's svysegment already has `build_rep_design()` and `replicate_variance()` (engine.R, VERIFIED), and many public-use files publish only replicate weights. v0 as scoped cannot analyse them correctly.

**The sketch** (VERIFIED by reading it and re-running pieces)

26. The "at least 2 PSUs" check is correct for this unclustered design. With `ids = ~1`, `design$cluster` has 200 distinct ids, so the count is per element. But it checks only the full sample, never domains, and it returns TRUE for an unstratified design without counting PSUs.
27. Kish formula: `1 + (sd(w)/mean(w))^2` gives 1.1873, and the exact n·Σw²/(Σw)² gives 1.1864. Right to two decimals. It is misleading here, though. `pw` is constant within each stratum (E 44.2, H 15.1, M 20.4), so 1.19 is entirely the result of intentional disproportionate allocation. A "weight variation" warning would fire on every Neyman or oversampling design. Sitting next to the real deff (1.20), it invites the reader to treat the two as one quantity.
28. Intervals: t intervals on 197 df. `confint()` honours `df` for both `svymean` and `svyby` (VERIFIED: the df = 197 and df = 2 results differ from the normal interval). Correct.
29. The "by domain" example uses `stype`, which is the stratification variable. A stratum is not a subpopulation, so the sketch never exercises the domain problem that 04 cites. The domain deffs of 1 are uninformative. A real domain (for example `awards`) is what needs testing.
30. Tests 1 and 2 compare `svymean` with `svymean`. They test the wrapper, not correctness. Test 3, "the CI covers the true mean", is one random draw. It fails 5% of the time by design and is not a known-answer test.
31. Smaller defects. `n` counts rows including missing values of y, while estimation uses `na.rm = TRUE`, so suppression can use the wrong n. Suppressed rows still show `n`. `design_hash()` hashes the YAML spec, not the data, so it does not identify what was estimated. The YAML has no `nest` field, so real files with PSU codes repeated across strata stop with "Clusters not nested in strata" (VERIFIED).

## 2. The strongest case against the recommendation

**(a) Hierarchy as data, not a chain of calls.** The owner asked for supervision, meaning someone above checks the work of someone below. The plan relabels that as routing plus one reviewer, and argues against it with evidence that does not fit. Zheng et al. is about persona prompts; the owner proposed division of labour. Huang et al. is about a model correcting itself *without external feedback*; a supervisor reading a subordinate's claims next to the cited passages is external review. Both were seen only as search snippets (research/07). A real version of supervision can work under the cap: postdoc drafts typed claims, R checks run, a reviewer with *different inputs* (the evidence only, not the draft's reasoning) returns pass, revise or unknown, and at most one revision follows. That is 5 to 6 calls. The plan's Level 1 with review is nearly this already, so calling it "not a chain" is wording, not substance. OPINION.

**(b) Two apps on one store.** For one app: two Connect apps each load about 540 MB per process (research/01 §8.3) and need a version-stamp contract test, a hand-off protocol between them, two deploys and two access lists. One app with two tabs loads the store once. Privacy can be handled inside it, because EstimatoR does not need the store loaded to compute. For fully separate apps: EstimatoR needs almost nothing from the 117 MB store. Linking to passage ids is a URL, not a shared store. The coupling buys a "why this method" link at the cost of a deploy-time dependency. OPINION: the separate-but-linked option was not considered.

**(c) Exam before hire.** Four specialists at 20 to 50 items each is 80 to 200 items, each needing a key and, for advice, a rubric, all written by one person. The trust problem moves to exam quality, and the exam is graded by an LLM judge from the same family (research/01 §6). Power: with 50 paired items and 20% discordant answers, the smallest difference detectable at 80% power is about 18 points; with 24 items it is about 26 (my arithmetic, VERIFIED in R). The default pipeline already scored 39 of 40 correct (eval_report, research/01 §6), so "beats the default" on correctness is close to impossible to show. Re-certifying after a model change: 50 items × (5 calls + 1 judge) = 300 calls, one full work window per specialist.

**(d) Building EstimatoR at all.** v0 is a form over `svymean`, `svytotal`, `svyratio` and `svyby` plus an LLM explanation. The R user it is built for can type that code. svysegment already holds design checks, replicate variance and the rule that no model sees a respondent. The likeliest real failure, a user mis-declaring PSU, strata or weights, is not caught by any planned check. OPINION: the cheaper tool is a design-declaration checker plus ExpeRt answering "what code do I run", with the user running it.

**(e) Starting with the representation arm.** It is where the library is deepest and where ExpeRt already performs best, so the marginal gain is smallest. The owner's stated interest (TEF, AI-augmented measurement, LLM-in-the-loop error in project_instructions.md) is the found-data and measurement side, and that side is deferred to Phase 4 or later. "Answers can be recomputed" applies to arithmetic, not to most representation *advice*: raking against propensity weighting is a judgement either way.

## 3. Survey methodology problems

- **Error source is the wrong unit of work.** TSE classifies the error in an estimate; it is not a consulting division. Real questions are decisions at a life-cycle stage, such as cluster size or mode choice, that trade several error sources against cost. The plan's own team table puts 3 or 4 specialists on every realistic question. The store already has a 13-value `stage` facet (research/01 §1.6), and a stage spine would route most questions to a single owner. OPINION.
- **Sampling is split into "design" (R2) and "inference" (R5).** Groves' strand has one sampling error. Variance estimation measures sampling error; it is not a source. The split is a split by course, not by error.
- **Modelling and analytic error sit in the data science arm (D3).** In the classic framework, inference sits at the "survey statistic" node where both strands meet. Design-based against model-based inference is core representation material (SURV740/701). research/09 lists modelling as cross-cutting, and 01 admits the shelf counts say "service". It is still built as an arm.
- **Adjustment error has two owners.** R4 owns weighting for probability samples and D1 owns quasi-randomization for found data, and the worked example produces exactly that conflict. "Show the disagreement" hands the user a problem the department exists to resolve. The estimand and the assumed selection model settle it; a rule should say who owns adjustment when a nonprobability component is present.
- **Disclosure is put under processing error (M4).** Statistical disclosure control is a deliberate perturbation at dissemination, a quality and ethics issue rather than a processing mistake.
- **TEF and TED-On are named but not used.** No component list is recorded (item 18), and the plan does not apply TEF to its own pipeline. Router misclassification is coverage error of a shelf; topic scopes are a frame with undercoverage; Gemma labels are processing and specification error; the judge is a measurement instrument with unknown reliability. The owner's instructions ask for exactly this lens.
- **"Trust" in the measurement arm is "a rubric you write".** That is one person's face validity. There are checkable instruments: QAS-99-style appraisal coding, SQP predictions of reliability and validity, and the direction of effects in published split-ballot experiments. QuestionR already exists for part of this. OPINION; I did not check whether SQP is reachable from R.
- **Missing areas.** There is no specialist for panels and longitudinal designs (attrition, conditioning; 58 passages sit under R2), mixed-mode designs (mode confounds selection and measurement; 47 passages), 3MC and translation (absent), survey ethics and consent (31 passages under CH), costs (28), paradata and responsive design (23), imputation variance (multiple imputation, 27), or total survey quality dimensions beyond accuracy.
- **The label audit design.**
  - It audits the wrong facet. 03 says the scopes were built from *topics* because the tse labels were too sparse, yet the audit targets error-source labels, and the Phase 1 gate covers "every label a scope will rely on", which means 105 topic values.
  - With 300 passages across 12 labels × 18 courses, the rare labels (22 to 42 passages in the store) have cells too small to estimate anything.
  - Passages are clustered in documents, so the design should be stratified and clustered, with variance to match.
  - The owner is the only coder, so the "gold" has no reliability estimate. Have a second coder do a subset, or the owner re-code blind after a delay.
  - The labels are multi-label (0 to 2 tse, 1 to 3 topics), so the agreement measure (per-label sensitivity and specificity, or kappa) has to be fixed in advance.
  - Estimating misses inside "none" (74%) needs a large share of the sample, because the miss rate may be low.

## 4. Missing risks

1. **The user mis-declares the design in EstimatoR**: wrong weight variable, unnested PSUs, ignoring replicate weights. Correct code then gives a confident wrong SE tagged "Trusted". Fix: before any user estimate, reproduce one published estimate and SE from the file's documentation.
2. **"Trusted" means "a registered function ran", not "the answer is valid".** Users will read it as validity. That is automation bias, created by the label.
3. **Disclosure through aggregates.** Suppression uses unweighted n only, n is still shown when suppressed (sketch), and overlapping domains allow differencing attacks. "The model never sees a respondent" is not a disclosure control.
4. **Latency.** Agent mode's median is 22 s (research/01 §3), so Level 2 with 8 to 14 sequential calls takes minutes inside a blocking process. Connect timeouts are unknown, and the background-job escape is ruled out (item 19).
5. **No demand data.** ExpeRt persists nothing across sessions (research/01 §2). Hiring order and shelf stocking are chosen by supply (shelf depth), not by the questions users ask.
6. **One person runs the whole department**: 16 specialists × (scope, skill, measures, exam) plus re-certification at a window each per model change (section 2c). The plan names upkeep but sets no retirement rule.
7. **Router errors compound.** A misrouted question gets the wrong shelf, and if scopes ever become filters it loses the right one.
8. **The quote check needs a new answer format.** answer.md cites [S#] and does not quote (research/01 §2), so the check means changing a prompt that has been tuned and evaluated. Even then, commons-style matching checks that the quote exists, not that it supports the claim (research/02 §2.5).
9. **Drift that already exists**: README against code on agent mode, 4,700 against 4,228 formulas, `www/reflexes/` paths. More specialists multiply the sources of truth.

## 5. Mis-framed decisions

1. **"Who is this for?"** The right question, but the real question under it is who pays the 300 calls and what error rate the users can tolerate. That sets the exam bar and whether the team shares one key.
2. **"Is tool calling still unavailable?"** The wrong question. Even if the answer is yes, commons cannot be installed at work (duckdb, ragnar), and btw adds only formats that need no package. Ask instead what native tool calling would buy over the validated JSON loop. Probably nothing that matters.
3. **"May btw, commons and vitals be added?"** It lumps three different things together. commons is moot at work, btw is not needed for its formats, and vitals would run in tests/ only, never on Connect. Ask whether vitals may be used for offline evals.
4. **"What is EstimatoR v0?"** This picks estimators before the user and the data. Ask whose data, which public-use files, and whether replicate weights are needed. The answer to the last is almost certainly yes, and svysegment already handles them.
5. **"How visible is the department?"** A UI decision made before there is evidence. Ask whether the route line helps a user catch a wrong answer, and test it.
6. **"Which thin shelves to stock first?"** This contradicts the plan's own default of abstaining. Ask for the abstention rule: the minimum shelf depth and the wording. Stock shelves later, by logged demand.
- **Missing decision**: which metric counts as "better" in every gate. The current gates use correctness, and correctness is at ceiling.

## 6. Top five changes (ranked)

1. **Make the Phase 0 `eval.R modes` result a gate, and pre-register every later gate.** Use a metric that is not at ceiling (unsupported claims per answer, which was 91 across 40 answers, and correct abstention), with a stated minimum detectable difference. *Why:* as written, Phase 0 is gated only on decisions, and "beats the default" on 20 to 50 correctness items cannot be shown (section 2c).
2. **Take commons off the work roadmap entirely.** Keep its vocabulary, but rename "Trusted" to "Computed". *Why:* it hard-imports duckdb and ragnar, which work Connect cannot install, and "Trusted" invites automation bias.
3. **Add replicate weights and a "reproduce a published estimate" step to EstimatoR v0.** Reuse svysegment's checks instead of the sketch's. *Why:* design misdeclaration is the largest real error source, and the planned checks miss it.
4. **Audit the facet the scopes actually use (topics, or a hand-built stage map), with a second coder on a subset.** *Why:* the planned audit targets labels the scopes deliberately do not use, and has no reliability estimate for the human gold.
5. **Build the owner's supervision idea in its cheapest real form, and test it on planted errors before adding ranks.** That form is a postdoc draft, R checks, and a reviewer that sees only the evidence, at 5 to 6 calls. *Why:* it keeps the owner's idea, it is about Level 1 cost, and the planted-error test is the plan's best idea, but it currently sits in Phase 4.

## 7. What the plan gets right

- Numbers come only from R, and no respondent record reaches a model. That is the right core rule for EstimatoR.
- It treats model-made labels as an unvalidated measurement and proposes a probability-sample audit with a pre-set bar.
- Abstaining on thin shelves is the default, and stocking them in a hurry is rejected.
- It keeps the existing validated JSON protocol instead of depending on tool calling or experimental packages.
- The planted-error test for the reviewer and the "four results that would change the plan" table are falsifiable gates, which is rare in plans like this.
