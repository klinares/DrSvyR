# Steps 2 and 4: the adjudication of the 113 items, and what it says

Written 2026-12-28 by `store/build/verify_adjudicate.R`. Verdicts are in `store/verify/adjudication_fable.csv`, a row an item and reader; every error found, with the words of the reading and of the page, is in `store/verify/adj_out/errors_long.csv`.

## How it was judged

- Each item went to two judges working apart, then to a third who looked at every error either had claimed against the page image and kept only what it saw itself. The judges saw the page at a higher zoom than the readers had, the PDF's own text, and seven readings marked A to G in an order shuffled for each item. They did not see reader names, scores or flags.
- Then a cross-check: wherever the scorer still saw a formula, a number or a table value differ between two readings both judged free of substantive error, two more checkers settled that place against the image. A verdict was raised only when both agreed.
- All of these are Claude (Fable 5.2), the same maker as Haiku and Sonnet. The judging was blind to the reader; it is not independent of the maker. The 20-item spot-check by Kevin is the only outside check.
- Strict standard: the reading must show what the page shows. A reading that silently mends a slip on the page (page `Fc`, reading `F_c`; page `GPT 40o`, reading `GPT 4o`) is counted as a substantive error.

## Verdicts by reader

| reader | pages read | no error | cosmetic only | substantive | gave no reading | substantive, weighted to the library (95% interval) |
|---|---|---|---|---|---|---|
| existing | 113 | 110 | 2 | 1 | 0 | 2% (0 to 10) |
| Haiku 5.5 | 113 | 91 | 15 | 7 | 0 | 6% (2 to 15) |
| Sonnet 5.6 | 113 | 111 | 1 | 1 | 0 | 1% (0 to 8) |
| Sonnet 5.5 | 113 | 107 | 1 | 5 | 0 | 6% (1 to 15) |
| local Qwen4 | 112 | 84 | 10 | 18 | 1 | 13% (6 to 23) |
| Qwen4 35B-A3B | 112 | 84 | 11 | 17 | 1 | 10% (4 to 19) |
| Gemma 4 31B | 108 | 52 | 9 | 47 | 5 | 27% (18 to 38) |

Weights: the sampling weight of the page, times 37/30 for a page outside the textbook that the first scoring did not flag (30 of those 37 are in the pack). Intervals are Korn-Graubard (`survey::svyciprop`, method beta), exact binomial on the plain count where there is no error. They are wide: 113 pages.

## Pages with a substantive error, by document type: count, then weighted rate (95% interval)

| reader | lecture | lab | assignment | reading_slides | textbook | all |
|---|---|---|---|---|---|---|
| existing | 1 of 44: 2% (0 to 12) | 0 of 15: 0% (0 to 22) | 0 of 14: 0% (0 to 23) | 0 of 10: 0% (0 to 31) | 0 of 30: 0% (0 to 12) | 1 of 113: 2% (0 to 10) |
| Haiku 5.5 | 3 of 44: 6% (1 to 18) | 0 of 15: 0% (0 to 22) | 1 of 14: 7% (0 to 34) | 1 of 10: 12% (0 to 56) | 2 of 30: 7% (0 to 26) | 7 of 113: 6% (2 to 15) |
| Sonnet 5.6 | 1 of 44: 2% (0 to 9) | 0 of 15: 0% (0 to 22) | 0 of 14: 0% (0 to 23) | 0 of 10: 0% (0 to 31) | 0 of 30: 0% (0 to 12) | 1 of 113: 1% (0 to 8) |
| Sonnet 5.5 | 3 of 44: 6% (1 to 18) | 0 of 15: 0% (0 to 22) | 1 of 14: 7% (0 to 34) | 1 of 10: 12% (0 to 56) | 0 of 30: 0% (0 to 12) | 5 of 113: 6% (1 to 15) |
| local Qwen4 | 6 of 44: 12% (4 to 25) | 3 of 15: 20% (4 to 50) | 0 of 13: 0% (0 to 25) | 1 of 10: 9% (0 to 42) | 8 of 30: 30% (12 to 54) | 18 of 112: 13% (6 to 23) |
| Qwen4 35B-A3B | 5 of 43: 9% (3 to 21) | 2 of 15: 12% (1 to 39) | 4 of 14: 29% (8 to 61) | 1 of 10: 9% (0 to 42) | 5 of 30: 15% (4 to 36) | 17 of 112: 10% (4 to 19) |
| Gemma 4 31B | 10 of 43: 20% (10 to 34) | 5 of 13: 35% (10 to 68) | 7 of 13: 53% (22 to 83) | 4 of 10: 39% (9 to 78) | 21 of 29: 87% (79 to 93) | 47 of 108: 27% (18 to 38) |

## Cause of the substantive errors (worst error on the page)

| reader | word | invention | layout | notation | number | omission | symbol |
|---|---|---|---|---|---|---|---|
| existing | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| Haiku 5.5 | 1 | 1 | 1 | 2 | 1 | 1 | 0 |
| Sonnet 5.6 | 0 | 0 | 0 | 0 | 0 | 0 | 1 |
| Sonnet 5.5 | 0 | 1 | 1 | 0 | 1 | 0 | 2 |
| local Qwen4 | 7 | 0 | 1 | 5 | 1 | 3 | 1 |
| Qwen4 35B-A3B | 5 | 2 | 1 | 3 | 3 | 0 | 3 |
| Gemma 4 31B | 15 | 2 | 2 | 3 | 14 | 1 | 10 |

