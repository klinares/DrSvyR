# Which model reranks, 2026-12-15

84 of 103 gold questions, the question text alone, through the app's hybrid search. Each model ranked the same 40 passages. Hit@k and MRR as in `retrieval_compare.md`.

| model | hit1 | hit5 | hit10 | mrr | replies used | median s | $ per 100 | holds up |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| no rerank | 0.607 | 0.833 | 0.940 | 0.721 |  |  |  |  |
| anthropic/claude-sonnet-5.5 | 0.631 | 0.917 | 0.952 | 0.746 | 99% | 0.9 | 2.48 | reference |
| google/gemma-4-31b-it | 0.560 | 0.869 | 0.952 | 0.699 | 99% | 1.2 | 0.17 | NO |
| google/gemma-4-26b-a4b-it | 0.571 | 0.869 | 0.952 | 0.706 | 98% | 0.9 | 0.07 | NO |

Holds up (set before the run): hit@5, hit@10 and MRR at most 0.02 below `anthropic/claude-sonnet-5.5`, at least 98% of replies usable, and a higher MRR than no rerank.

## Against `anthropic/claude-sonnet-5.5`, the same questions

MRR difference with a 95% bootstrap interval.

| model | gained top 5 | lost top 5 | MRR difference |
| --- | --- | --- | --- |
| no rerank | 0 | 7 | -0.025 (-0.073 to 0.021) |
| google/gemma-4-31b-it | 0 | 4 | -0.047 (-0.089 to -0.008) |
| google/gemma-4-26b-a4b-it | 1 | 5 | -0.040 (-0.086 to 0.006) |

## By question type: hit@5 / MRR

| type | n | no rerank | anthropic/claude-sonnet-5.5 | google/gemma-4-31b-it | google/gemma-4-26b-a4b-it |
| --- | --- | --- | --- | --- | --- |
| code | 18 | 0.889 / 0.787 | 0.944 / 0.840 | 0.944 / 0.747 | 0.944 / 0.804 |
| concept | 36 | 0.917 / 0.777 | 0.972 / 0.844 | 0.944 / 0.858 | 0.944 / 0.839 |
| equation | 30 | 0.700 / 0.614 | 0.833 / 0.571 | 0.733 / 0.478 | 0.733 / 0.488 |

252 model calls, about $2.28 from token counts at list prices; a random part of the questions, stopped at the spending limit.
