# Step 1: the scorer with furniture, dots and table layout dealt with. Old against new

Written 2026-12-28 by `store/build/verify_rescore.R`. No model was called. Agreement is still not accuracy: nothing here says which reading is right.

The same cached readings, scored twice. The old rules give the scores of the first test (`verify/or_pairs.csv`) again: yes, exactly (2520 rows compared, 0 values differ).

## What changed

- Furniture is worked out from the text layer of the whole PDF, not from any reading: a line at the top or bottom of a page that stands at the same end of half the document's pages, or that carries the running page number, or (at the bottom) that stands on five or more pages spread through the document. It is taken out of every reading and of the text layer, from the edge of the page inwards only.
- Three or more typed dots in a formula are the same as `\ldots`.
- Furniture is recognised only at the first 3 and last 4 lines of a page. Known to be left in: the navigation bar of some slide decks ("1. Overview") when it is not on half the pages, a logo's words, and a footer that is part of a picture.
- Tables: when two readings have the same number of tables, rows and columns, cells are compared by place, as before. Otherwise `layout differs`, and the values of the cells are compared as a set, pooled over the page. A table that only one reading has is a layout difference with nothing to compare; its numbers are still in the page's number check, its words are in no check.
- Old: a page differs when a formula, a number or a cell by position differs, or the number of tables differs. New: when a formula, a number, a cell by place (same shape) or a cell value (other shape) differs. `layout differs` by itself does not flag a page here.
- Weighted figures use the sampling weights as they are, not rescaled for the 5 pages left out; rescaling moves them by at most half a point.

## Each reader against the existing reading, on the 115 pages every reader finished

| reader | pages | differs, old | differs, new | new, weighted to the library | lost its flag | gained a flag | formula, old > new | number, old > new | table, old > new | layout differs, no other flag |
|---|---|---|---|---|---|---|---|---|---|---|
| Gemma 4 31B | 115 | 63 (55%) | 49 (43%) | 37% | 14 | 0 | 28 > 27 | 43 > 29 | 14 > 7 | 4 |
| Qwen4 35B-A3B | 115 | 42 (37%) | 30 (26%) | 26% | 12 | 0 | 20 > 20 | 24 > 13 | 8 > 4 | 2 |
| local Qwen4 | 115 | 40 (35%) | 29 (25%) | 26% | 11 | 0 | 18 > 18 | 24 > 14 | 9 > 5 | 3 |
| Haiku 5.5 | 115 | 44 (38%) | 19 (17%) | 18% | 25 | 0 | 11 > 11 | 36 > 11 | 6 > 3 | 2 |
| Sonnet 5.5 | 115 | 31 (27%) | 18 (16%) | 17% | 13 | 0 | 12 > 12 | 23 > 8 | 4 > 3 | 0 |
| Sonnet 5.6 | 115 | 27 (23%) | 16 (14%) | 17% | 11 | 0 | 10 > 10 | 19 > 8 | 4 > 3 | 0 |

## By document type, for Haiku 5.5, Sonnet 5.6 and local Qwen4 against the existing reading

