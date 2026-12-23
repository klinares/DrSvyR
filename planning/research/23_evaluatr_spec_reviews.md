# 23 · Reviews of the EvaluatR specification

22 December 2026. Three critics reviewed draft 1 of [20](../20_evaluatr_specification.md) and listed 40 findings. The drafter (`claude-opus-5-6`) checked each against the page, the other pages and R, then wrote draft 2.

| Verdict | Number |
|---|---|
| Applied | 32 |
| Applied in part | 8 |
| Rejected | 0 |

"M", "B" and "J" are the measurement, build and journey critics. New runs are in `data/eva_08_draft2.R` ("run 08"). I ran the critics' scripts again, except `eva_crit_build_3.R`.

**Where I went another way than the critics advised:** M2 (their figure of 152 belongs to another rule), M3 (a caution about large files), M4 (their cut-off is wider than needed), M11, B7, B12, J3, J4, J5 (the floor of 10 is dropped), J11.

## Measurement

| # | Severity | Problem | Verdict | Reason and what changed |
|---|---|---|---|---|
| M1 | High | The luck line prints how many flags stood out beside how many luck would give. That is an informal test of QuestionR, on a false assumption that flags are random | **Applied** | Confirmed by run 08: with flags that follow hard topics (correlation 0.5) and no wording effect, 61% of files have a flag that stands out even under the new rule. The line, `expected_by_luck` and `stood_out` are gone. A warning about the rule comes before the readings. Comparing the number with chance is banned (section 4, rule 7) |
| M2 | High | The headline false-alarm figure is for 32 comparisons, not the adopted minimum of 19. The 159 is only a Bonferroni figure | **Applied in part** | Rows at 19 added and quoted in the short version: 28% to 30% of files for the rank alone. The formula is printed. **152 is not used as proposed:** it holds only for a rule "higher than all others". Under the page's 1-in-20 rule a question may have one other above it from 39 comparisons on, and no number up to 400 brings the chance to 5% for 8 flags (run 08, part J). The page gives both facts |
| M3 | High | The reading ignores sampling error. A rank can rest on a handful of people | **Applied**, with a caution | Reproduced: the top item keeps its place in 62% of redraws at 2,800 people and 34% at 1,000. A second gate is added: the rank must hold in 80% of redraws. Its cost and gain are in both tables. The caution: ten copies of every person raise 62% to 99.8%, so the gate says nothing about the question. With 5,000 people it barely lowers false alarms (28% to 26%) |
| M4 | High | The rule for people who stopped early forces the last question's rate of blanks to zero. The page does not say which rate is ranked | **Applied in part** | The fault is real. New rule: a "last question shown" column, or a run of at least 5 blanks to the end. The ranked rate is fixed in advance. I did not switch the split off for the final questions. A run of 5 or more is just as good a sign there, and with nobody stopping early the rates did not move (run 08, part E). Those questions carry a note instead, because shorter runs cannot be told apart |
| M5 | High | Comparison conditions fit the no-answer rate but are used for all four calculations | **Applied** | Readings are now for the no-answer rate only. The other three give a figure and `cannot_be_judged`. The table of set lengths (33.1% to 5.6%) replaces the confounded one. The number of comparison questions with other flags is printed. At most 11 labels can get a reading |
| M6 | Medium | The evidence for the central risk is chosen on the favourable side | **Applied** | The table moved to section 1. It states group sizes, marks signs not in the first version, and adds "lower" and the one-at-a-time results. I added the second file one at a time: 2 of 18 higher, 1 after correction, 14 lower |
| M7 | Medium | The spread of 0.2 leaves out the one item with no missing answers | **Applied** | Confirmed: 0.21 without it, 0.72 with it. Both are given. "May be on the high side" is gone |
| M8 | Medium | "Opposites" counts only agreeing with both, which is the usual measure of acquiescence | **Applied** | Now "the same side of both", with two counts, midpoints left out, and a sentence on the habit of agreeing |
| M9 | Medium | The routing check is partly circular | **Applied** | It follows from the page's own definitions. The form needs a `rule` from the questionnaire. Only answers from outside the universe count. Blanks inside stay in the no-answer rate |
| M10 | Medium | The range for unknown eligibility is wider than the file allows | **Applied** | The formula matched a full search in all four cases (run 08, part D). The example is replaced |
| M11 | Medium | Every imputed value counts as no answer, though some replaced a real answer | **Applied in part** | Imputed is a fourth part, counted only if the codebook says so, with a low and high figure otherwise. I went further on readings: a question with any imputed value gets none, because the original kind of missing (refusal, don't know, blank) is lost |
| M12 | Medium | The hold-back rules cannot run without a design | **Applied** | Case counts, and the width a simple random sample would have, used silently. A rate held back for any reason cannot be judged |
| M13 | Medium | The sample-size table contradicts the 10-case floor | **Applied** | Counts of 1 to 9 are now shown with "few cases" (see J5), so 180 cases at 2% is right for showing a rate. A new column gives the size at which 80% of samples can get a reading: 630 at 2%. It is given for design effect 1 only |
| M14 | Medium | "20% is arithmetic" is false under the page's own denominator. 39.7% uses another base | **Applied** | Counting starts at 8, not 10, which puts multiples mid-group. Smooth simulated counts then gave 19.9% to 20.6%, against 20.1% to 24.7%. No expected share is printed. 40.7% is used |
| M15 | Low | "None of {n}" has no upper limit | **Applied** | Both sentences added, with a design and without |
| M16 | Low | The random-flag test cannot tell a good rule from a bad one | **Applied** | Kept as a coding check with fixed flags, seed and bound. Flags that follow hard topics are now the main test |

## Build

| # | Severity | Problem | Verdict | Reason and what changed |
|---|---|---|---|---|
| B1 | High | Stage order: design columns are dropped before the design is known | **Applied** | All four files are loaded in `data`. Columns are dropped only after `design`. A test follows a weight column |
| B2 | High | EstimatoR gets duties, but page 19 is not asked to change | **Applied** | Three rows for 19 in section 11. A `coding_hash` per variable replaces comparing whole codebooks. Entries that differ are not printed |
| B3 | High | The main test fails on a right rule and passes a wrong one | **Applied** | Reproduced: a right rule went over 5% in 11 of 50 seeds. A hand-built table comes first. The random run has a bound of 7% |
| B4 | Medium | The ban on words cannot be tested, because required text holds them | **Applied** | One list, three named sets of templates, flag label left out |
| B5 | Medium | U1 lacks its size and column limits | **Applied** | Reproduced: 1 and 0 columns stop with the limits, 5 and 5 without. Both limits are in U1 |
| B6 | Medium | Rows overlap, with no order. Group flags are not defined | **Applied** | Both tables have an order. For groups, at least 10 no-answers in each group, and comparisons ranked on the same difference |
| B7 | Medium | Hidden counts can be rebuilt from the lowest and highest rates | **Applied in part** | Confirmed. The bounds are in section 5's linked set. It applies when a threshold is set, not always (see J5) |
| B8 | Medium | Missing-code names differ from 15 and 19. "Other" has no place | **Applied** | 15's names plus `left_blank`. "Other" is in the denominator, as its own part, never in the main sign |
| B9 | Medium | A failed match is treated as "none given", against 15 and 19 | **Applied** | The declaration is refused. You must choose "none". The profile keeps `failed` |
| B10 | Medium | Start over and choosing the file again are not handled | **Applied** | I read `fields_restart()`: it clears fields and approvals only. The mark is tied to the file hash, survives both, and is in rule 6 |
| B11 | Medium | Two departures from page 18 are not listed | **Applied** | Round numbers get no reading, and TIME is out. Both are in section 11, for 18 and 09 |
| B12 | Low | A saved codebook cannot be loaded. The report writer is not stated | **Applied in part** | Codebook load and own report writer added. The plan download is dropped, not made loadable (see J4) |
| B13 | Low | No computing time or limit | **Applied** | Time and progress shown, and an advised limit of 200,000 rows. My second run gave 3.6 minutes at 200,000 rows, the critic's 2.4. Time for the redraws is not measured, and section 13 says so |

## User journey and data protection

| # | Severity | Problem | Verdict | Reason and what changed |
|---|---|---|---|---|
| J1 | High | Allowed fields let a reader rebuild hidden counts by five routes | **Applied** | Reproduced with the critic's invented counts. All routes are in the linked set and its test. It applies when a threshold is set (see J5) |
| J2 | High | Hiding a second cell is defined only for one case | **Applied** | One linked set per question, listed in the page. If any count in it is small, one figure is printed: the total rate as a whole percent. This is simpler and blunter than hiding cells one by one, and can be checked by hand |
| J3 | High | The page does not say what R drafts for "who was asked" | **Applied in part** | R always drafts `not_known`. "Set all to everyone" is absent, but you may answer several ticked questions at once with a source or a typed reason, which prints. With no flags, the `plan` stage is not skipped. It is one line to approve, so nothing is computed before an approval |
| J4 | High | An analyst with a finished codebook cannot load it | **Applied in part** | The codebook loads, is checked and approved again. The plan is not saved: it is short, and a loaded one could have been written after seeing results |
| J5 | Medium | The floor of 10 is defeated by EstimatoR, which prints small counts for public-use files | **Applied**, second option | EvaluatR now follows 16 rule 9: nothing is hidden with no threshold, and the report says so. The suppression code is still built and tested at 10. This removes two changes draft 1 asked of 15 and 16. The minimum of 10 no-answers for a reading stays, as a matter of precision |
| J6 | Medium | Two downloads can be subtracted | **Applied** | Stated as a limit in section 5 and in the report |
| J7 | Medium | The scan is named but not defined | **Applied** | Defined in section 8, with a refusal row, a rule, and a rule for error text |
| J8 | Medium | Two users get stuck: CSV with worded answers, and open-ended questions | **Applied** | Several columns can be marked at once where 10 cases hold every value. Open text gives blank or not blank only |
| J9 | Medium | The reading table has no order, and a hidden value could be bounded | **Applied** | Order given. Nothing is printed that would bound a hidden value |
| J10 | Medium | The short version cannot be approved on its own | **Applied** | Three sentences added. Decisions 9 to 11 are written out. Six pages change, not five, because 19 is added |
| J11 | Low | The declaration may state another source class | **Applied in part** | R stops, and the stricter class holds only until you correct one of the two. Taking the stricter value for good would block a user who mistyped it |

## What this review did not settle

- How strongly real flags follow hard topics, and how many questions in a real questionnaire are comparable. No real flags exist here.
- The 80% limit and the run of 5 blanks are judgements, tried on one public file and on simulated data.
- Redraws with replicate weights are a proposal. The rank rule was not run with clusters.
- Draft 2 was then read by one checker. See "Final check" below.

## Final check

22 December 2026. One checker read draft 2 and listed 10 findings. The drafter (`claude-opus-5-6`) checked each against pages 15, 16, 18 and 19 and with R, then wrote draft 3. New runs are in `data/eva_09_final_check.R` ("run 09"). Nobody has read draft 3 a second time.

| Verdict | Number |
|---|---|
| Applied | 7 |
| Applied, with a difference | 3 |
| Rejected | 0 |

| # | Severity | Problem | Verdict | Reason and what changed |
|---|---|---|---|---|
| F1 | High | Missing codes, imputation, format, "don't know offered" or the design can be changed after results, with no mark | **Applied, with a difference** | The gap is real. On the personality file, dropping the five highest comparison questions let 6 items pass the rank rule, not 1; 1 of them also held in redraws, not 0 (run 09). R now keeps a hash of everything that feeds a figure from the first results on. Any difference ends all readings and replaces the "fixed before" sentence. Two differences from the proposal: a variable's printed label is exempt, because it feeds no figure, and putting back exactly the first version lifts the mark, because that plan was fixed before results. Loading flags after a rates-only run counts as a change. Cost, stated on the page: an honest correction also ends the readings (sections 4, 8, 9, rule 6) |
| F2 | Medium | The warnings of page 18 are not required, and "exploratory" is not specified | **Applied, with a difference** | New table of fixed cautions in section 2, printed on the page and in the report, profile and EstimatoR (rule 8). 4 of the 17 labels are exploratory and 4 are inference (run 09). The study results that 18 quotes under STR and HEAP are not used on screen, because 18 itself says to read a paper first. The word "supported" is not printed either: section 4 bans it beside a flag |
| F3 | Medium | The short version quotes only the favourable case | **Applied** | Figures match a new run of eva_08: 60.6%, 20.5%, 25.7%. The 61% now comes first, and the lower figures are said to assume random flags and one spread |
| F4 | Medium | Page 19's codebook step is not asked to change | **Applied** | Confirmed in 19 section 3: four missing-code kinds, and "who was asked" for outcomes only. Two rows added to section 11: the same fields and codes, `not_known` or `none` for what EstimatoR does not ask, and one shared `coding_hash()`. The hash also covers the missing codes of the questions a rule names, because they decide who counts as asked |
| F5 | Medium | Small counts are defined only for the no-answer rate | **Applied** | Linked sets added for all three calculations. If any count is small, nothing is printed for that figure. One route the finding did not name is closed too: the cases left out of a set can give back a hidden no-answer count. "Exact middle throughout" was left over from draft 1 and is gone. Reasoned, not built |
| F6 | Medium | `indicator_row` gives back missing-case counts | **Applied, with a difference** | With 1,000 cases and a rate to one decimal, every count from 1 to 9 was rebuilt (run 09). Dropping the number of cases would not cure it, because 19 may send the number of rows. So no row goes for a question with a small count anywhere behind it, and 19 section 8 is asked to allow no-answer counts of 10 or more |
| F7 | Low | No row for no degrees of freedom, or for "all" | **Applied** | A group of 37 cases in one district gave a standard error of about 0 on 0 degrees of freedom (run 09). It would have been shown with a caveat. It is now held back, before the interval test, because no interval exists. "All" is treated like "none" |
| F8 | Low | Departures from page 18 are not all listed | **Applied** | DIM and BENCH added to section 11. The count of 17 labels does not change, because neither answered a flag. The routing flag now uses paper cases only, with their no-answer rate beside it. This needs a new codebook field, `paper_cases` |
| F9 | Low | Two match statuses, group wording and the warning's text are missing | **Applied** | All statuses but `failed` now print 19's sentence, without published figures or EstimatoR's values. Group flags say "had a gap this large". The profile holds `warning_sentence` |
| F10 | Low | "2 to 4 minutes" did not reproduce | **Applied** | My run today gave 2.6 minutes. With 2.4, 3.6 and the checker's 5.2, the page now says 2.4 to 5.2 in four runs |

To stay within 6,000 words outside tables, some repeated prose was cut. No rule, limit or decision was removed.

**Still open after draft 3:** the mark for changes, the linked sets, the shared `coding_hash()` and the gate change are reasoned, not built. A new session, or a file with one cell changed, still escapes the mark.
