# 12 · QuestionR today, and the measurement skills SurvAI_QuestionR would need

Research report, 21 December 2026. Read-only: nothing in any repository was changed, no model was called, nothing that costs money was run. The only R run was free local R (R 4.6.1, `utils::read.csv`) over the public catalog CSVs, for counts. No file named `private_*` was opened, and no secrets file.

Labels used on every claim:

- **[file]** verified in the file and line named.
- **[lit]** from my own knowledge of the survey methodology literature. I name the source. I did not re-read it for this report.
- **[inf]** my inference.

---

## 0. The short version

1. **QuestionR is a careful expert-review tool for one slice of measurement error**: what the wording, response options and order of a pasted questionnaire do to the four stages of the response process. Its engineering controls are strong. A flag must cite a checklist id R sent, must quote words R can find, and must fit a JSON schema R checks. R alone assembles every prompt, from versioned reflex files. **Its evidentiary controls are weak.** It has one test set, the reflexes were calibrated on that same set, its matches are scored by the same model family, 0 of 40 matches have been checked by a person, and there is one run on one model.
2. **Coverage of the measurement side of TSE** (section 2): wording, comprehension, retrieval, sensitive questions and agree-disagree formats are covered well. Construct validity, response scales, context and order, mode, satisficing and routing are covered in part. Interviewer effects, visual design, translation, item nonresponse and every pretesting method other than expert review are barely covered or not covered at all. Some of that is by design: `evaluate.md:136` bans probes and test plans.
3. **Three statements in the tool's own pages are no longer true** (section 1.10). One is "a second, stronger model edits", when one model does both. Another is that the bottom line "counts problems by step", when it counts by label. For a tool whose selling point is defensibility, fix these before anything else.
4. **The expansion should be mostly R checks plus a few new instrument-level passes, not a bigger prompt.** One review already sends up to 37 checklist questions per item call. Adding more to the same call costs no extra calls, but it probably dilutes attention and increases run-to-run variance [inf]. Section 4 proposes 9 R checks (free), 4 extended or new model passes that R verifies (about 3 to 5 extra calls a review), 3 on-demand jobs, and a list of 14 measurement-quality questions that cannot be answered without data and belong in EvaluatR.
5. **The hard rules allow this, with three warnings** (section 5). (a) The concurrency exception in `CLAUDE.md:47` names "QuestionR" literally, so renaming or merging the tool needs that rule reworded, or it breaks rule 3. (b) Three pages per tool means every new job must live on the one Questions tab. (c) EvaluatR's data methods (reliability, invariance, interviewer variance) need packages such as lavaan, psych and lme4 that are not in QuestionR's package list. I could not find the work list of approved packages in any file.

---

## 1. What QuestionR does today

### 1.1 Shape

- A Shiny app on the DrSvyR engine (`template/`), with three pages: Start here, Questions, Methodology [file `QuestionR/app.R:129-132`]. A chat docked on the right interviews the analyst and fills fields. It never reviews or writes a question [file `QuestionR/www/reflexes/questionr.md:17-21`].
- Two jobs, Evaluate and Write [file `R/fields_questionr.R:27`]. One model does every call: `claude-sonnet-5-5` from `APP_LLM` [file `R/llm.R:11-15`; `README.md:80-83`].
- Packages: shiny, bslib, plus digest, ellmer, htmltools, httr2, jsonlite, later, promises, purrr, rlang, S7, shinychat, stringr, tibble [file `app.R:53-58`]. ellmer's function signatures are checked when the app starts [file `app.R:67-81`].

### 1.2 Inputs (the fields)

[file `R/fields_questionr.R:74-122`]

| Field | Required | Job | Notes |
|---|---|---|---|
| job | yes | both | evaluate / write |
| research_question | yes | both | analyst's words; must not be blank (`form_research_question`, `R/reflexes.R:240-244`) |
| population | **no** | both | free text, no check |
| country | **no** | both | free text, no check |
| modes | **no** | both | web, mobile web, telephone, face-to-face, paper (`R/reflexes.R:209-210`) |
| kinds | no | evaluate | attitudinal / behavioral / sensitive; none ticked means all three (`R/reflexes.R:277-278`) |
| questionnaire | yes | evaluate | pasted text, at most 60,000 characters (`app.R:33`), own box on the tab |
| kind, construct, n_items (1 to 10), reference_period | varies | write | `R/reflexes.R:48`, `:255-260` |
| message | yes, gated | both | assembled by R, editable by the analyst, sent only after Approve (`R/fields_questionr.R:119-122`; `R/tool_questionr.R:20-32`, `:247-253`) |

Population and mode are optional. With no mode chosen, only `any_mode` goes to the model [file `R/reflexes.R:303`]. This matters for the blind spots in section 6.

### 1.3 The steps of a review (Evaluate)

1. R splits the pasted text into questions, on blank lines or else on lines that start with a label such as Q1., 1., 1) or A1 [file `R/review.R:185-198`].
2. R packs the questions into parts of at most 8 questions and 8,000 characters. A question is never cut [file `app.R:34-35`; `R/review.R:210-234`]. When there is more than one question, R adds one more "instrument" part holding the whole text [file `R/review.R:231-233`].
3. For each part R builds the prompt [file `R/reflexes.R:433-450`]:
   - **System prompt**: the rest of the persona, then every reflex in force as `- id (When) Say MUST NOT: Never`, then all prohibitions [file `R/reflexes.R:318-337`].
   - **User message**: the analyst's approved message (persona first sentence, task, brief, core guidelines), then R's tail: what the part is to do, the questions, the CHECKLIST of Check lines, a closing line and the reply format [file `R/reflexes.R:362-370`, `:407-421`]. The JSON quoting rule is added when the call is made [file `R/llm_questionr.R:34-39`, `:188`].
4. The calls go out 4 at a time (`REVIEW_AT_ONCE`) [file `R/review.R:397`, `:414-430`].
5. Each reply is validated, with up to 3 attempts per call (`max_times = 3L`) and a cap of 10 repeat attempts per session [file `R/llm_questionr.R:183-229`]. A reply cut off at the token ceiling is not retried [file `R/llm_questionr.R:200-202`].
6. R shapes the result, checks each quote, builds the bottom line with no model call, and draws a chip per question: Fix, Consider, None found or Not reviewed [file `R/review.R:285-345`; `R/ui.R:135-136`].

### 1.4 Model calls

| Job | Calls | Evidence |
|---|---|---|
| Evaluate, N questions | ceil(N/8) part calls (more if the 8,000-character limit binds), +1 instrument call if N > 1. 30 questions = 5 calls | [file `R/review.R:210-234`; `README.md:96-97`, `:133-136`] |
| Write | 2: draft, then refine in a fresh chat | [file `R/review.R:484-488`] |
| Chat | 1 per chat answer | [file `README.md:96-97`] |
| Re-run of one failed part | 1 | [file `R/review.R:446-453`] |
| Retries | up to 2 more per call; at most 10 per session | [file `R/llm_questionr.R:184`, `:190-192`] |

Reply ceilings (`max_tokens`, which includes thinking): items 24,000; instrument 8,000; draft 16,000; refine 24,000 [file `R/llm_questionr.R:17`]. Timeout: 600 s [file `:23`].