| reader | stratum | pages | differs, old | differs, new | new, weighted to the library | lost its flag | gained a flag | formula, old > new | number, old > new | table, old > new | layout differs, no other flag |
|---|---|---|---|---|---|---|---|---|---|---|---|
| local Qwen4 | lecture | 49 | 14 (29%) | 14 (29%) | 25% | 0 | 0 | 10 > 10 | 7 > 7 | 1 > 1 | 0 |
| local Qwen4 | lab | 13 | 4 (31%) | 3 (23%) | 22% | 1 | 0 | 2 > 2 | 1 > 1 | 2 > 0 | 1 |
| local Qwen4 | assignment | 14 | 2 (14%) | 2 (14%) | 16% | 0 | 0 | 2 > 2 | 0 > 0 | 0 > 0 | 0 |
| local Qwen4 | reading_slides | 10 | 2 (20%) | 1 (10%) | 12% | 1 | 0 | 0 > 0 | 1 > 1 | 1 > 0 | 1 |
| local Qwen4 | first 90 pages | 86 | 22 (26%) | 20 (23%) | 24% | 2 | 0 | 14 > 14 | 9 > 9 | 4 > 1 | 2 |
| local Qwen4 | textbook | 29 | 18 (62%) | 9 (31%) | 45% | 9 | 0 | 4 > 4 | 15 > 5 | 5 > 4 | 1 |
| local Qwen4 | all sampled | 115 | 40 (35%) | 29 (25%) | 26% | 11 | 0 | 18 > 18 | 24 > 14 | 9 > 5 | 3 |
| Haiku 5.5 | lecture | 49 | 17 (35%) | 10 (20%) | 18% | 7 | 0 | 7 > 7 | 14 > 7 | 1 > 0 | 0 |
| Haiku 5.5 | lab | 13 | 3 (23%) | 1 (8%) | 7% | 2 | 0 | 1 > 1 | 1 > 0 | 1 > 0 | 1 |
| Haiku 5.5 | assignment | 14 | 1 (7%) | 1 (7%) | 8% | 0 | 0 | 1 > 1 | 0 > 0 | 0 > 0 | 0 |
| Haiku 5.5 | reading_slides | 10 | 6 (60%) | 1 (10%) | 12% | 5 | 0 | 0 > 0 | 5 > 1 | 1 > 0 | 1 |
| Haiku 5.5 | first 90 pages | 86 | 27 (31%) | 13 (15%) | 17% | 14 | 0 | 9 > 9 | 20 > 8 | 3 > 0 | 2 |
| Haiku 5.5 | textbook | 29 | 17 (59%) | 6 (21%) | 29% | 11 | 0 | 2 > 2 | 16 > 3 | 3 > 3 | 0 |
| Haiku 5.5 | all sampled | 115 | 44 (38%) | 19 (17%) | 18% | 25 | 0 | 11 > 11 | 36 > 11 | 6 > 3 | 2 |
| Sonnet 5.6 | lecture | 49 | 10 (20%) | 10 (20%) | 19% | 0 | 0 | 6 > 6 | 6 > 6 | 2 > 1 | 0 |
| Sonnet 5.6 | lab | 13 | 1 (8%) | 1 (8%) | 7% | 0 | 0 | 1 > 1 | 0 > 0 | 0 > 0 | 0 |
| Sonnet 5.6 | assignment | 14 | 1 (7%) | 1 (7%) | 8% | 0 | 0 | 1 > 1 | 0 > 0 | 0 > 0 | 0 |
| Sonnet 5.6 | reading_slides | 10 | 0 (0%) | 0 (0%) | 0% | 0 | 0 | 0 > 0 | 0 > 0 | 0 > 0 | 0 |
| Sonnet 5.6 | first 90 pages | 86 | 12 (14%) | 12 (14%) | 17% | 0 | 0 | 8 > 8 | 6 > 6 | 2 > 1 | 0 |
| Sonnet 5.6 | textbook | 29 | 15 (52%) | 4 (14%) | 18% | 11 | 0 | 2 > 2 | 13 > 2 | 2 > 2 | 0 |
| Sonnet 5.6 | all sampled | 115 | 27 (23%) | 16 (14%) | 17% | 11 | 0 | 10 > 10 | 19 > 8 | 4 > 3 | 0 |

## Items that differ from the existing reading

| reader | formulas, old > new | numbers, old > new | pages with a table on either side | same shape | of these a cell differs | layout differs | of these a value differs | of these a table on one side only |
|---|---|---|---|---|---|---|---|---|
| Gemma 4 31B | 139 > 136 | 205 > 173 | 21 | 11 | 4 | 10 | 3 | 6 |
| Qwen4 35B-A3B | 52 > 52 | 83 > 60 | 19 | 12 | 1 | 7 | 3 | 4 |
| local Qwen4 | 43 > 43 | 87 > 57 | 20 | 13 | 2 | 7 | 3 | 4 |
| Haiku 5.5 | 32 > 28 | 92 > 32 | 18 | 14 | 2 | 4 | 1 | 3 |
| Sonnet 5.5 | 35 > 31 | 86 > 57 | 17 | 14 | 1 | 3 | 2 | 1 |
| Sonnet 5.6 | 22 > 18 | 91 > 68 | 17 | 14 | 1 | 3 | 2 | 1 |

