# Brief for the next chat: build the DrSvyR harness

Written 22 December 2026, at the end of the planning chat. Paste this whole file as the first message of a new chat opened in `D:\repos\DrSvyR`. It is written to the assistant.

## Who you are working with

Kevin is a survey methodologist and the sole maintainer. Act as an expert survey methodologist and data scientist who advises him. Give a frank read early, play devil's advocate, state limits without being asked, never invent a function or a citation, label what you verified against what is your judgement, and write plainly.

Three rules he had to repeat in the planning chat. Do not make him repeat them:

1. **The means are fixed.** Use the R packages `commons` and `btw`, agent skills, and `ellmer`. If a named tool hits an obstacle, stop and ask. Never plan around it silently.
2. **The store is all his**, including the purchased textbook. Do not ask about ownership and do not add "private" labels. The tools use the materials to inform agents and do not show book passages to users.
3. **Do not burn tokens on side specifications.** Build a working slice, test it, then decide what is next.

## The vision

DrSvyR is the home for tools that let people do good survey work from Kevin's materials, and that standardise estimation: a user who brings data from a complex design gets strata and clusters respected every time. Users know their survey, population and expected estimate. They do not know R, complex designs, design effects or intraclass correlation, and they rely on the margin of error.

| Tool | What it does |
|---|---|
| Surv_expeRt | Chat that answers survey research questions from the knowledge store. No required references to users; every retrieval is logged for testing |
| Surv_questionR | Helps write and evaluate attitudinal, behavioural and sensitive items, with agents skilled on the measurement side of total survey error |
| Surv_estimatoR | Users upload survey data and the technical report. Agents produce design-based estimates and a publish-ready HTML report with charts. Calibration, adjustment and evaluation come later |
| Home | A modern static website built from `README.md`: what the project is, how it was designed, one card per tool with the gap it addresses and a link to its source or readme, in the style of `D:\repos\klinares.github.io`. It has a "specialized tools" section for svysegment, inteRn, template and others to come |

Benched: Surv_designR (effective sample size and power for a wanted precision). Dropped: EvaluatR as a separate tool, and MCP (the tools do not depend on it).

## How the harness works

- **R computes every number.** Agents run registered scripts and never type a number. Packages: `survey`, `srvyr`, `PracTools`, `tidymodels`, and others as skills are written for them.
- **An academic department as a review structure.** Postdoc agents (Sonnet) do the work. Faculty agents (Opus) review it. One faculty reviewer always covers the trade-off between bias and variance. Gemma 4 is available at work through the same base address and is a second model family for an independent read.
- **The agent decides the variance estimator from the materials**: the knowledge store plus the survey's technical report, data dictionary (`data-dict.yaml`) and data. The decision is grounded in survey methodology, not in the model's training. It records which passages it used.
- **Ambiguity is settled by explaining, then asking.** If the agent finds no stratum variable, it says so, explains with examples what one usually looks like, and the user settles it. A telephone survey with only weights may be legitimate: the postdoc judges whether to estimate or ask its faculty adviser.
- **Human on the loop.** Users confirm what they know after an explanation. They can stop a run. They are not asked to read R code.
- **Three layers.** Store (experience and context, by theme), skills (how to use a package and how to explain the result), scripts (the R that computes).
- **Themes are a tree.** Total survey error is at the centre. Around it: applied sample design, survey statistics, social-science measurement, data science and survey machine learning, and newer frameworks. A passage may carry several themes.
- **Microdata never reaches a model.** Only labels and aggregates do. Errors must pass the same gate as results.
- **Technical reports are uploaded in each tool** where an agent needs them. A survey database (SPSS and Stata files, technical reports, fielded questionnaires) comes later; it does not exist at work yet.

## What was verified on 22 December 2026

Full worker reports are in `planning/checks_2026-12-22/` (`workers_summary.txt`, `workers_full_report.json`, and the scripts). Each was checked by a second worker. Re-run anything you rely on.

**Packages on this machine.** btw 1.5.1, commons 0.2.1, ellmer 0.5.2, shinychat 0.5.1, ragnar 0.3.0, mcptools 1.0.3, survey 4.5, srvyr 1.3.1, PracTools 1.7.5, R 4.6.1. Not installed: pins, vitals.

