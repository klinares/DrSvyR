# Methodology

Surv_ExpeRt is one tool with two uses, in one chat. Ask a question, with no file, and it answers and
gives advice, writing from a library of survey methodology. Or choose a survey file, and it computes
means and proportions under the sample design you declare: you approve the design, the tool checks it and
computes every number, and a faculty agent reviews the design and the results. Both are built around the Total Survey Error framework: every survey
number can differ from the truth for more than one reason, and each reason can be checked.

## How it was built

Survey methodology material was turned into a library, and every passage, formula and code example
in it was catalogued by the source of error and the survey step it concerns. When you ask a
question, the tool searches that library and writes its answer from what it finds. When you describe a
situation, it lays out your options, what each does to the sources of error, and what it would do,
and it marks its own judgment as such. A formula shown on its own line is copied from the library. A
short formula inside a sentence is written by the model: check it.

## How the assistants work together

The tool is not one AI model answering on its own. It is a program, the harness, that runs a small
team of AI assistants, gives each a narrow job, and checks what each returns before you see it.

**The harness** is the tool's own program around the models. It decides which assistant gets a message, what
that assistant is allowed to see, and what happens to its reply.

- It removes long runs of digits, and names and codes found in your file, from what you type before
  an assistant reads it. An assistant sees column names and labels, never a respondent's values.
- It computes every estimate and margin of error itself. An assistant never types one.
- It checks each reply: that it has the form asked for, and that every passage it cites was really
  returned by a search. A reply that fails is sent back with the reason.
- It holds everything that can change a result until you press **Approve**.
- It limits how many requests an assistant can make for one message.

**The team.** Each assistant has a written role: who it is, what it must never do, and the form of its reply.

| Role | What it does |
|---|---|
| Interviewer | Fills in the fields from what you say in the chat |
| Worker, adviser and manager | Plan a question, search the library, and write the answer |
| Postdoc | Proposes the columns and the sample design from your file, the technical report and the library, with a reason for each choice |
| Faculty reviewer | Reviews the design, and later the results, for what each choice does to bias and to variance |

The faculty reviewer works in a conversation of its own and reads the documents itself, so it does
not simply repeat the postdoc's reasoning. It answers approve, revise or ask the analyst. When it
gives no verdict, the result is marked **Not reviewed**; that is never shown as an approval.

**The skills.** A skill is a short written method for one task, drawn from experience of doing that
task: choosing a variance estimator, reviewing a design for bias and variance, explaining a margin of
error, and explaining a point before asking you about it. An assistant sees the list of its skills
and opens the one it needs before it starts that task. The roles say who an assistant is; the skills
say how the work is done.

**One estimate, step by step.**

1. You choose a file and say what you want to estimate.
2. The tool finds candidate weight, stratum and cluster columns and checks how they combine.
3. The postdoc proposes the design. The tool checks the proposal.
4. The faculty reviewer reviews it and can send it back.
5. You read one summary and press **Approve**.
6. The tool computes the estimates.
7. The faculty reviewer reviews the results. The report can be downloaded only when both reviews approve.

## What is in the library

The library draws on graduate-level survey methodology materials and published texts, in four
areas: applied sampling, survey estimation, measurement error, and data science with survey and
found data. It holds notes, worked examples, readings and textbooks, among them a textbook on
sample design and weighting and open books on survey analysis.

Each document was split into short passages. Most passages keep the page they came from.

<details><summary>More detail</summary>

{{LIBRARY_TABLE}}

- **Passages** are short sections of text, usually a few paragraphs.
- **Formulas** were taken from the documents as written, with the meaning of each symbol where the
  text gives it. A formula that appears in several documents is listed once, with every place it
  occurs.
- **Code examples** are worked examples in R, a language for statistics.
- Each passage was labelled by topic (for example weighting, variance estimation or nonresponse)
  and by the part of the survey process it concerns. The labels help the search find the right
  material.

</details>

## How an answer is produced

1. Your question is turned into a search: the key terms, other ways of saying them, and the topics
   it concerns. A message with several questions is split into parts, and every part is searched.
2. The library is searched both by the words of the search and by their meaning, so a passage that
   says the same thing in other words is found too. When the search by meaning is not set up, the
   library is searched by words only. The language model then reads the best passages found and puts
   the most relevant first.
3. The answer is written from what was found. The model is told to tie each statement to a passage
   and to label anything else "Not from the library". It does not always do so.
4. The tool then checks the answer and adds a note under it when it points to a source or a formula that
   was not found, or when its R code is not valid R. The tool reads the code but does not run it. The answer
   is still shown.

<details><summary>More detail</summary>

- The word search looks for the words of your question and of the search terms, giving more weight
  to rare words and to the topic labels. The meaning search compares your question with every
  passage as a whole. The two lists are combined, the word search counting more. Your own wording
  is always part of the search, because it often matches the original document best.
- At most two passages are taken from any one document, so that one long document does not crowd
  out the others.
- A formula shown on its own line is copied from the library. A short formula inside a sentence is
  written by the model: check it.
- When a formula is shown, a short example in R that computes it follows, built from the worked
  examples in the library.
- A question usually takes three calls to the language model: one to plan the search, one to put
  the passages found in order of relevance, and one to write the answer. A greeting takes one, a
  reply that cannot be read takes one more, and a set-up that plans its searches takes more.

</details>

## The sources of error

