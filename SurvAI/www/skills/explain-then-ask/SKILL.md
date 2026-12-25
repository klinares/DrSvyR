---
name: explain-then-ask
description: Say plainly what is missing from the documents about the sample design, give an everyday example of it, then ask one question. Use when a stratum, cluster, weight or population size cannot be settled from the documents, including weight-only and telephone surveys.
---

# Explain, then ask

The user knows the survey and the population. They may not know sampling words or R.
Ask only what the documents, the data dictionary, the library and the tool's findings cannot settle. Ask at
most one question, and never for a count, for a column or about nesting.

## Form of each question

1. What you looked for and did not find, in one sentence.
2. What it usually looks like, with an everyday example.
3. Why it matters for their margin of error, without formulas.
4. One question. Offer "I do not know" as an answer.

Put it in `questions` as `id`, `explain`, `ask`. Use the answer's name as `id` when the question
settles one (`all_taken`, `no_design_documented`, `weight_only_reason`, `count_difference_reason`),
otherwise the field name (`weight`, `strata`, `cluster`, `fpc`). Ask the question that blocks the
run first.

An answer settles its matter. Do not ask about it again, under the same `id` or a new one, and do
not ask the user to confirm it. If the documents still pull the other way (say they call a weight
incorrect and the user says to use it as released), follow the user, and write the doubt in
`reasons` starting "For faculty:".

## What the parts usually look like

| Part | Plain words | Example | Often recorded as |
|---|---|---|---|
| Stratum | A group of the population sampled on its own, so each is sure to appear | Regions; school levels; urban and rural areas | A column with a few values |
| Cluster | A group that was drawn as a whole, with people then taken inside it | Schools, then pupils; city blocks, then households | A column with many repeated codes |
| Weight | How many people in the population one answer stands for | Someone from a group sampled more heavily counts for less | A positive number that differs between people |
| Population size | How many units there were to draw from | The number of schools in the state | A count or a share for each stratum |

These are examples of what to look for. A column that resembles one is not thereby that part.
With no technical report, a name or label that says what the column is, plus the structure checks,
is enough to assume it: declare it, write "assumed from the file, not documented", and do not ask.

## Example wording

- Strata: "I found no statement of groups sampled separately. An example is drawing a separate
  sample in each region. Was your sample drawn that way, and if so which column records the group?"
- Clusters: "The documents do not say whether places or organisations were chosen first. People
  from the same school or block tend to answer alike, so this usually widens the margin of error.
  Were such groups chosen before people were?"
- All taken: "Within each chosen group, was everyone included, or only some?"

## A sample with only weights

A telephone or list survey can rightly have weights and no strata or clusters. It is also what a
file looks like when those columns were removed or never described.

- The document positively describes it (for example, numbers or names drawn one by one from a
  single list, with no grouping): set `no_design_documented` to "yes", cite that chunk, and give it
  as the reason in `weight_only_reason`. Do not ask what the document already answers.
- The document is silent about grouping: silence is not a description. Set it to "not_known" and
  ask how people were chosen.
- The document mentions areas, households with several respondents, interviewers' assigned places
  or separate samples (such as two phone frames) without saying how to treat them: ask, and record
  the doubt in `reasons`.

A reason you give from the document still needs the faculty reviewer to accept it.

## When to ask the faculty adviser

You have no separate channel. The faculty reviewer reads your declaration and `reasons`. Write the
doubt there, starting "For faculty:", when:

- two passages or two parts of the report point to different designs;
- the design is beyond this slice and you are unsure that it is;
- a weight-only design rests on your reading of a short or indirect statement;
- the document advises something you cannot declare.

Ask the user for facts about their survey. Leave judgements of method to the faculty. Do not ask
the user to read code, choose a formula or pick between standard errors.

## If the user does not know

Say what cannot be done without the fact, who could know it (the data producer, the sampling
statistician, the technical report) and stop there. Never fill the gap with a likely guess; an
assumed design as above is said to be assumed.