**JSON asked for and enforced** [file `www/reviewer/evaluate.md:110-136`; schemas `R/review.R:17-35`]:

- Part call: `{"items":[{id, summary, flags:[{check, stage, level, quote, why}], rewrite:{intro, stem, options, rows, open_format, programming} | null}]}`
- Instrument call: `{"instrument":[{check, stage, level, questions:[ids], why}]}`, at most 3 entries [file `R/review.R:42`, `:146-149`].
- Draft and refine: `{"items":[{id, domain, intro, stem, options, rows, open_format, parts, programming, why | changes}], not_covered, needs_from_analyst}` [file `generate.md:58-76`, `refine.md:44-62`].

### 1.5 Every rule in force, and where it comes from

The reflex files are listed in `R/reflexes.R:16-17`. Which files go with which call is in `R/reflexes.R:58-64` and `www/reviewer/README.md:37-46`. In a **review**, the kind files bring only reflexes that have a Check line [file `R/reflexes.R:301`]. `generate.md` is not sent at all [file `R/reflexes.R:63`].

| File (version) | Reflexes (ids) | With a Check (on the checklist) | Cited sources |
|---|---|---|---|
| core.md 0.5 | construct_first, response_process, plain_words, ambiguous_words, simple_syntax, no_negation, specific_concrete, one_thing, no_presupposition, neutral_wording, options_fit, brief_only, not_a_pretest; 8 guidelines; 4 prohibitions | 10 | Yan IASS/WSS S1 (most); Groves et al. 2009 Fig 2.5; Peytcheva and Yan 2025; Tourangeau, Rips and Rasinski 2000; SURV632; Sturgis et al. 2026; Haensch S3; Martini et al. 2026 [file `core.md:40-124`] |
| evaluate.md 1.1 | restraint, known_overcalls, known_misses, retrieval_and_judgment, response_scale, agree_disagree_and_grids, fix_or_consider, rewrite_ready; instrument checks: context_and_order, filters_and_routing, scale_consistency, fit_to_objectives | 3 item + 4 instrument | Sturgis et al. 2026; "NORC 2026 and Slowinski et al. 2026 **as reported in** Yan S2 and Haensch S3"; SURV632 Classes 7, 8, 11; Fuchs et al. 2026; "Padgett et al. 2024 **as reported in** Fuchs et al." [file `evaluate.md:19-101`] |
| attitudinal.md 0.5 | attitude_object, specific_before_vague, construct_specific_options, balanced_stem, direction_then_intensity, non_attitudes, keying, cover_the_construct, context_in_the_set, scale_is_a_draft | 7 | Yan S1; SURV632; Fuchs et al.; Behzad et al. 2026; Martini et al. 2026 [file `attitudinal.md:24-89`] |
| behavioral.md 0.6 | can_they_know, reference_period, bound_the_period, retrieval_cues, decompose_with_care, how_many_or_how_often, no_adding_up, open_number, does_it_apply, placement | 7 | Yan S1, S2; SURV632; Burton and Blair 1991 "as cited by Yan"; Belli et al. 2000; Sturgis et al. [file `behavioral.md:28-94`] |
| sensitive.md 0.6 | why_sensitive, likely_edited, mode_and_privacy, forgiving_intro, assume_behavior, ever_then_current, familiar_longer_wording, open_or_high_range, face_saving_options, brackets_for_amounts, placement_and_buildup, indirect_methods, respondent_safety | 8 | Tourangeau and Yan 2007; Yan 2021; Yan S1, S2; Peytcheva and Yan 2025; SURV632 [file `sensitive.md:34-118`] |
| mode.md 0.2 | any_mode, web, mobile_web, telephone, face_to_face, paper, mixed_mode (filtered to the modes chosen) | 1 + one per mode + mixed | Yan S1; Peytcheva and Yan 2025; Tourangeau 2017 "as presented in Yan"; SURV632 Classes 8, 10 [file `mode.md:10-60`] |
| generate.md 0.8, refine.md 0.3 | Write only: design_not_topic, declare_defaults, labelled_scales, midpoint_and_dont_know, response_order, existing_items_first, note_similarity; judge_the_design, check_then_finish, leave_for_the_analyst | | Haensch S3; Buskirk 2025; Fuchs et al.; Krosnick and Alwin 1987; SURV632; Martini et al. |

So a review with all three kinds and one mode sends **37 checks to every item call** (10 + 3 + 7 + 7 + 8 + 2) and 4 to the instrument call [inf, counted from the files above].

**Where the sources actually stand:**

- Every reflex has a Source line. That line is shown to the analyst and never sent to the model [file `www/reviewer/README.md:24`].
- `sources.csv` holds 9 documents. Three are webinar slide decks (Yan S1, Yan S2, Haensch S3). Six are 2025 to 2026 papers on LLMs in questionnaire work [file `www/reflex_materials/sources.csv:2-10`].
- **Most of the classic literature is cited with no file in the folder**: Groves et al. 2009, Tourangeau, Rips and Rasinski 2000, Tourangeau and Yan 2007, Yan 2021, Peytcheva and Yan 2025, Willimack and Snijkers 2012, Krosnick and Alwin 1987, Belli et al. 2000, Burton and Blair 1991, Tourangeau 2017. The README lists only two of these as "cited, with no file here" [file `www/reflex_materials/README.md:25-28`].
- Some of those files are in the course folder: Krosnick and Alwin 1987, Belli et al. 2000 and Krosnick 1991 are in `courses/cog_comm_surv_measurement_SURV632` [file: directory listing].
- Several rules rest on secondary reporting, marked in the files themselves: NORC 2026 and Slowinski et al. 2026 "as reported in" a webinar; Padgett et al. "as reported in" Fuchs et al.; Burton and Blair "as cited by Yan".
- "SURV632" and "SURV632 Class 8" are cited as course notes without passage ids.

No rule is uncited. But the cited chain usually runs through a teaching deck, and nothing links a Source line to a checkable passage id in the SurvAI store [inf].

### 1.6 What R checks without a model

[file `R/review.R` unless noted]

- Splitting, labels, packing and size limits (`:185-234`; `R/reflexes.R:246-253`).
- The form is whole and its values are in the allowed lists (`R/reflexes.R:229-281`).
- The reply schema: types of every field (`:17-35`, `:53-71`, `:154-170`).
- Per flag (`:78-88`): the check id is in the CHECKLIST that was sent; stage is one of comprehension, retrieval, judgment or reporting; level is fix or consider; a quote is present; a why is present and at most 30 words (the prompt asks for 25).
- Per reply (`:92-149`): one entry per question; at most 8 flags a question; a summary of at most 45 words; every fix flag has a rewrite, and the rewrite has a stem plus options or an open format; at most 3 instrument flags.
- **The quote check** (`:241-255`): whitespace, typographic quotes and case are normalised. A quote that is not found is shown with "quote not found in your text", never dropped (`R/ui.R:152-154`). In the gold run, 99 of 99 quotes were found [file `tests/gold_runs/2026-11-14-121355_claude-sonnet-5-5/summary.md:5`].
- Lines of a rewrite that are not in the original are tagged "(changed)" (`:265-269`; `R/ui.R:144-149`).
- The bottom line, with no model call (`:328-345`).
- The key is scrubbed from everything shown or saved (`R/llm_questionr.R:249-252`; `R/tool_questionr.R:446-455`).

