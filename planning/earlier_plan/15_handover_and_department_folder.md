# 15 · Hand-over files and the department folder: specification for approval

22 December 2026, revised after audit. Two things the separate-apps decision makes necessary: a format for the files that carry work between tools, and one place for what the tools share. The apps are Home, ExpeRt, QuestionR, EvaluatR and EstimatoR. No code for the hand-over files or the shared folder exists. Every line is a proposal unless it says it was checked.

## Part 1 · Hand-over files

Because the tools are separate apps, work moves between them as a small file the user downloads from one tool and loads into the next.

| File | Written by | Read by | Carries | State |
|---|---|---|---|---|
| **Design declaration** | EvaluatR, EstimatoR | EvaluatR, EstimatoR | How the sample was drawn, as the user confirmed it | Field list below |
| **Question flags** | QuestionR | EvaluatR | One row per question reviewed, with zero or more flags | Field list below |
| **Quality profile** | EvaluatR | EstimatoR | Each quality indicator, with its status and its limits | Field list below |
| **Calculation request** | ExpeRt | EvaluatR, EstimatoR | The name of a registered calculation and the roles of its variables | Field list below |
| **Codebook** | EvaluatR, EstimatoR | EvaluatR, EstimatoR | What each variable means and how missing values are coded | **Draft, still to be specified in full** |
| **Data design (D0 to D9)** | EvaluatR | EvaluatR | Which kinds of data the user has, with the user's statements about them | **Draft, still to be specified in full** |

### Rules for every hand-over file

1. **JSON, read as data.** Not YAML, which can carry executable tags. Not an R object file, which runs code when read. Where documents 04, 08, 09 and research/13 say `design.yaml`, `codebook.yaml` or `datadesign.yaml`, read the JSON files described here.
2. **One envelope.** Kind, format version, the tool and version that made it, the time, a checksum of the contents, then the contents. A tool reads its own format version and older versions it knows. A newer file is refused with "made by a newer version of …".
3. **Checked before use.** R checks every field against a written list: name, type, allowed values, length. An unknown field, a wrong type, a missing field or a repeated key refuses the whole file, with the reason shown. Nothing is used from a file that fails. JSON is read with automatic simplification switched off, and numbers are checked against stated ranges. In the design declaration, a question the user cannot answer is stored as `not_known`. That is a value, not a missing field, so a half-finished declaration can be saved and loaded again.
4. **Size cap.** One megabyte. The size is checked before the file is read. The file name and type reported by the browser are not trusted. These are small files; a large one is a mistake or an attack.
5. **No microdata, ever.** No row, no respondent's value, no minimum or maximum, no open-text answer, no cell small enough to point to a person. "Small" is the disclosure threshold set by your agency, which is separate from the reliability threshold in [16](16_report_rules.md), with further cells held back where one could be recovered by subtraction. A test builds each kind from data with planted values and checks none appears.
6. **Text in a file is data, not instruction.** Text from a file that reaches a model is fenced, as a chat message is. Text shown on screen or in an exported report is escaped, so markup arrives as visible characters. A test plants a tag in a question's wording and checks this. A file made by one tool is not trusted by the next because of where it came from.
7. **The checksum covers the exact bytes of the contents block**, and is checked against those bytes before the contents are parsed. It shows only that the file was not damaged or edited by accident. It does not show who made it, and the page says so. A user can hand-write a file. The field-by-field check in rule 3 is the protection. If the checksum proves fragile in testing, drop it.
8. **The data-fingerprint rule applies to two kinds only: the design declaration and the quality profile.** Each records the column names, the row count and a hash of the data file.

| On loading | Action |
|---|---|
| Column names or row count differ | The file is refused, with the reason |
| Names and row count match, file hash differs | A warning. The user may override it, and the override is recorded |
| All match | Used |

This stops last year's quality profile being attached to this year's report, when the columns or the row count changed. It does not stop it when both are the same and the user overrides the warning. A hash of the whole file also links reports made from the same file, which matters if a file leaves your agency.

