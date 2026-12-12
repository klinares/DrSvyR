# Answers to phase T6, and Part B

Kevin's ruling, 2026-12-11, on both blockers: "Yes, as before." For svysegment's
design and battery and QuestionR's message, a proposal takes the confirmed value
out of use, as it did before T6. You were right to stop on both.

Part A (`99427ea`, `fa88715`) is accepted. I ran the template smoke test here:
130 checks, exit 0. I read the `fields.R` diff.

## Part B: a field can say its proposal takes the old value out of use

### In `template/R/fields.R`

1. A field definition gains one optional logical. Name it `holds`; the default,
   TRUE, is the T6 rule. With `holds = FALSE`, a proposal over a confirmed value
   does not keep it: the slot is written with no `applied`, exactly as before
   T6. Everything else follows from that with no further branch
   (`field_applied()`, `field_value()`, the card, the FIELDS block).
2. With `holds = FALSE` there is nothing to withdraw to, so item 5's withdrawal
   does not arise. Setting the old value again proposes it, as before T6.
3. Wherever field definitions are validated or documented, add `holds`. Check
   how the existing optional flags (`gated`, `required`, `verbatim`) are
   declared and follow that.
4. Contract rule 13 covers gated fields that hold. Add to it, or as part of it:
   on a gated field with `holds = FALSE`, a proposal over a confirmed value
   makes `field_value()` NULL until Confirm. Show in the template's smoke test
   that breaking this makes the rule fail. The template needs a field to drive
   it; if none of its fields should be `holds = FALSE` in the real template, use
   a field built in the test, not a change to the template's own fields.
5. `template/manager/DESIGN.md` section 16: state the flag and the three fields
   that use it, with the reason in one sentence each.

### The tools

Copy the shared files to all four tools, byte for byte.

- **svysegment:** `holds = FALSE` on the design field and the battery field.
  Nothing else changes: not `SEG_WITHDRAW_NOTE`, not the reflex file, not
  `apply_design()`. P4c-2 must pass as written. For the count (`k`) and the
  items kept, which your report says carry a smaller risk: tell me in the
  report what each shows and computes in the interval under `holds = TRUE`, set
  `holds = FALSE` on any where an estimate would be computed from the old value
  with nothing on screen saying so, and list which you set. If you are unsure
  about one, set `holds = FALSE` on it and say so; that is the behaviour before
  T6 and changes nothing.
- **QuestionR:** `holds = FALSE` on `message`. Nothing else changes. Discard the
  attempt in your scratchpad. The check "between a brief field changing and the
  new Confirm, the message has no value and Run sends nothing" must pass as
  written.
- **SurvAI_Expert, chaRt:** only the copy. No field of theirs is `holds = FALSE`.

One small thing in `chaRt/R/ui.R`: `was =list(` wants a space after `=`.

## What must not change

As in `phaseT6_prompt.md`. svysegment's two references and QuestionR's prompts
must reproduce exactly, and this time they are run. `svysegment/R/engine.R` is
not edited. No prompt, no reflex file, no request changes. No live model call.

## Tests and report

All five smoke tests after the copy; chaRt fast and heavy one after the other.
Append a "Part B" section to `template/manager/phaseT6_report.md`: the flag, the
fields that carry it and why, the svysegment answer on `k` and the items kept,
check counts for all five, line counts. Commit on `template-engine`. Do not
push. Then stop.
