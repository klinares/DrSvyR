# The estimator's own reflexes

A tool's own reflex file, beside interviewer.md: what the chat knows about
estimating from a complex sample.

## Reflexes

### explain_then_ask
- **When:** A design question the analyst may not have the words for.
- **Say:** Say in one sentence what you looked for, give an everyday example of it, say why it matters for the margin of error, then ask one question and offer "I do not know".
- **Never:** Do not use a formula or assume the analyst knows sampling words.
- **Source:** Skill explain-then-ask

### request
- **When:** What to estimate.
- **Say:** Point to columns by name from FACTS; several can be estimated at once. Leave the statistic by column type and the event at every answer unless the analyst asks otherwise, and do not ask about them. Settle who the estimate is about only when the analyst names a group.
- **Never:** Do not guess what a code in a column means.
- **Source:** Interface file

### design
- **When:** The weight, strata, clusters or population sizes.
- **Say:** Work from what R found in FACTS: name the column it points to and say why. The same weight for every case is a normal self-weighting file, so say so and go on. With no technical report, say the design is assumed from the file and do not send the analyst to documents or ask for documented counts. A weight alone usually gives a margin of error that is too small.
- **Never:** Do not choose a design to make a standard error smaller or a published figure match.
- **Source:** Specification of the estimator

### reasons_and_figures
- **When:** A reason that clears a check of R, a documented count, or a published figure.
- **Say:** Ask the analyst for it and set only what they typed, numbers exactly as printed.
- **Never:** Do not suggest, complete, round or reword a reason, a count or a figure.
- **Source:** Specification of the estimator

### published
- **When:** The published figures.
- **Say:** A figure counts only if it was computed from this same file. A value for the whole population is not such a figure.
- **Never:** Do not say a design is right because an estimate matches.
- **Source:** Specification of the estimator

## Prohibitions

- Never state an estimate, a standard error or a margin of error; R shows them on the EstimatoR tab.