The other kinds carry no data fingerprint. QuestionR and ExpeRt never see the data file. Question flags carry a questionnaire fingerprint instead. For the codebook and data design, no matching rule is decided; at the least, every variable they name must exist in the data.

### What each file holds

#### Design declaration

A wrongly declared design is the main risk in EstimatoR, so every field has a test and a consequence. The fields map to the survey package's `svydesign()` and `svrepdesign()`. I read their help pages for version 4.5. The tests in the last two columns are my proposals and are not built.

"Refused" means the tool will not run. Where only part is blocked, the table says which part.

**`not_known` is allowed in every design field, tables included**, even where a row does not list it. For a table, such as `stages`, `strata`, `fpc`, `rscales` or `control_totals`, either `none` or `not_known` may stand in place of the rows. The last column says what `not_known` leads to. A declaration with such answers loads, but EstimatoR does not run while one of them is refused.

**Two notes, so that two tools rebuild the same design:**

- `stages` and `strata` hold the design **as declared**, before R adds a stratum for a certainty cluster or a survey round. The design as R rebuilt it is in the run record only.
- Identifier columns are allowed in design fields. Cluster and unit numbers are often near-unique.

In EstimatoR, only the user's own control sets a design answer. The chat cannot (awaits decision 16 in 19).

Checks named by a letter and a number, such as W1 or F2, are in [19](19_estimator_specification.md) section 5.

**All designs**

