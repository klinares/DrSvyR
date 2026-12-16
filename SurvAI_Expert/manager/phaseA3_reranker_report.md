# Phase A3, part 1: which model reranks

Date: 2026-12-15. Branch `survai-memory-store`. Paid run on OpenRouter, $2.28, test profile. Kevin chose this
part only; agent mode has not been evaluated.

## Result

**Neither Gemma 4 model holds up against Sonnet 5.5 as reranker, by the rule set before the run.** Both put
the right document in the first 10 as often as Sonnet does, but lower within them.

**In the app the difference is small.** The adviser is given the first 10 passages in the default mode and 6 per
search in agent mode. Questions, of 84, whose document was among them:

| | no rerank | Sonnet 5.5 | Gemma 4 31B | Gemma 4 26B |
|---|---|---|---|---|
| first 10 (default mode) | 79 | 80 | 80 | 80 |
| first 6 (as in agent mode) | 72 | 78 | 76 | 77 |

Recommendation: Sonnet 5.5 is the better reranker, but Gemma 4 is good enough to start with at work in the default
mode, with no change to the code. Decide for agent mode when its answers are evaluated.

| model | hit1 | hit5 | hit10 | mrr | replies used | median s | $ per 100 | holds up |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| no rerank | 0.607 | 0.833 | 0.940 | 0.721 |  |  |  |  |
| anthropic/claude-sonnet-5.5 | 0.631 | 0.917 | 0.952 | 0.746 | 99% | 0.9 | 2.48 | reference |
| google/gemma-4-31b-it | 0.560 | 0.869 | 0.952 | 0.699 | 99% | 1.2 | 0.17 | NO |
| google/gemma-4-26b-a4b-it | 0.571 | 0.869 | 0.952 | 0.706 | 98% | 0.9 | 0.07 | NO |

## Reading it

- Holding up meant at most 0.02 below Sonnet on hit@5, hit@10 and MRR, at least 98% of replies usable, and a
  higher MRR than no rerank. Both Gemma models fail on hit@5 and MRR; 26B also just misses on replies (82 of 84).
- For Gemma 4 31B the MRR difference is clear of zero (-0.089 to -0.008). For 26B it is not (-0.086 to 0.006).
- The hit@5 differences are 4 and 5 questions lost, 0 and 1 gained: small enough to be chance.
- Both Gemma models improve hit@5 over no rerank and lower the MRR slightly.
- Equation questions are where Gemma loses most: hit@5 0.733 against 0.833.
- Four replies of 252 could not be used. The three whose text was saved held a list, then second thoughts or a
  corrected list. The app then keeps the search order.

## Limits

- 84 of the 103 questions, stopped by the $2.30 limit. All but the first three, from the trial, were drawn at random.
- It measures where one known document lands, not the quality of the answer.
- The weight of the rerank (`RERANK_WEIGHT`) was tuned earlier with another model.
- The Gemma 4 at work may be another size or version. JSON was asked for in the prompt, as the work profile does.

## Costs

A Sonnet prompt had about 1.9 characters per token, not the 3 assumed in the first estimate. Comparing the two modes
(100 questions, 40 answered in each) is now estimated at about $20 with Sonnet as reranker and $13 with Gemma.

## To repeat or finish

`SURVAI_PROFILE=test Rscript --no-init-file tests/eval.R rerankers` goes on from `tests/reranker_compare.csv`.
The 19 questions left cost about $0.55, and need `RERANKERS_MAX_USD` raised.

## Open

In the app one role, `worker`, does both the plan and the rerank. Sonnet as reranker with Gemma 4 as planner needs a role
of its own for the rerank, a small change that has not been made.
