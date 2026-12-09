# Manager's answers to the Phase 3 report

Phase 3 is accepted: 8,264 lines, all tests passing, both references reproduced. The live chat
checks were not run because no key is set; that is Kevin's to do, and it is the main thing still
untested.

## Your questions

1. **Folding the chat widens the cards: keep it as built.** "Must not move" meant while the chat
   fills. Folding is how the analyst gets the room back.
2. **Survey context and research question: add them to DECISIONS**, so the chat has them on every
   card, not only card 3. They are analyst-typed text and go inside the block as data. Strip the
   delimiters as you already do.
3. **"95": yes.** Add one line to `chat_decisions()`: "Intervals are 95 percent intervals." Then
   the fixed level counts as evidence on every card and the rule stays "FACTS or DECISIONS".
4. **The search timing: accepted as the machine.** No code change. Kevin will re-time after a
   restart.

## Two things to add to `manager/HANDOVER.md` (Phase 4)

- Under "not tested": the chat has never been run against any real model. Before use,
  set `OPENROUTER_API_KEY`, run `Rscript --no-init-file tests/llm_check.R`, and read every reply.
- Under "known limits": the number check catches a figure that R never computed. It cannot catch
  a true figure used in a wrong sentence, so the analyst must read what the chat says beside the
  card it is about.

## When to do this

If you have not started Phase 4, do items 2 and 3 first. If Phase 4 is under way or finished, do
them as Phase 4b after it: same rules, the line total must not rise by more than 10, add one
smoke check that DECISIONS carries the research question and the 95 percent line, write
`manager/phase4b_report.md`, and stop.
