# 06. The DrSvyR suite: shared engine, sibling tools, website, plugin, history

Researcher F, 2026-12-21. Read-only survey of `D:\repos\DrSvyR` (branch `survai-chat-first`), `D:\repos\klinares.github.io`, and the installed plugin `survey-methodologist-advisor`. SurvAI_Expert was read only where it sits on the shared engine; another researcher covers it in depth. Anything inferred is marked **(inferred)**.

---

## 1. The engine contract

### 1.1 What is shared, byte for byte

`template/tests/contract.R` defines `CONTRACT_SHARED`:

| Shared file | Holds (main functions) |
|---|---|
| `R/shell.R` | `app_shell()`, `app_theme()`, `start_page()` (4 fixed cards; `START_WHAT_MAX_WORDS = 70`, `START_STEPS = 3`), `tool_tab()`, `app_card()`, `method_ui()`, `status_line()`, `hover_plot()`, `WHO_DECIDES` |
| `R/fields.R` | `APP_FIELDS` reading, `field_set()`, `field_confirm()`, `field_value()`, `field_next()`, verbatim check (`verbatim_found()`, `analyst_words()`), stages and approval (`approval_rows/ready/holds/changes`, `field_approve()`, `approval_keep()`), `hand_route()`, `fields_restart()`, the decision log (`field_log()`, `log_table()`) |
| `R/chat.R` | `read_reflexes()`, `reflexes_prompt()`, `chat_system_prompt()`, six reply types (`CHAT_TYPES`: ask, set, explain, point, draft, cannot), `chat_problems()`, `chat_reply()`, `md_text()` escaping, `chat_tell()`, `chat_send()`, `mod_chat_ui()`, `mod_chat_server(id, state, fields, facts, ask, max_exchanges, own, evidence, stages, approved, summary_extra)` |
| `R/llm.R` | `APP_LLM`, `.app_keys`, `.app_llm`, `key_in_force()`, `check_connection()`, `mod_key_ui/server()`, `llm_complete()`, `llm_json()`, JSON repair (`parse_json_block()`, `repair_json_quotes()`, `repair_json_close()`), `unknown_numbers()` (the number check) |
| `R/report.R` | `report_html()` (29 lines) |
| `www/drsvyr.css` | shared styling |
| `www/reflexes/interviewer.md` | the interviewer persona and reflexes (Version 0.2) |
| `tests/contract.R` | the contract test itself (836 lines, 17 rules) |

