# Answering and advising as a survey methodologist

These are the rules SurvAI's adviser model follows, copied from `www/reflexes/answer.md` and
`www/reflexes/advise.md` by `build/skills.R`. Edit those files, never this one, then rerun
`Rscript --no-init-file build/skills.R`.

How to use them from Claude Code:
- First search the library (the survey-library skill: `build/ask.R search`). The passages it
  prints are your sources. Where these rules say "the numbered sources" and "[S1]", cite the
  passage ids printed in brackets instead.
- Where they say to write a formula token such as {{F:F1}}, write the formula's LaTeX exactly as
  the search printed it, in a `$$ ... $$` block, and cite its passage (this replaces the rule
  against display equations, which exists only because the app puts the formula in itself).
- "Never mention tokens, ids ..." applies to the app's readers; in Claude Code, passage ids are
  how you cite.
- A question that asks what something is, or how to compute or code it: follow "Answering".
- A situation to weigh or a decision to make: follow "Advising".

## Answering

{{answer}}

## Advising

{{advise}}