**R checks nothing about the content.** It does not count options, look for overlapping numeric ranges, list vague quantifiers or negations, check consistency of scales across the instrument, or trace routing. Every judgement about content is the model's [inf, from reading `R/review.R` in full].

### 1.7 The three pages

- **Start here**: a text of at most 70 words, three steps and the key box [file `R/fields_questionr.R:16-24`; `app.R:130`].
- **Questions**: the questionnaire box, the hand route cards, Run (enabled only while the approval holds), the review card, the items card, Copy for Word and Download the report [file `R/tool_questionr.R:138-372`].
- **Methodology**: built from `www/methodology.md`. It covers the TSE figure, construct to question, the response process, sensitive questions, a worked example, controls and limits. The reflex table and sources are drawn from the files [file `R/tool_questionr.R:461-506`; `www/methodology.md`].

### 1.8 Output and report

- On screen: the bottom line, then a chip per question; the flags with label, level, quote and why; the rewrite; Details [file `R/ui.R:130-167`].
- Copy for Word: only the questions marked Fix, plus flags if "Include details" is ticked [file `R/ui.R:164-167`].
- HTML report, `questionr-report-YYYYMMDD-HHMM.html`. For each result it holds: what the result was run from, a stale mark, the message as sent, the result, "how produced" (date, model, reflex files with **version numbers**, number of calls, seconds) and a call table (model, prompt hash, status, attempts, tokens, seconds, refused attempts). Then the decision log and the limits [file `R/tool_questionr.R:367-455`; `R/ui.R:170-176`].
- The report does not hold the system prompts, the raw replies or the reflex sha [file `README.md:145-148`]. The report shows version numbers, which a person bumps by hand. The sha256 is computed [file `R/reflexes.R:117`] but not printed. A reflex edit without a version bump would show only as a changed prompt hash [inf].

### 1.9 Tests

- `tests/smoke.R` (no calls) does four things:
  - It rebuilds every prompt and compares it, character for character, with `tests/reference_prompts.rds`.
  - It checks the checksums of the reflex files.
  - It runs fake-model reviews and drafts, the interview, and the contract test.
  - It checks the gold script's CSV step [file `tests/smoke.R:72-186`, `:310-560`, `:803-1046`].
- `tests/llm_check.R review30`: live, 5 calls on the 30-question file [file `tests/llm_check.R:1-30`].
- `tests/gold_test.R`: 27 items from Sturgis, Roberts and Robinson 2026, Appendix B. They are 20 flawed items with 48 planted faults and 7 ESS control items. That is 27 review calls plus 20 **matching calls by the same model** [file `tests/gold_test.R:1-6`, `:105-163`].
- The last run (2026-11-14, Sonnet 5.5):
  - 40 of 48 faults found (32 fix, 8 consider).
  - Misses: 2 of 9 presupposition, 3 of 7 response-mapping, 2 of 4 sensitivity, 1 of 6 double-barrelled.
  - Controls: 2 fix flags on 1 item, and consider flags on **all 7**.
  - **A person had checked 0 of the 40 matches.**

  [file `www/gold_summary.md:1`; `tests/gold_runs/2026-11-14-121355_claude-sonnet-5-5/summary.md:3-29`]
- **The gold set is also the calibration set.** The comment in `evaluate.md` says: "Calibrated on Sturgis, Roberts and Robinson (2026) … The regression test for this file is their 20 flawed items and 7 ESS control items" [file `www/reviewer/evaluate.md:9-15`]. No held-out set exists [inf, none found in `tests/`].
- **The test does not reproduce the app's batching.** The gold test sends each question alone, with a fixed brief: population "Adults in the general population", mode web, all three kinds [file `tests/gold_test.R:59-62`]. The app sends 8 questions per call with the analyst's brief.

### 1.10 The concurrency exception

- `CLAUDE.md:47`: "Exception, for QuestionR's model calls only: several HTTP requests may be in flight at once inside the one R process, with no extra R processes and no new package."
- How it is done: `ellmer` `chat_async()` with `promises::then()`, driven by `later::run_now(0.5)` inside a `purrr::detect()` over half-second turns, which stands in for a loop [file `R/llm_questionr.R:145-170`]. At most 4 calls at once in the app [file `R/review.R:397`]. The gold test raises this to 14 [file `tests/gold_test.R:21`, `:65`]. The R process is blocked until all calls settle [file `README.md:123-124`].

### 1.11 Statements in the tool that are not true of the code

| Statement | Where | What the code does |
|---|---|---|
| "one model writes a draft and a second, stronger model edits it" | `www/methodology.md:17`, `:117` | One model does both [file `README.md:80-83`; `R/review.R:480-483`] |
| "Drafted by one AI model and edited by a second" | `R/ui.R:238` (`WRITE_NOTICE`, shown on screen and in the report) | Same as above |
| "a second model … less likely to share a blind spot" | `www/reviewer/refine.md:10-16` (comment) | Same; the reasoning no longer applies |
| "the bottom line of a review counts problems by step" | `www/methodology.md:71` | It counts the three most common **labels** [file `R/review.R:332`, `:342`, `:318-323`] |
| "Each result can be downloaded with … the reflex versions and the instructions sent" | `www/methodology.md:118` | True of the message. Not true of the system prompt [file `README.md:145-148`] |

These are documentation errors, not behaviour errors. But the methodology page is where a reviewer of the tool's defensibility will look first [inf].

---

## 2. Coverage of the measurement side of TSE

Rating: **Well** = there is a rule with a Check line on the review checklist, and some test evidence. **Partly** = a rule exists but is limited in scope, instrument-level only, Write-only or untested. **Not** = nothing.