**btw and shinychat need S7 1.0.1.** The main library still has S7 0.2.2, because six long-running R programs of Kevin's hold the file open. A side library has the fix. Until the main library is updated, start R work with:

```r
.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))
```

To fix it properly, Kevin stops those programs and runs `install.packages("S7")`.

**btw: use it as a parts library.**
- Good for skill folders, help-page tools and project context files (`btw.md`, then `AGENTS.md`, then `CLAUDE.md`).
- A skill is a folder with `SKILL.md` (front matter: `name`, `description`) and optional `scripts/`, `references/`, `assets/`. btw searches `./.btw/skills` and `./.agents/skills`, not `.claude/skills`. It does not run bundled scripts, and reference files must sit under the working directory.
- Do not build the postdoc and faculty roles on btw agent files. They cannot name your registered scripts, an agent with no `tools` field gets every tool including `run_r`, there is no depth limit, sessions are shared across users, and replies are free text.
- `btw_app()` is for local use only. Its data tools see only the global environment and can send real values.

**commons: use it as the registered-calculation layer.**
- `measure()` registers a calculation; a design-based mean ran with no model and matched `survey`.
- Run postdoc agents in `mode = "trusted only"`: no `run_r`, no `run_sql`, one process, no sandbox needed. That mode gives no provenance badge and no report, so the harness builds both.
- A measure that returns a raw `svystat`, `svyciprop` or `svyglm` object loses its standard error on the way to the model and the user. Every measure must return a table: estimate, standard error, interval, degrees of freedom, n, design id, script and version.
- Never define estimates in the data dictionary. A dictionary metric returned 662.29 marked trusted with no standard error, even in trusted-only mode. Reject any dictionary that holds metric definitions.
- The dictionary is `data-dict.yaml` with a top-level `tables` key. A column's `label` is not shown to the model; copy SPSS and Stata labels into `description`. Write it from `haven` labels with our own script.
- commons has one agent and no reviewer. Its context layer is keyword search limited to three chunks and is not the methodology store.

**So the roles are built directly in ellmer:** one postdoc and one faculty chat per Shiny session, created inside the server function, each with an explicit tool list, and the faculty review called from R code with a structured verdict so it cannot be skipped.

**The store already exists** in `SurvAI_Expert/` (builder `build/store.R`, search in `R/retrieve.R` and `R/embed.R`): 473 documents, 10,214 passages, keyword search in SQL, vector search, rank fusion, model re-ranking, fallbacks, and an export the app reads without DuckDB. Kevin's earlier test on 103 questions: right document in the top five 82% with keywords, 88% with re-ranking. Migrate and extend it; do not rebuild it.
- Add the theme tree and aliases (reuse the existing `passage_tags` table).
- Add parent sections, derived from existing headings. Keep current passages and ids, or all labelling and embedding must be redone.
- Add design facts to the query, a retrieval log, and section-level test questions scored in R.
- Do not build on `ragnar` for work: opening its store installs DuckDB extensions, which the work guide says the server does not allow.
- Test the work re-ranking model first. The two Gemma models ranked slightly worse than no re-ranking in the earlier test.
- A "not enough support" signal cannot come from the fused rank score.
- The current app shows passage text, including the textbook. The new design shows only the reference for book sources.
- Hosting, so the store stays out of GitHub: a restricted pin on work Posit Connect (about 117 MB, under the advised 500 MB) if `pins` is allowed there; otherwise bundle the export with the app.

**The central estimation risk, run in R on the public school samples.** A wrong design gives a right estimate and a confidently wrong standard error with no warning: clusters left out, 23.54 becomes 7.82; second stage declared as first, 30.10 becomes 20.02. A matching mean says nothing about the standard error. `survey` accepts a negative weight silently. `svyciprop(method = "beta")` returned 0.5 to 0.5 for a zero-variance proportion. Details and the checks that follow are in `planning/earlier_plan/19_estimator_specification.md` and `16_report_rules.md`.

**tidymodels cautions (from memory, not run).** Default cross-validation splits clusters; weights are not honoured by every engine; uncertainty from a model that makes weights is not carried into standard errors.