## Every substantive error of the existing reading and of the Claude readers

| reader | item | stratum | cause | reason |
|---|---|---|---|---|
| Haiku 5.5 | 1 | reading_slides | number | reading has 'GPT 4o Nov 2024', page has 'GPT 40o Nov 2024' (three characters, one dropped) |
| Sonnet 5.5 | 1 | reading_slides | number | reading has 'GPT 4o Nov 2024', page has 'GPT 40o Nov 2024' (three characters, one dropped) |
| Haiku 5.5 | 26 | assignment | invention | reading has link targets such as https://www.kaggle.com/datasets, page has only underlined link text with no URL; prose is word for word correct |
| Sonnet 5.5 | 26 | assignment | invention | reading has link targets such as https://data.techforpalestine.org, page has only underlined link text with no URL; prose is word for word correct |
| Haiku 5.5 | 39 | lecture | omission | reading has only the code, page has eight explanatory callout boxes that are all missing. |
| Haiku 5.5 | 46 | lecture | notation | reading has $CV_d^2 = S_d^2/\bar{y}_{Ud}^2$; page: where CV_d^2 = S_d^2/\bar{y}^2_{U_d}, with d set as a smaller nested subscript of U (unlike the first bullet, where ... |
| Sonnet 5.5 | 52 | lecture | symbol | Reading has 'emp.logit<--log(' (negated log), page has 'emp.logit<-log('. |
| Haiku 5.5 | 66 | lecture | notation | reading has Selecting a sample only from $F_c$ results in; page: Last line reads 'Selecting a sample only from Fc results in undercoverage bias.' with italic F and a f... |
| existing | 69 | lecture | word | reading has BCYu_NAoZynwZuDSgD3T, page has BCYu_NAoZynWZuDSgD3T (capital W) |
| Sonnet 5.6 | 80 | lecture | symbol | reading has \square between pi(theta/y_inc) and N(...), page has a relation sign (missing glyph drawn as a box; layer gives the approx character). |
| Sonnet 5.5 | 80 | lecture | symbol | reading has \square between pi(theta/y_inc) and N(...), page has a relation sign (missing glyph drawn as a box; layer gives the approx character). |
| Sonnet 5.5 | 82 | lecture | layout | reading has table rows 2009=21, 2013=15; page chart has 15 at 2009 and 9 near 2013 |
| Haiku 5.5 | 112 | textbook | word | reading has design = noPS.dsgn, svmean, (twice), page has svymean |
| Haiku 5.5 | 113 | textbook | layout | reading has composite measures of size as a main entry with new construction under it; page has all three as sub-entries of Area sampling |

## How far the judges agreed

| readings judged | two judges gave the same verdict | same on substantive or not | final adjudicator overruled both | raised by the cross-check | of these to substantive |
|---|---|---|---|---|---|
| 784 | 758 | 772 | 1 | 12 | 11 |

Kappa of the two judges on substantive or not: 0.92.

## The scorer against the adjudication: each second reader compared with the existing reading

A page counts as having a real error when the adjudication found a substantive error in the existing reading or in the second reader.

| reader | pages | scorer says the two differ | of these, a real substantive error in either | substantive error in either | of these, scorer missed | of the missed, flagged as layout differs |
|---|---|---|---|---|---|---|
| Haiku 5.5 | 113 | 21 | 2 | 8 | 6 | 0 |
| Sonnet 5.6 | 113 | 17 | 1 | 2 | 1 | 0 |
| Sonnet 5.5 | 113 | 19 | 2 | 6 | 4 | 0 |
| local Qwen4 | 112 | 30 | 10 | 18 | 8 | 0 |
| Qwen4 35B-A3B | 112 | 31 | 10 | 17 | 7 | 0 |
| Gemma 4 31B | 108 | 48 | 34 | 47 | 13 | 1 |

## Substantive errors the scorer missed, Haiku 5.5 and Sonnet 5.6 against existing

| reader | item | file | page | whose | cause | reason |
|---|---|---|---|---|---|---|
| Haiku 5.5 | 1 | added_reading_BuskirkFedCASIC2025Public.md | 17 | second reader | number | reading has 'GPT 4o Nov 2024', page has 'GPT 40o Nov 2024' (three characters, one dropped) |
| Haiku 5.5 | 26 | SURV727_assignment_gaze_incident_proposal.md | 1 | second reader | invention | reading has link targets such as https://www.kaggle.com/datasets, page has only underlined link text with no URL; prose is word for word correct |
| Haiku 5.5 | 39 | SURV617_lecture_Module1_Lecture2_Fall2025.md | 15 | second reader | omission | reading has only the code, page has eight explanatory callout boxes that are all missing. |
| Haiku 5.5 | 69 | SURV622_lecture_Web_Scraping_Example__IMDB_Top_250_Movies.md | 3 | existing |  | all tokens, code and prose match; only header/footer furniture absent |
| Sonnet 5.6 | 69 | SURV622_lecture_Web_Scraping_Example__IMDB_Top_250_Movies.md | 3 | existing |  | all tokens, code and prose match the page |
| Haiku 5.5 | 112 | practools_textbook_practical_tools_textbook.md | 768 | second reader | word | reading has design = noPS.dsgn, svmean, (twice), page has svymean |
| Haiku 5.5 | 113 | practools_textbook_practical_tools_textbook.md | 778 | second reader | layout | reading has composite measures of size as a main entry with new construction under it; page has all three as sub-entries of Area sampling |