| Topic | Rating | Evidence |
|---|---|---|
| Specification error / construct validity | Partly | `construct_first` checks each item against the construct in the brief [file `core.md:40-46`]. But Evaluate has **no construct field**: the brief for a review is research_question, population, country, modes, kinds and questionnaire [file `R/reflexes.R:42-45`]. So "the construct named in the brief" is only the research question. `fit_to_objectives` is an instrument check, limited to 3 flags for the whole questionnaire [file `evaluate.md:95-101`; `R/review.R:42`]. No domain-coverage matrix exists for Evaluate. `cover_the_construct` is item-level for attitudinal items [file `attitudinal.md:73-78`] |
| Question wording and comprehension | Well | 8 core checks [file `core.md:52-112`]. Gold: vague 9/9, leading 5/5, complex syntax 3/3, double-barrelled 5/6 [file `gold_summary.md`] |
| Response process, four stages | Well, as a frame | `response_process` (no Check), and every flag must name a stage [file `core.md:48-51`; `R/review.R:82`] |
| Retrieval | Well | `retrieval_and_judgment`; the behavioral checks [file `evaluate.md:35-40`; `behavioral.md:28-89`]. Gold: retrieval 5/5 |
| Judgment / estimation | Partly | Inside `response_process` and `no_adding_up`. No check for context-supplied anchors other than `context_and_order` |
| Satisficing | Partly | Acquiescence only through `agree_disagree_and_grids` and `keying` [file `evaluate.md:49-54`; `attitudinal.md:65-71`]. Nothing on primacy and recency in a review except the web and telephone Say text [file `mode.md:19`, `:34`]: `response_order` is in generate.md and is not sent in a review [file `R/reflexes.R:63`]. Nothing on battery length, respondent burden, straightlining risk in grids beyond keying, or "don't know" as a satisficing route [lit: Krosnick 1991; Krosnick et al. 2002 on no-opinion options] |
| Acquiescence | Well for agree-disagree; partly otherwise | As above. Yes/no acquiescence is not covered [lit: Krosnick 1991] |
| Social desirability / sensitive questions | Well, with known misses | 8 checks [file `sensitive.md`]. `known_overcalls` [file `evaluate.md:25-28`]. Gold: sensitivity 2/4. `why_sensitive` asks whether "the kind of sensitivity … is stated". That is a Write-time check, and in a review it is applied to existing items, which never state it. This invites over-flagging [inf, `sensitive.md:34-39`] |
| Response scales | Partly | `options_fit`, `response_scale`, `construct_specific_options`, `open_number`. `labelled_scales` and `midpoint_and_dont_know` are Write-only (generate.md) and are **not on a review's checklist** [file `R/reflexes.R:63`]. Gold: response mapping 4/7, the weakest family. Nothing on the number of scale points, unipolar versus bipolar in review, numeric labels, or the verbal labels of frequency scales beyond vague quantifiers [lit: Krosnick and Fabrigar 1997; Schwarz et al. 1991 on numeric labels] |
| Context and order effects | Partly | One instrument check, `context_and_order`, inside a cap of 3 instrument flags for the whole questionnaire [file `evaluate.md:74-79`; `R/review.R:42`]. Item calls see only their part of 8 questions [file `README.md:133-136`]. `specific_before_vague` and `ever_then_current` are item-call checks about order, sent to a call that may not see the related item [inf] |
| Mode effects | Partly | mode.md gives one Check per mode chosen [file `mode.md`]. Mode is optional, and with none chosen only `any_mode` runs [file `R/fields_questionr.R:89-93`; `R/reflexes.R:303`]. Nothing on which items are likely to differ across modes (social desirability with an interviewer, visual versus aural scales) beyond `mixed_mode`'s "use the same stimulus" [lit: de Leeuw 2005, 2018; Dillman et al. 2014] |
| Interviewer effects | Not (one sliver) | `face_to_face` checks that interviewer instructions and show cards are specified [file `mode.md:40-45`]. Nothing flags items prone to interviewer variance: open questions needing probing, ambiguous terms interviewers will define differently, items where interviewer characteristics matter [lit: Fowler and Mangione 1990; West and Blom 2017]. The Methodology page says this is out of scope [file `methodology.md:26`, `:127`] |
| Sensitive questions | Well | See above |
| Translation / cross-cultural | Not | Out of scope by statement [file `methodology.md:126`]. `known_misses` mentions "a framing that belongs to one culture" [file `evaluate.md:32`]. The model is told to "write a rewrite in the language of the question" [file `evaluate.md:112`] and to write everything else in English, which is a risk with non-English input [inf]. Nothing on TRAPD, advance translation or translatability [lit: Harkness 2003; Dept et al. advance translation] |
| Visual design, web / mobile | Partly, text only | `web` and `mobile_web` Says cover grids, sliders, vertical lists and labels [file `mode.md:17-30`]. The tool sees only pasted text [file `methodology.md:127`], so layout, spacing, scale direction on screen, progress bars and input controls cannot be seen [lit: Couper 2008; Tourangeau, Couper and Conrad 2004] |
| Skip logic / routing | Partly | `filters_and_routing` (instrument, model-judged from bracketed text) [file `evaluate.md:81-86`]. Programming text in brackets is read but not reviewed as wording [file `evaluate.md:114`]. No R trace of the routing graph |
| Expert review | Well | That is the tool |
| Cognitive interviewing | Not | No probes: "no probe, no test plan" [file `evaluate.md:136`]. `not_a_pretest` [file `core.md:120-124`] |
| Behaviour coding | Not | Needs recordings: EvaluatR or out of scope |
| QAS-99 | Not as a scheme | The checklist overlaps QAS-99 categories in content (clarity, assumptions, knowledge and memory, sensitivity, response categories) but does not use its codes [lit: Willis and Lessler 1999] [inf for the overlap] |
| QUAID | Not | No lexical analysis in R [lit: Graesser et al. 2006] |
| SQP | Not | No coding of item characteristics [lit: Saris and Gallhofer 2007/2014] |
| Split-ballot experiments | Not | Needs data. Could be designed by QuestionR and analysed by EvaluatR |
| Web probing | Not | Could be drafted. Needs fielding [lit: Behr et al. 2017] |
| Item nonresponse | Partly | Don't-know, not-applicable and brackets rules: `midpoint_and_dont_know` (Write only), `does_it_apply`, `brackets_for_amounts` (no Check, so not in a review) [file `sensitive.md:96-100`]. No R rule. Actual item nonresponse rates are data: EvaluatR |
| Processing (M4: coding of open answers, editing) | Not | Not in scope. Open questions are reviewed only for wording |

**Against the plan's specialists** [file `02_department_design.md:23-26`]:

- QuestionR covers most of M2 (questionnaire design and response process).
- It covers a little of M1 (constructs and validity), through construct_first and fit_to_objectives.
- It covers part of M3 (interviewers and modes), through the mode rules, with almost nothing on interviewers.
- It covers none of M4 (processing).

---

## 3. Grounding that exists

### 3.1 The store catalog

