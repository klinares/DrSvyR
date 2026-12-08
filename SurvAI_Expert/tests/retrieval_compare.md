# Retrieval comparison, 2026-12-07 (test profile)

All 103 gold questions of `tests/gold.csv`, the question text alone, no search plan, through `search_library()` as the app calls it (at most 2 passages per document). Hit@k: the question's source document is among the first k passages. MRR: mean reciprocal rank over the first 50.

Embeddings: `openai/text-embedding-3-large`, 1536 dimensions. Fusion: reciprocal rank, constant 10, best 30 by keywords and 100 by vector per query (tuned on the tuning half).

## hit@5

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.816 | 0.728 | 0.845 | 0.757 |
| source: jpsm | 98 | 0.806 | 0.714 | 0.837 | 0.755 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 0.800 |
| type: code | 27 | 0.852 | 0.778 | 0.852 | 0.852 |
| type: concept | 41 | 0.854 | 0.902 | 0.951 | 0.927 |
| type: equation | 35 | 0.743 | 0.486 | 0.714 | 0.486 |
| tuning half | 51 | 0.824 | 0.725 | 0.843 | 0.706 |
| held-out half | 52 | 0.808 | 0.731 | 0.846 | 0.808 |

## hit@10

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.932 | 0.816 | 0.874 | 0.893 |
| source: jpsm | 98 | 0.929 | 0.806 | 0.867 | 0.888 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.926 | 0.778 | 0.852 | 0.963 |
| type: concept | 41 | 0.951 | 0.951 | 0.951 | 0.976 |
| type: equation | 35 | 0.914 | 0.686 | 0.800 | 0.743 |
| tuning half | 51 | 0.941 | 0.804 | 0.863 | 0.863 |
| held-out half | 52 | 0.923 | 0.827 | 0.885 | 0.923 |

## MRR

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.710 | 0.593 | 0.679 | 0.595 |
| source: jpsm | 98 | 0.702 | 0.590 | 0.675 | 0.589 |
| source: practools | 5 | 0.867 | 0.650 | 0.750 | 0.700 |
| type: code | 27 | 0.731 | 0.639 | 0.752 | 0.641 |
| type: concept | 41 | 0.751 | 0.810 | 0.835 | 0.761 |
| type: equation | 35 | 0.644 | 0.303 | 0.440 | 0.364 |
| tuning half | 51 | 0.704 | 0.600 | 0.673 | 0.601 |
| held-out half | 52 | 0.715 | 0.586 | 0.685 | 0.589 |

## Pass rule

Hybrid + rerank must beat keyword search on hit@5 and MRR, overall and on formula (equation) questions, and no question type may fall by more than 1 point.

| check | a | d | ok |
| --- | --- | --- | --- |
| all hit5 beats keyword | 0.816 | 0.757 | NO |
| all mrr beats keyword | 0.710 | 0.595 | NO |
| type: equation hit5 beats keyword | 0.743 | 0.486 | NO |
| type: equation mrr beats keyword | 0.644 | 0.364 | NO |
| type: code hit5 does not fall more than 1 point | 0.852 | 0.852 | yes |
| type: code hit10 does not fall more than 1 point | 0.926 | 0.963 | yes |
| type: code mrr does not fall more than 1 point | 0.731 | 0.641 | NO |
| type: concept hit5 does not fall more than 1 point | 0.854 | 0.927 | yes |
| type: concept hit10 does not fall more than 1 point | 0.951 | 0.976 | yes |
| type: concept mrr does not fall more than 1 point | 0.751 | 0.761 | yes |
| type: equation hit5 does not fall more than 1 point | 0.743 | 0.486 | NO |
| type: equation hit10 does not fall more than 1 point | 0.914 | 0.743 | NO |
| type: equation mrr does not fall more than 1 point | 0.644 | 0.364 | NO |

**Did not pass.**

Against keyword search, 11 question(s) gained a place in the first 5 and 17 lost it.

Rerank: 103 calls to `google/gemma-4-26b-a4b-it`, 0 kept the search order (reply unusable or call failed); search cost about $0.041.
