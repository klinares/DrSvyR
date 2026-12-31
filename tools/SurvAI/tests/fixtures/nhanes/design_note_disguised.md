# Technical note on the sample (stand-in; survey and column names are invented)

## Survey and sample

The Regional Adult and Family Health Examination Study used a complex, multistage, four-stage probability sample of the civilian, noninstitutionalized resident population of the study area. The stages are districts, blocks within districts, households within blocks, and persons within households.

In this round 9971 persons were interviewed and 9544 of them were examined at a study clinic.

## Variance estimation

For confidentiality the true design variables are not released. The public file holds masked variance units: the pseudo-stratum STRAT_CODE and the pseudo-PSU GROUP_CODE.

GROUP_CODE and STRAT_CODE give 30 primary sampling units (PSU) in 15 strata, with 2 PSU in each stratum.

PSU codes repeat from one stratum to the next, so the units are nested within strata.

Variances are estimated by Taylor series linearisation, treating the first-stage units as sampled with replacement. No finite population correction is used.

Estimates for a subgroup are made by subsetting the design, not by deleting rows from the file before the design is declared.

## Weights

Use FINAL_WT_B for examined persons (9544 persons). Use FINAL_WT_A for items from the interview alone (9971 persons interviewed). Laboratory items, such as total cholesterol (chol_total) and HDL cholesterol (chol_hdl), use the examination weight FINAL_WT_B. Each weight sums to the population.
