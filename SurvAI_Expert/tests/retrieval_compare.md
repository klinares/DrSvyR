# Retrieval comparison, 2026-12-07 (test profile)

All 103 gold questions of `tests/gold.csv`, the question text alone, no search plan, through `search_library()` as the app calls it (at most 2 passages per document). Hit@k: the question's source document is among the first k passages. MRR: mean reciprocal rank over the first 50.

Embeddings: `openai/text-embedding-3-large`, 1536 dimensions. Fusion: reciprocal rank, constant 10, best 30 by keywords (weight 4) and 100 by vector (weight 1) per query; the rerank's order fused with that order at weight 0.5 (tuned on the tuning half).

## hit@5

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.816 | 0.728 | 0.835 | 0.845 |
| source: jpsm | 98 | 0.806 | 0.714 | 0.827 | 0.837 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.852 | 0.778 | 0.852 | 0.889 |
| type: concept | 41 | 0.854 | 0.902 | 0.902 | 0.902 |
| type: equation | 35 | 0.743 | 0.486 | 0.743 | 0.743 |
| tuning half | 51 | 0.824 | 0.725 | 0.863 | 0.863 |
| held-out half | 52 | 0.808 | 0.731 | 0.808 | 0.827 |

## hit@10

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.932 | 0.816 | 0.922 | 0.942 |
| source: jpsm | 98 | 0.929 | 0.806 | 0.918 | 0.939 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.926 | 0.778 | 0.926 | 0.963 |
| type: concept | 41 | 0.951 | 0.951 | 0.951 | 0.976 |
| type: equation | 35 | 0.914 | 0.686 | 0.886 | 0.886 |
| tuning half | 51 | 0.941 | 0.804 | 0.922 | 0.961 |
| held-out half | 52 | 0.923 | 0.827 | 0.923 | 0.923 |

## MRR

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.710 | 0.593 | 0.713 | 0.702 |
| source: jpsm | 98 | 0.702 | 0.590 | 0.705 | 0.700 |
| source: practools | 5 | 0.867 | 0.650 | 0.867 | 0.750 |
| type: code | 27 | 0.731 | 0.639 | 0.739 | 0.771 |
| type: concept | 41 | 0.751 | 0.810 | 0.795 | 0.850 |
| type: equation | 35 | 0.644 | 0.303 | 0.597 | 0.477 |
| tuning half | 51 | 0.704 | 0.600 | 0.699 | 0.662 |
| held-out half | 52 | 0.715 | 0.586 | 0.727 | 0.742 |

## Pass rule

Hybrid + rerank must beat keyword search on hit@5 and MRR, overall and on formula (equation) questions, and no question type may fall by more than 1 point.

| check | a | d | ok |
| --- | --- | --- | --- |
| all hit5 beats keyword | 0.816 | 0.845 | yes |
| all mrr beats keyword | 0.710 | 0.702 | NO |
| type: equation hit5 beats keyword | 0.743 | 0.743 | NO |
| type: equation mrr beats keyword | 0.644 | 0.477 | NO |
| type: code hit5 does not fall more than 1 point | 0.852 | 0.889 | yes |
| type: code hit10 does not fall more than 1 point | 0.926 | 0.963 | yes |
| type: code mrr does not fall more than 1 point | 0.731 | 0.771 | yes |
| type: concept hit5 does not fall more than 1 point | 0.854 | 0.902 | yes |
| type: concept hit10 does not fall more than 1 point | 0.951 | 0.976 | yes |
| type: concept mrr does not fall more than 1 point | 0.751 | 0.850 | yes |
| type: equation hit5 does not fall more than 1 point | 0.743 | 0.743 | yes |
| type: equation hit10 does not fall more than 1 point | 0.914 | 0.886 | NO |
| type: equation mrr does not fall more than 1 point | 0.644 | 0.477 | NO |

**Did not pass.**

Against keyword search, 9 question(s) gained a place in the first 5 and 6 lost it.

Rerank: 103 calls to `google/gemma-4-26b-a4b-it`, 0 kept the search order (reply unusable or call failed); search cost about $0.041.
