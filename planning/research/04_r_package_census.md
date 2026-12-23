# 04 · R package census

Run on 21 December 2026 with R 4.6.1. This replaces an earlier placeholder: the research agent assigned to this job did not finish, so I wrote a faster scanner and ran it myself.

## What was scanned

| Area | Folder | Files |
|---|---|---:|
| Coursework | `UMD_JPSM_coursework` | 190 |
| DrSvyR tools | QuestionR 10, SurvAI_Expert 25, chaRt 26, inteRn 4, svysegment 22, template 5 | 92 |
| Your other projects | 13 repositories under `D:\repos` | 102 |
| Course reference pages | `klinares.github.io/courses/*/_reference.html` | 18 |
| SurvAI catalog | the `packages` column of `code.csv` and `private_code.csv` | all rows |

Counts per folder are in [data/r_packages_census_files_scanned.csv](../data/r_packages_census_files_scanned.csv).

Rules:

- Only `.R`, `.Rmd`, `.qmd` and `.Rnw` files, up to 3 MB each. Identical files are counted once, by checksum.
- For the 18 reference pages, only text inside code blocks is read.
- Skipped: `.git`, `renv`, `_site`, `.quarto`, `*_files`, `*_cache`, the vendored tidy survey book, and everything under `SurvAI_Expert/data/`.
- A package is counted when it appears in `library()`, `require()`, `requireNamespace()`, `loadNamespace()`, `pkg::fn`, or `p_load()`. Whole-line comments are ignored.
- The script records package names and counts. It copies no code, text or data. It opens no data file and no key file.

## What came out

- **344 package names.** 317 are on CRAN, 10 are base R, 9 were once on CRAN and are now archived, 6 were never on CRAN, and 2 are misspellings of PracTools.
- [data/r_packages_census.csv](../data/r_packages_census.csv): one row per package, with courses, file counts by area, store code-block counts, CRAN status, and the functions called as `pkg::fn`.
- [data/r_packages_census_by_course.csv](../data/r_packages_census_by_course.csv): one row per course and package.

Packages per course, with the most frequent:

| Course | Packages | Most frequent |
|---|---:|---|
| SURV613 | 68 | caret, mlbench, tidyverse, pROC, learnr, mlforsocialscience, randomForest, ranger |
| SURV615 | 34 | knitr, tidyverse, faraway, dplyr, ISLR2, gridExtra, MASS, car |
| SURV616 | 43 | tidyverse, epiR, knitr, pacman, ggthemes, DescTools, ROCR, jtools |
| SURV617 | 41 | lmerTest, lme4, tidyverse, nlme, knitr, geepack, ggthemes, pacman |
| SURV621 | 4 | ggpubr, ggthemes, tidyverse, viridis |
| SURV622 | 20 | knitr, RecordLinkage, furrr, ggplot2, ggthemes, janitor, plotly, tidyverse |
| SURV625 | 14 | tidyverse, knitr, sampling, pacman, survey, readxl, scales, SDAResources |
| SURV626 | 12 | knitr, pacman, tidyverse, readxl, MESS, kableExtra, data.table, PracTools |
| SURV632 | 2 | ggplot2, tibble |
| SURV670 | 6 | ganttrify, ggplot2, knitr, scales, tidyverse, viridisLite |
| SURV701 | 17 | knitr, tidyverse, survey, pacman, haven, scales, kableExtra, viridis |
| SURV720 | 6 | dplyr, ggplot2, knitr, scales, tidyr, tidyverse |
| SURV721 | 8 | brms, glue, mice, miceRanger, mixgb, survey, tidyverse, xgboost |
| SURV727 | 59 | tidyverse, knitr, bigrquery, lubridate, quanteda, DBI, censusapi, RSocrata |
| SURV740 | 35 | tidyverse, knitr, pacman, Matching, readxl, tableone, scales, brms |
| SURV745 | 30 | tidyverse, knitr, pacman, PracTools, scales, survey, kableExtra, ggthemes |
| SURV751 | 19 | knitr, tidymodels, tidyverse, pacman, viridis, rpart, scales, class |
| SURV752 | 22 | ggthemes, pacman, tidyverse, patchwork, viridis, scales, foreign, gapminder |

The measurement courses (SURV621, 632, 720) name almost no packages. That is the same pattern the store shows: the measurement arm is taught in concepts, not in code.

## How CRAN status was decided

- **On CRAN:** the name is in the live CRAN package index.
- **Archived:** the name is in CRAN's archive index and not in the live index. I confirmed all nine against CRAN's full package database as well.
- **Misspelt:** the name matches a CRAN package when case is ignored.
- **Not on CRAN:** none of the above.

## Limits

- A file that names a package counts once, however many times it uses it.
- Packages attached indirectly, for example dplyr through `library(tidyverse)`, are not counted unless named.
- The course is read from the file path. Files with no course code in the path have no course.
- The store's code blocks and the coursework files are the same material in two forms. The two columns overlap and should not be added.
- The scan of `UMD_JPSM_coursework` covers course source files. The first agent reported that the website's course folders hold the same course folders, so there I scanned only the reference pages. I did not re-check that the two copies are identical.

## To run it again

```powershell
& 'C:\Program Files\R\R-4.6.1\bin\Rscript.exe' --no-init-file D:\repos\SurvAI_brainstorm\data\scan_r_packages.R
```

```powershell
& 'C:\Program Files\R\R-4.6.1\bin\Rscript.exe' --no-init-file D:\repos\SurvAI_brainstorm\data\compile_r_packages.R
```

Both finish in under a minute. Each makes one request to CRAN for its package index and sends nothing about your files.
