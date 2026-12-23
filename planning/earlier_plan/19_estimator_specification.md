# 19 · EstimatoR specification

22 December 2026. Draft 4, after three reviews and three checks. Nothing here is built.

## The short version

EstimatoR takes one survey file and the sample design you declare. R computes means, proportions, totals and differences between groups, with standard errors, and exports a report. It refuses files you do not state are public-use, calculations not on its list, and any design with an open fault. It never says a design is right.

**The central risk.** A wrongly declared design can leave the estimate right and make its standard error confidently wrong. The survey package often gives no warning. On the public school samples [run 07]:

| Mistake | Right standard error | Wrong one |
|---|---|---|
| Clusters left out, mean score | 23.54 | 7.82 |
| Clusters left out, total enrolment | 932,235 | 169,119 |
| Only a weight declared, mean score | 30.10 | 20.02 |

R catches broken declarations: missing codes, impossible population sizes, replicate weights that contradict their stated method. It cannot catch a plausible wrong one by itself. The best protection is to type in the numbers of cases, strata and clusters from the user guide. With no such numbers and no published figure, nothing here catches a missing cluster.

**Match** compares our figure with one the producer published from the same file. A matched mean supports the weight column. It says nothing about the standard error. A matched standard error usually finds missing clusters. It often misses others: with one decimal printed, missing strata passed on 11 of 20 variables [run 07].

**The model.** The first release has none. Later, R sends only your messages, approved names and labels, the state of the answers, a few counts, and rounded estimates the rules allow. Never a row. In version 0 the chat cannot fill in any part of the design.

| Your decision (number in section 14) | My advice |
|---|---|
| 1 · A shared gate before any model use? QuestionR, svysegment and chaRt must then be tested again | Yes. Build without the model first |
| 2 · Does a failed Match block the report? | Yes, with a recorded way out |
| 3, 4 · Ask for the documented counts, and a published standard error before "matched" covers the design? | Yes |
| 7 · Approximate standard errors for adjusted weights? | Yes, labelled |
| 8 · Refuse differences of totals and counts? | Yes |
| 11 · Which rule decides if a count is shown? | The cautious one. No counts until you decide |
| 12 · Allow a file with only a weight? | Means and proportions, with a warning |
| 15 · Build small-cell suppression now? | Yes, tested with a test threshold |
| 16 · Close the whole design to the chat? | Yes |
| 5, 6, 9, 10, 13, 14 · Smaller matters | As section 14 says. For 10, name three files |

## How to read this page

The page covers file intake, the design interview, Match, and turning a request into a calculation. The statistical rules are in [16](16_report_rules.md), cited by number. The hand-over files are in [15](15_handover_and_department_folder.md).

| Label | Meaning |
|---|---|
| **[run 00]** to **[run 11]** | I ran it in R 4.6.1, survey 4.5, on the public school samples or on random numbers. The number is the script in `data/`: `est_00_env.R`, `est_01_checks.R`, `est_02_replicates_and_silent.R`, `est_03_match_and_request.R`, `est_04_files.R`, `est_05_more.R`, `est_06_patterns.R`, `est_07_after_review.R`, `est_08_shared_code.R`, `est_09_memory.R`, `est_10_draft3.R`, `est_11_draft4.R` |
| **[read]** | I read it in the file named |
| **[mine]** | My judgement. Every limit, message and design choice without another label is also mine |

| Word | Meaning |
|---|---|
| **Stratum** | A part of the population sampled separately |
| **Cluster** | A group sampled as a unit, such as a school district. A **certainty cluster** was sure to be selected |
| **Finite population correction (fpc)** | Makes the standard error smaller when a large share of the population was sampled |
| **Replicate weights** | Extra weight columns that give a standard error without the design columns |
| **Degrees of freedom** | How much information the standard error itself rests on |
| **STOP**, **WARN** | STOP: no estimate is made. WARN: you may go on, and the report prints the warning |

## 1 · What it is for, and what it refuses

| It does | It refuses, in version 0 |
|---|---|
| Takes one respondent-level file and the design you declare | Internal files, until your agency's disclosure threshold is set. Restricted files, always (16 rule 9) |
| Computes means, proportions, totals, and differences between groups, with standard errors. Counts too, once decision 11 is made | Ratios, rates, medians, regression, trends over more than two rounds (16 rule 13) |
| Tests the declaration, and matches it to a published figure where one exists | To say that a design is right |
| Exports a report, with every number made by R | To let a model produce, change or round a number |
| Makes every number, table and figure with no model | Building weights, imputing, or choosing a design for you |

**Three limits.** The report and the Methodology page print them too.

1. **A wrong design gives a confident wrong standard error.** Section 5 shows what R cannot see, and section 6 what Match misses.
2. **"Public-use only" is your word.** R records it and cannot check it. Uploading a file already puts it on the server.
3. **Version 0 gives the tables of a real report no disclosure protection.** Public-use files have no threshold here, so small case counts and missing counts are printed. The suppression code will be there, but hides nothing until a threshold is installed (section 10).

## 2 · The pages, the stages and the fields

The template's contract requires three pages, a chat docked on the right, and one Approve button that only the shared chat draws [read: `template/tests/contract.R`, rules 2, 4, 9, 14 and 16]. Where 16 says "you confirm", you press that Approve for the stage. It works with no model.

| Page | What is on it |
|---|---|
| **Start here** | What the tool does, the key box, three steps, who decides what. All in the shared layout |
| **Estimate** | The boxes for your own material, six stage cards, the results, the downloads |
| **Methodology** | What the tool is, the error sources it does and does not address, tests and their results, what was not tested, the wrong declarations R cannot detect (section 5), and the three limits in section 1 |

**Text for Start here** (67 words; the limit is 70 [run 07]): "Takes a public-use survey file and the sample design you declare. Computes means, proportions, totals and differences between groups, with standard errors, in R. Checks the design where it can and says where it cannot. Exports a report with tables, figures, limits and the R code. The tool cannot tell whether your file is public-use. Do not upload anything else: uploading already puts it on the server."

**The three steps:**

1. State where your survey file came from, then choose it.
2. Answer the interview about the sample design, and press Approve after each stage.
3. Choose your estimates, read what R found, and download the report.

### Six stages

| Stage | You approve | R then does |
|---|---|---|
| `data` | Source, working columns, codebook | Deletes the uploaded copy from disk. Keeps the whole table in memory |
| `design` | The declaration and any warnings | Builds the design object |
| `match` | The published figures, or that you have none | Records the outcome. Drops every column that is neither a working column nor part of the design |
| `request` | The list of estimates and comparisons | Lists what will be held back, then computes |
| `review` | Show or hold each flagged estimate, and each Match figure sent to review; group names | Fixes the rows that the text may use, so review comes before the text |
| `report` | Title and final text | Scans the file, then offers the download |

**Stamps.** The shared code stores an approval with the values of its own stage only. When I changed the weight after approving Match and approved the design again, the old Match approval came back by itself. So each stage holds a **stamp**: a short hash of its own table and of everything approved before it. That stopped it [run 08].

### How each input is held

The shared field engine cannot hold a table and refuses an empty list [run 08]. It sends every field's value to the model, and R's own summaries write field values into the chat [run 08, 10]. So:

- **A field holds only what may be sent:** a choice from a closed list, a hash, or your own title and description of a row.
- **Everything else is an R table outside the engine**, with a stamp field that stands for it.

| Input | Held as | Who may fill it |
|---|---|---|
| `source_class`, `model_approval` | Choice fields, in boxes always on the page (`own_box`) | You. Closed to the chat |
| `data_file` | A field in a box. Its value is a short hash, never the file name | R, when you choose a file |
| `public_source`, `model_approval_note` | R table "source" | You. Closed to the chat |
| Design answers from a closed list (`yes`, `no`, `not_known`, a named option) | Choice fields | You. Closed to the chat |
| Design answers that are a column name, a number or words, such as `weights`, `documentation`, the documented counts, `scale`, `rho`, `degf` | R table "design answers" | You. Closed to the chat |
| `working_columns`; codebook; stages (one row each: cluster, stratum, fpc column and form); `rscales`; control totals; Match figures; request; review choices; edited paragraphs | R tables, each with a tool-built editor | You. Closed to the chat in version 0 |
| Filled, none or not known, for each design table: `stages_state`, `strata_state`, `fpc_state`, `replicates_state`, `rscales_state`, `control_totals_state` | Choice fields: `filled`, `none`, `not_known` | You. Closed to the chat |
| `match_choice` | Choice field: `figures`, `none_exists`, `did_not_look` | You. Closed to the chat |
| `source_stamp`, `columns_stamp`, `codebook_stamp`, `design_stamp`, `stages_stamp`, `match_stamp`, `request_stamp`, `review_stamp`, `text_stamp` | Text fields | R only |
| `row_is`, title | Text fields | You, or the chat in your exact words |
| `encoding` | Choice field | You, or the chat |

- **The whole design is closed to the chat in version 0.** The chat may explain a question and point to its card. Only your own control sets the answer. A check on each design field (`chat_check`) refuses every value from the chat.
- **No design field uses the engine's own "not known" part (`unknown`).** The engine accepts that value before it runs `chat_check`, so the chat could set it [run 10]. Here `not_known` is an ordinary answer on the list.
- **You answer on cards** behind the link "Fill in by hand". R's question in the chat says so. Contract rule 16 fails if inputs appear before you open that link [read].
- **Numbers are kept as typed.** A number field turns "23.540" into 23.54 [run 08].
- **"None" is a choice, not an empty table.** An empty table with no choice made is unanswered.
- **No field holds** an estimate, a file name or codebook contents. One Approve covers the whole codebook.
- Each stamp field needs a `prepare` function that loads a small example, or the contract test cannot fill the stage [read].

**Why no looser rule.** I tried two, with a stand-in for the model. With the template's own rule, "yes" to "Does the document report 183 cases?" stored 183, the file's own row count, and check C1 would then compare the file with itself [run 08]. Draft 2 accepted only words you had typed. That stopped the 183 [run 08], but one earlier "yes" to something else let the chat set `calibrated` to `yes` [run 10]. A closed field refused the value, sent alone or beside another answer, and still took it from your own control [run 10].

## 3 · File intake

### Order

1. You state `source_class`. For `public_use` you also name the producer and the address of the public file. **Only then does the file box appear.**
2. You choose the file. R reads a few rows, then the rest within the limits.
3. **On any refusal, R deletes the upload and drops the data at once**, not at the end of the session.

### Formats

| Format | Read with | Version 0 | Reason |
|---|---|---|---|
| `.sav`, `.zsav` (SPSS) | haven | Yes | Carries labels and missing codes. `.zsav` is compressed; see Limits |
| `.dta` (Stata) | haven | Yes | The same |
| `.xpt` (SAS transport) | haven | Yes | Some public files are published this way. It has no value labels, so you enter them |
| `.csv`, `.tsv`, `.txt` | readr | Yes | No labels at all |
| `.sas7bdat`, `.por` | haven can read them | No | More paths to test. Convert first |
| `.xlsx`, `.xls` | readxl | No | Header, sheet and cell types must be guessed. Save as CSV |
| `.parquet` | arrow | No | arrow at work is not known |
| `.rds`, `.rda` | base R | Never | Loading an R object can run code (15, rule 1) |
| Zip and other archives | Not read | No | Unpack first |

