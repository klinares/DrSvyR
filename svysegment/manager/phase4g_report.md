# svysegment Phase 4g report: card headings, drafted names in English, HANDOVER

2026-12-10, Claude Code. Done from `answers_phase4f.md`. No estimate changes, no live model calls,
`R/engine.R` untouched, no new files but this report, no new packages. QuestionR, chaRt and
SurvAI_Expert not edited. Branch `phone-workspace`, not pushed.

## A. Card headings

- `method_ui()` takes `what_heading`, `addresses_heading` and `tested_heading`, after `more`.
  Their defaults are the present headings, so a tool that passes none looks as before.
- `template/R/ui_pages.R`: the Methodology page passes placeholder headings ("Heading: what the
  tool is", "Heading: the source or sources of error it addresses", "Heading: how it was tested")
  beside its existing placeholder content, in the same style. Checked by loading the template
  with `shiny::shinyAppDir()`: the three placeholders are the card headings.
  `template/README.md` says the headings are arguments (one sentence).
- svysegment passes `addresses_heading = "The sources of error it addresses"`; the other two
  keep their headings. The comment above `method_page()` says "sources".
- `svysegment/R/ui_shell.R` and `template/R/ui_shell.R` are identical (`cmp`).
- **Other copies.** QuestionR, chaRt and SurvAI_Expert each hold their own copy of
  `R/ui_shell.R`, with the old `method_ui()` (headings written in). Left as they are. They are
  no longer identical to the template's copy; nothing breaks, since none of them passes a
  heading. chaRt's Methodology page is its own `mod_method_ui()` and does not use
  `method_ui()`. Copying the new `ui_shell.R` into the three would be one step when they are
  next worked on.

## B. Drafted names and descriptions in English

One sentence, the same in both places:

> Write the name and the description in English; where an answer label is used, quote it whole,
> in quotation marks, exactly as it appears in the file, or describe it in English, never mixing
> part of a label into the name.

- **The Names prompt:** the prompt itself is built in `R/engine.R`
  (`prompt_segment_label()`), which is not edited. Its system prompt is the AI reflexes, so the
  sentence was added to the `segment_names` reflex in `www/ai_reflexes.md` (its "Say" line).
  That reaches every Names call and the collision call, and the chat, since all of them send
  `ai_reflexes_prompt()`.
- **The chat's `draft` reply:** added to the `draft` line of `CHAT_FORMAT` in `R/llm.R`, on the
  same line.
- The sentence has no digits, so the number check is not affected.
- **This has not been seen by a model.** No live call was made.

## HANDOVER.md, sections 5 and 6

- Section 5: the model paragraph now says Sonnet 5.5 is the only model and `SVYSEGMENT_LLM` may
  be unset, `work` or `sonnet`; it adds the `llm_check.R` run of 2026-12-10 (11 calls, all
  checks passed first time) and drops `test`. "The review step with a strong model" and "The
  page in a browser after Phase 3" (the fold button, `testServer` only) are replaced: design A
  was driven in a browser on 2026-12-10 with Sonnet 5.5 (Setup, all four cards, the chat on the
  right, the review window); the report file was not downloaded and design B was not driven.
  The Phase 4g sentence is listed as not seen by a model.
- Section 6: a short paragraph on the four pages and the chat on the right; step A1 is the key
  box and its status line (no OpenRouter); the setup steps read "Setup, 1. Project" and
  "Setup, 2. Design"; "the chat on the right" in A7.
- The rest was not rewritten.

## Lines

`app.R` and `R/*.R`: up 2 (limit 6): `ui_shell.R` +1, `ui_help.R` +1, `llm.R` 0.

## Tests

`tests/smoke.R`: passes (exit 0; P4g printed; full search 200 s). New block P4g: the Methodology page shows "The sources of error
it addresses" and the other two headings; the sentence is in `ai_reflexes_prompt()`,
`chat_system_prompt()` and `CHAT_FORMAT`.

## For the manager

1. **HANDOVER section 4** still ends "`test` points the app at OpenRouter; `sonnet` keeps the
   work settings and uses Claude Sonnet 5.5". `test` no longer exists (`bb6b356`). Not changed:
   the brief named sections 5 and 6 only.
2. **The same claim as Phase 4f's, in one more place:** the tagline in `app.R`, line 140
   ("with intervals built from how the survey was collected"), shown in the bar on every page.
   `phase4_report.md` judged it true for every design kind; after the Methodology review it
   reads like the sentence 4f replaced. Not changed: not in this brief.

## Commits

1. `svysegment, template: Methodology card headings are arguments; the template passes placeholders`
2. `svysegment: drafted names and descriptions in English, answer labels quoted whole`
3. `svysegment: HANDOVER sections 5 and 6 match the app`
4. `svysegment phase 4g: report`

Added after acceptance: the tagline in `app.R` now says "with intervals built from the design the file records" (the phrase was nowhere else), and HANDOVER section 4 no longer mentions `test`.
Nothing else changed; the smoke test passes. Not pushed.
