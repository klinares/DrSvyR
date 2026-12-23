# Stand-in for a technical report: the apiclus1 school sample (from help(api, package = 'survey') and counts of the files)

## Sample

The population is all 6194 California schools with at least 100 students, grouped in 757 school districts. apiclus1 is a one-stage cluster sample: 15 school districts (column dnum) were sampled, and every school in each selected district was taken. The sample holds 183 schools. There is no stratification.

## Weights and variance

The column pw is the sampling weight. The help page says these weights are incorrect (757/15 would be right) but are as obtained from UCLA. The column fpc holds the number of school districts in the population, 757, for the finite population correction. The variable api00 is the Academic Performance Index in 2000.