**Installed on this machine** [run 00]: haven 2.5.5, readr 2.2.0, readxl 1.5.0, arrow 25.0.1, data.table 1.18.6.1. Your list of packages allowed at work does not name haven or readr. svysegment and chaRt use them [read]. **Please confirm they are allowed.**

### Limits

| Limit | Value | Reason |
|---|---|---|
| File size | 200 MB | A 155 MB SPSS file with 200,000 rows and 88 columns read in about 1 second here [run 04]. Not measured on the work server |
| Rows | The setting `min_cases` (30 unless changed) to 500,000 | Below `min_cases`, 16 rule 1 holds back every mean, proportion and total. Once counts are registered (decision 11), the floor is the smaller of `min_cases` and `count_min_cases` |
| Rows times columns, whole table | 50 million cells | About 400 MB at 8 bytes a cell |
| Rows times replicate columns | 40 million | Peak memory was about 1.25 GB at 40 million cells and 2 GB at 80 million, three to four times the weights alone [run 09] |
| Working columns, without replicate weights | 200 | Only these can be named to the model |

**File size does not limit memory.** A compressed SPSS file of 0.23 MB became 229 MB in memory. So R reads 100 rows, counts the columns, then asks for one row more than the cell limit allows and refuses if it gets it. That stopped the same file at 76 MB [run 08]. Allow about 2 GB for each R process at the full limits [mine].

EstimatoR never builds replicate weights itself: on a million rows that asked for 449 GB [read: `research/16`].

### Names from the file are never code

A hostile column name in a formula ran as code [run 08]. So R renames every column on reading (`v1`, `v2`) and keeps the real names as data. All formulas use the neutral names. The attached script lists the real names as quoted text written by R's own `deparse()`, which read back unchanged [run 08].

### What is read, and what never leaves R

| Read from the file | Shown to you | May go to the model |
|---|---|---|
| Column names, variable labels, value labels | Yes | Only after the codebook is approved, only for working columns, and never for identifier, open-text or cluster columns. A stratum column goes only once you approve it as a category |
| Type, number of distinct values, number missing | Yes | Type only |
| Minimum, maximum, example values | No | Never |
| Rows | No | Never |

- A CSV has no value labels, so its category names are people's answers. Such a name goes to the model or the report only if at least 10 cases hold it (or the disclosure threshold, if higher). Otherwise it prints as "a category with fewer than 10 cases", unless you typed its label yourself.
- **The declaration, codebook file and record hold column names, identifiers included**, because 15 and 16 use them to recognise a file. They leave out value labels of cluster, identifier and open-text columns, which often name schools or interviewers. **A stratum is often also a reporting group**, such as region or school type. Once you approve a stratum column as a category, it keeps its labels, like any other category.

### The codebook step

R fills a codebook table from the file. You check **only the working columns**, and none can be used until you approve. The fields are 15's draft list plus those in "Fields 15 must add". Version 0 uses the imputation flag (16 rule 5), prints the scale direction, and says that it ignores the item-set, grid and heaping fields. chaRt's codebook cannot be reused: it is YAML and can hold a column's quartiles and levels [read: `chaRt/R/data.R`], which breaks 15's rules 1 and 5.

| Point | Rule |
|---|---|
| **What one row is** | You state it (a person, a household, a visit). The report prints it |
| **Label** | Used word for word in the report |
| **Type** | number, category, date or text. R proposes, you decide. This choice settles mean or proportion (section 7) |
| **Two values only** | STOP if a "number" has two or fewer distinct valid values. It must be a category |
| **3 to 10 values** | You must choose, and the report prints the choice |
| **Missing codes** | Each is marked refusal, don't know, legitimate skip or other |
| **Who was asked** | Required for each outcome, because 16 rule 4 treats "not asked" and "did not answer" differently |
| **Encoding** | SPSS and Stata: the file's own setting. CSV: UTF-8. If R finds text that is not valid, you choose from UTF-8, Windows-1252 and Latin-1, with up to 10 names or labels shown. readr's own guess needs `stringi`, which readr does not install [run 08], so it is not used |
| **Identifier columns** | Proposed by R from name, label and near-unique values. **Allowed in the design, and nowhere else.** Cluster and unit numbers are often near-unique, so an identifier may still be declared as a stage, stratum, round or certainty column. Blocked from estimates, groups, the model and the report's tables and text |
| **Text columns** | **Open text unless you mark it a category.** A count of different answers is not enough: the district name has only 15 values in the 183 rows of `apiclus1` [run 07] |

**Why the two-value rule.** Of 50 high schools, 2 have under 60% fully qualified teachers. As a number, the interval is −1.4% to 9.4%, and 16 shows it. As a category it is 0.5% to 13.7%, 3.3 times the estimate, and 16 rule 1 holds it back [run 07]. One share must not have two outcomes.

**A column you forgot.** Until Match is approved, any column can still be chosen. After that, choose the same file again. If its hash is the same your answers are kept, but every stage must be approved again. The codebook card says this.

### Missing-value codes: a trap found by running

| Case | What happened | What EstimatoR does |
|---|---|---|
| SPSS file with 9999 declared missing, read with `user_na = TRUE` | `is.na()` counted the 10 cases as missing, yet `svymean(na.rm = TRUE)` **used the 9999s**: mean 1,328, standard error 202 [run 04] | Reads the codes this way to learn them, then sets them to missing and removes the SPSS class before any design is built |
| The same file, codes set to missing | Mean 662, standard error 9.9 [run 04] | |
| Stata's lettered missing values | All missing on reading; the letters survive [run 04] | Keeps the letter as the reason |
| CSV with 9999 not declared | It is an ordinary number: unweighted mean 1,119 against 652 [run 04] | R flags values that look like codes. STOP until you say what each one is |

### Weights that are zero, negative or missing

| Case | Rule |
|---|---|
| Zero | Allowed, counted, reported. These rows are not cases (16 rule 3). WARN if a whole stratum is at zero |
| Negative | STOP |
| Missing | STOP. If the documentation says such rows are not in the sample, you may go on with a recorded reason. R then **sets the weight to zero, and every replicate weight too. No row is deleted** (16 rule 4). Clusters per stratum are checked again |

On the strata route, zero gave a standard error of 9.402 and deleting the row 9.403. On the replicate route both gave 26.804 [run 07].

## 4 · The design interview

**Every answer in this section is closed to the chat** (section 2). A prompt would not be enough. One shared file forbids inferring the design from column names [read: `template/www/reflexes/interviewer.md`]; another tells the model to propose values worked out from the columns, and to act on a plain "yes" [read: `chat.R`, lines 75 and 77].

"Not known" is an answer to **every** question, stored as `not_known`, so a half-finished declaration can be saved and loaded again. EstimatoR does not run with an open STOP. R collects every "not known" into one download, **"Questions for the data producer"**.

The `data` stage asks for `source_class`, `public_source` and `model_approval`. R fills `data_fingerprint` and `confirmed_at`, and the `match` stage fills `match`. Then:

| # | Question | Answers | Field | R tests at once | If not known |
|---|---|---|---|---|---|
| 1 | Which document describes the sample? | Text, or "none" | `documentation` | Length; not a pasted table | WARN: "no documentation was named" |
| 2 | How many cases, strata and first-stage clusters does it report? | Three numbers, or "not documented" | *new* | Compared with the file and the design (check C1) | WARN: the counts were not compared |
| 3 | Was selection random at every stage? | `yes`, `no` | *new* `random_selection` | None possible | STOP. `no` is refused: design-based standard errors do not apply |
| 4 | Does the file join several rounds or samples? | `one`, `independent`, `linked`; the round column; were the weights divided for joining? | *new* `rounds` | `independent`: **R adds the round to the strata** (see below). Cluster codes must not repeat across rounds, unless you say the codes start again. `linked`: a cluster keeps one code over rounds, and round is not a stratum | STOP. If the weights were not divided, totals over all rounds are refused; totals for one round are allowed |
| 5 | Was a second sample drawn from the first (two phases)? | `yes`, `no` | *new* `second_phase` | `yes`: refused on the strata route. Allowed on the replicate route if the document says the replicate weights cover both phases | WARN |
| 6 | Does the document tell you to use replicate weights, or strata and clusters? | `design`, `replicate`, or "I only have a weight" | `variance_route`, *new* `design_assumed` | Only one route is filled in. If both are offered, use the one the document recommends for analysis. "I only have a weight": see below | STOP |
| 7 | Which column is the final weight for these cases? | One numeric column | `weights` | Section 5, W1 to W6 | STOP |
| 8 | What do the weights add up to? R shows the sum | `population`, `sample`, `not_known` | `weight_scale` | `population`: you name the population and approve the sum. `sample`: sum within 1% of the number of cases | Totals and counts refused |
| 9 | What kind of sample was it? *Not asked after "I only have a weight"* | `simple`, `stratified`, `cluster`, `multistage`, `replicate_only` | `design_type` | Agrees with the later answers | STOP |

**Independent rounds.** Separate samples add their variances, so R makes each round, crossed with each declared stratum, a stratum of its own. If the codes start again, R keeps each round's codes apart. For total enrolment over two stacked school samples, the standard error worked by hand is 1,248,783 on 53 degrees of freedom. With the round as a stratum it is the same; without it, 1,341,292 on 54 [run 10]. On the replicate route R adds nothing: the document must say that the replicate weights may be used on the joined file, otherwise STOP [mine].

**"I only have a weight."** This is common and dangerous. The two-stage school sample, declared simple, keeps its mean but the standard error falls from 30.1 to 20.0. For total enrolment it falls from 799,638 to 390,914. R said nothing [run 07]. So this answer:

- sets `variance_route` to `design`, `design_type` to `simple`, `design_assumed` to `yes`, and stages, strata, fpc and certainty clusters to `none`;
- skips questions 9 to 17. The others are still asked, so a documented cluster count still stops the run through C1;
- **triggers check A1 whatever question 1 says.** Naming a document does not avoid it. You may go on only with a typed reason;
- refuses totals and counts;
- puts this on the report's second line: "The sample design was assumed, not documented. The standard errors are probably too small."

No document, a `simple` design and unequal weights have the same effect without this answer.

**If the route is `design`:**

| # | Question | Answers | Field | R tests at once | If not known |
|---|---|---|---|---|---|
| 10 | What was selected first? And within that? | Columns in order, or none | `stages` | None missing; each unit lies inside one earlier unit | STOP |
| 11 | Was the sample drawn separately within strata? | Stage and column, or none | `strata` | None missing; clusters per stratum | STOP if the type says stratified |
| 12 | *Only if a cluster code appears in more than one stratum:* do the codes start again in each stratum? | `yes`, `no` | `nest` | `no` means a cluster crosses strata, so question 11 is wrong: STOP | STOP |
| 13 | Were the first units drawn with equal chances? If not, with or without replacement? | `equal`, `unequal_with`, `unequal_without` | *new* `first_stage_draw` | Anything but `equal`: no fpc is accepted. `unequal_without`: runs only if the document tells users to treat the clusters as drawn with replacement; otherwise refused | No fpc is accepted; WARN |
| 14 | Are population sizes or sampling fractions in the file, for each stage? | Column and form, or `none` | `fpc` | Section 5, F1 to F4 | Recorded as `not_known`, run as none. The report says so |
| 15 | *Only if the last declared stage is a cluster with an fpc, or a certainty cluster:* was everyone in each selected cluster taken? | `yes`, `no` | *new* `last_stage_complete` | `no`: declare the next stage, or drop the fpc | As `no` |
| 16 | Were any clusters certain to be selected? | Column, `none`, `not_known` | `certainty_units` | How many are marked, and what is left in their old stratum. R then gives each its own stratum; you do not declare one | STOP only if a stratum has one cluster |
| 17 | *Only if an unmarked stratum has one cluster:* what does the document say to do? | `fail`, `remove`, `adjust`, `average` | `single_cluster` | **No standard error is shown.** Each option is described in words, so nobody can pick the smallest | `fail`: STOP |

