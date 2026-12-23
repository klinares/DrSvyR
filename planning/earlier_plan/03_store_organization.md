# 03 · The store

How to organise the survey methodology store so one department can stand on it and two tools can share it.

Counts are from your catalog files on 21 December 2026. Recommendations are mine and untested. The audit design and the sharing plan were changed after an independent review; see [07_red_team_review.md](07_red_team_review.md).

## What you have

| Item | Count |
|---|---:|
| Documents | 473 (466 public) |
| Passages | 10,214 (8,803 public after removing duplicates) |
| Formulas | 4,228, in 3,687 groups |
| Code blocks | 5,113 (4,061 parse as R; none has been run) |
| Label vocabulary | 6 facets, 163 values: 12 error sources, 13 stages, 9 designs, 10 kinds, 12 roles, 107 topics |
| In-memory export | 117 MB on disk, about 540 MB in each R process |

Sources: your JPSM coursework (434 documents), the tidy survey book (17), an open sampling techniques book (12), questionnaire design training decks (3), and on the private side the Practical Tools textbook and six added readings.

The flat layout you settled on (`data/markdown` plus the catalog, with `private_*` files kept out of git) is sound. **I would not reshuffle folders.** What is missing is not structure. It is a small set of tables that tell the department who covers what and how far each label can be trusted.

## Three problems to fix first

**1. The labels have never been checked.** They were written by Gemma and Gemini. Nobody has compared them with a human coder.

| Error-source label | Public passages | Share |
|---|---:|---:|
| none | 6,503 | 74% |
| measurement | 1,055 | 12% |
| nonresponse | 654 | 7% |
| sampling | 261 | 3% |
| coverage | 242 | 3% |
| processing | 174 | 2% |
| specification, adjustment, linkage, selection, analytic, algorithmic | 365 together | 4% |

A passage can carry up to two labels, so the shares add to slightly more than 100%.

The sampling row shows why this matters. Only 261 passages carry the sampling label, yet 1,075 passages are about sample design topics. Had I built the specialists from error-source labels, the sample design specialist would have lost three quarters of its shelf. I built the scopes from topics instead, which cover far more passages.

**The fix is a small survey of your own store, aimed at the shelves.** My first design sampled by error-source label. That audited a facet the shelves do not use, and 300 passages spread over 12 labels and 18 courses would have left the rare labels with too few cases to estimate anything. The unit that matters is the shelf: is this passage rightly on it?

*What to estimate, for each shelf about to be hired:*

- **Precision.** Of the passages on the shelf, what share belongs there?
- **Misses.** Of the passages not on the shelf, what share should be? This includes the 728 unassigned passages and the "none" group.

*The design:*

| Choice | Recommendation | Why |
|---|---|---|
| Which shelves | The first four hires only: chair, sample design, estimation and variance, weighting | Audit what you are about to rely on. Repeat for later hires |
| Strata | The four shelves, plus one stratum for everything off them | One sample answers both questions |
| Clusters | Documents. Sample documents, then passages within them, or sample passages and treat the document as the cluster in the analysis | Passages from one document are alike. Ignoring that overstates precision |
| Size | About 60 passages a shelf and 150 off the shelves: about 390 in all | With 60 passages and 90% judged right, the 90% interval starts near 0.81. With 40 it starts near 0.79. Clustering widens both |
| Coding | You decide "belongs", "does not" or "unsure" for each shelf, without seeing the machine label | Blind coding is the point |
| Your own consistency | Re-code 60 of them, blind, two weeks later. A second coder on the same 60 is better if you have one | With one coder and no repeat, the standard has no reliability estimate |
| Measures, fixed first | Precision and miss rate for each shelf, with design-based intervals | A passage can sit on two shelves, so one overall agreement figure would mislead |
| Pass mark, fixed first | Yours to set. For example: the interval for precision stays above 0.80 | Decide before looking |

The interval figures come from [data/redteam_checks.R](data/redteam_checks.R). The audit is itself a small complex sample, so it can be analysed with the survey package, documents as PSUs. That makes it a good first exercise for the tool it supports.

About 390 coding decisions is several hours of your time. It is the one cost in Phase 1 that is not R.

Until the audit is done, labels and scopes should raise a passage's rank and never remove it from a search, which is how `TAG_BOOST` works today. If a shelf fails, that specialist runs without a scope: a skill file and the checks, searching the whole library.

