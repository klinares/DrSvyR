# Stand-in for a technical report: a simple random sample of schools (from help(api, package = 'survey') and counts of the files)

## Sample

The population is all 6194 California schools with at least 100 students. A simple random sample of 200 schools was drawn from the list of all schools, without replacement, so every school had the same chance of selection. The design has no strata and no clusters: the school is the only unit sampled.

## Weights and variance

The column pw is the sampling weight, the same for every school (6194 divided by 200). The population size for the finite population correction is 6194 schools. The variable api00 is the Academic Performance Index in 2000.
