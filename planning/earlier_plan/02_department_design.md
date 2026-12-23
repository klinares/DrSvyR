# 02 · The department

How the "agent faculty, agent postdocs, agent doctoral students" idea becomes something that can run inside a Shiny app on Posit Connect, under your call cap.

Everything on this page is my proposal unless it says otherwise. None of it is built or tested. It was corrected after an independent review; see [07_red_team_review.md](07_red_team_review.md).

## The roster

One chair, three faculty, sixteen specialists counting the chair's own shelf. The shelf counts come from your store on 21 December 2026 and are in [data/department_roster.csv](data/department_roster.csv). The topics behind each shelf are in [data/specialist_topic_scopes.csv](data/specialist_topic_scopes.csv).

Passages are counted on the public side only. Formulas and code blocks include the private textbook, so part of the depth in those two columns is material that may inform an answer and may never be quoted.

| Id | Specialist | Error source it mostly serves | Public passages | Formulas | R code blocks | Thinnest topics (passages) |
|---|---|---|---:|---:|---:|---|
| CH | Total survey error and design trade-offs | All: integration, cost and quality | 376 | 108 | 52 | survey management and costs 28 |
| | **Representation and inference** | | | | | |
| R1 | Coverage and frames | Coverage | 258 | 34 | 33 | multiple frames 14, area sampling 16 |
| R2 | Sample design | Sampling (design) | 1,075 | 998 | 720 | two-phase sampling 8 |
| R3 | Nonresponse and missing data | Nonresponse | 659 | 168 | 172 | incentives 17, responsive design 23 |
| R4 | Weighting and calibration | Adjustment | 353 | 213 | 262 | weight trimming 15, raking 29 |
| R5 | Estimation and variance | A method, not a source: it measures sampling error | 972 | 1,156 | 788 | small area estimation 2, quantiles 20 |
| | **Measurement and data collection** | | | | | |
| M1 | Constructs, validity and reliability | Specification, validity | 362 | 81 | 30 | reliability 47 |
| M2 | Questionnaire design and response process | Measurement: instrument, respondent | 701 | 13 | 3 | social desirability 63 |
| M3 | Interviewers and modes | Measurement: interviewer, mode | 464 | 57 | 20 | face-to-face 12, telephone 31 |
| M4 | Processing, coding and disclosure | Processing. Disclosure control is a release decision, kept here for the shelf | 301 | 17 | 158 | privacy and disclosure 71 |
| | **Data science and found data** | | | | | |
| D1 | Found data, selection and nonprobability | Coverage and selection in found data | 419 | 65 | 256 | MRP 5 |
| D2 | Linkage and integration | Processing (linkage) | 127 | 19 | 41 | one topic, mostly one course |
| D3 | Statistical modelling and causal inference | Modelling and analytic error. In practice a service to all three arms | 1,856 | 1,602 | 1,038 | experimental design 11 |
| D4 | Machine learning and prediction | Modelling error (algorithmic) | 792 | 241 | 551 | algorithmic fairness 9 |
| D5 | Text and AI-assisted measurement | Measurement in text and model output | 91 | 6 | 114 | one topic |
| D6 | Computing, reproducibility and visualization | Analytic error (reporting) | 686 | 11 | 944 | none thin |

Two things to read off this table:

- **Where answers can be recomputed.** R2, R5 and D3 each have around a thousand formulas and many hundreds of code blocks. M2 has 13 formulas and 3 code blocks. Supervision by calculation works for the first group and not for the second.
- **Where there is almost nothing.** D2 and D5 are one topic each. Small area estimation, MRP and two-phase sampling are in single digits. These specialists should stay switched off, or answer "the library has little on this", until the shelf is stocked.

A passage can sit on more than one shelf, so the rows do not add up to the store total.

**No specialist covers these**, and the library is thin on each: panels and attrition, mixed-mode design, translation and cross-cultural surveys, consent and ethics, survey costs, paradata, and variance after imputation. They belong on the abstain list until someone stocks them.

## What each rank really is

| Rank | In a university | In the harness | Model | Reports to |
|---|---|---|---|---|
| Chair | Sets direction, settles trade-offs | Reads the question, names the job and the specialist, picks a level, merges the result at Level 2 and above, states the assumption the answer rests on | Adviser model | You, through the trace |
| Faculty | Owns a research area, advises, reviews | The supervisor. Holds the arm's framework and a review rubric. Is given the claims and the passages they cite, not the drafter's reasoning. Answers pass, revise once, or unknown. Does not draft | A different model from the drafter | Chair |
| Postdoc | Deep in one topic, works in teams | One job. Gets a shelf, a skill file, and the calculations it may request. Writes the draft as a list of claims | Adviser model | Faculty of its arm |
| Doctoral student | Does the legwork, learns methods | One narrow task with a checkable result: find passages, fetch a formula, run a calculation, verify a quote | Mostly R. A cheap model only to read text | The postdoc that asked |