**2. The export drops columns the department needs.** The store build leaves out `course` and `doc_type` on passages, the error-source label on formulas, and `language` and `runnable` on code. A specialist cannot be limited to a course or to worked examples without them.

**3. No code block has been run.** 4,061 parse. Running them in a sandbox at build time, at home, at no cost, would mark which ones work. That turns "the store has code" into "the store has code that runs". It would also catch the nine archived packages and the two misspellings of PracTools found in the package census.

## Tables to add

Small, hand-editable, under version control, next to the catalog. Together they are the department.

| Table | One row is | Why |
|---|---|---|
| `roster.csv` | A role: id, rank, arm, reports to, model role, status | The org chart as data. Draft: [data/department_roster.csv](data/department_roster.csv) |
| `scopes.csv` | Specialist, facet, value | Defines each shelf. Draft with 105 rows: [data/specialist_topic_scopes.csv](data/specialist_topic_scopes.csv) |
| `sources.csv` | A source: rights holder, tier, may it be quoted | A rights register. Decides what a public app may show |
| `shelf_audit.csv` | A hand-coded passage: shelf, your decision, date, first or repeat coding | The evidence behind every shelf |
| `measures.csv` | A registered calculation: name, version, function, known-answer test | What EstimatoR and the specialists may compute |
| `method_cards.csv` | A rule behind a measure or a check: the rule in a sentence, and the passage ids it rests on | What EstimatoR carries in place of the library |
| `route_log.csv` | One answered question: topic labels, level, calls, abstained or not. No question text | Shows what people ask, so shelves are stocked by demand |
| `exams/` | One file per specialist: question, expected answer, rubric, source | The gate before a specialist is switched on |
| `skills/` | One generated folder per specialist | Extends what `build/skills.R` produces today |

Two notes on scopes:

- 728 public passages belong to two topics I left unassigned: course administration (356) and "other" (372). They should stay out of every shelf.
- A scope should start as a boost. Turn it into a filter for a specialist only after the exam shows the filter helps.

## Three tiers

| Tier | Holds | Rule |
|---|---|---|
| **Public library** | Your own coursework writing, open texts, package documentation | Ships with the apps. May be quoted with a source |
| **Private reading room** | The Practical Tools textbook, added readings, anything copyrighted | Stays on your machines. May inform an answer at home. Never quoted. Never deployed to a public app |
| **Project workspace** | Data a user brings to EstimatoR | Lives for one session. Never written to the store. Never sent to a model |

You already run the first two with the `private_` prefix. The third is new and exists only when EstimatoR does.

One question I cannot settle for you: the public tier contains lecture material written by your instructors. Whether an app open to the public may quote it depends on terms I have not seen. For an app used by you or your team this matters less. It is the main reason decision 1 in the [README](README.md) comes first.

## One store, two tools

You asked whether the store should be shared, and said you were open to separating the tools if their skills work separately. They do, and the answer is: **one store at build time, and only ExpeRt carries it at run time.**

| Asset | ExpeRt | EstimatoR |
|---|---|---|
| Passages, formulas, code, labels | Loads all of it: 117 MB on disk, about 540 MB in each process | Loads none of it |
| Method cards | Not needed | A small table built from the store: for each measure and check, the rule and the passage ids behind it |
| Roster and scopes | Yes | The four specialists it uses |
| Skills | Advice skills | Estimation skills |
| Measures | Calls them for worked numbers | Its core |
| Exams | Graded answers | Known-answer numeric tests |
| User data | None | Session only |

My first draft had EstimatoR bundle a copy of the library. The critic pointed out that it needs almost none of it. A "why this method" link is a passage id and a link to ExpeRt, not 540 MB of memory. Leaving the library out also puts a wall between the process that holds respondent data and the one that holds a chat over the library.

How both stay on the same version:

1. **The store build writes a version stamp.** ExpeRt's export and EstimatoR's method cards both carry it.
2. **A contract test fails if the stamps differ**, the way DrSvyR already keeps its engine files identical.

If several apps later need the full library, two further steps exist: smaller exports per arm, or the store as its own service on Connect. Both add moving parts. I would not take either until memory forces it [mine].

