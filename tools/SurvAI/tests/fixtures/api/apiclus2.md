# Stand-in for a technical report: the apiclus2 school sample (from help(api, package = 'survey') and counts of the files)

## Sample

The population is all 6194 California schools with at least 100 students, grouped in 757 school districts. apiclus2 is a two-stage cluster sample. At the first stage 40 school districts (column dnum) were sampled. At the second stage schools (column snum) were sampled within each selected district, at most 5 in a district. The sample holds 126 schools. There is no stratification.

## Weights and variance

The column pw is the sampling weight. The column fpc1 holds the number of school districts in the population, 757. The column fpc2 holds the number of schools in the district. The variable api00 is the Academic Performance Index in 2000.