Your model profiles already have three roles named worker, adviser and manager. They map straight onto student, postdoc and faculty. No new configuration idea is needed.

The framework each faculty member holds:

- **Representation:** target population → frame → sample → respondents → adjusted estimate (Groves et al. 2009).
- **Measurement:** construct → measure → response → edited response (same source).
- **Data science and found data:** the Total Error Framework for found and blended data (Amaya, Biemer and Kinyon 2020), TED-On for platform data (Sen et al. 2021), and Biemer's row, column and cell errors for data sets. The component lists, and how I obtained them, are in the appendix of [07_red_team_review.md](07_red_team_review.md). For large language models as respondents, the faculty rule is to say plainly that no accepted error framework exists yet.

### Route by the job, review by the error source

Total survey error classifies the error in an estimate. A question is usually a decision, such as how many clusters or which mode, and one decision moves several errors at once. So the two ideas get different roles:

- **The chair routes by the job.** It uses topic and stage labels, which is the vocabulary the shelves are built from. The plan step's `error_sources` cannot do this today: it has 12 values, and they cannot tell sample design from estimation, or questionnaire design from interviewers and modes.
- **The faculty reviews by the error source.** Its rubric asks which errors the advice moves, in which direction, and at what cost. That is where your three arms and their frameworks do their work.

One rule for the place where two specialists overlap. When a nonprobability sample is involved, the found-data specialist (D1) states the selection assumption the answer rests on, the weighting specialist (R4) does the mechanics, and the chair says in the answer which assumption carries the result.

## How a question travels

```
question
   │
   ▼
 CHAIR ── names the job, picks a level ────────────────────┐
   │                                                       │
   ├─ Level 0  lookup            → student fetches         │
   ├─ Level 1  one specialist    → postdoc drafts          │  every step
   ├─ Level 2  cross-arm consult → 2 to 4 postdocs draft   │  writes to
   └─ Level 3  full design review → staged, one step       │  the trace
                    │               per button press       │
                    ▼                                      │
              R CHECKS  (quote exists, code ran,           │
                         number reproduces, id is real)    │
                    │                                      │
                    ▼                                      │
              FACULTY SUPERVISOR  (claims + passages,      │
                rubric, different model)                   │
                pass · revise once · "unknown"             │
                    │                                      │
                    ▼                                      │
              CHAIR merges at Level 2 and 3, names the     │
                assumption the answer rests on ────────────┘
                    │
                    ▼
                 answer + route line + sources
```

Model calls only. Each search also makes one embedding request, and a bad JSON reply costs one retry. The two rows marked "today" are from your code (`R/ui.R` lines 184 and 188, `app.R` line 72). The others are my estimates.

| Path | When | What runs | Model calls | Questions per 300 calls |
|---|---|---|---:|---:|
| Level 0 Lookup | "What is the formula for the design effect from clustering?" | Search, fetch, format | 0 to 1 | 300 or more |
| *Your default pipeline today* | Every question, on the test and public profiles | Plan, rerank, answer | 3 | 100 |
| **Level 1 One specialist, supervised** | Most questions | Plan and route, rerank, draft, supervisor, at most one revision | 4 to 5 | 60 to 75 |
| *Your agent mode today* | Every question, on the work profile | Plan, up to 4 searches each with a manager turn and a rerank, answer | up to 14 | 21 at the cap |
| Level 2 Cross-arm consult | The question crosses arms | Route, 2 to 4 specialists at two calls each, merge, supervisor, one revision | 8 to 14 | 21 to 37 |
| Every rank on every question | For comparison | A chair, three faculty, fifteen specialists; students as R functions | 19 or more | 15 or fewer |
| Level 3 Full design review | A whole study design | Staged. The app shows a call estimate and asks first | 20 to 40 | 7 to 15 |

Three things to read off it:

- **Supervision is cheap.** One supervised specialist costs one or two calls more than the pipeline you run now.
- **Agent mode is the expensive thing you already have.** At work a question can cost 14 calls before any department exists. Whether that buys better answers has never been tested: `tests/eval.R modes` exists and has not been run. It is the first gate in [06_roadmap.md](06_roadmap.md).
- **Every figure is an upper limit on questions.** If embedding requests count against the 300, and if one key serves the whole team, the real numbers are lower.

