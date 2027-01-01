# Tools an analyst could use across the life of a survey

Written 1 January 2027, at Kevin's request, as options to choose from. Nothing here is built or
decided. The counts are passages in the library (`store/catalog/passages.csv`) tagged with that
stage or topic on this date; they say how much written method a tool's skills could be drawn from,
not how good it is.

**1 January 2027:** Kevin was asked whether to start candidate 1, the planner, and said not now.
Its design is kept in `planning/PLANNER_DESIGN.md`.

## What exists, by stage

| Stage | Tool today |
|---|---|
| Questionnaire design | QuestionR |
| Estimation and variance; advice on any topic | Surv_ExpeRt |
| Analysis: respondent types; what a battery measures | svysegment, svymeasurement |
| Charts for a report | chaRt (its own repository) |
| Sample design, fieldwork, processing, weighting, documentation | none |

## Candidates, in the order I would build them

### 1. A sample size and allocation planner

- **The gap.** Before fieldwork an analyst must say how many interviews are needed for a stated
  margin of error, and how to spread them over strata. It is usually done in a spreadsheet, with
  the design effect guessed or left out.
- **What it would do.** The analyst gives the estimate that matters, the precision wanted, the
  strata and their sizes, the expected response rate and a design effect (or the last survey's
  technical report, from which the tool proposes one). The tool computes the sample size, the
  allocation (proportional, Neyman, or with a floor per stratum), the sample to release, and the
  margin of error each subgroup would get.
- **Library.** Sample size determination 303, sample allocation 183, design effect 186, PPS
  sampling 209; 864 passages on sample design in all.
- **Why first.** Every number is a formula, so the tool computes all of it and the model only
  proposes inputs. It needs no respondent file. It is the smallest tool here and fits the engine
  as it stands.
- **Risk.** Inputs are guesses (variance, response rate); the tool must show how the answer moves
  when they change, or it gives false comfort.

### 2. A weighting tool

- **The gap.** Weights are built by hand or by a contractor, and the analyst rarely sees what each
  step did to them.
- **What it would do.** From base weights to final weights in approved steps: nonresponse
  adjustment by class, raking or calibration to population totals the analyst supplies, and
  trimming. After each step it shows the spread of the weights, the loss of precision from
  weighting, and how far the weighted sample is from each target.
- **Library.** Weighting 668, nonresponse adjustment 201, nonresponse bias 258.
- **Why second.** It is the step that most often goes wrong quietly, and Surv_ExpeRt already reads
  a design and a weight column, so much of the file handling exists.
- **Risk.** It reads respondent rows on the machine. The rule that rows never go to a model must
  hold as it does in Surv_ExpeRt. Targets from the wrong year or the wrong population give neat,
  wrong weights; the tool cannot check that.

### 3. A methods statement writer

- **The gap.** Each release needs a methods note: who was sampled and how, the mode, dates,
  response rate, weighting, margin of error, and the limits. It is written late and from memory.
- **What it would do.** Collect those facts in fields (many are already fields in the other
  tools), check that none is missing against a disclosure checklist, and draft the note for the
  analyst to edit. Every number in it is one the analyst typed or another tool computed.
- **Library.** Reporting 543.
- **Why third.** Cheap to build on the engine, and it makes the other tools' outputs end in
  something an office must produce anyway.
- **Risk.** Low. The main one is a fluent note that hides a missing fact; the checklist is what
  prevents that.

### 4. A fieldwork monitor

- **The gap.** Problems in the field (an interviewer with odd patterns, a stratum falling behind,
  respondents racing through) are found after the data are final.
- **What it would do.** From the file so far: outcome rates by stratum and over time, indicators by
  interviewer, and signs of poor answering such as the same answer down a grid or very short
  interviews. It flags; a supervisor decides.
- **Library.** Data collection 798, interviewer effects 188, nonresponse bias 258.
- **Risk.** It depends on process data (call records, timings) that differ by office and vendor,
  so it is the hardest to make general. A flag on a named interviewer is a personnel matter and
  needs care in how it is shown.

### 5. A file and codebook checker

- **The gap.** A delivered data file does not always match the questionnaire: a skip not followed,
  a value outside its range, labels that do not match the question.
- **What it would do.** Read the questionnaire's routing and the file's labels, and list where the
  file breaks them. Counts only; it shows no respondent's answers.
- **Library.** Processing 677, coding and editing 173.
- **Risk.** Needs the routing in a form it can read, which today is a document, not data.

### Considered and set aside for now

- **Coding open-ended answers with a model.** Useful, but the answers are respondents' own words,
  so they would be sent to a model. That breaks the rule the suite is built on. It would need its
  own decision from Kevin, and probably a model running inside the office.
- **Translation and comparability across languages.** QuestionR says plainly it does not do this.
  I have not checked how much the library holds on it, so it is not proposed.
- **An item bank search.** Already planned as a tool inside QuestionR, once the database exists.

## A frank read

- The case against starting any of these now: four tools exist and none has been measured at
  work. QuestionR's reviewer has one test on an older version. A fifth tool adds surface before
  the first four are trusted.
- If one is started, the planner (1) is the one I would pick: it is deterministic, small, needs
  no data file, and sits at the start of the survey where the suite has nothing.
- The library counts are a rough guide. A passage tagged "weighting" may be a slide title. Before
  a tool is built, its skills should be drafted from the library and the thin spots named, as was
  done for `response-scales`.
