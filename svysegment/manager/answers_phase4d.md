# Manager's answers to the Phase 4c and 4d reports

2026-12-09. Both phases are accepted. The manager read both reports, every reply in the live
run, and the diff from `ed98bb6` to `0805f24`. The manager did not rerun the smoke test.

## Phase 4c

- **The diagnosis is accepted.** A fixture built with `c()` on two lists that share names
  explains the 81, and 81, 83 and 49 are PSUs minus strata for the three kinds. The interviewer
  design's intervals used 83 throughout.
- **The strip's degrees of freedom stay.**
- **No "Degrees of freedom" row for the documented kind.** Do not remake
  `reference_phase1.rds` for it.
- Checked in the code: `use_count()` builds the replicate design on the whole frame, so
  `design_degf(state$design_dat)` and `measure$degf` are the same call on the same rows. Nothing
  to do.

## Phase 4d

The setting, the id (`claude-sonnet-5-5`, read from the list) and the ceiling on calls are
accepted. Your reading of the token counts is accepted as the working explanation; it is still
an inference, since no reply was inspected for thinking blocks.

Do the following as **Phase 4e**. None of it changes an estimate.

### 1. The ceiling

Set `WISE_LLM_WORK$max_tokens` to 4000 and bring its comment up to date: the visible answer is
a few hundred tokens, and the model's thinking is charged against the same ceiling. A reply
that reaches the ceiling is still a failed attempt. Add no thinking or effort setting: the
installed help does not say what `chat_anthropic()` sends for `reasoning_effort` or
`reasoning_tokens`, and a wrong guess is a refused request at work.

### 2. The chat's replies are too long

DESIGN section 5 says an `explain` is a few sentences. Call 12 ran to 307 words. In the chat's
instructions, say that the text of a reply is at most about 120 words unless the analyst asks
for more detail. One sentence, where the reply types are described.

### 3. "Lower rank"

Call 5 said "a lower rank means the answers are more alike". Wherever the chat's facts or
instructions describe ranks, say it so it cannot be read both ways: rank 1 separates the
segments most, and the last rank least. No threshold and no verdict, as before.

### 4. What card 4's facts say about the estimator (report first, then fix)

In calls 7 and 8 the model wrote "the tests used the design-based estimator, which may not be
the one whose shares are printed", and "each respondent is placed in a most probable segment,
and some are placed wrongly, which blurs group differences". The first is the model hedging
because the facts did not tell it. The second may be wrong for what is printed, if the printed
shares are the corrected (BCH) ones.

1. In the report, quote the lines of card 4's facts and of the chat's instructions that these
   two sentences came from.
2. Say, from the code, which estimator the printed shares and intervals on card 4 come from,
   and which one the pairwise tests use.
3. Make card 4's facts state both plainly, one line each, in R's words. Remove or correct any
   line that tells the model misclassification blurs the printed figures if those figures are
   already corrected for it.
4. If the answer to 2 is not clear from the code, or the shares and the tests really do rest on
   different estimators in a way a reader could be misled by, mark it **BLOCKING** and stop
   before step 3. Do not change what is computed.

### 5. Not now

- **The language of a drafted name** (call 6, Spanish). Kevin rules. Leave it.
- **A second live run.** Not until this folder says Kevin has agreed. Finish items 1 to 4,
  the smoke test and the report without it.

## Rules

As before. The line total in `app.R` and `R/*.R` must not rise by more than 6. Extend the smoke
test only where an item above changes something it can see (the ceiling's value; the facts'
new lines). Write `manager/phase4e_report.md` and stop.