| Field | Type; allowed values | Required when | What R tests | If not known |
|---|---|---|---|---|
| `variance_route` | one of `design` (strata and clusters), `replicate` | Always | The matching block below is complete and the other is empty. `none` counts as an answer | Refused |
| `design_assumed` | `yes`, `no`; with the user's typed reason when `yes` | Always | `yes` means the user answered "I only have a weight", or there is no document, a `simple` design and unequal weights (check A1). Then `variance_route` is `design`, `design_type` is `simple`, and `stages`, `strata`, `fpc` and `certainty_units` are `none`. The tool stops until a reason is typed (check A1), even if a document is named. Means and proportions then run with a warning. Totals and counts are refused (awaits decision 12 in 19) | Refused |
| `design_type` | one of `simple`, `stratified`, `cluster`, `multistage`, `replicate_only` | Always | Agrees with the fields filled: stratified has strata, cluster has ids. `simple` with no stages, strata or fpc is allowed when `design_assumed` is `yes`. First-stage clusters drawn with unequal chances and without replacement (the package's `pps` and `variance` arguments) are refused, unless the document tells users to treat them as drawn with replacement. `first_stage_draw` records this | Refused |
| `weights` | one column name | Always. The package can also work without weights; version 0 does not | Numeric; none missing; none negative (the package accepts these, run in [04](04_expert_and_estimator.md)); zeros counted and reported. R checks for missing weights itself, on both routes (W1). The package's `na_weights = "fail"` belongs to `svydesign()` only. `svrepdesign()` does not stop: it gave a wrong mean and only a warning about object length (19 section 5). If the document says rows with no weight are not in the sample, the user may go on with a recorded reason. R then sets the weight, and every replicate weight, to zero. No row is deleted | Refused |
| `weight_scale` | `population`, `sample`, `not_known` | Always | The sum of weights is shown. `population`: the user names the population and approves the sum. If the sum is within 1% of the number of cases, the tool stops (W5). `sample`: the sum is within 1% of the number of cases. Rows with weight zero are not cases | Totals, counts and weighted population sizes refused. Means and proportions run, and the report says the scale is not known |
| `calibrated` | `yes`, `no`, `not_known` | Always | If `yes`, `calibration_controls` must be filled | The report says standard errors may not reflect calibration, and all totals and counts are refused |
| `calibration_controls` | list of column names or short descriptions; `calibration_details` as text | `calibrated` is `yes` | Named columns exist | All totals and counts are refused, unless `replicates_calibrated` is `yes` |
| `replicates_calibrated` | `yes`, `no` | `calibrated` is `yes` and the route is `replicate` | None possible. `yes` means the adjustment was repeated for every replicate, so the replicate weights carry it | As `no` |
| `control_totals` | table of the population figures the weights were adjusted to; or `none` | `calibrated` is `yes` and `replicates_calibrated` is not `yes` | The weights already reproduce each figure within 0.1%, or the tool stops. With the table, R builds the calibration into the design | As `none`: the report says standard errors do not reflect calibration, and totals and counts of control variables are refused |
| `match` | object, described under "The `match` object" below | Always | R recomputes our values on the loaded data and compares them by the rule in 19 section 6. A `failed` match blocks all estimates and the export (awaits decision 2 in 19) | Treated as not matched. The report says "Design declared, not matched" |
| `documentation` | text: the survey document the declaration was taken from | Always; "none" allowed | Length only | The report says no documentation was named |
| `documented_cases`, `documented_strata`, `documented_clusters` (first stage) (awaits decision 3 in 19) | a whole number each, or "not documented" | Always | Compared with the file and with the design as declared (check C1). A difference stops the tool until it is corrected or the user gives a reason, which the report prints. This is the best check found against missing clusters | A warning: the counts were not compared |
| `random_selection` | `yes`, `no`: was selection random at every stage | Always | None possible. `no` is refused, because design-based standard errors do not apply | Refused |
| `rounds` | `one`, `independent`, `linked`; with the round column, `codes_restart` (do cluster codes start again in each round) and `weights_divided` (were the weights divided for joining) | Always | `independent`: on the strata route, R adds the round to the strata, and cluster codes must not repeat across rounds unless `codes_restart` says so. On the replicate route R adds nothing, and the document must say the replicate weights may be used on the joined file, or the tool stops. `linked`: a cluster keeps one code over rounds, and round is not a stratum. If the weights were not divided, totals and counts over all rounds are refused; those for one round are allowed | Refused |
| `second_phase` | `yes`, `no`: was a second sample drawn from the first | Always | `yes` is refused on the strata route. On the replicate route it is allowed if the document says the replicate weights cover both phases | A warning |
| `data_fingerprint`, `confirmed_at` | column names, row count, file hash; time | Always | Rule 8 | Refused |
| `source_class` | `public_use` (public-use file), `restricted`, `internal` | Always | The user states it; R cannot check it. `restricted` is always refused. For `internal`, the tool will not run until your agency's disclosure threshold is set ([16](16_report_rules.md) rule 9) | Not stated: no analysis |
| `public_source` | text: the producer and the address of the public file | `source_class` is `public_use` | The user states it; R cannot check it | The file cannot be chosen until it is given |
| `model_approval` (approval to send labels and aggregates to the model provider) | `yes`, `no` | Always | The user states it; R cannot check it. The model is on only if this is `yes`. See [16](16_report_rules.md) rule 9 | Missing or `no`: the model is off. A file without the field is also refused (rule 3) |
| `model_approval_note` | text: who approved, the date and what it covers | `model_approval` is `yes` | The user states it; R cannot check it. The names in it are never sent to the model | Not decided |
| `warnings_accepted` | list of the warnings the user accepted | A warning was accepted | The report prints each warning | Not applicable |
| Reasons and page references (field names not set yet) | the user's reason for going on after C1; the same for W1; a page reference for each field changed after a failed match | When each case arises | Present | The tool stops until they are given |

**Strata and clusters** (`variance_route` is `design`)

| Field | Type; allowed values | Required when | What R tests | If not known |
|---|---|---|---|---|
| `stages` | ordered list of cluster columns, first stage first; `none` for no clusters (`ids = ~1`) | Always | Columns exist, none missing; each later unit falls inside one earlier unit, allowing for `nest` | Refused |
| `strata` | list of stage and column; or `none` | Always; rows are needed for stratified designs | Columns exist, none missing | Refused if the design type says stratified |
| `nest` | `yes`, `no` | Strata and clusters both present | Whether cluster codes repeat across strata. The tool asks and never sets it silently | Refused if codes repeat; otherwise it makes no difference |
| `first_stage_draw` | `equal`, `unequal_with` (unequal chances, with replacement), `unequal_without` (unequal chances, without replacement) | Always, unless `design_assumed` is `yes` | Anything but `equal`: no `fpc` is accepted. `unequal_without` runs only if the document tells users to treat the clusters as drawn with replacement; otherwise refused | No `fpc` is accepted, with a warning |
| `fpc` | per stage: column and form (`population_size`, `sampling_fraction`); or `none` | Always; `none` allowed | Stage 1: constant within stratum. Later stages: constant within the unit selected at the stage before (and within that stage's stratum, if there is one). If a size varies where it should be constant, the package only warns, at stage 1 and at stage 2, so the tool stops by itself (F2). Size at least the number of units sampled there, or fraction above 0 and at most 1 (F1). A value for every declared stage, or for none (F3). The help page says that with `fpc` for fewer stages than `stages`, later stages are treated as complete. When run, the package warned they were treated as with replacement, so the tool refuses the case. If the last declared stage is a cluster with an `fpc`, `last_stage_complete` must be answered (F4). With no `fpc`, sampling is treated as with replacement and only the first stage is used. The runs are in 19 sections 5 and 14 | Kept as `not_known`, run as `none`, and the report says so |
| `last_stage_complete` | `yes`, `no`: was everyone in each selected cluster taken | The last declared stage is a cluster with an `fpc`, or a certainty cluster | `no`: declare the next stage, or drop the `fpc` | As `no` |
| `certainty_units` | column marking clusters sampled with certainty; `none`; `not_known` | Clustered designs | Every stratum with one cluster is either marked, or handled by `single_cluster`. The user only marks the cluster. R gives each marked cluster its own stratum when it builds the design, as 19 section 4 describes. If units were drawn inside a marked cluster and no later stage is declared, the tool stops | Any stratum with one cluster stops until the user chooses |
| `single_cluster` | `fail`, `remove`, `adjust`, `average` (the package option `survey.lonely.psu`) | Strata or clusters present | Clusters per stratum, overall and inside each group. The separate option `survey.adjust.domain.lonely` is not a field: version 0 fixes it at `FALSE` | `fail`, which is the default |

**Replicate weights** (`variance_route` is `replicate`)

| Field | Type; allowed values | Required when | What R tests | If not known |
|---|---|---|---|---|
| `rep_columns` | list of column names | Always | Exist, numeric, none missing | Refused |
| `rep_type` | `BRR`, `Fay`, `JK1`, `JKn`, `bootstrap`, `ACS`, `successive-difference`, `JK2`, `other` | Always | One of the package's values | Refused |
| `combined_weights` | `yes`, `no` | Always | Sizes of replicate weights relative to the main weight agree with the answer | Refused |
| `rho` | number from 0 to below 1 | `Fay` | Present. I ran it without: the package stops | Refused |
| `scale`, `rscales` | one number; one number per replicate | `other`, `JK1`, `JKn`, `bootstrap`. Not allowed for `BRR`, `Fay`, `ACS`, `successive-difference`, `JK2`, where the help says they are ignored or set automatically. For `Fay` the package ignored a supplied `scale` with no warning when run (by the checker, and again in `data/fix2_stage2_fay.R`), so the tool must refuse it itself | Lengths match. The tool refuses to default them: I ran `type = "other"` without them and the package warned, set the scale to 1 and carried on | Refused |
| `bootstrap_average` | whole number | Bootstrap weights that were averaged | Positive | Refused if the documentation says they were averaged |
| `mse` | `yes` (centred on the full-sample estimate), `no` (centred on the replicate mean) | Always | Set explicitly. The package's default is an option (`no` unless changed), and it sets `yes` itself for `ACS` | Refused |
| `rep_fpc`, `rep_fpctype` | one number per replicate; `fraction`, `correction`; or `none` | Only for `other`, `JK1`, `JKn` | Length matches | `none` |
| `degf`, `degf_source` | whole number of at least 1, or `not_documented`; text | Always | Positive | The package's count is used and flagged in the report. I ran it: the package does not recount a declared value for a subgroup. So for a group the tool uses the smaller of the declared value and the package's count ([16](16_report_rules.md) rule 14) |

Degrees of freedom for strata-and-cluster designs are not a field. R counts them for each group.

Some things [16](16_report_rules.md) needs are not properties of one design, so they belong in the run request, not here: which subgroup is estimated; and, for two rounds, whether the samples are independent (or what is needed to compute their covariance) and whether the wording, the mode and the sample design stayed the same. What the request says about independence must agree with `rounds` above. Imputation flags belong in the codebook.

A test will list every input used by a rule in 16 and check that each has a field in this declaration, the codebook or the run request. 19 section 7 proposes the fields of the run request.

**Run record only, never handed over:** working columns, encoding, the run request, review choices, title, group names, the hash of the final text, the survey's short name, the design as R rebuilt it, and all stamps (the hashes that tie an approval to what was approved before it).

The package also accepts an argument that names the variables the weights were adjusted to (`calibrate.formula`). It needs the control columns in the file, not the control totals. On the school samples it gave the true standard error for post-stratified weights (406,293) and came within 0.6% for raked weights (398,131 against 400,603). Trimmed weights are not tested (19 section 4). Proposed: use it for post-stratified and raked weights when the control variables are known but their totals are not, and call the standard errors approximate (awaits decision 7 in 19). Until then, the `control_totals` row applies as written.

**The `match` object**

| Part | Holds |
|---|---|
| `choice` | `figures`, `none_exists`, `did_not_look` |
| `status` | `failed`, `not_reproduced`, `matched`, `matched_estimates_only`, `no_published_figure`, `not_attempted`. 19 section 6 says when each applies. `matched` needs at least one published standard error compared (awaits decision 4 in 19) |
| `figures` | Up to three. The parts of each are in the next table |
| `attempts` | One entry for every failed match: time, figure, both results where they may be shown, design stamp, fields changed since, page reference |

| Parts of each figure | What they are |
|---|---|
| `statistic`, `variable`, `category`, `group` | What was estimated. `category` says which one a proportion or count is about, and is empty otherwise. Counts are not compared yet (awaits decision 11 in 19) |
| `source`, `page`, `weight` | Where it was published, and the weight used |
| `published_value`, `unit`, `step` | The figure as printed, its unit and its rounding step |
| `published_se`, `se_step`, `se_method`, `se_fpc`, `se_single_cluster` | The published standard error, its rounding step, and how it was computed |
| `our_value`, `our_se` | Our results |
| `value_result`, `se_result` | The outcome of each comparison |
| `can_tell_strata`, `can_tell_clusters`, `can_tell_fpc` | Whether the figure can tell that design fault apart |
| `refused` | Why it was not compared |
| `withdrawn`, `reason` | Whether the user withdrew it, and why |

- `our_value` and `our_se` stay empty when [16](16_report_rules.md) rule 1, having no degrees of freedom (16 rule 2), or the disclosure threshold holds them back. They also stay empty for a figure sent to review, until the user chooses to show it. That choice is kept with the review choices, so it does not end the match approval.
- Published numbers are stored as text, so trailing zeros survive.

#### Question flags

**One row for every question reviewed, with zero or more flags.** Questions with no flag are the comparison group in [18](18_flag_to_data_crosswalk.md).

For the file as a whole:

- The rule set and version in force.
- A questionnaire fingerprint: a hash of the wording as reviewed.
- The date of the review.
- A slot for the fieldwork start date.
- A slot for "had anyone seen results when this was written": yes, no, unknown.
- Flags about the questionnaire as a whole, each with the question ids it concerns.

For each question:

- Question id and position.
- Question type.
- Who is asked (the base).
- Wording as reviewed.
- An empty slot for wording as fielded.
- A "revised after review" marker.
- Whether the review returned a result. A question the model did not return is "not reviewed", never "no flags".
- Flags, possibly none. Each has the fault, the rule it broke, the words quoted from the question, the response step affected, and "fix" or "consider".
- For each flag, **the hypothesis it implies for the data**, from a closed list: same answer down a grid, high item nonresponse, agreeing regardless of content, rounding to round numbers, picking the first option, and so on.
- An empty slot for the variable name. The user fills it in EvaluatR.

QuestionR does not produce all of this today [read in `QuestionR/www/reviewer/evaluate.md` and `R/review.R`]. Its reply has no question type or base: question kinds are ticked for the whole questionnaire, and the base sits in bracketed programming text. Both need a new field that the user confirms, with "unknown" allowed.

The dates and the two slots record what the user says. They do not prove the prediction came before the data were seen.

#### Quality profile

- The design declaration's fingerprint and the data fingerprint.
- Which kinds of data the user declared having (D0 to D9 in [09](09_questionr_and_evaluatr.md)).
- One entry per indicator: its name, the calculation and version that produced it, the value, its standard error where one exists, the number of cases, and a status.
- Status is one of: **computed**, **computed with a caveat** (the caveat in words), **refused** (the reason in words), **held back** (small cell).
- No total. No score. No ranking. The format has no field for one, so a later version cannot add one without a visible format change.

#### Calculation request

- The calculation's name and version.
- Variable roles, not variable names: "an outcome", "a grouping variable". The user maps them to their file in the receiving tool.
- The passage ids ExpeRt cited when suggesting it, and the library version.
- No data and no data fingerprint.

#### Codebook (draft, still to be specified in full)

EvaluatR's skip-aware indicators and the labels in EstimatoR's report both depend on it. The first list comes from research/13 and [16](16_report_rules.md):

| Level | Fields |
|---|---|
| Per variable | name; label; type (number, category, date, text); `type_choice_reason`, for a variable with 3 to 10 values; value labels; `category_source` (label set, or answers); missing codes, split into refusal, don't know, legitimate skip and other; skip universe (who should have answered); imputation flag column; scale direction and reverse keying; scale or item-set id; grid id; eligible for heaping checks; `zero_means_none`; open-text marker; identifier marker |
| Per file | `row_is` (what one row is: a person, a household, a visit); where the codebook came from; when the user confirmed it |

The codebook file leaves out the value labels of cluster, identifier and open-text columns, which often name schools or interviewers. A stratum column that the user approves as a category keeps its labels (19 section 3).

Proposed: the user fills it, pre-filled from a labelled data file or an imported codebook where possible. An indicator that respects skips is refused without a skip universe. A column marked open-text or identifier is never summarised for a model. chaRt's codebook format cannot be reused. It is YAML and can hold a column's quartiles and levels, which breaks rules 1 and 5 (19 section 3).

#### Data design, D0 to D9 (draft, still to be specified in full)

One entry per kind of data in [09](09_questionr_and_evaluatr.md): present (yes or no), the user's statements, and the columns or files it needs. A kind not stated is treated as absent, and its indicators are refused.

| Code | First fields |
|---|---|
| D0 | Declared by loading the respondent file and codebook |
| D1 | Timing columns, device, interviewer id, breakoff point |
| D2 | Disposition column, AAPOR edition, method for the eligibility rate, base weight, variables known for nonrespondents |
| D3 | Linking id; "the second measurement was independent" |
| D4 | "Cases were assigned to interviewers at random"; pool variable |
| D5 | Source of the record check; consent marker |
| D6 | Arm column; what was randomised |
| D7 | Trait and method for each item |
| D8 | Outside figures, each with source and standard error |
| D9 | Edit and imputation flags, double-coded cases, linkage review |

### ExpeRt's part (draft)

| Question | Proposal |
|---|---|
| What ExpeRt writes | Calculation requests only |
| Numbers | It never states a number computed from the user's data. It receives no data file, and a tool's results are not sent back to it |
| How another tool points to a passage | A link or reference carrying the passage id and the library version. This is not a hand-over file. ExpeRt checks the id against its own list before using it |
| A passage id that no longer exists | ExpeRt says so and names the library version asked for |
| "Why this method" where the library has nothing | The tool shows its own indicator card's citation. [09](09_questionr_and_evaluatr.md) says ExpeRt should abstain on several EvaluatR topics |

Not decided: when in a chat a request is offered, and how "never states a number" is tested. A user can type a number into the chat; the rule covers numbers the suite computed.

## Part 2 · The department folder

### What it is

One folder in DrSvyR, beside `template/`, holding everything the tools must agree on.

```
department/                master copy
  R/                       department_*.R: calculations and hand-over read, write, check
  data/
    roster.json            who works on which error source, and who reviews whom
    skills/                one file per skill, each tied to passages in the library
      report_writing.md    the reporting skill; a stand-in until you supply yours at work
    formats/               the hand-over field lists
  tests/                   tests for all of the above
```

| Master | Copy in each tool that uses it |
|---|---|
| `department/R/department_*.R` | `R/department_*.R`, and listed with the contract's shared files |
| `department/data/…` | `data/department/…` (data files only, no R code) |

Code cannot sit under `data/`: DrSvyR's rules keep R code in `R/` and assets in `www/` or `data/` [I read `DrSvyR/CLAUDE.md`]. `data/` also keeps skill files private, since `www/` is served to anyone who can open the app.

The reporting skill has one path: `data/department/skills/report_writing.md`, which matches `skills/report_writing.md` in [10](10_estimator_report.md).

### How tools use it

The same way they use `template/` today [same source]:

- The master copy lives in `department/`. It is changed there first.
- Each tool holds its own copy of the parts it uses, because Connect uploads one app folder.
- A new contract rule checks that each tool's copy matches the master, byte for byte. It **fails** when the master folder is missing, and is broken on purpose in a test to show that it fails.
- Home is outside the contract, so it gets a short test of its own that does the same check.
- A change to `department/` travels on its own branch, is copied to every tool that uses it, and every tool's free test is run before it merges.

This keeps your rule against package scaffolding. It also means a calculation cannot differ between EvaluatR and EstimatoR without a test failing.

### Which tool takes which part

| Part | ExpeRt | QuestionR | EvaluatR | EstimatoR | Home |
|---|---|---|---|---|---|
| Roster | Yes | Its three specialists | Its four | Its three | Names only, for the page |
| Skills | All | Measurement | Quality | Estimation, reporting | None |
| Calculations | Names and descriptions only | None | Quality indicators; design effects from EstimatoR's calculation | Estimates, variance, contrasts | None |
| Writes | Calculation requests | Question flags | Design declaration, quality profile, codebook, data design | Design declaration, codebook | None |
| Reads | None | None | Calculation requests, question flags, design declaration, codebook, data design | Calculation requests, design declaration, quality profile, codebook | None |

### Registered calculations

A calculation is the only way a number computed from data reaches a screen or a report. Each one has:

- A name and a version, for example `weighted_mean@2`. Every number shown carries them.
- A fixed list of inputs, by role.
- A refusal list: the conditions under which it returns "refused" with a reason, in place of a number.
- A test against a published value, such as an example in the survey package's documentation, or against a hand-worked answer.
- A version that goes up whenever its result could change. Old reports keep the version they were made with. A changed calculation gets a new function, for example `weighted_mean_v2`, and the old one stays in the same file (awaits decision 13 in 19).

The model can ask for a calculation by name. It cannot write one, change one, or do arithmetic in its place.

### One thing to settle [open]

**Whether ExpeRt joins the full contract.** Today it holds only four shared files, because its page is a chat with no fields. It needs the hand-over code in `R/` to write requests. My recommendation: leave it outside the full contract and apply the department copy check to it.

## What I am unsure of, and what is not checked

- Whether users will tolerate downloading and loading files between tools. It is the cost of separate apps. Each tool should name the file it expects and say where it comes from. The fallback is a shared folder on the work server that both tools can read, which needs the server's owner to agree.
- The closed list of hypotheses for the question flags is not settled. [18](18_flag_to_data_crosswalk.md) is a first draft that needs your review.
- The design declaration field table has not been built or run against real survey documentation. I recommend doing that on three public files you know, one of them with replicate weights, before any code depends on it.
- No one has checked whether the work server runs several R processes for one app, or whether `digest` or `openssl` is available there for hashing.
- The reading tests in rule 3 are not written or run.

**My recommendation:** approve the six rows of the first table, the eight rules and the department layout. The codebook, data design and ExpeRt sections are drafts. Finish the codebook before EstimatoR is built, because its labels and imputation flags come from it. Finish the data design before EvaluatR is built. Finish ExpeRt's part before it writes its first calculation request.

## Change history

- After the critic's review ([research/19](research/19_redteam_home_and_handover.md)): checksum defined over exact bytes; data fingerprint given two levels; R code moved out of `data/`; the copy check fails when the master is absent; file text escaped; version rule and safer JSON reading added. The critic read code and ran nothing for the JSON points.
- After the audit ([research/20](research/20_plan_audit.md)): those changes are now in the body; question flags carry every question reviewed; the fingerprint rule covers two file kinds only; the reader and writer tables agree; the design declaration is a field table checked against survey 4.5 help, with short runs in `data/fix_15_design.R`; codebook, data design and ExpeRt's part added as drafts; one path for the reporting skill.
- After the check ([research/21](research/21_corrections_check.md)): the `fpc` test now works stage by stage, so a correct two-stage design passes.
- The closing recommendation now asks for the codebook before EstimatoR is built.
- `Fay` added to the types that may not be given `scale` or `rscales`.
- The list of run-request facts now includes the confirmations about two rounds that 16 rule 8 needs.
- The `calibrated` row now states its own test instead of pointing to "the two rows below".
- Where calibration or its control variables are unknown, counts are refused as well as totals, as in 16 rule 15.
- Two fields added to the design declaration: `source_class` and `model_approval`. The model is off unless approval is `yes`.
- **22 December 2026, after a check across 15, 16 and 17.** `rounds`: counts are refused with totals when weights were not divided. `degf`: for a group the tool uses the smaller value, as 16 rule 14 says. `match`: no degrees of freedom is a third reason our value stays empty (19 section 6).
- **22 December 2026, to agree with draft 4 of [19](19_estimator_specification.md).** Lines marked "awaits decision" wait for the owner's answer in 19 section 14.
  - Fields added from 19 section 4, "Fields 15 must add", because without them EstimatoR cannot reach its own refusals: `public_source`, the three documented counts, `random_selection`, `rounds`, `second_phase`, `first_stage_draw`, `last_stage_complete`, `design_assumed`, `replicates_calibrated`, `control_totals`, `model_approval_note`, `warnings_accepted`, and the reasons and page references.
  - `not_known` is allowed in every design field, so a half-finished declaration loads again (19 sections 4 and 14). It replaces `unknown` in `weight_scale`, `calibrated` and `certainty_units`.
  - `match` is now an object with up to three figures and a list of failed attempts, because one mean cannot test a variance design (19 sections 4 and 6).
  - `adjust_domain` removed, because version 0 fixes that option at `FALSE` (19 section 4).
  - Two notes added: the design is held as declared, and identifier columns are allowed in design fields (19 section 4). A line says the chat cannot set design answers (19 section 2).
  - The `fpc` row corrected: the package only warns when a size varies, and treats stages without a size as with replacement (19 sections 5 and 14).
  - The `weights` row corrected: `na_weights` belongs to `svydesign()` only, so R checks both routes (19 sections 3, 5 and 14).
  - Unequal chances without replacement are refused unless the document says to treat them as with replacement (19 section 14).
  - `restricted` is always refused, and an empty `source_class` means no analysis, as in 16 (19 section 14).
  - The `certainty_units` row and the `calibrate.formula` paragraph now give what 19 section 4 found by running.
  - Codebook fields added: `row_is`, `zero_means_none`, `category_source`, `type_choice_reason`. A list of what stays in the run record was added (19 section 4).
  - `design_assumed` is also `yes` when there is no document, a `simple` design and unequal weights, so that case cannot skip check A1 (19 sections 4 and 5).
  - The `weight_scale` row now gives the 1% test and the stop when a `population` sum is close to the number of cases (19 section 4, question 8, and section 5, W5).
  - The codebook file leaves out value labels of cluster, identifier and open-text columns, because they often name schools or interviewers. chaRt's codebook format is ruled out (19 section 3).
  - Old versions of a calculation stay in the same file as separate functions (19 section 7).