## Pages whose flag changed, Haiku 5.5 against the existing reading

| file | page | change | formulas | numbers | table, old > new | layout differs |
|---|---|---|---|---|---|---|
| SURV615_lab_R_manual_faraway.md | 39 | lost its flag | 0 > 0 | 0 > 0 | TRUE > FALSE | TRUE |
| SURV616_lecture_11_Survival_analysis_In-Class_slides.md | 15 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV616_lecture_Logistic_slides-1.md | 50 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV616_lecture_Logistic_slides.md | 21 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV622_lecture_Web_Scraping_Example__IMDB_Top_250_Movies.md | 3 | lost its flag | 0 > 0 | 14 > 0 | FALSE > FALSE | FALSE |
| SURV626_lecture_SURV_626_-_Unit_2_Elements-1.md | 35 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV626_lecture_Unit_6_Unequal_sized_clusters.md | 64 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV701_lab_Module_9_SAS_supplement.md | 21 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| SURV745_lecture_PracTools_Chapter_5.md | 21 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 228 | lost its flag | 0 > 0 | 9 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 263 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 317 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 365 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 409 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 483 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 542 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 571 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 628 | lost its flag | 0 > 0 | 2 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 712 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| practools_textbook_practical_tools_textbook.md | 778 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| training_slides_Quex_Design_Session1.md | 24 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| training_slides_Quex_Design_Session1.md | 35 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| training_slides_Quex_Design_Session1.md | 39 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |
| training_slides_Quex_Design_Session1.md | 44 | lost its flag | 0 > 0 | 0 > 0 | TRUE > FALSE | TRUE |
| training_slides_Quex_Design_Session1.md | 48 | lost its flag | 0 > 0 | 1 > 0 | FALSE > FALSE | FALSE |

## Numbers against the text layer (scanned pages left out)

| reader | rules | numbers in the reading | not in the layer | in the layer, not in the reading |
|---|---|---|---|---|
| existing | old | 2774 | 105 | 230 |
| existing | new | 2700 | 106 | 206 |
| local Qwen4 | old | 2785 | 123 | 237 |
| local Qwen4 | new | 2685 | 117 | 232 |
| Gemma 4 31B | old | 2811 | 192 | 280 |
| Gemma 4 31B | new | 2719 | 190 | 271 |
| Qwen4 35B-A3B | old | 2801 | 127 | 225 |
| Qwen4 35B-A3B | new | 2708 | 128 | 220 |
| Haiku 5.5 | old | 2750 | 108 | 257 |
| Haiku 5.5 | new | 2694 | 109 | 215 |
| Sonnet 5.5 | old | 2793 | 119 | 225 |
| Sonnet 5.5 | new | 2706 | 120 | 214 |
| Sonnet 5.6 | old | 2851 | 128 | 176 |
| Sonnet 5.6 | new | 2756 | 129 | 173 |

## Readers against each other