Level 3 cannot run in the background: your rules bar the packages that would allow it. It has to be staged, one blocking step per button press, with the running total shown. It also fits your work rule of telling yourself before a run goes past 20 calls.

Time matters as well as calls. Agent mode took a median of 22 seconds a question in your home test. A Level 2 consult would run several times that in a process that blocks.

### An example

*"We have a probability web panel and want to add an opt-in top-up sample to reach young adults. How should we weight, and what can we say about error?"*

1. **Chair** names the jobs: combining a probability and an opt-in sample (D1), weighting (R4), variance (R5), and possibly mode (M3). Level 2.
2. **Each specialist** receives a brief with its scope. Students fetch passages and formulas from that shelf only.
3. **Each specialist** returns claims. Each claim is tagged as sourced (with passage ids), calculated (with the calculation name) or judgement. D1 states the selection assumption. R4 gives the weighting steps under it.
4. **R checks** every sourced claim's quote against the passage text, and re-runs every calculation.
5. **The representation faculty** supervises with its rubric: is the estimand stated, is the selection assumption named, are the variance consequences of the adjustment addressed. It sees the claims and the passages, and uses a different model from the drafters.
6. **The chair** merges, and says which assumption the recommendation rests on: here, that the opt-in cases resemble panel cases once the weighting variables are accounted for.
7. The answer ends with a link to run the calibration in EstimatoR.

## Messages have a fixed shape

Every hand-off is a small JSON object that R validates, the way `agent_validate()` works today. That is what makes "reports to" something that can be checked instead of free text. It also suits a work endpoint that cannot call tools.

```
route    { level, error_sources[], specialists[], reason }
brief    { specialist, task, scope, max_calls }
evidence { passage_ids[], formula_ids[], code_ids[] }
draft    { claims[ { text, kind: sourced | calculated | judgement,
                     source_ids[], measure, confidence } ], open_doubts[] }
review   { verdict: pass | revise | unknown, issues[ { claim, problem } ] }
answer   { text, route_line, sources[], disagreements[] }
```

Field names are a sketch. The idea that matters is the `kind` on each claim: it tells the checks which test to apply.

## The checks

In order of cost. The first five are R code and cost no model calls.

| Check | What it catches | Cost | State today |
|---|---|---|---|
| Every cited id exists in the store | Invented sources | Free | `check_answer()` does this |
| The quoted words appear in the cited passage | Misattributed claims. One study found only about half of generated statements with citations were fully supported (Liu et al. 2023, in [research/07](research/07_agent_harness_evidence.md)) | Free | New. Answers cite `[S1]` and do not quote, so this means changing `answer.md`, a prompt you have tuned, and testing it again |
| Any R code in the answer parses, and runs in a sandbox | Broken code | Free | Parsing is checked. Running is new |
| Every number in the answer was in the evidence or came from a named calculation | Invented or miscalculated numbers | Free | `unknown_numbers()` exists in the shared `R/llm.R` and ExpeRt does not call it. It needs tightening first: it reads "4,721" as two numbers, and small common values nearly always pass |
| The claim stays inside the specialist's scope | A weighting specialist opining on question wording | Free | New |
| Faculty supervisor, different model | Missing assumptions, wrong estimand, overconfidence | 1 call | New |
| Cross-arm review by the chair | Contradictions between arms | 1 call | New |

One more gap between today and this table. `check_answer()` annotates an answer. It never blocks one or asks for a retry. Every check above is meant to be a gate, so the blocking and the single retry are new work.

A quote check has a limit of its own: it shows the words exist in the passage, not that they support the claim. The supervisor is there for the second part.

The supervisor may answer "unknown". An answer that says the library does not cover a topic is a correct answer.

A caution on the reviewer: a model reviewing its own family's writing tends to prefer it [contested; see research/07]. A different model helps. A rubric with yes or no items helps more than asking for an overall opinion.

## Academic rituals as controls

| In a department | In the harness | Exists today? |
|---|---|---|
| Syllabus and reading list | The specialist's skill file, every rule with source ids | Partly: `build/skills.R` |
| Qualifying exam | A test set the specialist must pass before it is switched on | Partly: `tests/gold.csv`, `advice.csv`, `plain.csv` |
| Advising | Faculty rubric review | No |
| Dissertation committee | Cross-arm review at Levels 2 and 3 | No |
| Lab notebook | A trace for every question: route, briefs, evidence, checks, calls, cost | Planned in your `agent_harness_plan.md` |
| Statistics consulting core | Registered R calculations with known-answer tests | No. svysegment has the seed functions |
| Ethics board | A privacy gate: no respondent records to a model, small cells suppressed | Partly: svysegment and inteRn patterns |
| Peer review and replication | A different model reviews. Code is re-run. A declared design must reproduce a published figure | No |
| Citation norms | Each claim marked Computed, Cited or Unverified | Partly: `check_answer()` |
| Hiring and tenure | Switch a specialist on only with a shelf, a skill and a passed test. Re-test when the model changes. Switch it off if it is not used or fails a re-test | No |
| Pre-registration | Every gate's measure and pass mark written down before the run | No |
| Office hours | The chat itself | Yes |