Read with R `utils::read.csv` from `D:\repos\DrSvyR\SurvAI_Expert\data\catalog\`, public files only.

- 8,953 passages, 3,658 formulas, 5,021 code blocks; 473 documents in the manifest. The vocabulary has 163 values across the facets tse (12), stage (13), topic (107), design (9), kind (10) and role (12).
- 1,055 passages are labelled tse = measurement, and 113 tse = specification. 696 are labelled stage = questionnaire, 727 stage = data collection.
- Questionnaire-stage passages by course: SURV632 255, SURV621 187, non-JPSM 134, SURV720 83, SURV622 16, SURV670 13, others ≤3.

Passages by measurement topic. The topic label is machine-written; a passage can carry several. Top courses are by passage count, and a blank course means a non-JPSM source.

| Topic label | Passages | Courses | Top courses |
|---|---:|---:|---|
| cognitive response process | 248 | 6 | SURV632 178, SURV621 41 |
| interviewer effects | 182 | 6 | SURV621 65, SURV632 48, SURV720 36 |
| TSE framework | 157 | 12 | SURV720 91, SURV621 27 |
| mode effects | 155 | 6 | SURV621 86, SURV632 39 |
| coding and editing | 155 | 13 | SURV720 61, SURV632 39 |
| pretesting and cognitive interviewing | 150 | 6 | SURV621 87, non-JPSM 34 |
| measurement error models | 134 | 9 | SURV720 62, SURV632 29 |
| validity | 131 | 7 | SURV720 45, SURV632 22 |
| question wording | 123 | 6 | non-JPSM 41, SURV632 28 |
| latent variable models | 88 | 7 | SURV617 70 |
| response scales | 78 | 6 | SURV632 34, SURV621 24 |
| web surveys | 72 | 7 | SURV621 45 |
| satisficing | 71 | 5 | SURV632 48 |
| paradata | 71 | 10 | SURV622 49 |
| context and order effects | 68 | 6 | SURV632 46 |
| social desirability | 63 | 5 | SURV621 26, SURV632 18 |
| data quality | 63 | 12 | SURV720 25 |
| mean squared error | 63 | 9 | SURV720 33 |
| reliability | 47 | 6 | SURV720 23 |
| mixed-mode surveys | 47 | 4 | SURV621 37 |
| item nonresponse | 34 | 7 | non-JPSM 11, SURV720 7 |
| telephone surveys | 31 | 7 | SURV621 19 |
| face-to-face surveys | 12 | 3 | SURV621 8 |
| experimental design | 11 | 5 | SURV615 7 |

The vocabulary has **no topic for translation or cross-cultural surveys, visual design, routing or skip logic, or questionnaire appraisal systems**.

A rough keyword count over each passage's description, heading path and free topic gives a hint of whether these appear at all. These are approximate: the search runs over metadata, not full text, and a hit is not a relevant passage.

| Keyword | Passages |
|---|---:|
| translation | 28 |
| cross-cultural or cross-national | 19 |
| visual design or layout | 4 |
| skip, routing or branching | 15 |
| behaviour coding | 9 |
| QAS or questionnaire appraisal | 3 |
| QUAID | 0 |
| SQP or survey quality predictor | 0 |
| split ballot | 2 |
| web probing | 2 |
| acquiescence | 5 |
| straightlining or non-differentiation | 24 |
| cognitive interview | 82 |
| expert review | 6 |
| MTMM | 1 |
| response latency | 17 |
| randomized response or list experiment | 0 |
| mobile or smartphone | 52 |

What this means [inf]:

- The response process, interviewers, modes and cognitive interviewing are well stocked, enough to ground skills with passage ids.
- Translation, visual design, routing, appraisal systems (QAS, QUAID, SQP), split-ballot designs and indirect techniques for sensitive questions are thin to empty. A skill there must either be grounded in a document added to the store first, or say "the library has little on this".

### 3.2 Course folders bearing on measurement

These are under `D:\repos\klinares.github.io\courses\`. Counts are of files; titles from file names; no `private_*` files were found in these six folders.

| Course folder | Files | What it holds (from file names) |
|---|---:|---|
| `cog_comm_surv_measurement_SURV632` | 41 | Class 01 to 12 notes; readings including Krosnick 1991, Krosnick and Alwin 1987, Belli 1998, Belli et al. 2000, Clark and Schober 1992, Fowler and Cannell 1996, Kreuter, Presser and Tourangeau 2008, Conrad et al. 2014 and 2017, Lee et al. 1999 |
| `fund_data_coll_1_SURV621` | 79 | "Reducing measurement error"; Beatty and Willis 2007 (cognitive interviewing); Biemer and Lyberg 2003; Couper 2000 (web surveys); Couper 2011 (modes); De Leeuw 2018; Fowler 1995 chapters 2 and 3; Groves et al. 2009 chapters 2, 3, 6; AAPOR reports |
| `Fund_data_collection_SURV622` | 37 | Paradata and measurement; "Evaluating Measurement Quality" (Lecture 11); "Evaluation Methods for Surveys"; text analysis and LLMs; Keusch and Conrad 2021 |
| `total_survey_error_SURV720` | 34 | Class 01 to 12 (2025); Amaya and Presser 2017; Amaya et al. 2020; Biemer and Lyberg chapter 2; Lessler and Kalsbeek 1992 chapter 8 (nonsampling errors); Ghiselli, Campbell and Zedeck 1981 (measurement theory) |
| `total_survey_error_II_SURV721` | 4 | Class 1 (2026), reference list, Groves et al. 2012, syllabus |
| `design_seminar_SURV670` | 17 | Design seminar weeks; experimental-design readings |

Data visualization (SURV752, SURV727) bears on the report, not on measurement.

Two gaps in the grounding of the current reflexes [inf]:

- QuestionR's Source lines cite "SURV632" without passage ids, and SURV632 is in the store (474 passages). Linking each reflex to store passage ids would cost nothing at run time.
- Classic sources the reflexes cite are in these folders, for example Krosnick and Alwin 1987, Belli et al. 2000 and Beatty and Willis 2007, but not in `reflex_materials/`.

---

## 4. The proposed skill list for SurvAI_QuestionR

### Principles

[inf, from sections 1 to 3]

1. **Every skill names its kind.** (R) is an R check, with no model. (M) is a model judgement. (M+R) is a model judgement that R verifies: quote found, check id valid, a feature R computed agrees.
2. **R runs first and hands the model facts, not hunches.** For example: "Q7 options are 0-5, 5-10, 10+ (overlap at 5)"; "Q3 to Q14 share one 5-point agree-disagree set (a battery of 12)". The model judges what those facts mean for this population and mode. This adds no calls.
3. **Skills that need the whole instrument go in instrument passes, not item passes.** Today's cap of 3 instrument flags for a whole questionnaire [file `R/review.R:42`] is too small once routing, scale consistency, order and construct coverage are separate concerns.
4. **Every Source line points to a store passage id or a file in `reflex_materials/`,** and R checks that the id exists (the same idea as `check_answer()` in ExpeRt [file `02_department_design.md:156`]).
5. **A topic the library cannot ground is "flag for a specialist", never advice.**

### 4.1 R checks (no model call)

| # | Skill | What it checks | Input | Grounded in | Known-answer test |
|---|---|---|---|---|---|
| R1 | parse_audit | Questions found, options found per question, programming lines found. Any question with neither options nor an open-answer cue is listed for the analyst before Run | Pasted text | Existing `split_questions()` [file `R/review.R:190`] | Fixtures with known counts; extends the smoke tests that exist |
| R2 | option_set_lint | Duplicate options; numeric ranges that overlap or leave gaps ("0-5, 5-10"); an open top or bottom; option count; presence of don't know, refused or not applicable as a fact (not a fault) | Options as parsed | Exhaustive and exclusive options: Yan S1 guideline 5 [file `core.md:107-112`] | Synthetic items with planted overlaps and gaps; exact expected output |
| R3 | scale_inventory | Groups identical option sets across the instrument; finds reversed direction of the same labels; finds batteries (k or more items in a row on one set); lists reference periods by regular expression ("past 7 days", "last 12 months") and where they change | Whole instrument | `scale_consistency`, `agree_disagree_and_grids` [file `evaluate.md:49-54`, `:88-93`] | Synthetic instrument with planted reversals and period switches |
| R4 | lexical_cues | Lists candidate spans: vague quantifiers, negations ("not", "never", "don't"), "and" or "or" inside a stem, absolute words, words outside a plain-word list. **These are candidates handed to the model, not flags** | Stems | QUAID-inspired [lit: Graesser et al. 2006]. QUAID's own lexicons are not in the library, so this must not be called QUAID | Gold items: R4 recall of the planted vague, negation and double-barrel faults, reported separately from the model |
| R5 | length_profile | Words per stem, sentences, words per option; reported as description with the instrument's own distribution (longest decile), **not** against a fixed cut-off | Stems | Yan S1 "simple syntax" [file `core.md:66-71`]. No accepted numeric threshold exists [lit; inf] | Deterministic |
| R6 | routing_graph | With structured input (question id, filter, go-to): targets that do not exist, unreachable questions, cycles, filters with an answer that has no destination, questions asked twice. Fixpoint reachability with `purrr::accumulate()`, bounded by the number of questions | A routing table (new, optional) or bracketed notes in a strict form | `filters_and_routing` [file `evaluate.md:81-86`] | Synthetic graphs with planted dangling, unreachable and cyclic routes; exact expected output |
| R7 | mode_fit_facts | Given the modes: options read aloud over a threshold, grids or matrices on mobile, an open number with no unit, show-card mentions in face-to-face | Parsed items plus brief | mode.md Says [file `mode.md:17-45`] | Synthetic items per mode |
| R8 | trend_lock | Items the analyst marks "keep as is" (trend, benchmark, calibration variable) get flags but **no rewrite**. R suppresses the rewrite and says why | A new brief field | `fit_to_objectives` mentions benchmarks [file `evaluate.md:97`] | Unit test: a locked item with a fix flag shows no rewrite |
| R9 | evidence_link | Every reflex Source maps to a passage id or a file in `sources.csv`. The app refuses to start if an id is missing. Methodology shows the link | Reflex files plus catalog | ExpeRt's id check [file `02_department_design.md:156`] | Smoke test with a broken id |

### 4.2 Model judgements, verified by R (the review passes)

| # | Skill | What it judges | Pass | Grounded in | Known-answer test |
|---|---|---|---|---|---|
| M1 | wording_and_process (today's item pass, trimmed) | The 10 core checks plus retrieval, given R4 and R5 facts | Item, ceil(N/8) calls | Yan S1; Tourangeau, Rips and Rasinski 2000 via SURV632 passages | The existing gold set, plus a **held-out** set (see 6.8) |
| M2 | scales_and_options | Scale fit, bipolar or unipolar, labels, midpoint, don't-know policy, construct-specific formats, given R2 and R3 facts. Moves `labelled_scales` and `midpoint_and_dont_know` into the review checklist. Contested choices are consider only, with both sides stated | Item pass, or its own pass if the prompt grows | SURV632 response-scales passages (34); Krosnick and Alwin 1987, in the SURV632 folder | Gold response-mapping faults (the weakest family, 4/7); new planted scale faults |
| M3 | satisficing_and_acquiescence | Batteries, grids, agree-disagree and yes/no acquiescence, primacy and recency by mode, don't-know as an easy exit, item position late in a long instrument, given R3 battery facts | Instrument pass | SURV632 satisficing passages (48); Krosnick 1991, in the SURV632 folder | Planted batteries on mobile; planted agree-disagree runs. The expected flag is the check id, matched by R |
| M4 | order_and_context | Assimilation and contrast, general before specific, ever before current, sensitive and demographic items late, carry-over. One instrument pass with its own cap (for example 8 flags), not shared with routing | Instrument pass | SURV632 context-and-order passages (46) | Planted order faults; direction-of-effect items from published split-ballot results [lit: Schuman and Presser 1981]. Expected output is the flag, not a predicted effect size |
| M5 | routing_and_applicability | Who is asked what: presupposition across parts (the item call cannot see an earlier filter), filters without destinations, given R6 facts | Instrument pass | `no_presupposition`, `filters_and_routing` | Gold presupposition faults (7/9), plus items whose filter sits in another part |
| M6 | construct_coverage | Maps each item to a domain the analyst listed. R builds the matrix and flags domains with no item, items with no domain, and domains covered by near-duplicates | Instrument pass. Needs a new Evaluate field: construct and its domains, in the analyst's words | `construct_first`, `cover_the_construct`; SURV720 validity passages (45) | Synthetic questionnaire with a known domain map; R compares the mapping |
| M7 | mode_and_interviewer_risk | For each item: is it likely to behave differently across the modes given (aural versus visual scales, social presence), and is it prone to interviewer variance (needs probing or definitions, open answer, sensitive, ambiguous)? **A risk flag only. It never estimates an effect** | Item pass | SURV621 mode-effects passages (86) and interviewer-effects passages (65); de Leeuw 2018 in SURV621 | Expert-coded set: the owner codes 30 items blind. Report agreement, not accuracy |
| M8 | sensitive (today's, fixed) | As today. `why_sensitive` is removed from the review checklist (it is a Write check) so reviews do not flag "sensitivity not stated" on existing items | Item pass | sensitive.md sources | Gold sensitivity faults (2/4); controls should draw no sensitivity flags |

Each M skill keeps today's verification [file `R/review.R:78-149`]: the check id is in the list sent, the quote is found, the stage is valid. Where R computed a fact, R also checks agreement. For example, a "battery" flag must name questions R found in a battery, or it is marked "not supported by R's inventory".

### 4.3 On-demand jobs (separate buttons, with a call estimate shown before Run)

| # | Skill | What it produces | Kind | Grounded in | Test |
|---|---|---|---|---|---|
| J1 | pretest_planner | For each Fix item: which pretest method fits, with the reason. Cognitive interview for comprehension and retrieval; behaviour coding for interviewer-read items; split ballot where two wordings are both defensible; web probing for web surveys. Then draft probes (think-aloud prompts, comprehension and paraphrase probes) for the top items. This lifts today's ban on "probe, test plan" [file `evaluate.md:136`] inside a separate job only | M, with an R schema | Beatty and Willis 2007 (in SURV621); SURV621 pretesting passages (87); Willis 2005 [lit] | Probe types checked by R against an allowed list. Method choice checked against a rule table the owner writes. Gold: expert ratings of 20 plans |
| J2 | appraisal_coding (QAS-99 style) | Codes each item against the QAS-99 categories, so the review can be compared with a published scheme | M+R, with R checking the allowed codes | **Needs the QAS-99 manual added to the store first.** The library has about 3 metadata hits [§3.1]. I believe it is a public NCI document [lit: Willis and Lessler 1999]; not checked | Agreement with the owner's blind coding of 30 items (kappa) |
| J3 | sqp_coding_sheet | Codes the item characteristics SQP asks for, so the analyst can enter them in SQP. **The tool does not predict quality itself** | M+R, with allowed values | Saris and Gallhofer [lit]. The library has 0 hits for SQP. Whether SQP can be reached from R is unverified [file `07_red_team_review.md:186`] | Hold until a document is in the store |

**Translation and cross-cultural work.** I would not build a skill now. The library has no topic label for it and about 28 rough hits. Equivalence cannot be judged without bilingual reviewers [lit: Harkness 2003, TRAPD]. Today's limit should stay: "it does not judge whether two language versions … are equivalent" [file `methodology.md:126`].

Two narrow additions are defensible:

- An R check that the rewrite is in the language of the question. A language detector would need a package; a simpler character-set check would not [inf].
- A model flag "term may not travel": culture-bound terms and idioms, with a consider level only.

### 4.4 What cannot be checked without data: EvaluatR

None of these can be answered from question text. Each needs responses, paradata or an experiment. Package names are from my knowledge [lit]. Their presence on the work approved list is **unverified**.

| Question | What is needed | Typical method (R package) |
|---|---|---|
| Reliability of a scale | Responses | Coefficient alpha or omega (psych); test-retest correlations |
| Validity | Responses plus criteria | Correlations with criteria; MTMM (lavaan) |
| Measurement invariance across groups, modes or languages | Responses by group | Multi-group CFA (lavaan) |
| Interviewer variance (ρ_int) and its design effect | Interviewer ids | Multilevel models (lme4), with care about the sample design |
| Mode effects | Mode experiment or selection-adjusted comparison | survey-weighted regression (survey) |
| Response-order and wording effects | Split-ballot data | Design-based tests (survey) |
| Straightlining and non-differentiation | Battery responses | Indices computed in R |
| Item nonresponse, don't-know and refusal rates by item and subgroup | Responses | Weighted rates (survey) |
| Breakoff by item | Paradata | Survival-style curves |
| Response latencies and speeding | Paradata | |
| Social desirability bias | Validation against records | Record linkage |
| Behaviour coding | Recordings | Coding of exchanges |
| Cognitive interview findings | Transcripts | Coding of probe responses |
| Acquiescence | Balanced item pairs | Agreement with both keys |

A link between the tools follows naturally [inf]. QuestionR can export its flags per item (CSV or JSON: item id, check id, level). EvaluatR can then direct its data checks at the flagged items: "items flagged for acquiescence: test agreement on reversed pairs; items flagged for interviewer risk: estimate ρ_int". That turns QuestionR's predictions into hypotheses that data can test. It is also the only route by which QuestionR's own accuracy on real questionnaires could ever be measured.

---

## 5. Feasibility under the hard rules

| Rule | Effect on the expansion |
|---|---|
| No for or while [file `CLAUDE.md:35-37`] | All R checks are lists over questions with purrr. Routing reachability is a fixpoint by `purrr::accumulate()` or `reduce()`, bounded by the number of questions, as `qr_complete_all()` already uses `purrr::detect()` [file `R/llm_questionr.R:164-167`]. **Cheap and compliant** [inf] |
| No parallelism, except QuestionR's in-process HTTP [file `CLAUDE.md:47`] | New passes can use the same `qr_json_all()`. **But the exception is written for "QuestionR's model calls only".** A rename to SurvAI_QuestionR, or moving these calls into a shared suite file, needs the rule reworded by the owner. Otherwise it breaks rule 3. If EvaluatR or EstimatoR want concurrent calls, each needs its own ruling |
| Three pages per tool [file `template/README.md:63`] | Start here, Questions, Methodology stay. New jobs (pretest planner, routing check) become choices of `job` on the Questions tab, as Evaluate and Write are today [file `R/fields_questionr.R:27`]. A suite landing page cannot be a fourth page of this tool; it must be its own app or the hub's Start here [inf] |
| Package list | R1 to R9 need nothing beyond the current `APP_PACKAGES` (stringr, purrr, jsonlite) [file `app.R:57-58`]. No igraph is needed. A language detector would be a new package; avoid it. **EvaluatR needs lavaan, psych, lme4 or similar.** I found no file with the work list of approved packages. `05_r_packages.md:140` refers to the list but does not hold it. Must be confirmed at work |
| 300 calls per 4 hours at work [file `README.md:96`] | See the cost table below |
| No native tool calling at work | Already met: replies are JSON in text, read by R [file `R/llm_questionr.R:203-209`]. Every proposed pass is R-orchestrated, fixed steps; none needs the model to call a tool |
| One R process blocks during a run [file `README.md:123-124`] | More instrument passes lengthen the blocking time. A 30-question review is about 2 minutes today [file `README.md:135`]. Three more instrument passes, sent together, add roughly one call's latency, not three [inf] |

**Cost per 30-question review.** These are my estimates. "Today" is from `README.md:96-97`.

| Design | Calls | Reviews per 300 |
|---|---:|---:|
| Today: 4 part calls + 1 instrument | 5 | 60 |
| Proposed: R1 to R9 (0) + item pass (4) + instrument passes M3, M4, M5, M6 (4) | 8 | 37 |
| + stability check (each part twice, compare) | 12 | 25 |
| + pretest planner on Fix items (≈ 1 to 2) | 9 to 10 | 30 to 33 |
| Alternative: one call per skill family per part (5 families × 4 parts + 4) | 24 | 12 |

**Cheap:** all R checks; moving checks between files; a trend lock; evidence links; fixing the documentation; R-based matching in the gold test. If planted faults are tagged with the check id that should catch them, R can match by check id plus quote overlap. That saves the 20 matching calls a run [file `tests/gold_test.R:105-163`] and removes the circular judge.

**Expensive:** a stability check (doubles calls); every new gold set. Each run is items + matching calls, and the owner's memory notes say paid tests run at work only. Re-testing after a model change, which is needed: home uses Haiku 5.5, work uses Sonnet 5.5, and the only gold run is Sonnet 5.5 [file `gold_summary.md:1`]. The token ceilings are also tuned for Sonnet's thinking [file `R/llm_questionr.R:14-17`].

**Would break a rule as written:** naming another tool in the concurrency exception without a ruling; a fourth page; any background job for long reviews (needs mirai, banned [file `CLAUDE.md:76-78`]); installing lavaan, psych or lme4 on Connect without approval.

---

## 6. Blind spots: ways an LLM question reviewer gives indefensible advice, and a control for each

| # | Failure | Evidence in or near QuestionR | Control |
|---|---|---|---|
| 6.1 | **Inventing rules.** The why or summary states a "rule" that is not on the checklist ("questions should be under 20 words"; "5-point scales are best") | The check id is forced [file `R/review.R:81`], but why and summary are free text up to 30 and 45 words | R scans why and summary for numbers and for "rule", "should always" and "best practice"; any number not in the question is marked (the `unknown_numbers()` idea [file `02_department_design.md:159`]). Each Check also carries a passage id (R9), so the Methodology page can show the source of each flag type |
| 6.2 | **Ignoring population and mode.** Advice fit for an English-speaking web panel is given to a face-to-face survey of rural adults | Population, country and mode are optional [file `R/fields_questionr.R:83-93`]. With no mode, only `any_mode` runs [file `R/reflexes.R:303`]. The gold test fixes "Adults in the general population, web" [file `tests/gold_test.R:60-61`] | Make mode required, or have R print in the bottom line "Mode not given: mode checks were not run". Show the brief at the top of every result (partly done: "Run from", [file `R/tool_questionr.R:79-84`]). Add a gold variant of the same items under telephone, where a different answer is expected (for example on scale length) |
| 6.3 | **Over-flagging good items.** Every item gets "consider" flags, so flags lose meaning and analysts over-edit tested items | Consider flags on 7 of 7 ESS controls, plus 2 fix flags on one [file `gold_summary.md:1`]. README: about 2 consider points per control item [file `README.md:130-132`] | Report the false-alarm rate on controls as a headline number beside recall. Enlarge the control set: well-tested items from large surveys, more than 7. Collapse consider flags by default. Set a pass mark before the run (for example ≤ 0.5 consider flags per control item) |
| 6.4 | **Treating contested design choices as faults.** Midpoints, don't-know options, number of scale points and forgiving introductions all have mixed evidence | `fix_or_consider` already says design choices are consider [file `evaluate.md:56-60`]. `response_scale` says to have "a midpoint and a don't-know … where needed" [file `evaluate.md:44`]. Offering don't-know can invite satisficing [lit: Krosnick et al. 2002] | Mark contested choices in the reflex file with a new field (for example `Contested: yes`). R then forces level = consider and requires the why to state both sides. Test: items with a deliberate no-midpoint design should draw no fix flag |
| 6.5 | **Rewrites that break comparability or the construct.** A trend or benchmark item is "fixed"; a rewrite changes what is measured or adds a new fault | `rewrite_ready` always rewrites Fix items [file `evaluate.md:62-66`]. Rewrites are never re-reviewed | Trend lock (R8). An optional re-review of rewrites against the same checklist (+1 call a part). R checks the growth in word count and that the rewrite's options still cover the original's range (R2 on the rewrite) |
| 6.6 | **Cultural and language overreach.** Confident advice on a culture, a translation, or wording in a language the model handles poorly; English commentary on non-English items | `known_misses` asks for culture-bound framing [file `evaluate.md:32`]; output is in English [file `evaluate.md:112`]; translation is out of scope [file `methodology.md:126`] | Abstain by rule: culture and translation flags are consider-only and say "needs a local reviewer". R detects a non-Latin script or a language other than English and adds a banner. No country facts: `brief_only` [file `core.md:114-118`] already does this; keep it |
| 6.7 | **Fabricated effects.** "This wording will raise reported voting by 10 points"; "most respondents will misread this" | Prohibitions exist [file `evaluate.md:105-108`] but are not enforced by R | The same number scan as 6.1, plus a phrase list ("respondents will", "percent of"). A matching flag is refused and retried, the way an over-long summary is [file `R/review.R:139-140`] |
| 6.8 | **A circular test.** The reviewer is tuned on the test set, scored by the same model family, with no human check | Calibrated on the gold set [file `evaluate.md:9-15`]. Matches are by the model, 0 of 40 checked by a person [file `gold_summary.md:1`] | Split the item set into tuning and **held-out** halves, or add a second published planted-fault set as the held-out set. Score matches in R by check id and quote (§5), and have the owner code a sample blind. Fix the measure and pass mark before the run, as the plan already requires for ExpeRt [file `07_red_team_review.md:80`] |
| 6.9 | **Run-to-run instability presented as a single answer** | "Flags vary from run to run" [file `README.md:130`]; one run reported | Measure agreement of flags across 3 runs on the gold set (per item and check, a kappa or simple percent agreement) and print it on Methodology. Offer "check stability" for key items, marking flags that appear in only one of two runs |
| 6.10 | **Blindness from batching.** An item call sees 8 questions at most, so a filter in an earlier part looks absent and presupposition is flagged wrongly; order checks are made without the related item | [file `README.md:133-136`]; `specific_before_vague` and `ever_then_current` are item-call checks [file `attitudinal.md:31-36`; `sensitive.md:72-77`] | Move all order and set checks to the instrument passes (M4, M5). Give each part call R's routing summary for its questions: "Q12 is asked only if Q11 = yes" (R6) |
| 6.11 | **Write-time checks applied in review.** For example, "Is the kind of sensitivity … stated?" asked of a fielded item | `why_sensitive` has a Check line, so it enters every review that ticks sensitive [file `sensitive.md:34-39`; `R/reflexes.R:301`] | Add an `Applies to: write / review` field to reflexes, so R sends each check only to the job it suits. A smoke test lists the review checklist and asserts that none of the Write-only ids are in it |
| 6.12 | **The tool's own description not true of the code.** A defensibility review finds "a second, stronger model" on the methodology page | §1.11 | A smoke test that asserts each claim on the Methodology page against a constant: the number of models, what the bottom line counts by, what the report holds. Fix the five statements in §1.11 |
| 6.13 | **Authority framing.** The persona says "senior survey methodologist", and the Fix chip and the copy to Word read as a verdict | Persona [file `core.md:15`]; Word copy holds only Fix items [file `R/ui.R:164-167`] | Keep "expert-review appraisal, not a pretest" on every export (already in the report limits). Add the test result line (recall, false alarms, stability, model) to the Word copy, so it travels with the flags |

---

## 7. Advice on placing SurvAI_QuestionR

This is my judgement for the decision the owner asked about [inf].

- **Keep it a separate app that shares the engine,** as today. Connect deploys one folder per app [file `CLAUDE.md:15`]. The rules are written per tool: three pages, the concurrency exception for QuestionR. Its test suite and reflex checksums only make sense per tool.
- **Link the tools by files, not by code.** QuestionR exports flags per item. EvaluatR reads them as hypotheses to test against data. ExpeRt answers "why" questions and can cite the same store passages the reflexes link to (R9). A landing page or hub routes the user to one of the four tools and holds no tool's logic.
- **The order of work:**
  1. Fix the five false statements (free).
  2. Add evidence links, R9 (free).
  3. Fix the checklist routing: drop `why_sensitive` from review, add `labelled_scales` and `midpoint_and_dont_know` to it, move order checks to instrument passes (free in calls; it changes the prompts, so the reference prompts and checksums are re-made deliberately).
  4. Add the R checks R1 to R8 (free).
  5. Build a held-out gold set and R-based matching, then run at work on the work model.
  6. Only then add the instrument passes M3 to M6, each switched on after it passes its own pre-registered test, as the department plan requires for any specialist [file `02_department_design.md:245-252`].
  7. Leave J2, J3 and translation on hold until their source documents are in the store.

---

## Files read

- `D:\repos\DrSvyR\CLAUDE.md`, `README.md`
- `D:\repos\DrSvyR\QuestionR\`:
  - `README.md`, `app.R`
  - `R/fields_questionr.R`, `R/llm_questionr.R`, `R/reflexes.R`, `R/review.R`, `R/tool_questionr.R`; `R/ui.R` (parts)
  - `www/reviewer/*.md` (all 9)
  - `www/reflexes/questionr.md`, `www/methodology.md`, `www/gold_summary.md`
  - `www/reflex_materials/README.md`, `www/reflex_materials/sources.csv`
  - `tests/gold_test.R`; the 2026-11-14 run's `summary.md` and `matches.csv` (header and first rows); `tests/smoke.R` (section headings); `tests/llm_check.R` (header)
  - The shared engine files (`R/chat.R`, `R/fields.R`, `R/llm.R`, `R/shell.R`, `R/report.R`) were read only where cited. The reflex_materials markdown copies of the papers were not re-read.
- `D:\repos\DrSvyR\template\README.md`
- `D:\repos\SurvAI_brainstorm\`: `README.md`, `02_department_design.md`, `07_red_team_review.md`, `data/specialist_topic_scopes.csv` (M rows)
- `D:\repos\DrSvyR\SurvAI_Expert\data\catalog\`: `passages.csv`, `vocabulary.csv`, `manifest.csv`, `formulas.csv`, `code.csv`. Parsed with R, counts only
- `D:\repos\klinares.github.io\courses\`: six folder listings, file names only

The scratch scripts for the counts are at `C:\Users\keval\AppData\Local\Temp\claude\s\951852124415\scratchpad\cat1.R`, `cat2.R`, `cat3.R`.
