# Retrieval comparison, 2026-12-08 (test profile)

All 103 gold questions of `tests/gold.csv`, the question text alone, no search plan, through `search_library()` as the app calls it (at most 2 passages per document). Hit@k: the question's source document is among the first k passages. MRR: mean reciprocal rank over the first 50.

Embeddings: `openai/text-embedding-3-large`, 1536 dimensions. Fusion: reciprocal rank, constant 10, best 30 by keywords (weight 6) and 100 by vector (weight 1) per query; the rerank's order fused with that order at weight 0.5 (tuned on the tuning half).

## hit@5

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.816 | 0.728 | 0.835 | 0.883 |
| source: jpsm | 98 | 0.806 | 0.714 | 0.827 | 0.878 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.852 | 0.778 | 0.889 | 0.889 |
| type: concept | 41 | 0.854 | 0.902 | 0.902 | 0.927 |
| type: equation | 35 | 0.743 | 0.486 | 0.714 | 0.829 |
| tuning half | 51 | 0.824 | 0.725 | 0.863 | 0.922 |
| held-out half | 52 | 0.808 | 0.731 | 0.808 | 0.846 |

## hit@10

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.932 | 0.816 | 0.932 | 0.961 |
| source: jpsm | 98 | 0.929 | 0.806 | 0.929 | 0.959 |
| source: practools | 5 | 1.000 | 1.000 | 1.000 | 1.000 |
| type: code | 27 | 0.926 | 0.778 | 0.926 | 0.963 |
| type: concept | 41 | 0.951 | 0.951 | 0.951 | 0.976 |
| type: equation | 35 | 0.914 | 0.686 | 0.914 | 0.943 |
| tuning half | 51 | 0.941 | 0.804 | 0.941 | 0.980 |
| held-out half | 52 | 0.923 | 0.827 | 0.923 | 0.942 |

## MRR

| group | n | a. keyword | b. vector | c. hybrid | d. hybrid + rerank |
| --- | --- | --- | --- | --- | --- |
| all | 103 | 0.710 | 0.593 | 0.723 | 0.786 |
| source: jpsm | 98 | 0.702 | 0.590 | 0.715 | 0.775 |
| source: practools | 5 | 0.867 | 0.650 | 0.867 | 1.000 |
| type: code | 27 | 0.731 | 0.639 | 0.737 | 0.810 |
| type: concept | 41 | 0.751 | 0.810 | 0.780 | 0.894 |
| type: equation | 35 | 0.644 | 0.303 | 0.644 | 0.641 |
| tuning half | 51 | 0.704 | 0.600 | 0.709 | 0.772 |
| held-out half | 52 | 0.715 | 0.586 | 0.736 | 0.800 |

## Pass rule

Hybrid + rerank must beat keyword search on hit@5 and MRR, overall and on formula (equation) questions, and no question type may fall by more than 1 point.

| check | a | d | ok |
| --- | --- | --- | --- |
| all hit5 beats keyword | 0.816 | 0.883 | yes |
| all mrr beats keyword | 0.710 | 0.786 | yes |
| type: equation hit5 beats keyword | 0.743 | 0.829 | yes |
| type: equation mrr beats keyword | 0.644 | 0.641 | NO |
| type: code hit5 does not fall more than 1 point | 0.852 | 0.889 | yes |
| type: code hit10 does not fall more than 1 point | 0.926 | 0.963 | yes |
| type: code mrr does not fall more than 1 point | 0.731 | 0.810 | yes |
| type: concept hit5 does not fall more than 1 point | 0.854 | 0.927 | yes |
| type: concept hit10 does not fall more than 1 point | 0.951 | 0.976 | yes |
| type: concept mrr does not fall more than 1 point | 0.751 | 0.894 | yes |
| type: equation hit5 does not fall more than 1 point | 0.743 | 0.829 | yes |
| type: equation hit10 does not fall more than 1 point | 0.914 | 0.943 | yes |
| type: equation mrr does not fall more than 1 point | 0.644 | 0.641 | yes |

**Did not pass.**

Against keyword search, 10 question(s) gained a place in the first 5 and 3 lost it.

Rerank: 103 calls to `qwen/qwen4-35b-a3b`, 0 kept the search order (reply unusable or call failed); search cost about $0.080.