## Teams

"Postdocs specialise in one error source but collaborate on teams" becomes: the chair forms a team for each Level 2 or 3 question from the jobs it named. Some pairings will recur, and those can be named so their briefs are written once:

| Team | Members | Typical question |
|---|---|---|
| Weighting | R3, R4, R5 | Nonresponse adjustment, calibration, and the variance that results |
| Design | R1, R2, CH | Frame choice, allocation, cost |
| Questionnaire | M1, M2, M3 | Does this item measure the construct, in this mode |
| Integration | R1, D1, D2, R4 | Combining a probability sample with found data |
| Quality report | CH and all three faculty | A total survey error profile of a finished study |

Team members never talk to each other directly. Each writes to the faculty reviewer, who sees all drafts. That avoids the most common multi-agent failure, agents misreading each other's messages (MAST, in research/07).

## What a specialist is made of

Four files and one row in the roster. The agent and skill files follow the btw and Agent Skills layouts so they also work in an editor.

```
specialists/R4_weighting/
├── agent.md      role, description, model, tools
├── SKILL.md      generated from the store; every rule carries passage ids
├── scope.csv     facet,value rows that define the shelf
├── measures.R    the calculations it may request
└── exam.csv      questions, expected answers, rubric
```

```yaml
---
name: weighting_postdoc
title: Weighting and calibration
description: Base weights, nonresponse adjustment, raking, calibration,
  trimming, and their effect on variance.
client: anthropic/claude-sonnet-5-5
tools: [skills]
---
You cover adjustment error. Load the weighting skill before answering.
Return claims, each marked sourced, calculated or judgement.
```

The agent file format is the one btw reads, as described in [research/02](research/02_btw_commons.md). I have not run it.

## Who to hire first

| Order | Specialist | Why |
|---|---|---|
| 1 | Chair | Nothing routes without it. The plan step is where it goes: one call that plans and routes |
| 2 | R2 Sample design | Deepest shelf with the most formulas. Answers can be recomputed with PracTools and sampling |
| 3 | R5 Estimation and variance | Second deepest. This is what EstimatoR computes |
| 4 | R4 Weighting and calibration | Completes the path from design to estimate |
| Then | R3 Nonresponse, D3 Modelling | Deep shelves, natural team partners |
| Later | M2 Questionnaire design | Deep shelf but needs a rubric from you, and QuestionR already covers part of it |
| Hold | D2 Linkage, D5 Text and AI, small area estimation | Too thin. Stock first |

The case against this order: the representation arm is where the library is deepest and ExpeRt already does best, so the gain there may be the smallest, and your own interest lies in measurement and found data. I keep the order because the first hires are a test of the machinery, and a test needs answers that can be checked. It is your decision; see the README.

**The gate for each hire.** My first draft said "beat the default pipeline on its own exam". That cannot be shown: the pipeline already scored 39 of 40, and an exam of 50 questions can only detect a gap of about 18 points. The gate is now, on the specialist's own questions and with the pass marks written down first:

1. No loss of correct answers: at most one more wrong answer in 40.
2. Fewer unsupported claims per answer, by an amount you fix beforehand. Your last run averaged 2.3. With 40 questions answered by both systems, a true drop of about half a claim is the least that can be detected.
3. It abstains on questions its shelf cannot answer. These need writing: about ten per specialist.
4. No more than five model calls a question.

If it does not pass, the specialist adds cost without adding quality, and stays off.

The exam does not have to be written from nothing. Your 108 gold questions can be split by specialist, and most of them sit in the representation courses. What is new is the abstain questions, and versions of problem-set questions with the numbers changed so the exam is not a test of looking up an answer key.

Two warnings about the measure. The unsupported-claims count comes from a model judge of the same family as the answers, and its spread in your last run was oddly narrow (a variance of 0.82 on a mean of 2.28), which is what a judge that says "two or three" by habit would produce. Code fifteen answers yourself, blind, before leaning on it. And a test costs about 400 calls per specialist: 240 for its own answers and 160 for the default pipeline on the same questions. The same again after every model change.