Where the department lives: a sibling folder in DrSvyR, for example `DrSvyR/department/`, holding the store build, the tables above, skills, measures and exams. It is a plain folder, not an app and not a package. Apps copy what they need at deploy time, checked by the contract test. That is a change to your repository layout, so it needs your yes.

## Thin shelves

| Topic | Public passages | Sits with |
|---|---:|---|
| Small area estimation | 2 | R5 |
| MRP | 5 | D1 |
| Two-phase sampling | 8 | R2 |
| Algorithmic fairness | 9 | D4 |
| Experimental design | 11 | D3 |
| Face-to-face surveys | 12 | M3 |
| Multiple frames | 14 | R1 |
| Weight trimming | 15 | R4 |
| Dimension reduction | 15 | D4 |
| Area sampling | 16 | R1 |
| Incentives | 17 | R3 |
| Responsive and adaptive design | 23 | R3 |
| Record linkage | 127, nearly all from one course | D2 |
| Text analysis | 91 | D5 |

For each one, pick a path:

- **Stock it** from sources you may use: your own project write-ups (next section), open texts, and the vignettes of CRAN packages, which carry an open licence and runnable code. Candidates by gap are listed in [05_r_packages.md](05_r_packages.md).
- **Leave it thin and say so.** The specialist answers "the library has little on this" and stops. That is an honest answer and costs nothing.

The second path should be the default. A shelf stocked in a hurry from sources you have not read is worse than an empty one.

## What to bring in from your other repositories

None of your other repositories is in the store today. The ranking below is from [research/05](research/05_other_repos.md). Documents only.

| Order | Source | What it adds |
|---|---|---|
| 1 | eight-mile-sample: cheatsheet, sampling code document, manuscript | A documented sample design with equations and built-in checks, on public data |
| 2 | michigan-teen-survey-design: report and README design table | A full cost-optimal two-stage design with stated numeric answers |
| 3 | weighted_inference_survey_estimation: README, design note, code comments | Your own treatment of design-based variance for latent class models. Also the seed of EstimatoR |
| 4 | weighted_and_biased: mode bridge analysis, `PROMPT.md`, modelling notes, the TSE talk | Coverage, nonresponse, mode and adjustment in one place. `PROMPT.md` is a template for a student's work order |
| 5 | hot_topic: README, hand-off note, tests | The found-data arm, with tested code and a Connect deployment |
| 6 | Latent_to_Language and UM-IHC: manuscript, prompt notes, talk | Language models in surveys, where the store is thin |
| 7 | ask-the-rotarians: prompt design document | A coding protocol for open-ended answers with a human audit |

Two of these double as exam material because they contain worked answers. The Michigan design gives intraclass correlations of 0.0306, 0.0204 and 0.0143, an optimal cluster size of 53, 88 schools, 4,721 students and a cost of $497,200. Those are from the research report. I have not recomputed them.

## What never goes in

- Any respondent-level file: the `.sav`, `.rds` and `.parquet` survey files in your project folders, open-text responses, scraped comments.
- Sampling frames and rosters, such as the school frame and student list.
- Copyrighted PDFs: readings, literature folders, course handouts.
- Any key or token file.
- Course data sets. They help code run, so they belong in a sandbox data folder for the build step, not in a text store.

Some public data sets come with terms of use that limit redistribution. Check those before anything from them appears in a shared store.

## Gaps in the coursework side

From [research/03](research/03_coursework_inventory.md):

- **Syllabi (18).** Not in the store. They would give each specialist its course objectives and week structure. Worth adding.
- **Raw R scripts.** No `.R` file is in the store, only documents. Scripts are the best source for student skills.
- **Office files.** Budget and schedule workbooks from SURV670 and Solver workbooks from SURV745 are worth converting. They are the only material on survey costs.
- **SURV721.** Only 6 documents, for a course that was a research project.
- **SURV621 and SURV632.** No assignments or labs in the store, though some exist on disk.
- **A defect to fix before reuse:** in `equation_catalog.csv`, `\beta` has been read as a backspace followed by "eta".

## Order of work

1. Export the dropped columns.
2. Add `roster.csv`, `scopes.csv` and `sources.csv`.
3. Run the shelf audit for the first four hires.
4. Run the code blocks and record which work.
5. Add syllabi and raw scripts.
6. Bring in the first three project sources.
7. Decide thin shelf by thin shelf whether to stock or abstain.

Steps 1 to 4 cost nothing at home. They come before any hiring.