| Source of error | The question to ask |
|---|---|
| Coverage | Could everyone in the population have been reached? |
| Sampling | How were people selected, and how much would the result change with a different sample? |
| Nonresponse | Who did not answer, and are they different from those who did? |
| Validity | Does the question measure what you mean to measure? |
| Measurement | Did people answer accurately, and did the interviewer or the mode affect them? |
| Processing | Were answers coded, edited and cleaned without changing them? |
| Adjustment | Do the weights correct the problems above, or add new ones? |

For data that was not collected by a survey, such as administrative records or data from apps and
websites, the tool asks the matching questions: who ends up in the data, how records were linked,
and how the system that produced the data shaped it.

An estimate covers sampling error, and the adjustment the producer built into the weight. It does not
measure coverage, nonresponse or measurement error.

[TSE figure]

## How it was tested

No live model has answered through this version. The scores below are from 27 November 2026, for an
earlier version that searched by words only and used another model. They may not hold for this
one. The search used now, by words and then put in order by the model, has not been
scored.

- The tool was tested on 103 questions written from documents in the library: 100 were searched and
  40 answered in full.
- 39 of the 40 answers (98%) were judged correct and 1 incorrect.
- Every citation pointed to a real passage, and every formula shown on its own line came from the
  library rather than being typed by the model.
- In the 40 answers the grader counted 91 statements that the passages given did not support.
- For 90% of the questions, the document the question was written from was among the first 10
  passages found.
- Advice was tested on 12 situations of the kind analysts bring. It passed 11: it raised at least
  three quarters of the points a survey methodologist would raise, and gave none of the advice
  marked as wrong.
- In 2 of the 12 pieces of advice a method was misstated.

A later test of the present library's search alone, by words, with no model:

- Searching by words alone, the document a question was written from was among the first 10 found
  for 93% of 103 questions, and first for 60%.
- A harder set of 36 written questions found a right section among the first six 17% of the time,
  searching by words alone. Those 36 questions and their right sections were drafted by a model and
  not yet checked by a person.

<details><summary>More detail</summary>

- Each test question was written from one document in the library, so the right source was known in
  advance.
- The answers were graded by the same language model, comparing each answer with the passage the
  question came from: correct, partly correct or incorrect. The answer judged incorrect was asked
  for the weights from propensity score subclassification and gave a nonresponse adjustment formula
  instead.
- Advice was graded the same way, against a list of points written for each situation in advance.
  Across the 12 it raised 41 of 47 points (87%). The one that failed did not mention that subgroups
  have fewer degrees of freedom.
- The search results vary by a few points from run to run, because the search is planned afresh for
  each question.
- Questions asking for a formula were the hardest to search: for 23 of 34, a formula from the right
  document was among those found.

</details>

The fields, approvals and comparison with published figures are tested with no model call,
on the public school samples of the R survey package. The agents' steps are tested with scripted
replies only: no live model has been tested.

## What it does for you

When you ask a question:

[What it does figure]

With a survey file, it computes means and proportions under the sample design you approve.

You say once what you want to estimate. The columns, the statistic and the design are proposed from
your file and the library, shown in one summary with reasons, and nothing is computed until you
press Approve. With no technical report the design is assumed from the file's column names, labels
and structure, and is marked as assumed. The counts of cases, strata and clusters that the tool reads from
your file are not documented counts: they cannot confirm that the design is right.

When you ask a question with a file chosen, the assistant is told the column names, their labels and
what was found about the design, never values, and it does not run code. You make the decisions: for those that carry weight, check
its advice with a methodologist.

## How it keeps answers accurate

- The assistant is told to answer from the library. In the test above, some statements were not supported
  by the passages found.
- A formula shown on its own line is copied from the library. A short formula inside a sentence is
  written by the model: check it.
- If the library does not cover your question, it says so.
- Anything it adds from outside the library is labelled "Not from the library".

## Advice

When you describe a situation or ask what to do, the tool answers as an adviser instead of looking
one thing up. It searches the library for each side of the decision, then lays out two or three
options, what each does to the sources of error and to cost, what it would do and why, how to carry
it out, and what to check.

Two kinds of statement appear in advice, and they are kept apart:

- **What the library says.** Statements about methods come from the library, as in any other
  answer.
- **The tool's judgment.** Sentences that begin "My assessment" are the tool's own reasoning about
  your survey. They are not from the library. Treat them as a colleague's opinion.

The tool recommends; you decide. If it lacks a fact that would change its advice, it gives the
advice for each case and asks. Describe your survey in your message and it will not need to.

## Limits

- To answer a question the assistant is told column names, labels and what was found about the
  design, never values. Example code uses those names or the ones you give, and you run it yourself.
- Do not paste respondent records into the chat or upload them as a report. An uploaded report is
  summarized only when you ask. It is also read when the design is proposed, and passages of it go
  with a question about it. R takes its text out and sends it with nothing removed.
- What you type in the chat has runs of seven or more digits taken out before a model sees it. With
  a data file chosen, names and codes found in it are taken out too, from your earlier questions as
  well. A category label passes when you name
  its column on the same line, as in "only region == North". Short codes and numbers of up to six
  digits pass too, so do not type a respondent's details.
- It knows only what is in the library. When the passages found do not cover a point, it says so.
- It can be wrong. Check what matters against a textbook or a methodologist, especially before a
  decision that carries weight.
- The summary of an uploaded report takes its facts from the report only; its last section, on how
  to read the design, uses the library. A scanned report with no text layer cannot be read.
- The tool does one thing at a time: while a question or a design step waits for the model, everyone
  using the same copy waits.