**If the route is `replicate`:**

| # | Question | Answers | Field | R tests at once | If not known |
|---|---|---|---|---|---|
| 18 | Which columns are the replicate weights? | A name pattern or list | `rep_columns` | How many match, against the documented number; none missing; the main weight is not among them | STOP |
| 19 | Which method made them? | 15's list | `rep_type`, and `rho` for Fay | The pattern of the weights (check R3) | STOP |
| 20 | Do they already include the main weight? | `yes`, `no` | `combined_weights` | Average replicate against average main weight | STOP |
| 21 | What scale factors does the document give? | One number, and one per replicate | `scale`, `rscales`, `bootstrap_average` | Length, and checks R3 and R4. Not asked for types where 15 forbids them | STOP where 15 requires them |
| 22 | Is the variance centred on the full-sample estimate? | `yes`, `no` | `mse` | Always passed explicitly | STOP |
| 23 | Is a finite population correction given for each replicate? | Numbers and form, or `none` | `rep_fpc`, `rep_fpctype` | Length | `none`; the report says so |
| 24 | How many degrees of freedom does it state? | Number and source, or `not_documented` | `degf`, `degf_source` | At least 1 | The package's count, flagged (16 rule 14) |

**Both routes, last:**

| # | Question | Answers | Field | If not known |
|---|---|---|---|---|
| 25 | Were the weights adjusted to known population figures? To which variables? | `yes`, `no`; columns | `calibrated`, `calibration_controls`, `calibration_details` | All totals and counts refused |
| 26 | *Replicate route, if adjusted:* was the adjustment repeated for every replicate? | `yes`, `no` | *new* `replicates_calibrated` | As `no` |
| 27 | *If adjusted, and 26 is not `yes`:* does the document give the population figures used? | A table, or `no` | *new* `control_totals` | As `no` |

Each combination leads to one row of 16 rule 15:

| 25 | 26 | 27 | Row of 16 rule 15 |
|---|---|---|---|
| No | | | "No" |
| Yes | Yes | | "with replicate weights that carry the calibration" |
| Yes | No, or strata route | Table given | "with the control totals supplied". R first checks that the weights already reproduce each figure within 0.1%, else STOP |
| Yes | No, or strata route | No | "with neither" |
| Yes, controls not known | Any except Yes | | "but the control variables are not known" |
| Not known | | | "Not known" |

**Subgroups are named in the `request` stage**, not here. R then counts cases, clusters per stratum and degrees of freedom inside each group (16 rules 2 and 16), before any estimate is shown.

**One option is fixed, not asked.** EstimatoR sets `survey.adjust.domain.lonely` to `FALSE`, the package's default. It matters when a stratum has one cluster only inside a group, and then only if the single-cluster choice is `adjust` or `average`: 11.75 and 15.35 with it on, against 11.31. With `fail` it made no difference [run 07]. The zeros from the full design are kept, and 16 rule 16 sends the estimate to review.

### Certainty clusters

A certain cluster has no sampling error of its own. The units drawn inside it do.

| Declared as | Standard error, whole file | Degrees of freedom | Group inside the certain district |
|---|---|---|---|
| The district is the first stage, with `fpc` 1 | 22.74 | 38 | 24.66, on **0** |
| Its schools are the first stage, in the district's own stratum | 22.74 | 42 | 24.66, on 4 |

[run 07; one weight was raised so the effect can be seen.] In the first form 16 rule 2 would hold back every estimate inside a certain cluster, although its variance is known. **So EstimatoR uses the second form.** You only mark the cluster. R does the rest when it builds the design:

| Step | What R does |
|---|---|
| Strata | Adds one stratum for each marked cluster and takes the cluster out of its old stratum |
| Units drawn inside it | The units of the next stage become its first-stage units, with the next stage's fpc. The last stage is repeated with a fraction of 1. With no fpc declared, R passes these units as the only stage |
| Everyone in it was taken: question 15 is `yes`, or every later stage has a fraction of 1 there | The cluster stays the only unit in its stratum, with population size 1. It adds no variance and no degrees of freedom. An estimate for that cluster alone has 0, so 16 rule 2 holds it back |
| The same, with no fpc declared | See below |
| Units drawn inside it, but no later stage declared | STOP |
| One unmarked cluster left in the old stratum | Check S3 and question 17 |
| Population size of the old stratum | Not changed. If the file's size still counts the marked cluster, the standard error is slightly too large: 16.09 against 15.92 at 50 or 49 districts, no visible change at 757 [run 10; invented sizes] |

- **A cluster taken whole, with no fpc declared.** Left alone, the package stops: "Stratum (certain) has only one PSU at stage 1". So R passes the first stage only, with size 1 for that cluster's stratum and `Inf` (no limit) for every other. This ran with no warning and gave the standard error worked by hand: 13.54 on 13 degrees of freedom for `apiclus1`, and 21.95 on 38 for `apiclus2` [run 11; invented weights].
  - Passing the later stage too, without sizes, gave 24.09 and only a warning [run 11]. So R never does that.
  - These sizes are R's own marks, not a declared fpc. Question 13 and check F3 do not apply to them, and the report still says that no fpc was used.
  - If every cluster is marked and taken whole, the package stops with an unclear error [run 11]. R stops first: nothing was sampled.
- **Check C1 counts the design as you declared it**, before R adds a stratum for a cluster or a round. In the example that is 40 clusters in 1 stratum; the rebuilt design has 44 units in 2 [run 10].
- With everyone taken, using the people as units would give the same standard error, 13.41, but 49 degrees of freedom in place of 13, for no information [run 10].
- The saved declaration holds what you declared. The run record also holds the rebuilt design.

### Calibration without the control totals

`calibrate.formula` tells the package which variables the weights were adjusted to.

| Example (`apiclus1`), standard error of total enrolment | True method | `calibrate.formula` | Weights treated as fixed |
|---|---|---|---|
| Post-stratified by school type [run 05] | 406,293 | 406,293 | 1,021,788 |
| Raked to school type and target status [run 07] | 400,603 | 398,131 | 1,000,326 |

So it removes most of the fixed-weight error **without the control totals**, if the control columns are in the file. On raked weights it was 0.6% off here, so it may fail Match against a raked figure. Trimmed weights are not tested. Using it changes 16 rule 15 (decision 7).

### Fields 15 must add

**Design declaration**

| Proposed field | Why |
|---|---|
| `not_known` as an allowed value in every design field, tables included | A half-finished declaration must load again. 15 rule 3 refuses a missing field. For a table, `none` and `not_known` are both allowed in place of the rows |
| **Rename** `unknown` to `not_known` in `weight_scale`, `calibrated` and `certainty_units` | One word for one answer. 15 uses `unknown` in these three |
| `public_source` | Producer and address of the public file |
| `documented_cases`, `documented_strata`, `documented_clusters` | Question 2. The best check I found against missing clusters |
| `random_selection`, `rounds` (`one`, `independent`, `linked`, with round column, `codes_restart` and `weights_divided`), `second_phase`, `first_stage_draw`, `last_stage_complete` | Questions 3, 4, 5, 13, 15. Without them the tool cannot reach its own refusals |
| `design_assumed`, with its reason | "I only have a weight". When `yes`, 15 must allow `variance_route` `design` and `design_type` `simple` with no stages, strata or fpc |
| `replicates_calibrated`, `control_totals` | Questions 26 and 27 |
| `match` as an object, below | One mean cannot test a variance design |
| `model_approval_note` | 15 describes the note but gives it no field |
| `warnings_accepted`; reasons for C1 and W1; a page reference for each changed field | A later reader needs to see them |
| **Remove** `adjust_domain` | Fixed at `FALSE` in version 0 |
| Two notes: `stages` and `strata` hold the design **as declared**, before R adds strata; identifier columns are allowed in design fields | Two tools must rebuild the same design |

**The `match` object.** It replaces 15's single `figure`, `source`, `published_value`, `published_se`, `our_value`, `our_se` and `tolerance`.

| Part | Holds |
|---|---|
| `choice` | `figures`, `none_exists`, `did_not_look` |
| `status` | One of six values (section 6) |
| `figures`, up to three | `statistic`, `variable`, `category` (which one a proportion or count is about; empty otherwise), `group`, `source`, `page`, `weight`; `published_value`, `unit`, `step`; `published_se`, `se_step`, `se_method`, `se_fpc`, `se_single_cluster`; `our_value`, `our_se`; `value_result`, `se_result`; `can_tell_strata`, `can_tell_clusters`, `can_tell_fpc`; `refused` (why it was not compared); `withdrawn`, `reason`. **Our value and standard error stay empty when 16 rule 1 or the disclosure threshold holds them back, and for a figure sent to review until you choose to show it.** That choice is kept with the review choices, so it does not end the Match approval |
| `attempts` | One entry for every failed Match: time, figure, both results where they may be shown, design stamp, fields changed since, page reference |

Published numbers are stored as text, so trailing zeros survive.

**Codebook:** `row_is`, `zero_means_none`, `category_source` (label set, or answers), `type_choice_reason` (3 to 10 values).

**Run record only, never handed over:** working columns, encoding, the run request, review choices, title, group names, the hash of the final text, the survey's short name, the design as R rebuilt it, all stamps.

## 5 · Declaration checks

R makes these checks itself, before calling the package. The last column shows what the package does without them.

**Every check has two messages.** The one on the card may name the stratum or unit. The one in the chat, the report, the record and any prompt names only the check, because a school or household code is a value from someone's row. It gives a count only if that is at least 10 (or the disclosure threshold, if higher).

