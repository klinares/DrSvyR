# Tools to build next on the harness

Revised 1 January 2027 on Kevin's direction: the tools are to help evaluate **survey quality and
design**. Applied sampling is handled elsewhere and is out of scope, so the sample size planner
is dropped (`planning/PLANNER_DESIGN.md` is kept only as a record). Nothing here is built.

The counts are passages in the library (`store/catalog/passages.csv`) tagged with that topic on
this date. They say how much written method a tool's skills could be drawn from, not how good it is.

## What exists

| Question an analyst asks | Tool today |
|---|---|
| Are these questions well written? | QuestionR |
| What does the method say, and what is the estimate? | Surv_ExpeRt |
| What does this battery measure; what types of respondent are there? | svymeasurement, svysegment |
| Can I trust this survey? Is this design sound? | none |

## Candidates, in the order I would build them

### 1. A survey quality review, from the survey's own documents

- **The gap.** An analyst handed a survey (their own, a vendor's, or a published one) has no
  structured way to say how far to trust it, or what to ask the vendor.
- **What it would do.** The analyst supplies the technical report, methods statement or design
  proposal. The tool reads it against a checklist organised by source of error: coverage,
  sampling (described, not designed), nonresponse, measurement, processing, and adjustment. For
  each it reports what the document states, with the page; what it does not state; and how much
  that matters for the analyst's purpose. It ends with the questions to put to whoever ran the
  survey. Two jobs, as QuestionR has: review a finished survey, or review a proposed design
  before fieldwork.
- **Library.** TSE framework 171, coverage 183, nonresponse bias 258, response rates 154, mode
  effects 160, interviewer effects 188, coding and editing 173.
- **Why first.** It is the direct answer to "evaluate quality and design". It reads documents
  only, so no respondent row is involved. It fits the harness as it stands: a postdoc reads, a
  faculty reviewer checks, skills hold the checklist, every finding cites a page. Surv_ExpeRt
  already reads technical reports, so that code exists.
- **Risk.** A model reading a report will fill gaps with what surveys usually do. The rule must
  be "not stated" unless a page says it, and that needs a test: reports with facts removed on
  purpose, scored on whether the gaps are found. Without that test the tool is an opinion.

### 2. Data quality indicators, from the file

- **The gap.** The documents say what was planned; the file shows what happened.
- **What it would do.** Computed on the machine, rows never sent to a model: item nonresponse by
  question, the same answer down a grid, very short interviews where timings exist, breakoffs,
  the spread of the weights and the precision they cost, and the weighted sample against
  benchmarks the analyst supplies. The assistant explains each indicator and what it cannot show.
- **Library.** Data quality 75, paradata 80, nonresponse bias 258, weighting 668.
- **Why second.** It pairs with candidate 1: one reads the claims, the other checks them against
  the data. Much of the file handling exists in Surv_ExpeRt.
- **Risk.** Indicators are easy to compute and easy to over-read. Thresholds for "bad" are mostly
  convention; the tool should show distributions and comparisons, not verdicts.

### 3. A nonresponse bias assessment

- **What it would do.** From the file plus frame or benchmark variables: response rates by
  group, respondents against the frame or a benchmark, and how much estimates move under
  alternative adjustments. It reports a range of plausible bias, not a single figure.
- **Library.** Nonresponse bias 258, nonresponse adjustment 201, response rates 154.
- **Risk.** Depends on auxiliary data many surveys do not have. Could be a section of candidate 2
  rather than a tool of its own.

### 4. A pretesting planner

- **What it would do.** For a questionnaire and a budget: which questions most need testing,
  which method suits each (cognitive interview, expert review, behaviour coding, a split test),
  how many interviews, and a probe list. It starts from QuestionR's flags.
- **Library.** Pretesting and cognitive interviewing 188, cognitive response process 252.
- **Risk.** Small. Might be better as a third job inside QuestionR than as a tool of its own.

### 5. A mode and comparability check

- **What it would do.** When a survey changes mode or mixes modes: which questions are most at
  risk of answering differently by mode, and what comparisons the data allow.
- **Library.** Mode effects 160, mixed-mode surveys 48.
- **Risk.** Separating a mode effect from who chose each mode needs a design most surveys lack;
  the tool would mostly say what cannot be concluded.

### Set aside

- **Sample size, allocation, selection, weighting construction.** Applied sampling; handled
  elsewhere.
- **A methods statement writer.** It documents a survey rather than evaluating one. Candidate 1
  run on one's own draft statement does most of what it would.
- **Coding open-ended answers with a model.** Sends respondents' words to a model; needs its own
  decision.
- **An item bank search.** Planned inside QuestionR once the database exists.

## A frank read

- Candidate 1 is the one I would build. It is also the one most likely to sound authoritative
  while being wrong, so its planted-omission test is part of the tool, not an extra.
- Candidates 1 and 2 could be one tool with two tabs. I would build 1 alone first: it needs no
  data file and its failure mode is different.
- None of the four existing tools has been measured at work. That argument for waiting has not
  changed.
