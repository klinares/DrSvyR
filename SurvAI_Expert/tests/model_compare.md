# Models for agent mode, 2026-12-19

Each model ran the whole question alone (the plan, the manager's searches, the rerank and the answer) on 24 gold questions, each asked in the course's words and in plain words (tests/plain.csv): 336 runs, all of them live, $10.30 in all with the judge.
Correct is Sonnet 5.5's grade against a passage of the question's source document (tests/eval.R's judge). Source found: that document among what was gathered (a passage, a formula from it, or an R example from it).

| Model | Correct, course words | Correct, plain words | Partly correct | Incorrect | Right where the baseline was wrong / wrong where it was right | Source found | Valid citations | Answered as advice | Failed | Median seconds | Searches | USD a question |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Claude Sonnet 5.5 (baseline) | 92% | 100% | 4% | 0 | baseline | 65% | 100% | 5 | 0 | 22 | 1.9 | 0.0849 |
| Claude Haiku 5.5 | 96% | 92% | 6% | 0 | 2 / 3 | 65% | 100% | 10 | 0 | 24 | 2.3 | 0.0056 |
| Gemma 4 31B | 88% | 62% | 23% | 1 | 1 / 11 | 60% | 100% | 11 | 0 | 18 | 1.8 | 0.0050 |
| Gemma 4 26B-A4B (mixture of experts) | 79% | 42% | 38% | 1 | 1 / 18 | 67% | 100% | 16 | 0 | 9 | 1.8 | 0.0013 |
| Gemma 4 12B (local, 4-bit) | 83% | 50% | 33% | 0 | 1 / 15 | 62% | 100% | 14 | 0 | 86 | 1.5 | 0.0000 |
| Gemma 4 E4B (local, 4-bit) | 67% | 25% | 50% | 2 | 1 / 25 | 58% | 100% | 22 | 0 | 23 | 1.7 | 0.0000 |
| Gemma 4 E2B (local, 4-bit) | 62% | 17% | 46% | 7 | 0 / 27 | 60% | 100% | 24 | 0 | 13 | 1.9 | 0.0000 |

## How far to trust this

- 24 questions per wording: a difference of one question is 4 points, and differences under about 15 points between two models may be chance.
- The judge is Sonnet 5.5, the baseline, which may favour answers written like its own.
- Local models ran 4-bit in Ollama on a laptop GPU (RTX 4070, 8 GB) with a context of 32,768 tokens; their seconds are this machine's, and the hosted Gemmas ran on OpenRouter's providers.
- Not tested: the advice cases (tests/advice.csv), the chat's short replies, and the default (non-agent) search.