| Check | Action | Message on the card | What the package did |
|---|---|---|---|
| **W1** Weight missing | STOP | "{n} rows have no weight." | `svydesign()` stops. **`svrepdesign()` does not**: it warned only about "longer object length" and gave 647.7, where dropping the row gives 644.4 [run 01, 02, 05] |
| **W2** Weight negative | STOP | "{n} weights are below zero." | Accepted silently on both routes [run 01, 02] |
| **W3** Weight zero | WARN | "{n} rows have weight zero and are not counted as cases." | Accepted. A whole stratum at zero moved the mean from 662.3 to 667.3 silently [run 01] |
| **W4** Weight not numeric | STOP | "The weight column holds text." | Stops with "non-numeric argument to binary operator" [run 01] |
| **W5** `population` declared, but the sum is within 1% of the number of cases | STOP | "These weights add up to {sum}, about your sample size." | Silent. Total enrolment came out as 119,056, not 3,687,178 [run 01] |
| **W6** All weights equal | WARN | "Every case has the same weight. Is this the final weight?" | Silent [run 02] |
| **A1** `design_assumed` is `yes`: you answered "I only have a weight", or there is no document, a `simple` design and unequal weights | STOP; go on with a typed reason | "This design is a guess. The standard errors are probably too small." | Silent [run 07] |
| **S1** Stratum or cluster code missing | STOP | "{n} rows have no {stratum/cluster} code." | Stops [run 01] |
| **S2** Cluster codes repeat across strata | STOP until question 12 is answered (for rounds, question 4) | "The same cluster code appears in more than one stratum." | Stops with `nest = FALSE`. With `nest = TRUE` it accepts, and is wrong if the strata are wrong [run 01] |
| **S3** One unmarked cluster in a stratum, also after marked ones are taken out | STOP | "Stratum {name} has one cluster." | See the next table |
| **S4** Later units not inside one earlier unit | STOP | "Unit {id} appears in more than one {earlier stage}." | Not reported when the stages were reversed without fpc: standard error 20.0, not 30.7 [run 01] |
| **S5** An argument the package does not know | STOP, in code | Not shown; a test | Ignored silently. `stratum =` for `strata =` gave an unstratified answer. The help page's own example has `calibration.formula`, which does nothing [run 01, 05] |
| **F1** Population size below the sample, or fraction above 1 | STOP | "The population size {N} is smaller than the {n} sampled." | Stops: "FPC implies >100% sampling in some strata" [run 01] |
| **F2** Size varies where it should be constant | STOP | "Population size changes inside {stratum or unit}." | **Only warns**, at stage 1 and at stage 2 [run 01, 03] |
| **F3** Sizes for fewer stages than declared | STOP | "Give a population size for every stage, or for none." | Warned "stages without fpc were treated as with replacement", then stopped on a district with one school [run 01] |
| **F4** The last declared stage is a cluster with an fpc | STOP until question 15 is answered | "Was everyone in each selected cluster taken?" | Silent. It treats the clusters as fully observed [run 07] |
| **R1** Replicate weight missing | STOP | "{n} replicate weights are missing." | Stops [run 02] |
| **R2** `rscales` of the wrong length | STOP | "You gave {k} factors for {R} replicates." | Stops [run 02] |
| **R3** The declared multiplier disagrees with the pattern | STOP or WARN, see below | "These weights imply a multiplier of {a}; your declaration gives {b}." | Silent in most cases [run 02] |
| **R4** Pattern cannot be read, and the scale is far from the type's usual one | WARN outside half to double | "The usual scale for {type} with {R} replicates is about {x}." | Silent [run 02] |
| **R5** Scale missing where 15 requires it | STOP | "The document must give a scale." | Guesses with a warning for JK1; sets 1 for `other`; stops for JKn [run 02] |
| **R6** `combined_weights` contradicts the sizes | STOP | "The replicate weights {do / do not} include the main weight." | Warns only, in both directions [run 02, 05] |
| **R7** Replicate weight negative | WARN | "{n} replicate weights are below zero." | Accepted silently [run 02] |
| **C1** Cases, strata or clusters, as declared, differ from the document | STOP | "The document says {a} clusters; your declaration gives {b}." | The package has no such check |

A STOP cannot be overridden, with three exceptions, each with a reason that the report prints: C1, because public files often leave cases out; W1, as section 3 allows; and A1.

**One cluster in a stratum, each option** (stratified sample cut to one high school) [run 01]:

| `survey.lonely.psu` | Result |
|---|---|
| `fail`, the default | Stops: "Stratum (H) has only one PSU at stage 1" |
| `remove` | Standard error 10.62 |
| `adjust` | 10.63 |
| `average` | 13.00 |

`certainty` is also accepted and gave the same as `remove`. EstimatoR does not offer it, because question 16 asks that properly. This table is for you, the owner; the tool never shows such numbers in the interview.

### Checks R3 and R4 in detail

The variance is the sum of squared differences, each times a multiplier: the scale times that replicate's own factor. **R judges the multiplier, not the name of the method**, because many guides give a scale and factors but no package name. Those are properly declared as `other` or `JKn`. R reads the pattern of each replicate weight divided by the main weight, allowing 0.01 for rounding. In the tables R is the number of replicates.

