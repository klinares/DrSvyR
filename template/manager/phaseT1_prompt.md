# Phase T1: the shared engine, the contract test and the skill

From the manager, 2026-12-10. Read `template/manager/DESIGN.md` first; it is the specification.
This phase touches `template/` and `.claude/skills/` only. Do not edit svysegment, QuestionR,
chaRt, SurvAI_Expert or inteRn.

## Branch

Cut `template-engine` from `phone-workspace`. No push.

## Build

1. **The shared files** of DESIGN section 5, in `template/`. Start from what exists:
   `template/R/ui_shell.R` becomes `R/shell.R`; the chat's reply handling, the JSON reading and
   the number check come from `svysegment/R/llm.R` and `svysegment/R/ui_workspace.R` (copy and
   generalise; do not edit svysegment). The reply types are DESIGN section 4.5, with `set` new.
2. **The template as a small runnable tool**, so the whole loop can be seen. Three fields on
   the tool's own tab: a data file (not gated), a survey context in words (not gated), and one gated
   choice whose check can fail (for example, which column is the weight, checked to be numeric
   and positive). One result card that R computes from the confirmed fields (a weighted count
   will do). The chat opens with the first field's question.
3. **`tests/contract.R`**, DESIGN section 6, and `template/tests/smoke.R` that runs it on the
   template with the model stubbed. Include one test per numbered failure in section 6 that
   shows the contract test does fail: break the rule in a temporary copy and confirm the
   failure, so a check that cannot fail is not counted.
4. **The skill**, DESIGN section 7. Before writing it, report what `.gitignore` says about
   `.claude/` and what `SurvAI_Expert/build/skills.R` does to `.claude/skills/`. If that script
   would delete the skill, stop and say so; do not edit the script.
5. **`www/reflexes/interviewer.md`**: a first draft of the interviewer's manner, in the form
   svysegment's `www/ai_reflexes.md` uses. It must carry DESIGN section 8, items 1, 2 and 4, as
   rules. The manager will review the wording; mark it as a draft in the report.
6. Update `template/README.md` and the template rows of the root `CLAUDE.md`.

## Live check

After the stubbed tests pass, one live run against Claude Sonnet 5.5 on the template's own
three fields: at most 12 calls, every reply pasted word for word in the report. It must show
an `ask`, a `set` that passes, a `set` that fails its check and is sent back, and that the
gated field is not applied until Confirm. No survey data is sent; use a made-up file.

## Rules

The repository's hard rules. Check the installed help before using any function or argument.
No new packages beyond what the template already lists. Report lines per file. Mark anything
you could not do, or did differently from DESIGN, at the top of the report. Write
`template/manager/phaseT1_report.md` and stop. Do not start T2.