I hashed them on disk (MD5, first 6 chars): **all identical** in template, svysegment, QuestionR, chaRt. SurvAI_Expert holds only `R/shell.R`, `R/llm.R`, `www/drsvyr.css`, `tests/contract.R`, also identical. (CLAUDE.md says the same: SurvAI's page "is a chat of its own with no fields and no interview".)

### 1.2 What `tests/contract.R` enforces (`CONTRACT_RULES`)

1. Shared files equal the template's, by hash. 2. Page is `app_shell()` with three pages: Start here, the tool's tab, Methodology. 3. Start here is `start_page()` within word limits. 4. No `page_navbar()` and no Confirm/Approve/Change something/Start over button outside shared files. 5. The tool's own CSS is one file `www/<tool>.css` scoped under `.app-tool-<tool>`. 6. Every field has `ask`, `check`, `gated`; a gated field is not applied without Approve. 7. A chat `set` that fails its check, or is not the analyst's verbatim words, is not applied. 8. Methodology is last and is `method_ui()`. 9. The chat is `mod_chat_ui()` with one append behind `md_text()`. 10. A tool's own turn takes a message or passes it once. 11. `chat_tell()` output is escaped. 12. Suggestion/`chat_send()` text is not the analyst's words. 13. Proposal-over-confirmed semantics (`holds`). 14. The approval is the analyst's: one R summary per ready stage, no model call; stale Approve refused; stages in order. 15. Start over is R's. 16. Interview first: no field inputs on the tab except `own_box` fields while a key is present. 17. `APP_LLM` assigned only in `R/llm.R` and at most once in `app.R`; no value looks like a key.

The test drives the chat with a stub (no model) via `shiny::testServer`. Stated limit (header and SKILL.md): it cannot prove a tool's computing code uses only applied values; "the manager" reads computing code at each conversion. `tests/smoke.R` in the template breaks each rule on a temporary copy to show it fails.

### 1.3 How a new tool is created (`.claude/skills/drsvyr-app/SKILL.md`, `template/README.md`)

1. Copy `template/`, rename it, delete `manager/`. 2. Rename own files to `R/fields_<tool>.R`, `R/tool_<tool>.R`, `www/<tool>.css`, `www/reflexes/<tool>.md`; set `APP_TOOL`. 3. Declare `APP_FIELDS` (ask, check, gated; optional `needs`, `required`, `verbatim`, `unknown`, `holds`, `applies`, `own_box`, `stage`); gate anything that moves an estimate (weight, design). 4. R computes every number; the chat may only say what `tool_facts()` gives (number-checked). 5. Tool reflexes in `www/reflexes/<tool>.md`, same format, **no digits**. 6. Finish with `Rscript --no-init-file tests/smoke.R` passing (which runs the contract test). Never edit a shared file inside a tool: change `template/`, run its smoke test, copy to every tool.

A tool owns: `app.R` settings, `new_state()`, its fields, computing code, reflexes, CSS, tests, Start here and Methodology text (DESIGN §5).

### 1.4 How LLM calls are plumbed (`template/R/llm.R`)

| Aspect | Verified behaviour |
|---|---|
| Endpoint | `APP_LLM <- list(format = "anthropic", base_url = "https://api.anthropic.com/v1", key_var = "ANTHROPIC_API_KEY", model = "claude-sonnet-5-5", max_tokens = 4000, timeout = 120, cache = "5m")`; `format = "openai"` switches to `ellmer::chat_openai_compatible()` |
| Key | Pasted per session into `.app_keys[[session$token]]`, removed on session end. Environment key used only when `app.R` assigns `SERVER_KEY <- TRUE` to `globalenv()` (SurvAI public/haiku). Key passed as `credentials = function() key` (closure), scrubbed from error text with `gsub(key, "[key]", ...)` |
| Key check | `check_connection()` lists the endpoint's models (no prompt, no tokens) and checks `cfg$model` is listed |
| One call | `llm_complete()`: fresh `ellmer` chat per request (no history), records `finish` attribute (`"length"` when cut off), classes 4xx (not 429) as `llm_client_error` |
| JSON mode | Prompt-based: `JSON_QUOTE_RULE` appended; `llm_json()` parses with `parse_json_block()` + two repair passes; rejects echoed placeholders (`is_placeholder_reply()`) |
| Retries | `llm_json(max_times = 2L)` via `purrr::reduce`; client errors and cut-offs not retried usefully |
| Call counting | `.app_llm$calls` incremented per call (per R process) |
| Cost caps | **None in the shared file.** Caps live in tools: QuestionR `.llm_state$retries` per session ("a session stops after 10 repeat attempts"), work budget 300 calls / 4 h noted in its README; SurvAI `CALLS_PER_WINDOW`, `CALLS_PER_DAY`, `AGENT_MAX_SEARCHES/SECONDS/USD/TOKENS` in `SurvAI_Expert/app.R`; template `tests/live_check.R` "at most 12" calls |
| Number check | `unknown_numbers(txt, evidence)`: every number in model text must appear in evidence at written precision or as a percentage of a proportion |

---

## 2. Each tool

| Tool | What it does / user | Inputs -> outputs | TSE arm | Maturity | Model steering |
|---|---|---|---|---|---|
| **svysegment** | Weighted latent class segments of a battery, compared across groups with design-based intervals. Analyst who knows the survey, does not fit LCA | `.sav`/`.dta` upload (`APP_MAX_UPLOAD_MB <- 300`), design columns, battery -> one self-contained HTML report | Analysis/estimation; measurement (latent constructs, BCH correction of classification error); representation only via design-based variance | Most mature: 10,227 lines in `R/`+`app.R`; references `tests/reference_phase1.rds`, `reference_phase2.rds` reproduced; no STATUS file; `manager/DESIGN.md` | `www/reflexes/svysegment.md` (writer + chat), `svysegment_chat.md` (chat only), `www/reporting_style.md` (report writing only, has digits so the chat never gets it); `R/ai_reflexes.R`; two named roles `SEG_LLM_ROLES <- c("pm", "worker")` that map to one model |
| **QuestionR** | Expert-review appraisal and item writing for a questionnaire. Public opinion analyst. "It is not a pretest" | Pasted questionnaire + brief -> review rows (Fix / Consider / None found), drafted items, HTML report, Copy for Word | Measurement (questionnaire-induced measurement error: wording, response options, order, mode) | In development; on engine since T3; gold test 27 items (20 flawed, 7 controls); README says history before the engine is in git (commit `b3157da`). **No `STATUS.md` exists in the folder now** (README table names one; not present) | Reviewer/writer reflexes in `www/reviewer/*.md` (8 files, checksummed); chat reflexes `www/reflexes/questionr.md`; R assembles every prompt (`R/reflexes.R`: `build_step_prompt()`, `assemble_system()`, `reflexes_in_force()`); several requests in flight (`qr_complete_all()`) |
| **chaRt** | Publishable charts, codebook and HTML report from a data file (not survey microdata; "no weighting and no design-based inference", DESIGN §1) | CSV/TSV/Excel -> specs drawn by one R renderer, dashboard, codebook, report, export zip | Reporting/delivery (SURV752, SURV727) | v1.0 tag `chart-v1.0`; on engine T5-T8; 701/701 fast + 35/35 heavy checks; STATUS lists what nobody has seen (T8 interview live, work server) | Reflex files in `www/chart_calls/*.md` (one per call family, drafted "from the SURV752 and SURV727 course materials, not by Claude Code", checksummed), `www/reflexes/chart.md` for the chat, and `www/skills/*.md` "design skills" (analyst picks one per dashboard; office skills via `APP_SKILLS_DIR`); `spec_lint()` rules enforced by R with no model call |
| **inteRn** | AI coding intern in RStudio (not an app) | Console `ask()`, `%ask%`, `open_intern()` Viewer chat | Coding help (cross-cutting) | `tests/smoke.R` (no API) and `tests/live.R` (~40 live questions, transcript `live_log.md`) | `system.md` (40 lines) plus tool-calling: `describe_object`, `env_summary`, `profile_object`, `get_function_source`, `list_files`, `read_file`, `edit_file`, `write_file`, `run_code`; `INTERN_LLM$pm` model; own config in `config.R` |
| **SurvAI_Expert** (context only) | Methodology Q&A and situational advice from the course store | Question (and optional report upload at work) -> answer with passages, formulas, R examples | Cross-cutting "faculty" knowledge | Most active (all recent commits) | Its own pipeline prompts in `www/pipeline/`; roles `worker`, `adviser`, `manager`, `embed` per profile in `MODEL_PROFILES` |

Documentation drift found: root `CLAUDE.md` says svysegment's endpoint is `WISE_LLM` in `R/llm.R` and its writing reflexes are `www/ai_reflexes.md`; svysegment's README says `WISE_LLM_WORK`. The code uses the shared `APP_LLM`, and `AI_REFLEXES_FILE <- file.path("www", "reflexes", "svysegment.md")`. inteRn's README says "powered by Claude Opus" while `INTERN_LLM$pm = "claude-sonnet-5"`.

---

## 3. The reflex pattern: is a reflex file an agent skill?

**Format** (shared parser `read_reflexes()` in `R/chat.R`; stricter parser `parse_reflex_file()` in `QuestionR/R/reflexes.R`): `## Persona`, `## Reflexes` with `### id` blocks of one-line `When / Say / Never / Source` (QuestionR adds `Check`, `Label`, `Applies`; chaRt adds `Label`), `## Prohibitions`, optional `## Output format`. HTML comments and `Source` lines are stripped before sending ("Sources are for people and are never sent"). Files carry a `Version:` line (QuestionR reviewer files 0.2 to 1.1). No digits outside Source lines in chat reflexes, because a number in the prompt would pass the number check.

**Loaded per call, scoped by R.** QuestionR's `www/reviewer/README.md` table fixes which files go to which call (draft: core, generate, kind, mode; refine adds a CHECKLIST of Check lines; evaluate part vs. whole questionnaire). chaRt's DESIGN §7: "R picks the reflex files", core always, a family file only when that family is in play. The chat reads `interviewer.md` first, then the tool's files alphabetically, on every message (edits take effect next message).

**Protection.** QuestionR `tests/smoke.R` holds `REFLEX_SHA` (SHA-256 per reviewer file) and fails on any change: "The reflex files are edited only in the Claude project; a change here must be deliberate." chaRt checksums its call files in its smoke test (per `www/chart_calls/README.md`). Shared `interviewer.md` is protected by contract rule 1. QuestionR's parser stops the app on any line outside the format ("a dropped line is a rule a model is never told").

**Grounding today.** Hand-drafted in "the Claude project" (the manager), not generated. Source lines cite course codes and readings, for example QuestionR `core.md` cites "SURV632 (four-stage response-process model)" next to Yan IASS/WSS sessions; chaRt cites SURV752 and SURV727; svysegment's engine comments cite SURV701 ("subset the design, not the data"). QuestionR's sources are external papers stored in `www/reflex_materials/` with `sources.csv` (not from the SurvAI store).

**Verdict (analysis).** A reflex file already behaves like a scoped agent skill: a versioned, checksummed, human-edited instruction set, selected by deterministic R per call, with provenance kept out of the prompt. What it lacks compared with a Claude skill: no passage-level citation into the SurvAI store, no tool list, no explicit role owner. The closest existing bridge is `SurvAI_Expert/build/skills.R`, which *generates* 11 Claude Code skills into `SurvAI_Expert/.claude/skills/` (topic skills under 150 lines, public catalog only, each check citing a passage id like `[jpsm/applied_sampling_SURV625/lectures/Lecture3#p0033]`, "Generated by build/skills.R from the public catalog; do not edit by hand"). So both directions exist: hand-written reflexes (checksummed) and store-generated skills (regenerated). A reflex file could carry store passage ids in its `Source` line without changing what is sent **(inferred: the parsers already strip Source)**; generating reflexes would collide with the "edited only in the Claude project" and checksum rule unless the generator output is reviewed and the checksum is updated deliberately, as chaRt's `build/convert_skill.R` ledger design (DESIGN §11) already proposes for an office skill.

---

## 4. Estimation code that already exists

All in svysegment; it uses the **`survey` package only** (no `srvyr` anywhere in `svysegment/R`; grep verified). inteRn's `describe_design()` recognises both `survey` designs and `tbl_svy` (srvyr) objects, and its system prompt requires "`survey` or `srvyr` design objects".

| Function (file) | What it does | Seed for a "trusted calculations" layer? |
|---|---|---|
| `build_design_frame(raw, map, kind)` (`R/data.R`) | Normalises design columns to `id, strata, psu, wt` for three kinds: `documented` (strata + PSU), `interviewer` (interviewer as PSU, one stratum), `groups` (only a weight: `DESIGN_GROUPS = 50` hash-dealt random groups via `design_groups()`) | Yes: the design-specification step |
| `design_key()`, `design_checks()`, `design_degf()`, `assert_design_ok()`, `design_words()` (`R/data.R`) | Type-safe identifiers, checks (singleton strata, interviewer share over `DESIGN_SHARE_WARN = 0.20`, df under `DESIGN_DF_WARN = 30`), `survey::degf()` of the replicate design, plain-language description | Yes: design diagnostics and the "documented or assumed" wording |
| `build_rep_design(dat, cfg)` (`R/engine.R`) | Stops on single-PSU strata; `svydesign(ids, strata, weights, nest = TRUE)` then `as.svrepdesign(des, type = "JKn", mse = TRUE)`; comments explain why `mse = TRUE` is explicit | Yes, core |
| `replicate_variance(rep_des, theta_fun, theta_hat, keep)` (`R/engine.R`) | Generic JRR variance for any statistic: `V = scale * crossprod(d * sqrt(rscales))` centred on full-sample estimate; `keep` index restricts rows of the full design (unconditional subpopulation); counts failed replicates, reports `travel_ratio`, `n_wild` | Yes, the most reusable single function |
| `em_run()`, `best_of_starts()`, `search_sizes()`, `align_to()`, `entropy_R2()`, `bvr_pairs()`, `item_discrimination()` (`R/engine.R`, `R/model.R`) | Weighted EM latent class model, two-stage start sets, label alignment across replicates, diagnostics | LCA-specific |
| `bch_weights()`, `BCH_RCOND_MIN` (`R/engine.R`) | BCH classification-error correction | Measurement-error correction |
| `share_ci()`, `measurement_se()` (`R/model.R`) | Share intervals with transform/truncation; replicate SEs for measurement parameters | Yes |
| `group_shares()`, `domain_marginals()`, `domain_estimates()`, `estimate_domain()` (`R/results.R`) | `survey::svymean()` and `survey::svyby(~ .segf, reformulate(v), rep_des, survey::svymean)` with row/column checks for levels svyby silently omits | Yes: domain estimation with guards |
| `domain_separations(..., wald, alpha = 0.05)`, `pick_estimator()` (`R/engine.R`) | Which groups differ, by design-based Wald test with Holm adjustment using replicate covariance (fallback: non-overlapping intervals) | Yes: "R decides which groups differ" |
| `check_map()`, `apply_map()`, `recode_audit()` (`R/data.R`) | Recode rules checked on replicates (six rules, e.g. empty in at least one replicate) | Yes: recode safety |

Historical: commit `b41b0a0` (2026-11-06) added `ai_skills/survey-design/scripts/design_check.R` with `design_spec()`, `check_weights()`, `check_strata_psu()`, `check_fpc()`, `check_repweights()`, `check_design_inputs()`, `build_design()`; the `ai_skills/` folder is not in the current tree (removal commit not identified).

No other estimation code in DrSvyR: template computes a weighted count only; chaRt explicitly applies no weight or design; QuestionR estimates nothing.

---

## 5. Privacy patterns an estimation tool must keep

- Root README: "Respondent data never enters this repository." `.gitignore` blocks `*.sav *.zsav *.dta *.parquet *.rds`, `/*/data/*`, `output/ cache/ decisions/ dict/`, re-admitting only the LAPOP demo file and two reference `.rds`.
- svysegment `R/core.R`: `assert_outside_repo()`, per-session temporary work folder deleted when the tab closes; "Nothing in the workflow writes to the repository at run time." `R/data.R`: "The codebook is also the boundary for confidentiality ... the only object from this stage that is ever put in a prompt."
- Engine (DESIGN §3, §4.5, §8.6): "No model sees a respondent record or a standard error." The model gets column names, labels, value labels and counts; R computes every number; replies are number-checked (`unknown_numbers()`).
- inteRn: sees names, classes, column types, labels, factor levels; `profile_object()` gives unweighted aggregates with counts below `suppress_n = 10` shown as `<10` and one more cell marked "suppressed" so the small one cannot be derived (`suppress_counts()`); refuses data-file extensions (`INTERN_DATA_EXT`) and secret files (`INTERN_SECRET_FILES`, `is_secret_name()`); only inside `allow_dirs`; `with_approval()` / `intern_approve()` before `run_code`, `edit_file`, `write_file`; the model sees only whether code ran, not its output, unless the user shares it.
- chaRt DESIGN §4: no rows; categories over 30 levels and free text sent as a distinct count; column names treated as untrusted data in a delimited block. Exception since Phase 11B: aggregated tables up to 60 rows and the chart image on Design (limit `APP_DESIGN_IMAGES`).
- Classification: svysegment `APP_CLASSIFICATION <- "UNCLASSIFIED"`, the default answer to the chat's "Report classification" question; no banner drawn.
- Upload limits: `APP_MAX_UPLOAD_MB <- 300` sets `shiny.maxRequestSize` (svysegment). SurvAI public profile: no upload at all.
- Keys: never in repository; contract rule 17 checks no value looks like a key; QuestionR `scrub_secrets()`; reports scrub the key (chaRt STATUS).
- SurvAI: `private_*` markdown never linked (`NOT_IN_REPO_PREFIX`), never in the public bundle (`build/public_bundle.R` stops if one is present) or in generated skills.

---

## 6. Deployment patterns

- One app = one top-level folder = one Connect upload; each tool carries its own copy of the shared files for that reason (template README). `R/_disable_autoload.R` stops Shiny double-sourcing `R/`.
- `.rscignore` per app: template (`README.md .rscignore tests manager`), svysegment (`README.md .rscignore tests manager`), QuestionR (`tests README.md .rscignore`; plus `www/reflex_materials/.rscignore` for PDFs), chaRt (`tests build probe README.md DESIGN.md STATUS.md .rscignore .gitignore .Renviron .env Rplots.pdf`). **SurvAI_Expert has no `.rscignore`**; its deploys use explicit `appFiles` (`WORK_LAUNCH.md`) or a staged bundle outside the repo (`build/public_bundle.R`, writes `manifest.json`, 100 MB per-file limit, R capped at 4.6.0 for Connect Cloud).
- Connect runtime: svysegment's search blocks its R process (~3 min), so **Max connections per process = 1**, Max processes sized to memory. ExtendedTask not used because it would need mirai (rule 3). QuestionR sends four requests at once inside one process (the single exception to rule 3).
- Profiles: SurvAI `SURVAI_PROFILE` = `work` (placeholders until filled; Gemma 4 worker, Opus 5 adviser, Sonnet 5.5 manager), `test` (OpenRouter Sonnet 5.5), `haiku` (server key, password `SURVAI_PASSWORD`), `public` (Llama 4 Maverick, server key, no upload, call caps, AI label on every page). Other tools: one `APP_LLM`, key pasted per session; at work change `base_url`/`model` in `template/R/llm.R` and copy.
- Recorded deploy: `SurvAI_Expert/rsconnect/connect.posit.cloud/<account>/survai-expert.dcf` (Connect Cloud content). `.claude/launch.json` defines local preview ports 8765 to 8772 for each app.
- **Website embed correction:** `klinares.github.io/assets/site.js` embeds **"Ask Kevin"** (`chat/app.R`, Gemma 4 31B via OpenRouter, `PER_VISIT <- 20`, `PER_DAY <- 400`, knowledge from `chat/knowledge.md` and a repo corpus), not SurvAI. It creates an iframe to `CHAT_URL + "?theme=dark"` lazily when the panel opens; any `[data-ask]` element opens it. SurvAI appears on the site only as a project card (`data/projects.yml`) and in `chat/knowledge.md`. The website's `methods.qmd` is a TSE atlas with three arms (representation, measurement, inference); `coursework.qmd` groups 18 course reference notes as Design / Measure / Model / Deliver.

---

## 7. Analysis: three ways to organise the suite

Hard rules that bind every option (root `CLAUDE.md`): no `for`/`while`; `R/` holds only definitions; no parallelism (QuestionR's in-process HTTP is the one exception); **no package scaffolding** (no DESCRIPTION/NAMESPACE/`system.file()`); assets only in `www/` or `data/`; do not change estimates unasked; each app is one uploaded folder; shared files copied byte for byte. Note: the rule forbids *being* a package, not *using* installed ones (`pkg::fn()` via `APP_PACKAGES`); but DESIGN §12 and rule 3 treat "no new package" as a norm with named exceptions (shinychat), so adding `btw` or another harness package to every tool needs an explicit ruling.

| | (i) One front door app routing to specialists | (ii) Separate apps sharing a store and agent definitions | (iii) Shared engine/library of agents and skills copied under the contract |
|---|---|---|---|
| Shape | One Connect content; a router chat; specialists as modules or tabs | Each tool its own Connect content; store and agent files are data each reads | Extend `template/` with shared agent files (e.g. `R/agents.R`, `www/agents/*.md`) checked by contract rule 1; tools stay separate apps |
| Fits contract? | **Breaks rule 2** (three pages: one tool tab) and DESIGN §4.1; would need a new contract | Yes, unchanged | Yes, by design: the same mechanism that holds `interviewer.md` today |
| Cost | Merging 10k+ (svysegment) and 16k (chaRt) line tools into one process; svysegment's 3-minute blocking search with Max connections = 1 would block every router user; store loaded once (good) | Store duplicated per bundle (SurvAI public export is ~101 MB); version skew between copies; no cross-tool routing except links | Every shared change is copied to 4-5 tools and re-tested; the contract test must learn new rules (agent hierarchy, supervision); the copy grows each bundle |
| Stays simple | One URL, one key box | Each tool's maturity and tests untouched; deploy independently | One definition of agents, roles, reflexes and checks; contract guarantees sameness |
| Breaks | Per-tool smoke tests, references, Connect runtime sizing | Agent definitions drift unless checksummed like reflexes | Byte-identity means a tool cannot specialise a shared agent; specialisation must go in own files (as `<tool>.md` reflexes do now) |

A lightweight hybrid of (ii) and (iii) **(inferred)**: SurvAI's own `agent_harness_plan.md` (2026-12-19, "not built") already proposes "one service, two front doors": a deterministic tool layer (`search_library`, `get_passage`, `get_formula`, `get_code`, `check_answer`, later `find_concepts`) served as an MCP endpoint on Connect for agents, with the Shiny app's agent mode calling the same layer. Specialist apps could call that one store service over HTTP rather than each bundling the store, which removes the duplication cost of (ii) without breaking the one-folder rule (the service is its own Connect content).

**Closest existing tool per arm**

| Arm / role | Closest tool now | Gap |
|---|---|---|
| Measurement | **QuestionR** (questionnaire-induced measurement error), plus svysegment's BCH correction for latent measurement | Interviewer, mode and processing error not covered |
| Representation | **svysegment's design layer** (`build_design_frame`, `design_checks`, `build_rep_design`) | No weighting, nonresponse adjustment, calibration, coverage tool exists |
| Estimation (EstimatoR) | **svysegment's engine** (`replicate_variance`, `domain_estimates`, `domain_separations`) | LCA-bound; would need extracting into a general estimator tool on the template |
| Found data / data science | Nothing; inteRn's suppressed profiling and chaRt's codebook are the nearest data-handling patterns | No linkage, model or LLM-error (TEF) tool |
| Reporting / delivery | **chaRt** (and the shared `report_html()`) | Not design-aware by design |
| Coding help | **inteRn** | Outside the contract; RStudio only |
| Faculty knowledge | **SurvAI_Expert** + its generated `.claude/skills/` | Not yet a callable service |

Existing role vocabulary to reuse **(inferred mapping)**: svysegment `SEG_LLM_ROLES <- c("pm", "worker")`; SurvAI `worker`, `adviser`, `manager`; inteRn `pm`; the repo's own governance of "the manager" (Claude project) reviewing Claude Code phases with reports in `manager/`. These map naturally onto faculty (adviser/manager), postdoc (pm), doctoral student (worker), and the "Who decides what" card already makes R and the analyst the final authority.

---

## 8. Mentions of an estimation tool, agent harness, roadmap or planned tools

- **No mention of "EstimatoR" / "SurvAI_EstimatoR"** anywhere in DrSvyR `.md`/`.R` (outside course markdown) or in commit messages (grep of `git log --all`).
- `SurvAI_Expert/manager/agent_harness_plan.md` (commit `751e04e`, 2026-12-19): the agent harness plan above; order: model test (`tests/models.R`), tool layer as plain R functions, MCP endpoint at work, app agent mode on the same tools with traces, concept graph.
- Agent mode commits: `f7b942c` (Phase A2, agentic search, JSON loop), `aca0304` (live model comparison, $10.30), `a01aeb7` (agent mode for work and haiku profiles).
- `b41b0a0` "ai_skills: shared skills for inteRn, Claude Code and other agents" (tidyverse-style, dataviz, survey-design, codebook; `reflexes.md` an append-only lessons log): an earlier attempt at a shared skills layer, no longer in the tree.
- `template/manager/DESIGN.md` §9 open question 4: whether Claude Code is available at work. §7: `SurvAI_Expert/build/skills.R` rewrites `.claude/skills/`, and the drsvyr-app skill must not be deleted by it.
- chaRt DESIGN §11: planned `build/convert_skill.R` to convert an office (Python) skill into a reflex file with a reviewed ledger: a template for "generated skill, human-reviewed".

---

## D. The plugin `survey-methodologist-advisor`

- Location: `C:\Users\keval\.claude\plugins\synced\<id>\survey-methodologist-advisor\` with `.claude-plugin/plugin.json` (239 bytes) and `skills/survey-methodologist-advisor/SKILL.md` (2,618 bytes, ~45 lines). Meta file: `marketplace_name: "My Uploads"`, `marketplace_kind: "account_uploads"`: uploaded by the account owner, synced. Nothing under `C:\Users\keval\.claude\skills` by that name.
- Content: persona ("JPSM / Michigan SRC trained survey methodologist. Make the work better, not validate it"); grounding instruction to search `SURV*_reference.qmd` docs for 613, 615, 616, 617, 621, 622, 625, 626, 632, 670, 701, 720, 721, 727 and cite course file plus author/year; claim grading (a)/(b)/(c); a fixed four-part review shape; a checklist (TSE + TEF, design per wave, `svydesign(nest = TRUE)`, lonely PSU, svyglm pseudo-likelihood, conditional vs marginal effects, contextual exposures/Mundlak, linkage, interpretation); R conventions; "Do not" list.
- **Not generated from the SurvAI store**: no passage ids, no formulas, no "Generated by build/skills.R" line; it points at `.qmd` reference files of a "JPSM project" rather than the store. It omits SURV740, 745, 751, 752 that the website lists. By contrast, the 11 store-generated skills in `D:\repos\DrSvyR\SurvAI_Expert\.claude\skills\` (1,399 lines total, tracked in git) are generated and cite passages.

---

## E. Git history signals

- `git log --all`: 623 commits. Current branch `survai-chat-first` is 15 commits ahead of local `main` (`53a59e2`); `origin/main` is at `3bd589c` (merge of PR #10 `repo-cleanup`).
- Branch tips: `survai-expert` (2026-11-10, Phase 0/1 scaffold, first SurvAI); `phone-workspace` (2026-12-10, svysegment phone designs and one-page workspace; merged into main); `survai-hybrid` (2026-12-08, hybrid retrieval, skills bank from public docs, WORK_GUIDE; merged as PR #9); `template-engine` (2026-12-14, the T1-T8 engine; merged as PR #8); `survai-memory-store` (2026-12-15, Phases A0-A4: in-memory search without duckdb/DBI, agentic search, reranker comparison; contained in `survai-chat-first`); `repo-cleanup` (removed finished phase prompts).
- Evolution: individual tools (Nov) -> svysegment phone/workspace -> one template and contract (T1-T8, 10-14 Dec) -> SurvAI memory store and agent mode (15-19 Dec) -> chat-first SurvAI with persona and work launch steps (19-21 Dec).

---

## Sure of / Inferred / Not verified

**Sure of (read or computed):** the shared-file list and their identical hashes across tools; the 17 contract rules; the drsvyr-app skill steps; `APP_LLM` fields, key handling, retries (`max_times = 2L`), `.app_llm$calls` and the absence of cost caps in the shared `llm.R`; svysegment's design kinds and the functions named in section 4 (survey package only, JKn with `mse = TRUE`); QuestionR's reviewer files, versions and `REFLEX_SHA` check; chaRt's no-design stance and checksummed call files; inteRn's suppression and approval mechanics; SurvAI profiles and limits in `app.R`; that the website iframe embeds "Ask Kevin", not SurvAI; the plugin's size, origin (account upload) and that it is not store-generated; the harness plan text; no "EstimatoR" mention anywhere.

**Inferred:** that reflex files function as agent skills and could carry store passage ids in Source lines without changing prompts; the role mapping to faculty/postdoc/student; the hybrid "store as a Connect service" option; the costs in the section 7 table.

**Not verified:** whether chaRt's smoke test checksums every file in `www/chart_calls/` (stated in its README, not opened); the commit that removed `ai_skills/`; whether the public SurvAI copy is currently live on shinyapps.io or Connect Cloud (commit `be1a93b` and `7d0c3d0` mention shinyapps.io; the `.dcf` shows Connect Cloud); SurvAI's contract compliance under the chat-first rewrite (left to the SurvAI researcher); no app or test was run.
