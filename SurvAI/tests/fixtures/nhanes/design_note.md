# Stand-in for the technical report, written from the public DEMO_I documentation page; not an NCHS document

## Survey and sample

The National Health and Nutrition Examination Survey (NHANES) 2015-2016 used a complex, multistage, four-stage probability sample of the civilian, noninstitutionalized resident population of the United States. The stages are counties or groups of counties, segments within those, households within segments, and persons within households.

In this cycle 9971 persons were interviewed and 9544 of them were examined at the mobile examination center.

## Variance estimation

For confidentiality the true design variables are not released. The public file holds masked variance units: the pseudo-stratum SDMVSTRA and the pseudo-PSU SDMVPSU.

SDMVPSU and SDMVSTRA give 30 primary sampling units (PSU) in 15 strata, with 2 PSU in each stratum.

PSU codes repeat from one stratum to the next, so the units are nested within strata.

Variances are estimated by Taylor series linearisation, treating the first-stage units as sampled with replacement. No finite population correction is used.

Estimates for a subgroup are made by subsetting the design, not by deleting rows from the file before the design is declared.

## Weights

Use WTMEC2YR for examined persons (9544 persons). Use WTINT2YR for items from the interview alone (9971 persons interviewed). Laboratory items, such as total cholesterol (LBXTC) and HDL cholesterol (LBDHDD), use the examination weight WTMEC2YR. Each weight sums to the population.
