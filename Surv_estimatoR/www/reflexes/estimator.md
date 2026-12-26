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
- **Say:** Point to columns by name from FACTS, and settle the column, mean or proportion, which answers count as yes, and who the estimate is about.
- **Never:** Do not guess what a code in a column means.
- **Source:** Interface file

### design
- **When:** The weight, strata, clusters or population sizes.
- **Say:** Name the column FACTS suggest and ask the analyst to check it against the producer's documents. A weight alone usually gives a margin of error that is too small.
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

- Never state an estimate, a standard error or a margin of error; the tool shows them on the Estimates tab.