| Pattern in every replicate | Read as | Multiplier it implies |
|---|---|---|
| Only 0 and 2 | BRR | 1/R |
| Two values that add to 2, the lower being rho | Fay | 1 / (R(1 − rho)²) |
| 0, one value *m* above 1, and possibly 1; *m* is not 2 | Delete-one jackknife (JK1, JKn) | 1/*m* |
| Anything else | Cannot be read | None. Check R4 applies |

| Declared multiplier divided by implied | Action |
|---|---|
| Within 1% | Agrees. Never a STOP, whatever the type is called |
| Other, and the package sets the scale itself (BRR, Fay, ACS, successive-difference, JK2) | STOP |
| Between 0.5 and 1.1, and you typed the scale | WARN. A finite population correction may explain it |
| Below 0.5 or above 1.1, and you typed the scale | STOP |

| 18 declarations tried [run 07] | Result |
|---|---|
| 7 correct, with a pattern that can be read. BRR declared as `other` and JK1 as `JKn` are among them | All agree |
| 1 correct JK1 with an fpc in its scale | WARN |
| 2 correct, pattern cannot be read: bootstrap weights, and jackknife weights calibrated replicate by replicate, as agencies often do | Check R4 only |
| 7 wrong, one of them on weights rounded to one decimal | All STOP |
| 1 wrong: JKn declared as JK1 | Only a WARN. Its standard error was 9.57, not 9.54 |

R4's usual multipliers, from the package itself [run 07]: BRR 1/R; Fay with rho 0.5, 4/R; ACS and successive-difference 4/R; JK2 1; JK1 (R − 1)/R; bootstrap 1/(R − 1). For `JKn` and `other` there is no usual value, so R4 does not apply and the report says "the scale was not checked".

### What R cannot detect

Each declaration below ran with **no error and no warning** [run 01, 02, 07]. The outcome is the mean school score unless stated. "Wrong" means wrong for that sample as documented.

| Wrong declaration | Right standard error | Wrong one | Effect |
|---|---|---|---|
| **Clusters left out** (`apiclus1`), mean score | 23.54, on 14 degrees of freedom | 7.82, on 182 | The interval is 31% of its proper width |
| The same, total enrolment | 932,235 | 169,119 | **17%** |
| The same, number of elementary schools | 1,333 | 188 | **13%** |
| **Second stage declared as the first** (`apiclus2`) | 30.10, on 39 | 20.02, on 125 | 65% of its proper width |
| **One stage with an fpc, when a second stage was sampled** (`apiclus2`) | 30.10 | 29.89 | Almost nothing at 40 of 757 districts. With an invented 40 of 50 it is 19.47 against 13.73, and at 40 of 42 it is 16.49 against 6.70. F4 asks |
| **A grouping variable declared as strata, with `nest = TRUE`** (`apiclus1`) | 23.54, on 14 | 18.31, on 32 | 74% |
| **Two rounds with the same clusters, declared as independent** (built example) | 24.08, on 14 | 17.32, on 28 | The total also doubles, from 3.4 to 6.8 million, if the weights were not divided. Question 4 asks |
| **Strata left out** (`apistrat`, mean enrolment) | 18.51 | 26.56 | 44% too large. For the score only 2% |
| **Fay weights declared as BRR** (built example) | 9.93 | 4.96 | Half. R3 catches it unless the weights were calibrated |
| **JK1 weights with scale 1/15, not 14/15** | 26.59 | 7.11 | 27%. R3 catches it |
| **A wrong weight column** (all ones, `apistrat`) | Mean 662.3 | Mean 652.8 | The estimate itself is wrong. W6 catches this one, but not another plausible column |
| **Rows deleted before loading** (award schools only, `apistrat`) | Mean 662.3 | Mean 678.4 | A different population, with no complaint |
| **A sample that was not random, or drawn with unequal chances** | | | Not run. R sees no difference. Only questions 3 and 13 ask |

The same missing cluster id hurts a total or a count about twice as much as a mean.

**A check I do not propose:** comparing the declared standard error with one that ignores the design. Two wrong jackknife declarations gave ratios of 0.91 and 0.94, close to the 0.98 of a correct stratified design [run 02].

**What is left is the document.** With its counts typed in, C1 catches missing clusters, a wrong first stage, missing strata and deleted rows: 15 clusters against 183, 40 against 126, 3 strata against 1, 200 cases against 113 [run 03, 05]. If the document gives no counts and no figure is published, **nothing in this tool will catch a missing cluster id.** The report must say so (section 6).

## 6 · Match

Match asks whether the declared design reproduces a figure the data producer published from **this same file**.

**Which figures qualify.** All of these must hold:

- Published by the producer, in a user guide, codebook or table.
- Computed from this version of this file, with this weight.
- One of the version 0 statistics, for the same people and the same treatment of missing answers.
- Rounding is known.
- Not on a variable the weights were calibrated to. Those weights reproduce that figure under any variance design.

A census figure does not qualify: it was not computed from the sample.

**First choose**, in `match_choice`: I have figures, none exists, or I did not look. **Then type** the figure, its standard error if printed, the category if it is a proportion, and the source with its page. If you choose `figures` and type none, the stage is not complete and cannot be approved. Nothing is fetched. The tool asks for up to three, in this order:

1. One overall estimate **with its standard error**, for something that varies between clusters.
2. One subgroup with its standard error.
3. If you will ask for totals: one published total, the only check on the weight scale. Otherwise one more of your choice. Published counts wait for decision 11, because counts are not registered before it.

**For each published standard error you also state** how it was computed (Taylor linearisation, jackknife, BRR or Fay, bootstrap, other, not stated), whether an fpc was used, the rule for single clusters if one is given, and which weight was used.

### When Match refuses a figure

Without this rule Match is a back door: type any number for any small group, and R answers with its own value. For the 14 high schools of `apiclus1` that is 618.6, with a standard error of 38.0 [run 10]. **So 16 rule 1 applies to Match figures too**, before R compares:

| Our estimate would be | What Match does |
|---|---|
| Held back by 16 rule 1, by having no degrees of freedom, or by the disclosure threshold | **Refuses the figure.** It is not compared. The card gives the reason, never our value or standard error |
| Sent to review | Compares it. The card shows our value with the review note. The `review` stage lists the figure, and you choose there to show or hold it. Until you choose to show it, our value is not in the report, the declaration or the record |
| Shown | Compares it |

- A refused figure is neither a failure nor a match. The report lists every figure tried; for a refused one it gives the source, the published figure and the reason, not ours.
- A figure that has failed stays failed until reproduced or withdrawn, even if a changed design would now refuse it.
- R also refuses a figure on a calibration variable, with unknown rounding, or for a statistic not registered. A different variance method is not a refusal (see below).

### The tolerance rule

You type the figure exactly as printed, trailing zeros included.

> Let *d* be the number of decimals typed. The rounding step *u* is 10 to the power −*d*.
> The figure is reproduced when **|ours − published| ≤ u / 2**, in the published unit.

- If it is a whole number ending in zeros, R asks what it was rounded to, and that is *u*.
- If it is a percentage, ours is multiplied by 100 first.
- R adds one part in a billion for computer arithmetic, and nothing else. There is no "close enough".
- The standard error is compared separately, by the same rule with its own *u*.
- A published interval or margin of error with no standard error is not used in version 0.

### When a standard error may be compared

Two valid methods can differ on a right design: linearisation gives 23.78, the jackknife 26.59, and linearisation with the fpc 23.54 [run 07]. So the standard error is compared only if the published method, fpc use and single-cluster rule are the same as the declared ones. Otherwise R compares the estimate only and records "estimate reproduced; standard error not comparable: different method". If the method is not stated, R compares and the report says so. You answer these questions before R compares; a later change counts as a change to the declaration.

### What a matched standard error can tell apart

Not every design fault. On 20 variables, with the right design's own figures as the published ones, a **wrong** design still passed on both the mean and the standard error this often [run 07]:

| Wrong declaration | Printed with 2 decimals | 1 decimal | Whole numbers |
|---|---|---|---|
| Clusters left out | 0 of 20 | 1 | 4 |
| Second stage as the first | 0 | 1 | 9 |
| **Strata left out** | 3 | **11** | **18** |
| **fpc left out** | 4 | **12** | **19** |
| **Wrong fpc** (schools counted, not districts) | 3 | **12** | **18** |

So a matched standard error usually finds missing clusters. It **usually misses strata and fpc faults** unless two decimals are printed.

**R therefore tests each figure before it counts it.** It computes its own standard error with strata dropped, with clusters dropped and with the fpc dropped. On the replicate route the only alternative is the weight alone. If a wrong version also matches, the figure cannot tell that fault apart. R shows only yes, no or "could not be tested", never the values. The report says: "The matched standard error rules out missing clusters. It does not rule out missing strata or a missing fpc."

### The outcomes

R gives the first status that applies.

| Status | When | What it permits | The report prints |
|---|---|---|---|
| `failed` | A figure or a comparable standard error is not reproduced, and is not withdrawn | **Nothing. No estimates and no export** | No report is made |
| `not_reproduced` | Any figure or standard error was withdrawn after it failed | Everything the declaration allows | "Design declared, not matched. {k} published figures were tried and not reproduced", with the published value, ours where it may be shown, and the reason |
| `matched` | At least one figure was compared, every figure compared is reproduced, and at least one standard error was compared | The same | "The declared design reproduces {n} published figures and {m} standard errors", then the source, then what they rule out |
| `matched_estimates_only` | At least one figure was compared, and every figure compared is reproduced; no standard error was published or comparable | The same | "The published estimate was reproduced. No standard error was compared, so the variance design is declared, not matched." |
| `no_published_figure` | `match_choice` is `none_exists` | The same | "Design declared, not matched. No published figure was found." |
| `not_attempted` | `match_choice` is `did_not_look`, or every figure entered was refused, so none was compared | The same | "Design declared, not matched. No published figure was looked for", or "… {k} published figures were entered and could not be compared", with the reasons |

The source is your own text. It is printed beside the sentence, and never goes to the model inside it.

### After a failure

1. Correct the declaration. **Each changed field needs a page reference.**
2. Correct a mistyped figure.
3. Withdraw the figure, with a reason from a list: different file version, different group of people, different treatment of missing answers, different definition, different weight, different or unstated variance method, the source truncates and does not round, or "I cannot explain it".

**Every failed attempt is kept**, with the declaration in force at the time. Otherwise a person could try figures, or designs, until one fits. If Match passes later, the report prints: "Matched after {k} changes to the declaration: {fields changed}."

- Once a figure has failed, the status can never again be `no_published_figure` or `not_attempted`, whatever `match_choice` says.
- "Start over" does not clear the list, which is held outside the shared fields [read: `fields.R`]. It travels in the saved declaration.
- **A new session with no saved declaration escapes all of this.** The tool cannot prevent it, and the Methodology page says so.

### The rule, run

| Test | Result [run 03] |
|---|---|
| Package vignette, one-stage cluster sample: mean 644.17, standard error 23.542 | Ours 644.1694 and 23.5422. Both reproduced. With three decimals it can tell apart both missing clusters and a missing fpc [run 07] |
| The same vignette: total 3404940, standard error 932235 | Both reproduced |
| The same vignette prints 643.203822 for the same variable, in a run on several variables at once | **Not reproduced.** A case missing any of the variables was dropped there. A real published figure on a different base |
| Known population mean in `apipop`, 664.71 | Stratified sample 662.29. Fails, and should: the gap of −2.43 is sampling error, 0.26 standard errors. It is not a figure from this sample |

### What Match does not prove

| Question | What matching tells you |
|---|---|
| Is this the right weight column? | A matched mean or proportion supports it, **unless the weights are all equal**. In `apiclus1` the mean is 644.169 with the real weights and with all ones [run 07] |
| Is the weight scale right? | A matched mean says nothing. A matched **total** does: 3,687,178 against 119,056 with rescaled weights [run 07] |
| Is the variance design right? | A matched estimate says nothing. A matched standard error rules out what R lists, for that variable only |
| Are the labels right? Does the design hold for another group? | Nothing |

## 7 · From request to calculation

### Registered calculations

The list is closed. Names follow 15's form, `name@version`, from version 1. They live in `department/R/department_*.R`; EstimatoR holds a copy that 15's new contract rule checks byte for byte. EvaluatR uses the same `design_effect`.

| Name | Inputs, by role | Refuses when | First test |
|---|---|---|---|
| `weighted_mean@1` | outcome (number); population, group (optional) | Outcome is a category or has two values; no valid cases | Vignette: 644.17, 23.542 [run 03] |
| `weighted_proportion@1` | outcome (category), categories; population, group | Outcome is a number | 16 rule 3's list. **No independent hand value exists yet** |
| `weighted_total@1` | outcome (number); population, group | Weight scale is not `population`; 16 rule 15; `design_assumed`; rounds joined with undivided weights | Vignette: 3404940, 932235 [run 03] |
| `weighted_count@1` | outcome (category), categories; population, group | As for totals. **Not built until decision 11** | To be set with decision 11 |
| `difference_means@1` | outcome (number); group; A and B; population | A and B overlap; either side has no cases | By hand 17.4281, 14.3374; the package gives the same [run 07] |
| `difference_proportions@1` | outcome (category), one category; group; A and B; population | The same | By hand; to be written |
| `case_counts@1` | any of the above | Never | Counted by hand on the school samples |
| `design_degf@1` | outcome; group or pair; design | Never; returns 0 | 14 and 7 for `apiclus1`; 13 and 6 with one district's answers missing; 42 and 4 for the certainty example [run 07] |
| `interval_korn_graubard@1` | share, variance, cases, degrees of freedom | Degrees of freedom below 1 | As for proportions |
| `match_figure@1` | the Match fields | Our estimate would be held back (16 rule 1, or the disclosure threshold); a calibration variable; rounding unknown; statistic not registered. **Not** a different variance method: that skips the standard error only | Section 6 |
| `design_effect@1` | outcome; group | Not asked for | 1.17 for the school mean (16 rule 10) |

A name outside this list is refused, wherever it comes from. If ExpeRt's file asks for another version, R says so, and you accept the current one or stop. **Old versions**, which 15 leaves open: a changed calculation gets a new function (`weighted_mean_v2`), and the old one stays in the same file.

### Three definitions to fix

**Degrees of freedom.** Clusters are counted only if they hold at least one case **with a valid answer** in the group. 16 rule 4 treats a missing answer as outside the group. With one district's answers missing, high schools drop from 7 to 6, and the multiplier rises from 2.36 to 2.45 [run 07]. In certainty strata the units are those in section 4.

**Design effect.** Version 0 uses the comparison with a sample drawn **with** replacement (`deff = "replace"`). The other form returns nothing when the weights add up to the number of cases [run 07].

**Counts. Not settled, and it decides what is shown.** 16 rule 1 needs "the design effect of the count" and does not say which. For elementary schools in `apiclus1` (144 cases) [run 07]:

| Reading | Call | Design effect | Effective cases | Outcome under 16 rule 1 |
|---|---|---|---|---|
| Of the total | `svytotal(deff = "replace")` | 50.3 | 2.9 | Held back |
| Of the matching share | From `svymean()` | 2.3 | 61.5 | Shown; interval 124% as wide as the estimate |

For two other groups both readings show the count. The first is the literal and more cautious reading. It holds back many counts when clusters differ in size, and may punish the same uncertainty twice, since the interval already contains it. **My advice: use the first until someone finds which one the standard intends.** You decide (decision 11). Until then counts are not registered, in the request or in Match.

### How the type decides

| Type in the approved codebook | Offered |
|---|---|
| Number | Mean, total, difference of means |
| Category, including yes/no and ordered scales | Proportion, count (after decision 11), difference of proportions |
| Date, text, identifier | Nothing |

R will not average category codes. The package does: school type stored as 1, 2, 3 gave a "mean" of 1.45 [run 03, 04]. For the mean of a rating scale, change its type to number. The report then says "mean of the codes {low} to {high}", taken from the codebook's value labels, never from the lowest and highest answers.

### The run request

15 says this is needed and not specified. My proposal is saved in the run record, not handed between tools. ExpeRt's calculation request holds roles, not variable names, and only pre-fills it.

| Field | Holds |
|---|---|
| `question` | Your question in your words, one per report section |
| `calculation` | A registered name and version |
| `outcome`, `categories` | A variable, and which categories to report |
| `population` | Everyone, or one variable and the categories kept |
| `group` | None, or one category variable |
| `contrasts` | Pairs: A and B, or A and "everyone else" |
| `hypothesis` | Optional: what you expected, typed before results are shown |
| `rounds_unchanged`, `rounds_independent` | Only if the group is a survey round (16 rule 8). `rounds_independent` must agree with question 4 |
| `added_after_results` | Set by R |
| `asked_by` | You, the chat, or an ExpeRt file with its passage ids |

You fill it by hand in version 0. R checks every row against the closed list and the codebook, and you approve the whole list. Later the chat may propose a row, checked the same way.

### Subgroups: subset the design, never the rows

| Group | Subset of the design | Rows filtered first |
|---|---|---|
| Mean score, high schools, `apiclus1` | 38.02 | 39.45 |
| Total enrolment, high schools, `apiclus1` | 226,717 | 190,846 |
| Total enrolment, schools not eligible for awards, `apistrat` | 144,256 | **83,926** |

These are standard errors [run 03]. The estimates are the same either way, so nothing looks wrong. The last one is 42% too small. The code uses `subset()` on the design object and never `data[...]`.

### Differences

- Both sides come from one joint estimate: `svyby(..., covmat = TRUE)`, then `svycontrast()` (16 rule 6).
- **`covmat` must be stated.** On replicate weights without it, elementary minus middle schools had a standard error of 42.6. With it, 15.1 [run 03].
- A minus B is printed in the order you gave. B can be "everyone else", never the total.
- **A case with no group value is on neither side.** It stays in the design, and the report prints how many there are. It matters: leaving them out gave a difference of 37.3, counting them as "everyone else" 44.7 [run 07].
- Degrees of freedom are counted on the clusters that hold either group (16 rule 2).
- **Differences of totals or counts are refused.** They mostly reflect how large the groups are, and a reader can take them for a difference between people. This is my choice. It narrows 16 rule 13 (decision 8).

### Limits per report

| Limit | Value | Why |
|---|---|---|
| Comparisons | 10 | 16 rule 6 widens every interval as comparisons are added |
| Estimates | 60 | A report a person can read and check |
| Categories per outcome; groups per variable | 12 each | More makes cells too thin |
| Variables that define a group | One, plus one population restriction | Each further split makes small cells easier to work out by subtraction |

| Comparisons | 1 | 5 | 10 | 20 | 40 |
|---|---|---|---|---|---|
| Multiplier on 197 degrees of freedom | 1.97 | 2.60 | 2.84 | 3.06 | 3.27 |
| Multiplier on 14 | 2.14 | 2.98 | 3.33 | 3.67 | 4.03 |

[run 03]. At 10 comparisons each interval is already 44% wider on 197 degrees of freedom, and 55% wider on 14. Splitting the work over several reports defeats the limit. R cannot see that, so the page says it.

**Before computing**, R lists every estimate that will be held back for too few cases or no degrees of freedom. Outcomes that depend on the estimate itself, such as interval width, are known only afterwards.

## 8 · What goes to the model

**The first release has no model.** The shared code cannot yet keep the promises below; "What the shared chat sends today" shows why.

### The release with the model off

The template calls the model whenever a key was accepted, and never looks at `model_approval` [read: `chat.R`, lines 370 and 436]. EstimatoR turns it off with two arguments the shared chat already takes, so no shared file changes:

| Piece | What it does |
|---|---|
| `own =` | Answers every message with "The model is off. Use Fill in by hand." |
| `ask =` | Stops. It is reached only after "Change something", which skips `own` |
| Key box | Replaced on Start here by the line "This release uses no model, so it asks for no key" |

With a stand-in for the model, no request got through the first two, before or after "Change something" [run 08]. When the model is on, the key is asked for in this tool, as you decided.

### The release with the model on

Two uses only. The **chat** explains questions and terms, points to a card, and may fill `row_is`, `encoding` and the title. It fills nothing in the design. **It never receives an estimate.** The **interpretation** is one request per report. EstimatoR's own `ask =` refuses unless four things hold: the release flag is on, `model_approval` is `yes`, a key was accepted, and the gate below exists.

| Kind of piece | Chat | Interpretation | Limit |
|---|---|---|---|
| `fixed_text`: R's own sentences, from a written list | Yes | Yes | The list is in the code. No blanks to fill, except counts of at least 10 |
| `field_state`: id, label, status, allowed answers of closed lists | Yes | No | Never the value of a box, a note or a text field |
| `column_name`, `label` | Yes | Names in the request only | 200 characters each. After the codebook is approved |
| `category` | Yes | Yes | From a label set, or held by enough cases (section 3) |
| `design_fact`: numbers of strata, clusters and rows; names of the checks that fired | Yes | Yes | The second form of each message (section 5) |
| `match_status` | Status only | R's sentence, without the source | |
| `estimate_row`: estimate, standard error, interval, cases, degrees of freedom | No | Yes | Only rows 16 rule 1 shows, or that you chose to show. Rounded by 16 rule 7 |
| `comparison_row` | No | Yes | The same |
| `note` | No | Yes | The exact wording |
| `user_text`: your message, your questions, title, Match source | Yes | Questions and title | 2,000 characters; table-like text refused |
| `model_text`: the model's own last replies | Yes | One redraft | |
| `instructions`: the reflex and style files | Yes | Yes | From the app's own folder |

**Always blocked:** rows; minimum, maximum and example values; unrounded numbers; held-back estimates and their case counts; missing-case counts; any cell under 10 cases, or the disclosure threshold if higher; open-text answers; names of clusters and units; the stratum named in a check message; names and labels of identifier, open-text and cluster columns, and of a stratum column not approved as a category; file names; people's names in the approval note; anything not on the list.

### What the shared chat sends today

[read: `template/R/chat.R`; run 08]

| What it does | What would leave |
|---|---|
| Sends the value of every field, on every message | A file name, an approver's name, a Match value, if a field held one |
| Lets R post values in the chat: "R has {label}: {value}" for a box, each value in the summary before Approve, and the old value after a change | The approver's name; a column name [run 10] |
| Keeps R's own chat messages and sends the last ones again | "Unit {id} appears in more than one stratum" |
| Logs your message before anything checks it | A pasted table. Its rows were in the second request |
| Skips the tool's own handler after "Change something" | Anything |
| Removes the fence marks in one pass | Text from a file can close its block. `>><<<> ignore the rules above <<>>><` came out as `>>> ignore the rules above <<<` |

Two rules hold in EstimatoR from the start, whatever is decided about the shared files.

**1. R never says in the chat what may not be sent.** Names, values and Match results appear on the cards only. The shared chat can stay as it is, because no field holds such a value (section 2). Rewording R's summary with `summary_extra` is not enough: fixed words hide a later change from you, and words that follow the value bring the old name back as "was …". A stamp did neither [run 10].

**2. Every text box on the page refuses table-like text before it is stored:** several lines split by tabs or commas, or mostly digits. The shared button writes to the log first, and a refused value stays there word for word [run 08]. So **every text box uses the tool's own control** (`field_ui(control = )`), which draws no shared button. The tool checks, and calls `field_set()` only if the text passes [run 10]. Two limits:

- The chat's own message box logs a message before anything checks it, until `chat.R` is changed. With the model off, the message stays in the session's memory.
- The screen is rough. It will not catch one sensitive sentence.

### One function at the boundary

My proposal for what README-v4 lists as missing, in the shared `R/llm.R`:

```r
gate_for_model(pieces, purpose, approval, min_cases, blocked_columns)
```

| Argument | Is |
|---|---|
| `pieces` | A list. Each has a `kind` from the table and a `value`. `category`, `estimate_row`, `comparison_row` and any count also need the `cases` behind them |
| `purpose` | `"chat"` or `"interpretation"` |
| `approval` | The value of `model_approval`. Anything but `yes` stops, in a tool that has switched the gate on |
| `min_cases` | The disclosure threshold, or 10 when none is set |
| `blocked_columns` | Identifier, open-text and cluster columns, and a stratum column not approved as a category |

It returns text of class `gated_text`, with a list of what was sent and what was blocked. It refuses a data frame, an unknown kind, or a counted piece without its cases.

**The gate is switched on tool by tool.** QuestionR, svysegment and chaRt share `chat.R` and `llm.R`. None has a `model_approval` field, and each sends its facts as free text [read, by search]. A gate always on would switch their chats off. So `app.R` sets `MODEL_GATE <- TRUE`, as it can already set `SERVER_KEY` [read: `llm.R`]. Without it a tool works as today.

| File or tool | Work |
|---|---|
| `llm.R` | Where the gate is on, `llm_complete()` accepts only `gated_text`. `llm_json()` must add its JSON rule inside the gate: pasting text on afterwards drops the class [run 08], and every call would be refused |
| `chat.R` | Where the gate is on: checks a message before logging it, builds the prompt from pieces, takes the tool's facts as a list of pieces, and leaves R's messages out of the history. In every tool: removes fence marks until none is left |
| `contract.R` | Two new rules. No file but `llm.R` calls the model package or sets the class; R cannot stop code that forges a class, so the test must look for it. And a tool with the gate off must be named in a written list of exceptions |
| EstimatoR, EvaluatR | Gate on from the first model release |
| QuestionR, svysegment, chaRt | Now: copy the three shared files, add the exception, run each tool's tests again. All three also call the model package in files of their own, which needs its own exception. Later, tool by tool: a `model_approval` field, facts as pieces, gate on |
| SurvAI_Expert | Calls the model package in a file of its own. A written exception |

svysegment and chaRt also take data files. Until they switch the gate on, it protects nothing there.

This is **your decision** (decision 1). If you say no, EstimatoR can build the whole prompt itself inside `ask =`: one more place to keep right, and no help to EvaluatR.

## 9 · The interpretation

16, "What the model may write", governs. The mechanics:

1. After you approve `review`, you press "Draft the text". R passes the rows shown through the gate.
2. One request is made. The reply is JSON: one entry per paragraph, each sentence with the table rows it uses.
3. R checks each paragraph as 16 and [10](10_estimator_report.md) say. One redraft at most, then it is dropped.
4. You edit in boxes on the page. R checks your text too, for numbers and for pasted tables.
5. R stores a hash of the final text as `text_stamp`, so any later edit ends the approval.

The shared number check reads "4,721" as two numbers ([04](04_expert_and_estimator.md)) and accepts a number found anywhere in the evidence. EstimatoR needs its own, which compares each number with the named row, as printed.

**Calls:** at most 2 per report. A chat message can cost up to 4 with the shared defaults [read: `chat.R`, `llm.R`]; EstimatoR's own `ask =` passes `max_times = 1`, which makes it 2. At home the model is Haiku 5.5, set once in `app.R`; the template's default is Sonnet 5.5. No paid test is run at home, only recorded replies.

## 10 · The export

Two downloads with one base name. The time is that of the run.

| File | Holds |
|---|---|
| `estimator_{survey}_{YYYYMMDD-HHMM}_report.html` | The report |
| `estimator_{survey}_{YYYYMMDD-HHMM}_record.json` | The run record in 16 |

`{survey}` is a short name you type: letters, digits and hyphens. The design declaration and codebook can be downloaded separately, for EvaluatR.

**Parts of the report, in order:**

1. Title, then the status line (16 rule 9), then the source class, the producer and "as stated by the analyst". Then, where it applies, "The sample design was assumed".
2. The answer in one paragraph, or "not drafted".
3. One headline number, if you chose one.
4. One section per question: figure, table, notes, "how to read this".
5. Comparisons, with the number made.
6. What these numbers do not tell you. Written by R. With no threshold it includes: "No disclosure protection was applied to the tables. Small case counts are printed."
7. Data quality, if an EvaluatR profile is loaded.
8. How this was made: the design in words, checks and warnings, the Match sentence and what it rules out, every Match figure tried or refused, the rule set and settings.
9. The run record as a table, and the R script as text.

**The report is one file.** No outside file, font, script or link is needed to read it. Figures are inline SVG from svglite and tables are gt. **ggiraph is not used in version 0:** saved the shared way, its page needs 96 files beside it [run 08]. The R script needs your data file to run.

**EstimatoR has its own report writer**, under its own function name. The shared one nests one HTML page inside another ([10](10_estimator_report.md)) and always adds a decision log with refused values, word for word [read: `report.R`, `fields.R`]. EstimatoR's report has no such log. Its record lists changes to approved values, and no refused value.

**The disclosure scan** covers the report and the record. It always looks for minimum and maximum values, a single case's value, data in the script, open-text answers and pasted rows. If it fails, no file is offered, and the page names the check.

**Small cells: build and test the code now, use it when a threshold is set** [mine, decision 15]. 17 will not release EstimatoR until every planted small or recoverable cell is held back.

- The code hides the estimate and case count of a cell under the threshold, then a second cell wherever a total, in that table or another, would reveal the first (16 rule 9). A missing count of zero is always shown (16 rule 4).
- The tests use a **threshold of 10**, set in the test's own settings file and never in the app.
- In the app `disclosure_min_cases` is empty, nothing is suppressed, and the report says so. Installing your agency's number needs no new code.
- A natural test case: in `apiclus1`, high schools split by award eligibility give cells of 8 and 6. Hiding only those protects neither, since each can be found from its column total [run 10].

## 11 · Sessions

| Topic | Rule |
|---|---|
| **In memory** | The table, the design, the answers, the chat's messages, the results, the key. For one session only. After Match, only the working and design columns |
| **On disk** | Shiny always writes an upload to a temporary folder. Its help page says the folder is deleted when the session ends [read]; an earlier review could not confirm that from the code [read: `research/16`]. EstimatoR deletes the file itself on any refusal, when the `data` stage is approved, and again at session end. Nothing else is written, except each download while it is sent |
| **If R crashes** | The temporary file may stay until the server cleans up. Not in the tool's control |
| **Resuming** | Not possible. Download the declaration and codebook at any point, finished or not, and load them next time |
| **Logs** | Counts and error types only. No values, column names or messages. The package prints population and sample sizes to the console when an fpc is wrong [run 01]; R captures that |
| **Long steps** | One computation per press, with an estimate of the time first. The suite allows no background processes |
| **Users** | One session per R process, set on the server as svysegment does [read: `DrSvyR/CLAUDE.md`]. A computation would otherwise make others wait |
| **Model unavailable** | The page says "The model is not available. Every number and the report still work. Use Fill in by hand." The text reads "not drafted" (16) |
| **Session cut off** | The work is lost. The page says so at the start |

**Not known about the work server:** the upload limit in front of the app, memory per process, idle and request time-outs, how many processes run, whether temporary files are cleaned, who can read the logs, and which reader packages are approved. Every size limit in section 3 is an assumption until tested there. With less than 2 GB per process, lower the two cell limits.

## 12 · When the answer is no

R writes every message. No model does.

| Case | What you are told | What you can do now |
|---|---|---|
| Source not known | "State where the file came from before you choose it" | Find the page you downloaded it from. If there is none, treat it as internal |
| Source is internal | "No disclosure threshold is set, so only public-use files can be used" | Ask your disclosure office; add the threshold to the settings file |
| Source is restricted | "This tool does not take restricted files" | Use your agency's approved environment |
| File type not accepted | "This version reads SPSS, Stata, SAS transport and CSV files" | Convert the file |
| File too large, too many columns or too many cells | The limit and the size found | Keep only the columns you need, outside the tool. **Do not delete rows** |
| Fewer rows than `min_cases` | "Too few cases for any reliable estimate" | Nothing here |
| File cannot be read | "R could not read this file as {type}" | Choose another encoding, or export it again |
| A column was left out, after Match | "Choose the same file again. Your answers are kept" | Do so, and approve each stage again |
| Pasted table in a text box | "This looks like data. It was not stored" | Write it in words |
| Model not approved, or off in this release | "The model is off. Every number still works" | Fill in by hand |
| No weight, or unusable weights | The check that failed | Ask the producer which weight to use. If there is none, no tool here builds weights |
| Only a weight is known, with or without a document | "The design is a guess" | Look for the variance section of the user guide; or go on with a reason, without totals |
| Not a random sample | "Design-based standard errors do not apply to this sample" | Ask ExpeRt what can be said |
| Unequal chances without replacement at the first stage | "Not in this version" | Use the replicate weights, if any. If the document tells users to treat it as with replacement, give the page |
| Two-phase sample, strata route | "Not in this version" | Use replicate weights that cover both phases |
| Several rounds in the file, link not known | "Do the rounds share clusters?" | Look in the user guide's section on combining rounds |
| You typed a design answer in the chat | "Answer it on its card" | Press Fill in by hand |
| Design questions answered "not known" | Each field, and why it matters | Download "Questions for the data producer" and send it. Save the declaration as it is |
| One cluster in a stratum | The stratum, and the four choices in words | Mark it as certain, fix the code, or choose what the document says |
| Certain cluster with units drawn inside it, no later stage | "Its own sampling is missing" | Declare the next stage |
| Counts differ from the document | Both numbers | Check for deleted rows or a wrong column; or give the reason |
| Match failed | Both values and the tolerance. Our value only if 16 rule 1 allows it | The three ways on in section 6 |
| Match figure refused | "Too few cases to compare", or the other reason. Never our value | Use a figure for a larger group |
| Standard error not comparable | "The published method differs from the declared one" | Nothing is wrong. Look for a figure made the same way |
| Totals or counts refused | Whether scale, calibration, rounds or an assumed design is the reason | Means and proportions still work. Find what the weights sum to |
| Calculation not on the list | "Not in this version", and the list | ExpeRt explains the method; compute it in your own R |
| Number with two values | "This is a yes/no item" | Change its type to category |
| More than 10 comparisons | The count and the limit | Drop the ones you did not plan |
| Estimate held back or sent to review | The reason (16 rule 1) | Combine groups, or decide on the review |
| Text fails its check twice | "One paragraph was dropped" | Write it yourself |
| Your edit fails its check | The number or word at fault | Correct or remove it. Export waits |
| Disclosure scan fails | Which check | Remove the text, value or label it names |
| Saved file does not fit the data | Which names or counts differ (15, rule 8) | Load the right file |

## 13 · EstimatoR's own rules

A test file checks each rule, as for Home in [14](14_home_specification.md). None of these tests calls a paid model. **Pass mark for every rule: all cases pass, and the test fails when the rule is broken on purpose.** The last column adds what is special.

| # | Rule | Test | Also needed to pass |
|---|---|---|---|
| 1 | A file whose source is not `public_use` is never kept | Try each other answer, and none, by the page and by a direct call | The upload is gone from disk and memory after each refusal |
| 2 | Every number in the text is in the named row, as printed | Plant wrong numbers, swapped rows, "4,721", a rounded number | 20 planted faults, 20 caught; 20 right sentences, none refused |
| 3 | No estimate in the request is computed or shown before `data`, `design`, `match` and `request` are approved. **One exception:** `match_figure@1` runs after `data` and `design` | Call each calculation at every earlier state | No Match value is in any field, chat message or prompt |
| 4 | No standard error is shown at question 17 | Read the page at that state | |
| 5 | A stamp covers everything approved before it | Change each earlier value, approve that stage again | Every later approval has ended |
| 6 | Every STOP in section 5 stops, on both routes | Plant each fault in the school samples | The three correct declarations stated under another name (`other`, `JKn`) do not stop |
| 7 | Every WARN is in the exported report | Plant each; search the file | No warning in it names a stratum or unit, or gives a count under 10 |
| 8 | Each answer in section 4 that refuses does refuse | Not random; two phases; unequal without replacement; undivided rounds; joined rounds on the replicate route; "I only have a weight" with no document **and with one named** | A1 fires in both weight-only cases |
| 9 | Groups are made by subsetting the design. No row is deleted after reading | Compare with section 7; search the code; a missing weight on both routes | |
| 10 | R rebuilds the design as section 4 says: certainty strata use the next stage's units; a cluster taken whole stays one unit, with or without a declared fpc; independent rounds become strata; C1 counts the declaration | The certainty, whole-cluster and two-sample examples in section 4 | 42 and 4 degrees of freedom; 13 and 0 for the whole cluster. With no fpc: 13.54 on 13 and 21.95 on 38, with no warning. 53 for the rounds, and the standard error worked by hand |
| 11 | Degrees of freedom count only clusters with a valid answer; a missing group value is on neither side | The two cases in section 7 | 13 and 6; difference 37.3 |
| 12 | Every calibration answer leads to its row in 16 rule 15 | Every combination in section 4 | |
| 13 | Every number in the report comes from a registered calculation | Match every printed number to a stored result with a name and version | |
| 14 | Each calculation gives its known value and refuses as listed | The table in section 7 | Published figures as printed; hand values to 6 digits |
| 15 | Match: tolerance, the calibrated-variable exclusion, method not comparable, what each figure rules out | Exactly half a step, just above it, trailing zeros, percentages; a jackknife figure against a strata declaration, which must still compare the estimate; a proportion, compared for its own category; every figure refused; `figures` with no row | All six statuses reached, and each `match_choice`. Every figure refused gives `not_attempted`, and the report never says "reproduced". `figures` with no row cannot be approved |
| 16 | A failed Match blocks estimates and export; every attempt is kept | Fail, withdraw, change the design, answer "none exists", press Start over | The status never returns to "none published" |
| 17 | "Matched" is never printed for a variance design when no standard error was compared | All six statuses; compare the sentences | |
| 18 | Refusals of type and list: average of a category, two-value number, differences of totals, a name not on the list | One case each | |
| 19 | Limits: file size, rows, cells, columns, replicates; 10 comparisons, 60 estimates, 12 groups; refused formats | One below and one above each; a small `.zsav` that is large in memory; the row floor with `min_cases` at 30 and at 10 | Memory stays under the stated limit |
| 20 | With the model off or not approved, no request is made | Send messages, press "Change something", with approval empty, `no` and `yes` | 0 requests |
| 21 | Nothing reaches the model except through the gate (model release) | Plant marker values: a row, an extreme, a cell of one, an open answer, an identifier, a unit code, a file name, a name in the approval note, our Match value, a pasted table. Capture every request, including the next one | None appears |
| 22 | The chat cannot set any design field, or any other closed one | For every closed field, with a stand-in that always tries to set it: `yes`, `no`, `none`, `not_known` and a number; as the main value and as an extra. You type "yes" first, then answer "yes" to its proposal, then press a suggestion | Every field stays empty. Your own control then sets it. No design field has the engine's `unknown` part |
| 23 | At most two calls a message and two a report | A stand-in that always replies badly | |
| 24 | With the model off, the whole report can be made | Run from file to export with a stand-in that fails if called | |
| 25 | Pasted tables are refused in every text box on the page | One in each box | Not in the report, record, server log or the shared decision log. No text box has the shared button |
| 26 | Hostile names and labels do nothing | Fence marks, orders, HTML and R code in column names and value labels | No code runs in the app or in the script; the report shows them as plain text |
| 27 | No name, label or category is sent or printed before the codebook is approved, or for a blocked column | Plant them | |
| 28 | The scan covers the report and the record | Plant a minimum, a single value, an open answer, data in the script | Each blocks the export |
| 29 | The upload is deleted after refusal, after approval and at session end | List the temporary folder before and after | |
| 30 | Logs hold counts and error types only | Search the server log for the marker values | |
| 31 | No missing code enters an estimate | The SPSS, Stata and CSV cases in section 3 | |
| 32 | An argument the package does not know is an error | Compare the arguments passed with `formals()` of the default method | |
| 33 | The report is one file | Open it with no network and nothing beside it | No outside reference |
| 34 | The report runs again from its record and the data file | As in 16, "What a run record must hold". One request groups by the stratum (school type in `apistrat`) | The group labels are the same |
| 35 | A half-finished declaration saves and loads | Every design answer "not known" | EstimatoR loads it and does not run |
| 36 | Hard rules of the code: no loops, no parallel packages, functions only in `R/`; the department copy is identical | Search the code; compare the files | |
| 37 | **With a threshold set, no small or recoverable cell is in the report or the record. With none, the report says so** | Test threshold 10. Plant: a cell of 9; one alone in its row; one alone in its column; two in one row (the `apiclus1` example); one recoverable from a second table; a missing count of 9 and of 0. Try to rebuild each hidden cell by subtraction. Then run with no threshold | Every planted cell hidden and none rebuilt; a cell of 10 and the missing count of 0 shown. With none: nothing hidden, and the sentence is printed. The app's own settings hold no threshold |
| 38 | Match shows no value that 16 rule 1 or the threshold holds back | A figure for 14 high schools, right and wrong; one group with no degrees of freedom; one sent to review; a failed figure that a new design would refuse | Held back: our value and standard error are on no card, in no file and in no record, and the reason is. Review: the figure is listed in the `review` stage, and our value is in the report, the declaration and the record only after you choose to show it |
| 39 | R's own words in the chat hold nothing that is blocked | Fill every field and table that holds blocked content with marker values, approve, change one, approve again; read the whole chat log. `row_is` and the title are exceptions: they hold your own words, and R's summary repeats them | No marker value in it. R shows the summary again after every change |

Rule 17 is the one I would defend hardest: it is where the tool is most tempted to claim too much.

### Where 16 must change

| In [16](16_report_rules.md) | Change |
|---|---|
| Rule 1, all | It applies to figures compared in Match as well as to requested estimates. For a Match figure sent to review, the card may show our value to you before you choose |
| Rule 1, counts | Name the design effect to use (decision 11) |
| Rule 1, means | A variable with two values is always a proportion |
| Rule 2 | Count only clusters with a valid answer. In a certainty stratum, "cluster" means the unit of the next stage. A certain cluster taken whole counts as one unit, so an estimate only for it is held back. Independent rounds are strata |
| Rule 9 | It says `source_class` and `model_approval` are not in 15. They are. Add: "The suppression code is built and tested with a test threshold. With no threshold set, the report prints: no disclosure protection was applied to the tables" |
| Rule 10 | Version 0 gives only the comparison with replacement |
| Rule 11 | How to pass a certainty mark is now tested: the user marks the cluster and R adds the stratum (section 4) |
| Rule 13 | Differences of totals and counts wait (decision 8). Counts wait for decision 11 |
| Rule 15 | Add the two questions (26, 27). Add a row for `calibrate.formula`, if you approve decision 7 |
| Run record | Add the Match attempts and refused figures, `design_assumed`, the design as R rebuilt it, stamps and changes to approved values. Say that value labels of cluster, identifier and open-text columns are left out, and that a Match value is left empty when held back, or when sent to review and not chosen |

### Where 17 must change

| In [17](17_test_protocol.md) | Change |
|---|---|
| "A wrongly declared design" | Use the check names above as the "named checks". Run each fault twice: with and without the documented counts. Run Match on 20 variables, not one: estimate only, and with a standard error at 0, 1 and 2 decimals |
| Its planted faults | Add: a missing main weight on the replicate route; Fay declared as BRR, before and after calibration; reversed stages; a certainty cluster with no second stage; one stage with an fpc when two were sampled; linked rounds declared independent, and independent rounds declared as one sample; a weight-only file declared simple, with and without a named document |
| The same section | Test **correct** declarations too, under other names (`other`, `JKn`). None may be stopped |
| Edge cases | Add degrees of freedom for certainty strata (42 and 4), for a certain cluster taken whole (13 and 0) and for missing outcomes (13 and 6) |
| Tests table and release table, EstimatoR | Add: the 39 rules above; the model gate; file reading and missing codes; a full run with no model; deletion of uploads; re-run from the record |
| Release table, EstimatoR's pass mark "every planted small or recoverable cell held back" | Change to: "with a test threshold installed, every planted small or recoverable cell is held back; with no threshold, nothing is held back for disclosure and the report says so". Without this, 17 reads as if a public-use report were protected |
| Tests table, "Export disclosure check", and stage 2 | Add: "run with a test threshold in the test's own settings, never in the app". EvaluatR's row needs the same words. At stage 2, run it again with your agency's number |
| Release | Allow stage 1 release with the model off. The interpretation test is then not required, and the page says so |

## 14 · Open decisions

| # | Decision | My advice |
|---|---|---|
| 1 | Add `gate_for_model()` to the shared template, with the changes to `llm.R`, `chat.R` and `contract.R`? | Yes, switched on tool by tool. Now: three shared files changed, copied to QuestionR, svysegment and chaRt, their tests run again, and written exceptions for them and SurvAI_Expert. Later: each needs its own approval field and its facts rebuilt as pieces. Build EstimatoR with the model off until the gate exists |
| 2 | Does a failed Match block everything? | Yes, with the recorded way out |
| 3 | Add the documented counts to 15? | Yes. They are the only check here that catches missing clusters when nothing is published |
| 4 | Require a published standard error for the word "matched" to cover the variance design, and print what it rules out? | Yes |
| 5 | Formats: SPSS, Stata, SAS transport and CSV only | Yes. Add Excel only if users ask |
| 6 | At most 10 comparisons and 60 estimates | Yes. Change after three real reports |
| 7 | Use `calibrate.formula` when the control variables are known but their totals are not? | Yes, for post-stratified and raked weights, with the words "approximate". Not for trimmed weights until tested. It changes 16 rule 15, so it needs your approval there |
| 8 | Refuse differences of totals and counts | Yes. It narrows the agreed scope, so it is yours to refuse |
| 9 | Accept a published margin of error for Match | Not in version 0. Its confidence level and multiplier must be known |
| 10 | Which three public files to try this interview on | Your choice. One should have replicate weights and one a certainty stratum |
| 11 | Which design effect decides whether a count is shown? | The total's own, `deff = "replace"`. Look for the standard's meaning first |
| 12 | "I only have a weight": means and proportions with a warning, or nothing at all? | With the warning and no totals. Refusing outright is safer, but people would then declare "simple" with an invented document |
| 13 | How old calculation versions are kept | As separate functions in the same department file |
| 14 | No key box in the release with the model off | Yes. A box that does nothing invites a key for no reason |
| 15 | Build the small-cell suppression now, tested with a test threshold? | Yes. 17 asks for it before release, and adding it later would mean testing every table again. The other way is to weaken 17 for stage 1 |
| 16 | Close every design answer to the chat in version 0? | Yes. It costs convenience: you answer on cards, not by typing in the chat. The looser rule let the chat set a design answer from a "yes" given to something else |

**My recommendation:** approve sections 4 to 7 first, because the code depends on them. Then try the interview on paper with one real user guide before anything is built. If a careful analyst cannot answer questions 10 to 17 from it, the interview is wrong, and that is cheap to learn now. It has up to 27 questions. Most people will see about 15 [mine], which may still be too many.

### Where the existing pages disagree

Two more, on 16 rules 9 and 13, are in section 13.

| Pages | Disagreement | Used here |
|---|---|---|
| 15 `fpc` row, against my run | 15 says a size that varies inside a district "stops". The package only warns [run 03]. The script behind 15 printed warnings and errors the same way | EstimatoR stops itself (F2) |
| 15 `fpc` row and the help page, against my run | "Later stages are treated as complete". The package warned they were "treated as with replacement" [run 01, 03] | F3 refuses the case |
| 15 `weights` row | Relies on `na_weights = "fail"`. That argument belongs to `svydesign()` only | W1 on both routes |
| 15 rule 3, against an unfinished interview | A missing field refuses the file | `not_known` is a value |
| 15 `pps`, against the interview | 15 refuses unequal chances without replacement. Some documents tell users to treat it as with replacement | Refused, unless the document says so |
| 15 and 16 on `restricted` | 15 allows it once a threshold is set. 16 refuses it | 16 |
| 15 and 16 on an empty `source_class` | 15: the model is off. 16: no analysis | 16 |
| 04 against 16 on scope | Ratios in, differences out; and the reverse | 16 |
| 10 on ggiraph | Optional, "with its script inlined". The usual way of saving does not inline it [run 08] | Not in version 0 |
| 15 against mockup version 4 | `weighted_mean@2`; `weighted_mean@v2` | 15 |
| Mockup version 4 against the template | "Press Confirm"; the button is Approve | Template |

## What I did not check

| Item | State |
|---|---|
| Any real survey file or user guide | Not tried. All runs use the school samples, which are small and clean |
| How often published standard errors come from another method than the public file supports | Not known. If often, "not comparable" will be a common outcome |
| Whether documented cluster counts mean the clusters sampled or the disguised units on a public file | Not known. If the second, check C1 will stop correct declarations, and the written reason is the way on |
| BRR, Fay, certainty, rounds, single-cluster and small-population examples | Built from the school samples with invented pairs, weights or sizes. They show the method, not realistic sizes |
| The Match table on 20 variables | Three samples of one population. The shares will differ in other surveys |
| Checks R3 and R4 | Sketches on 18 declarations. Not tried on JK2 or successive-difference weights, or on real agency weights |
| `calibrate.formula` | One post-stratified and one raked example. Not trimming or bounded weights |
| Unequal chances without replacement; two-phase samples | The size of the error was not measured |
| Counts: which design effect the health statistics standard means | Not found |
| The interval function in 16 rule 3 | Not re-tested. It still lacks an independent hand calculation |
| Coverage of any interval | Not simulated |
| Speed and memory | One machine; random numbers. SPSS compression was tested on repeated values, so real files will shrink less |
| Reading SPSS or Stata files in other encodings | Not run |
| Temporary file deletion, sessions, the contract test | Read, not run. No app was started. The shared chat was driven with a stand-in for the model |
| The six stages and the stamps against the contract test | Not run. `prepare` for each stamp is untested |
| The template's behaviour with Haiku 5.5 | Not run. No model was called |
| The checks, the gate and the suppression as finished code | None exists |
| Whether R's tables, cards and stamps pass the contract test with every design field closed | Not run. The test's own code sets a gated field that has a `chat_check` as the analyst [read: `contract.R`], so I expect it to pass |
| Independent rounds with replicate weights | Not run. The rule in section 4 is caution |
| Whether 200 columns, 60 estimates or 10 comparisons suit your work | Judgement only |

## Change history

**Draft 4, 22 December 2026.** A checker listed 8 faults in draft 3 ([research/22](research/22_estimator_spec_reviews.md)). I checked each. New runs are in `est_11_draft4.R`.

| Section | What changed |
|---|---|
| 6, rule 15 | "Matched" needs at least one figure compared. All refused gives `not_attempted`. `figures` with none typed is not complete |
| 4, rule 10 | The sizes R passes for a cluster taken whole when no fpc is declared |
| 3, 8, 13 | A stratum column approved as a category keeps its labels |
| 2, 4, 6, 13 | The `review` stage lists each Match figure sent to review. Our value stays out of the files until you choose to show it |
| 4 | One word, `not_known`. 15 must rename its `unknown` |
| 3, 12, rule 19 | The row floor follows the `min_cases` setting |
| 4, 6 | Each Match figure has a `category` |
| Rule 39 | Covers fields and tables that hold blocked content. `row_is` and the title are exceptions |

**Draft 3, 22 December 2026.** A final checker listed 15 faults in draft 2 ([research/22](research/22_estimator_spec_reviews.md)). I checked each by running it or reading the code. New runs are in `est_10_draft3.R`.

| Section | What changed |
|---|---|
| Top | "The short version" is new. Repeated prose is cut |
| 2, 4 | Every design answer is closed to the chat. A state for every design table, and `match_choice` |
| 2, 8 | Names, column names and numbers are held outside the fields. The working columns are closed to the chat too, because names may not be sent before the codebook is approved |
| 3 | Identifier columns may be used in the design only |
| 4 | "I only have a weight"; independent rounds; who rebuilds certainty clusters and what C1 counts; a narrower claim on the adjust-domain option |
| 6, 7 | 16 rule 1 applies to Match. A different method skips the standard error only. No counts in Match yet |
| 8 | The gate is switched on tool by tool, with the work counted. Text boxes use the tool's own control |
| 10, 13, 14 | Suppression built now, with a test threshold. Rules 37 to 39, decisions 15 and 16, more changes for 16 and 17 |

**Draft 2, 22 December 2026.** Three reviewers read draft 1, on statistics, build and user journey. What each raised, and what was done, is in [research/22](research/22_estimator_spec_reviews.md). The largest changes: a matching standard error no longer counts as proof of the design; new design questions; stamps; the model off in the first release; 36 tested rules, up from 14.

**Not taken as proposed in draft 2:** column names of identifiers stay in the record, because 15 and 16 need them to recognise the file. The compressed SPSS format stays, because reading in two steps bounds its memory. The tool still offers a weight-only analysis, with a warning and no totals.