## State of the repository

- `klinares/DrSvyR` is now **private**.
- Local `main` holds everything: it was fast-forwarded to `survai-chat-first`, plus one commit renaming the six added-reading PDFs, plus this planning folder. **It is ahead of `origin/main` and not pushed.** Ask before pushing.
- `survai-expert` could not be merged (conflicts in three files; it is a November scaffold that the tool has moved past). It is kept and tagged `archive/survai-expert`. No branch was deleted; `CLAUDE.md` rule 8 forbids it without Kevin's yes.
- The store's build still uses the `private_` prefix on seven markdown files and four catalog files to keep them out of the public store. Kevin wants no private labels, so drop that split in the rebuild. The repository being private is now the protection.
- The textbook and course documents are still in the history of the repository, including two old pull requests.
- On GitHub, the shared-file contract fails for QuestionR and chaRt until `main` is pushed.
- `D:\repos\SurvAI_brainstorm` was sent to the Recycle Bin. What matters from it is in `planning/`.
- SurvAI_Expert has no separate repository on this machine; it lives in `DrSvyR/SurvAI_Expert`. Migrate what is needed; leave the rest alone for now.
- Read `CLAUDE.md` for the hard rules: tidyverse style, no `for` or `while`, function-only `R/` files, no parallelism, never edit a shared template file inside a tool, small commits, never force-push.

## What is in `planning/`

| Folder | Holds |
|---|---|
| `earlier_plan/` | The pages worth keeping from the planning chat. They assumed four separate apps and no commons, so treat them as source material for skills, checks and tests, not as the plan. Most useful: `19` (design interview, declaration checks, Match), `16` (report rules), `17` (test protocol), `18` (wording flags to data indicators), `20` (data-quality indicators), `05` (packages by course) |
| `research/` | Research notes and reviews, and the course and package inventories |
| `r_checks/` | R scripts behind the verified figures |
| `checks_2026-12-22/` | Today's worker reports and scripts on btw, commons, the store and the repository |

## Order of work

1. **Confirm the ground.** Read `CLAUDE.md`, this brief and the worker summary. Check that btw loads. Ask Kevin whether to push `main`.
2. **Write one map page for approval**: tools against themes, skills, R packages, review standards and source materials. Keep it to one page.
3. **Build the store.** Migrate the SurvAI_Expert store into the clean structure, add the theme tree, parent sections, aliases and the retrieval log. Test retrieval with R scoring on the existing question set, re-baselined first.
4. **Build Surv_estimatoR's first slice on the store.** One public survey with its technical report and data dictionary. Estimation only: a mean and a proportion under the complex design. Postdoc and faculty roles in ellmer, calculations as commons measures in trusted-only mode, the microdata gate, and the HTML report.
5. **Test it.** One command, scored by R: did the declared design equal the truth, did the estimate and margin of error match the published ones, did the faculty reviewer catch planted wrong designs. Run each case three times. Compare with and without the reviewer.
6. **Review what worked** with Kevin before starting the other tools or the website.

## Testing rules

- Prefer scoring by R over scoring by a model. Where a judge model is needed (ExpeRt answers), use a different model family and check it against a small set Kevin has marked.
- No paid model call at home without Kevin's explicit yes. Tests at home use recorded replies. Kevin runs paid evaluations at work.
- Tests use cheaper models; the judge at home is Haiku 5.5.

## Not known yet (ask Kevin, or check at work)

- Whether each work model supports tool calling through the work base address, and how well Gemma chooses tools.
- Work Posit Connect: version, time-outs, memory per process, writable storage, whether `pins` is allowed, whether an embedding model is available.
- Whether the GitHub organisation should come now or later. Advice from the planning chat: keep one repository until the first slice works, because the template contract test compares each tool with the template folder beside it.
- Whether to remove the textbook and course documents from the repository's history.

## Safety rules that always hold

- Never open or print keys, `.Renviron`, `.env`, `api-keys.csv` or `hf_token.txt`.
- Respondent-level data never enters a repository, a log, an error message or a model.
- Never push, force-push, merge to `main` on GitHub or delete a branch without Kevin's yes.
- Never overwrite a file Kevin already has; save a new version under a new name.