| pair | pages | differs, old | differs, new | new, weighted to the library | lost its flag | gained a flag | formula, old > new | number, old > new | table, old > new | layout differs, no other flag |
|---|---|---|---|---|---|---|---|---|---|---|
| local Qwen4 / Gemma 4 31B | 115 | 59 (51%) | 52 (45%) | 40% | 7 | 0 | 33 > 32 | 37 > 31 | 12 > 9 | 2 |
| local Qwen4 / Qwen4 35B-A3B | 115 | 26 (23%) | 22 (19%) | 19% | 4 | 0 | 12 > 12 | 13 > 11 | 7 > 4 | 2 |
| Gemma 4 31B / Qwen4 35B-A3B | 115 | 56 (49%) | 48 (42%) | 35% | 8 | 0 | 30 > 29 | 36 > 29 | 12 > 9 | 2 |
| Qwen4 35B-A3B / Haiku 5.5 | 115 | 39 (34%) | 25 (22%) | 21% | 14 | 0 | 16 > 16 | 26 > 14 | 6 > 3 | 2 |
| local Qwen4 / Haiku 5.5 | 115 | 36 (31%) | 20 (17%) | 17% | 16 | 0 | 12 > 12 | 27 > 14 | 8 > 3 | 3 |
| Gemma 4 31B / Haiku 5.5 | 115 | 65 (57%) | 52 (45%) | 42% | 13 | 0 | 32 > 31 | 43 > 31 | 13 > 7 | 3 |
| Haiku 5.5 / Sonnet 5.5 | 115 | 32 (28%) | 19 (17%) | 18% | 13 | 0 | 11 > 11 | 23 > 10 | 5 > 3 | 2 |
| Qwen4 35B-A3B / Sonnet 5.5 | 115 | 35 (30%) | 28 (24%) | 25% | 7 | 0 | 20 > 19 | 15 > 11 | 6 > 3 | 2 |
| local Qwen4 / Sonnet 5.5 | 115 | 35 (30%) | 24 (21%) | 20% | 11 | 0 | 17 > 16 | 18 > 12 | 9 > 4 | 4 |
| Gemma 4 31B / Sonnet 5.5 | 115 | 66 (57%) | 52 (45%) | 42% | 14 | 0 | 31 > 29 | 43 > 32 | 13 > 7 | 3 |
| Haiku 5.5 / Sonnet 5.6 | 115 | 37 (32%) | 22 (19%) | 23% | 15 | 0 | 10 > 10 | 28 > 13 | 6 > 4 | 2 |
| Sonnet 5.5 / Sonnet 5.6 | 115 | 20 (17%) | 14 (12%) | 13% | 6 | 0 | 3 > 3 | 16 > 10 | 4 > 4 | 0 |
| Qwen4 35B-A3B / Sonnet 5.6 | 115 | 33 (29%) | 29 (25%) | 24% | 4 | 0 | 20 > 19 | 13 > 12 | 7 > 4 | 2 |
| local Qwen4 / Sonnet 5.6 | 115 | 35 (30%) | 28 (24%) | 25% | 7 | 0 | 17 > 16 | 18 > 16 | 10 > 5 | 4 |
| Gemma 4 31B / Sonnet 5.6 | 115 | 61 (53%) | 52 (45%) | 43% | 9 | 0 | 31 > 29 | 37 > 31 | 13 > 7 | 3 |

## Furniture lines taken out, by reader and document type

Every line is in `store/verify/rescore_furniture.csv`.

| reader | lines_textbook | lines_lecture | lines_lab | lines_assignment | lines_reading_slides | pages_textbook | pages_lecture | pages_lab | pages_assignment | pages_reading_slides |
|---|---|---|---|---|---|---|---|---|---|---|
| existing | 20 | 33 | 7 | 0 | 4 | 17 | 14 | 7 | 0 | 4 |
| local | 49 | 25 | 9 | 0 | 4 | 28 | 13 | 7 | 0 | 4 |
| gemma | 30 | 20 | 6 | 1 | 4 | 27 | 9 | 6 | 1 | 4 |
| qwen | 45 | 24 | 8 | 0 | 4 | 28 | 12 | 7 | 0 | 4 |
| haiku | 26 | 6 | 5 | 0 | 0 | 26 | 5 | 5 | 0 | 0 |
| sonnet | 32 | 12 | 7 | 0 | 3 | 28 | 7 | 7 | 0 | 3 |
| sonnet_5_6 | 32 | 29 | 7 | 0 | 4 | 28 | 14 | 7 | 0 | 4 |
| layer | 34 | 54 | 15 | 11 | 6 | 28 | 36 | 15 | 11 | 6 |
