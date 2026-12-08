# Retrieval comparison

All 103 gold questions of `tests/gold.csv`, the question text alone, no search plan. Hit@k: the
question's source document is among the first k passages. MRR: mean reciprocal rank.

## Step 0: baseline (keyword search), the numbers to beat

| group | n | hit@5 | hit@10 | MRR |
| --- | --- | --- | --- | --- |
| all | 103 | 0.806 | 0.913 | 0.708 |
| source: jpsm | 98 | 0.796 | 0.908 | 0.700 |
| source: practools | 5 | 1.000 | 1.000 | 0.867 |
| type: code | 27 | 0.852 | 0.926 | 0.730 |
| type: concept | 41 | 0.854 | 0.951 | 0.750 |
| type: equation (formula questions) | 35 | 0.714 | 0.857 | 0.642 |

Formula questions are the weakest type.
