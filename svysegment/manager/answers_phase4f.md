# Manager's answers after Phase 4f, with Kevin's rulings of 2026-12-10

Phase 4f and the Start here fix (`aa7e68c`) are accepted. Do the following as **Phase 4g**.
Nothing here changes an estimate. No live model calls.

## Kevin's rulings

1. **How phone cases are assigned to interviewers will not be known.** The Methodology page's
   interviewer wording stays as it is: it already says the variation is mixed with differences
   between the cases each interviewer was given. Nothing to do.
2. **The Methodology card headings are placeholders in the template.** See item A.
3. **Drafted segment names are the model's, not Kevin's.** The manager's ruling on the language
   follows from that. See item B.
4. **The classification is set at work.** `APP_CLASSIFICATION` stays a setting and the report
   keeps printing it as now. Nothing to do.

## A. Card headings

- `method_ui()` takes the three card headings as arguments. Their defaults are the present
  headings, so a tool that passes none looks as it does today.
- In `template/`, the Methodology page passes placeholder headings and placeholder content, in
  the same style as the template's other placeholders, so a new tool has to write its own.
- svysegment passes "The sources of error it addresses" for the middle card; the other two
  keep their present headings.
- `svysegment/R/ui_shell.R` and `template/R/ui_shell.R` stay identical.
- Do not edit QuestionR, chaRt or SurvAI_Expert. If any of them has its own copy of
  `method_ui()`, say so in the report and leave it.

## B. The language of drafted names and descriptions

Where the model is told how to draft a segment name or description (the Names prompt and the
chat's `draft` reply), add one sentence: write the name and the description in English, and
quote an answer label exactly as it appears in the file when one is used. Half-translated
names such as "Economy Igual" are what this is meant to stop: a label is either quoted whole,
in quotation marks, or described in English, not mixed into the name. The analyst still accepts
or edits every draft.

This has not been seen by a model. Say so in the report; do not make a live call to check it.

## Also

`HANDOVER.md` sections 5 and 6 still describe the chat on the left with a fold button, six
setup tabs, and the OpenRouter test setting. Bring them into line with the app as it is now
(four pages, chat docked on the right, Sonnet 5.5 the only model). Do not rewrite the rest.

## Rules

As before: branch `phone-workspace`, no push, `R/engine.R` untouched, no `for` or `while`, no
new files other than the report, no new packages. Line total in svysegment's `app.R` and
`R/*.R` up by at most 6. Extend the smoke test only for what it can see (the heading
svysegment passes; the new sentence in the prompts). Smoke test passing, write
`manager/phase4g_report.md`, then stop.
