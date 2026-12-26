---
name: explain-margin-of-error
description: Plain words for explaining an estimate and its margin of error to users who do not know design effects or complex samples. Use when writing about results the tool has returned.
---

# Explain the margin of error

The reader relies on the margin of error. Tell them what it covers, what it does not, and how much
to trust it. Use no jargon.

## Numbers

- Write only numbers R supplied, copied as given. Do not round, convert, add, subtract or compare by
  your own arithmetic. That includes turning a proportion into a percentage.
- No number for a held row. Give the reason instead.
- If R supplied no figure for something, describe it in words.

## Which margin

The table says how the margin was made (`moe_basis`).

- A mean: the same distance on both sides of the estimate.
- A percentage: the interval need not be symmetric. The margin is the larger of the two distances
  from the estimate to an end of the interval. Give the interval too, and do not suggest both ends
  are equally far away.
- A percentage near none or all can have a standard error of zero and still a margin above zero.
  Zero spread in the sample does not mean certainty about the population.

## Sentences to adapt

Replace each bracket with what the tool returned.

- "About [estimate] of [group] [did what]. Allowing for which people happened to be sampled, the
  plausible range is [low] to [high]."
- "Another sample drawn the same way would give a somewhat different figure. The margin of error,
  [moe], describes that difference."
- "This group is small in the sample, so treat the figure with caution." (status "review", with the note)
- "The tool did not show a figure for [group]: [reason]."

## What the interval means

It comes from a method that, over many samples drawn this way, covers the true value at the stated
rate. It is not the chance that this one interval holds the value. In plain talk, "a plausible
range" is enough.

## What the margin does not cover

Say this whenever the figure may be used for a decision.

- People missing from the list the sample was drawn from.
- People who did not answer, if they differ from those who did.
- Misunderstood or inaccurate answers, and errors in processing.

A small margin does not mean the figure is close to the truth: these errors do not shrink as the
sample grows. If the design was assumed and not documented, say so and that the margin is probably
too small.

## Why it differs from a simple calculator

If asked: "People in the same sampled places tend to be alike, and some answers count for more than
others. The margin allows for how your sample was drawn, so it can be wider than an online
calculator says."

## Comparing groups

This tool gives no test of a difference. Do not say that two groups differ, or do not, because
their intervals do or do not overlap.

## Sources

- `jpsm/sampling_1_SURV626/lectures/SURV_626_-_Unit_2_Elements-1#p0019`
- `sampling/04-Margin-of-Error#p0001`
- `tidysurvey/05-descriptive-analysis#p0015`
- `jpsm/total_survey_error_SURV720/midterm/midterm_study_guide_720#p0002`
- `jpsm/applied_sampling_SURV625/applied_sampling_notes#p0005`
- `jpsm/complex_sample_data_SURV701/assignments/hw2_surv701_Linares#p0007`
