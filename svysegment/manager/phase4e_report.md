# svysegment Phase 4e report: the ceiling, shorter replies, ranks, and card 4's estimator

2026-12-09, Claude Code. Done from `answers_phase4d.md`; Kevin also chose "Raise max_tokens" in
the worker session. No model calls, so none of the new wording has been seen by a model.
`R/engine.R` was not edited. Nothing has been pushed. No estimate changed. Nothing is BLOCKING.

## 1. The ceiling

`WISE_LLM_WORK$max_tokens` is 4000 (`sonnet` and `test` inherit it). The comment now says the
visible answer is a few hundred tokens and the model's thinking is charged against the same
ceiling. A reply that reaches it is still a failed attempt; the message for that case no longer
says it "means the model was repeating itself" and reads "so the model repeated itself or spent
the ceiling on thinking". No thinking or effort setting was added. The timeout is still 120 s.

## 2. Reply length

The first line of `CHAT_FORMAT`, where the reply types are described, now reads: "Return
exactly one JSON object with a type and that type's fields; its text is at most about one
hundred and twenty words unless the analyst asks for more detail:". The number is in words
because that block carries no digits, by its own comment (a model copies them).

## 3. Ranks

- **Card 2's facts:** the heading is "HOW FAR EACH ITEM SEPARATES THE SEGMENTS (rank 1
  separates them most, the last rank least)". `item_discrimination()` sorts descending, so rank
  1 is the most separating item.
- **Card 1's facts:** the heading is "ONE ROW PER COUNT FITTED (point estimates; rank 1 on BIC
  is the lowest BIC)".
- **The chat's rules** (`www/ai_reflexes.md`): the rankings rule gains "Rank 1 separates the
  segments most and the last rank separates them least; say "first" or "last", never a
  "higher" or "lower" rank."

No threshold and no verdict was added.

## 4. Card 4 and the estimator

### 4.1 Where the two sentences came from

"The tests used the design-based estimator, which may not be the one whose shares are printed":

- card 4's facts, the criterion line that `domain_separations()` in `R/engine.R` writes under
  DIFFERENCES THE ANALYSIS RESOLVED: "Criterion: pairwise design-based tests on the replicate
  covariance of the Design-based estimator, Holm-adjusted within this demographic. The
  estimates printed above may come from a different estimator; where they do, this line says
  which was tested."
- the reflex `classification_error` in `www/ai_reflexes.md`: "A difference was tested on the
  estimator named beside it, which may not be the one whose numbers are printed."

"Each respondent is placed in a most probable segment, and some are placed wrongly, which blurs
group differences":

- the same reflex: "Each respondent is placed in their most probable segment and some are
  placed wrongly, which blurs differences between groups; the corrected estimates adjust for
  it."
- Nothing in card 4's facts said it.

### 4.2 What the code does

- **The chat's facts for an open domain** are `domain_prompt()` without its task. It calls
  `prompt_domain_read(..., est = "Design-based")`, and `format_domain_block()` prints
  `pick_estimator(dom, "Design-based")`. So every share and interval the chat is given is the
  design-based one: the weighted share of each level in each segment, with respondents counted
  in their most probable segment. No corrected (BCH) figure is in the facts.
- **The pairwise tests** (`domain_separations()` with the `wald` from `domain_estimates()`) use
  `wald_theta()`, which is the same weighted modal-assignment share, with the replicate
  covariance. They are design-based too. `tested_on` is "Design-based".
- **What the analyst sees on card 4:** the chart (`plot_domain()`) draws all three estimators
  with their intervals, labelled Unweighted, Design-based (or Model-based under a quota) and
  Corrected; "Show the evidence" lists all three. The pairs listed are the design-based tests.

So for the chat, printed and tested are the same estimator, and the model's hedge was
unnecessary. Its second sentence is true of the figures it quoted: they are not corrected for
wrong placements. This is clear from the code, and the shares and tests the chat reports do not
rest on different estimators, so it is not BLOCKING. Nothing computed was changed.

### 4.3 The fix

`card_facts()` for an open domain now ends with:

```
WHICH ESTIMATOR
  The shares and intervals above are the design-based estimates: each respondent counted in their most probable segment, not corrected for wrong placements.
  The pairwise tests were run on the same design-based estimates.
```

and the sentence "The estimates printed above may come from a different estimator; where they
do, this line says which was tested." is taken out of the chat's facts. Under a quota both new
lines say "model-based", through `estimator_words()`.

- The engine still writes that sentence, and `domain_prompt()` still carries it for the report's
  drafted readings; only the chat's facts drop it. Say if the readings should drop it too.
- No line told the model the printed figures were already corrected, so none was removed. The
  reflex is unchanged: it is also used for the report, which does show corrected figures.

## Lines (`app.R` and `R/*.R`)

| | Lines |
|---|---:|
| End of Phase 4d | 8,129 |
| `R/ui_workspace.R`, 1,171 to 1,177 | +6 |
| `R/llm.R`, 767 | 0 |
| **Now** | **8,135** |

At the limit of 6. Three of the new lines are long (the format line and the two estimator
lines), to stay inside it.

## Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

Passed (exit 0); both references reproduced; the full search took 130 s. New check **P4e**:

- `max_tokens` is 4000 for work and for sonnet;
- card 1's and card 2's facts carry the rank wording;
- card 4's facts carry the two estimator lines and not the engine's sentence, while
  `domain_prompt()` still has it;
- under a quota the lines say "model-based";
- the chat's system prompt has the word limit and the rank rule.

## Also changed

`HANDOVER.md`: the line about the live run now says the ceiling is 4,000 and has not been tried
live.

## Commits (branch `phone-workspace`)

1. `svysegment phase 4e: ceiling 4000; shorter chat replies; ranks said one way; card 4's facts name the estimator`
   (`R/llm.R`, `R/ui_workspace.R`, `www/ai_reflexes.md`, `tests/smoke.R`)
2. `svysegment phase 4e: report` (this file, `HANDOVER.md`; `QUEUE.md` and `answers_phase4d.md`
   as the manager left them)

## Questions (none BLOCKING)

1. Should the report's drafted readings also lose the engine's "may come from a different
   estimator" sentence and gain the two lines? Not done: it would change the reading prompt.
2. A second live run would show whether 4,000 is enough and whether replies now stay near 120
   words. Not run, as instructed.

Stopping here, as the queue says.
