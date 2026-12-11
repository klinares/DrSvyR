# svysegment: the queue

Kevin is no longer carrying messages between the worker and the manager. The manager reads this
folder directly and writes here.

## Order

1. `phase3_prompt.md` (the chat)
2. `phase4_prompt.md` (the report, Start here, hand-over notes)

Phase 2b is accepted as reported (8,049 lines, all tests passing).

## How to work through it

1. Before starting a phase, read every `answers_*.md` in this folder that is newer than your last
   report, and act on it first.
2. Do the phase. Write its report (`phase3_report.md`, `phase4_report.md`).
3. Go on to the next phase without waiting **only if** every test passes and your report has no
   question marked **BLOCKING**. Put ordinary questions in the report with the choice you made;
   the manager answers in `answers_phaseN.md` and you pick the answer up at step 1.
4. Mark a question **BLOCKING**, and stop, when going on would mean guessing at a method, at what
   a number means, or at anything that changes an estimate.
5. After Phase 4, stop.

Standing rules (DESIGN section 8) hold throughout: branch `phone-workspace`, no push,
`R/engine.R` untouched, no `for` or `while`, no new packages, no model sees a respondent record
or a standard error, R decides which groups differ.

## Added 2026-12-09, after the Phase 3 review

3. After Phase 4: read `answers_phase3.md` and `answers_phase4.md` (if present) and do what they
   ask as Phase 4b. Then stop.
4. Phase 4c: `answers_phase4.md`. Write `phase4c_report.md`.
5. Phase 4d: `phase4d_prompt.md` (a Sonnet setting and the chat's first live run). Go on to it
   without waiting only if Phase 4c passed every test and its report has nothing marked
   **BLOCKING**. Then stop.
6. Phase 4e: `answers_phase4d.md`. No live model calls. Then stop.
7. Phase 4f: `methodology_review.md`, section 4 and its rules (the Methodology page's text).
   Text only, no model calls. Write `phase4f_report.md`. Then stop.
8. Phase 4g: `answers_phase4f.md` (card headings as placeholders, the language of drafted
   names, HANDOVER brought up to date). No model calls. Write `phase4g_report.md`. Then stop.
