# Retrieval comparison, 2026-12-07

All 103 gold questions of `tests/gold.csv`, the question text alone, no search plan. Hit@k: the question's source document is among the first k passages. MRR: mean reciprocal rank over the first 50.

Embeddings: `openai/text-embedding-3-large`, 1536 dimensions. Fusion: reciprocal rank, constant 10, best 30 by keywords and 100 by vector, chosen on the tuning half (51 questions) from 80 settings.

## hit@5

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.806 | 0.728 | 0.845 | 0.835 |
| source: jpsm | 98 | 0.796 | 0.714 | 0.837 | 0.827 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.852 | 0.778 | 0.852 | 0.889 |
| type: concept | 41 | 0.854 | 0.902 | 0.951 | 0.951 |
| type: equation | 35 | 0.714 | 0.486 | 0.714 | 0.657 |
| tuning half | 51 | 0.824 | 0.725 | 0.843 | 0.843 |
| held-out half | 52 | 0.788 | 0.731 | 0.846 | 0.827 |

## hit@10

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.913 | 0.796 | 0.864 | 0.913 |
| source: jpsm | 98 | 0.908 | 0.786 | 0.857 | 0.908 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.926 | 0.778 | 0.852 | 0.963 |
| type: concept | 41 | 0.951 | 0.951 | 0.951 | 0.976 |
| type: equation | 35 | 0.857 | 0.629 | 0.771 | 0.800 |
| tuning half | 51 | 0.922 | 0.784 | 0.863 | 0.902 |
| held-out half | 52 | 0.904 | 0.808 | 0.865 | 0.923 |

## MRR

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.708 | 0.588 | 0.676 | 0.695 |
| source: jpsm | 98 | 0.700 | 0.585 | 0.673 | 0.684 |
| source: practools | 5 | 0.867 | 0.650 | 0.740 | 0.900 |
| type: code | 27 | 0.730 | 0.636 | 0.750 | 0.818 |
| type: concept | 41 | 0.750 | 0.808 | 0.833 | 0.850 |
| type: equation | 35 | 0.642 | 0.294 | 0.435 | 0.418 |
| tuning half | 51 | 0.703 | 0.595 | 0.671 | 0.702 |
| held-out half | 52 | 0.713 | 0.582 | 0.682 | 0.687 |

## Pass rule

Hybrid + rerank must beat keyword search on hit@5 and MRR, overall and on formula (equation) questions, and no question type may fall by more than 1 point.

| check | a | d | ok |
| --- | --- | --- | --- |
| all hit5 beats keyword | 0.806 | 0.835 | yes |
| all mrr beats keyword | 0.708 | 0.695 | NO |
| type: equation hit5 beats keyword | 0.714 | 0.657 | NO |
| type: equation mrr beats keyword | 0.642 | 0.418 | NO |
| type: code hit5 does not fall more than 1 point | 0.852 | 0.889 | yes |
| type: code hit10 does not fall more than 1 point | 0.926 | 0.963 | yes |
| type: code mrr does not fall more than 1 point | 0.730 | 0.818 | yes |
| type: concept hit5 does not fall more than 1 point | 0.854 | 0.951 | yes |
| type: concept hit10 does not fall more than 1 point | 0.951 | 0.976 | yes |
| type: concept mrr does not fall more than 1 point | 0.750 | 0.850 | yes |
| type: equation hit5 does not fall more than 1 point | 0.714 | 0.657 | NO |
| type: equation hit10 does not fall more than 1 point | 0.857 | 0.800 | NO |
| type: equation mrr does not fall more than 1 point | 0.642 | 0.418 | NO |

**Did not pass.**

Against keyword search, 12 question(s) gained a place in the first 5 and 9 lost it.

Rerank: 103 calls to `claude-sonnet-5-5`, 0 kept the search order (reply unusable or call failed), about $2.59.

## Note on the formula questions (written by hand, 2026-12-07)

The pass rule failed on formula questions, so nothing here is shipped. What was seen:

- A question counts as found only when its own source document is among the results. For 31 of
  the 35 formula questions that document is a student assignment (the other 4: the textbook).
- 7 formula questions left the first 5 and 5 entered it. In all 7, the first three passages after
  reranking were lecture slides, lecture notes, study guides, class code or the textbook on the
  topic asked about, ranked above the assignment. Example: "What is the formula used to calculate
  a weighted mean?" returned the course slides on survey weighted estimates; only a homework counts.
- This is a reading of headings and document names, not a measurement: whether those passages give
  better answers has not been tested.
- The fusion values were tuned on the tuning half (constant 10, 30 keyword and 100 vector
  candidates, against 60, 50 and 50 at the start). Nothing else was tuned.
- `tests/eval.R answers` and `tests/eval.R advice` were not run with the new pipeline.
