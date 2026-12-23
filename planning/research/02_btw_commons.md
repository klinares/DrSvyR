# 02 - btw and commons: what they give a survey-methodology agent harness

Source of truth: local clones read on 2026-12-21.

- btw: `D:\repos\btw`, DESCRIPTION Version **1.5.1.9000** (dev, after CRAN 1.5.1), MIT licence.
- commons: `D:\repos\commons\pkg-r`, DESCRIPTION Version **0.2.1.9000**, MIT licence, README badge "Lifecycle: experimental" and the line "This package is highly experimental." Python sibling `pkg-py` is version 0.1.0.

Everything below was read in source unless marked *inferred* or *not verified*. Nothing was run.

---

## Decision summary (read this first)

| # | Finding | Why it matters for SurvAI |
|---|---|---|
| 1 | **commons is the closest thing to "trustworthy estimation" off the shelf.** A measure is any R function you register; calling it tags the tool result `A` and the answer shows a green **Trusted** marker. Model-written SQL or R is tagged `B`; it becomes **Cited** only if a quoted passage matches trusted text exactly, otherwise **Untrusted**. The model does not pick the marker; code does (`R/provenance.R::derive_provenance_tag`). | `survey`/`srvyr` estimators can be measures, so a design-based estimate carries a Trusted marker. Good fit for SurvAI_EstimatoR. |
| 2 | **commons "normal" mode starts an extra R process.** `run_r` runs model-written R in a `callr::r_session` worker that is OS-sandboxed (`R/run-r.R`, `src/sandbox.c`). Document rendering uses the same kind of worker. Pins prewarm uses `callr::r_bg`. On Windows, `agent()` in normal mode **errors** unless `options(commons.allow_unsafe_fallback = TRUE)` is set. | This breaks your "no extra R processes" rule. **`agent(mode = "trusted only")` avoids it**: no `run_sql`, `run_r` or `edit_artifact`, no worker, no documents, no markers. |
| 3 | **btw has a real delegation system, but it is synchronous and flat by design.** `btw_tool_agent_subagent` and custom agent files (`.btw/agents/*.md`) each run `chat$chat(prompt)` in the same R process and return the final text. The built-in subagent is **forbidden from spawning subagents**. Custom agents are not blocked from calling other custom agents if you list them by name in `tools:` (*inferred*, not tested). | You can build faculty -> postdoc -> student, but every level blocks the R process until the whole tree finishes. A Connect app serves other users from the same process, so they wait too. |
| 4 | **Neither package has a reviewer, approval or permission gate.** btw: tool allowlists only (`btw.subagent.tools_allowed`), and the skill field `allowed-tools` is display-only. commons: read-only SQL and the sandbox are its safety; it has no human approval step either. | "Reports to a higher-up" has to be your own orchestration: the parent passes the child's memo to a reviewer agent (the pattern in btw's `custom-agents` vignette). |
| 5 | **The data dictionary has no survey-design vocabulary.** `data-dict.yaml` has tables/columns/relationships/glossary/definitions. It has no weight, strata, PSU, replicate-weight or FPC roles. Definitions compile to SQL aggregates, so they can give a weighted point estimate but no design-based SE. | Keep design metadata in your own YAML block (or `details` prose) and enforce it inside measures. Estimates with variance belong in R measures, not in definitions. |
| 6 | **btw and commons can share one app** (both MIT, ellmer >= 0.5.1 satisfies both, shinychat >= 0.5.1 satisfies both). No exported names overlap (btw exports all start with `btw`/`use_btw`/`edit_btw`/`install_btw`; commons exports `agent`, `commons`, `measure`...). They do not know about each other, though: a commons agent is an `ellmer::Chat` subclass that you could wrap as a btw-style tool, but provenance markers are computed only in `stream_async()`, not in `$chat()`. | A btw parent calling a commons agent gets the answer text without the Trusted/Untrusted verdict unless you rebuild it from the tool-result tags (`commons:::collect_appended_tags`, unexported). |

---

## 1. btw

### 1.1 What it is

DESCRIPTION: "A Toolkit for Connecting 'R' and Large Language Models". It has four entry points (AGENTS.md):

| Entry point | Exported function | File |
|---|---|---|
| Copy-paste context | `btw(..., clipboard = TRUE)` | `R/btw.R` |
| Tool registration for any ellmer chat | `btw_tools(...)` | `R/tools.R` |
| Configured chat client | `btw_client(..., client, tools, path_btw, path_llms_txt)` | `R/btw_client.R` |
| Shiny chat app | `btw_app(..., client, tools, path_btw, messages, model_choices)` | `R/btw_client_app.R` |
| MCP server (btw tools to Claude Desktop etc.) | `btw_mcp_server(tools = NULL)`, `btw_mcp_session()` | `R/mcp.R` |
| Markdown task runner | `btw_task(path, ..., client, mode = c("app","console","client","tool"))` | `R/btw_task.R` |
| Custom agent from a file | `btw_agent_tool(path, client = NULL)` | `R/tool-agent-custom.R` |

Other exports: `btw_this()` (S3 describer), `use_btw_md()`, `edit_btw_md()`, `btw_task_create_btw_md()`, `btw_task_create_readme()`, `btw_task_create_skill(..., name, client, mode, tools = "docs")`, `btw_skill_prompt(skill_name)`, `btw_skills_register_slash_commands(chat, reserved)`, `btw_skill_install_github(repo, skill, scope, overwrite)`, `btw_skill_install_package(package, skill, scope, overwrite)`, `btw_skill_install_project(path, scope, overwrite)`, `install_btw_cli()`, plus every `btw_tool_*` below.

### 1.2 Every tool group and tool (from `.btw_add_to_tools()` calls)

| Group | Tool | Purpose (one line) |
|---|---|---|
| agent | `btw_tool_agent_subagent` | Delegate a task to a fresh chat with a tool list the caller picks. Can resume with `session_id`. |
| agent | `btw_tool_agent_{name}` (one per agent file) | Delegate to a custom agent defined in a Markdown file. |
| cran | `btw_tool_cran_search`, `btw_tool_cran_package`, `btw_tool_cran_versions` | Search CRAN, package info, release dates. |
| docs | `btw_tool_docs_package_help_topics`, `btw_tool_docs_help_page`, `btw_tool_docs_available_vignettes`, `btw_tool_docs_vignette`, `btw_tool_docs_package_news` | Read installed package documentation. |
| env | `btw_tool_env_describe_data_frame`, `btw_tool_env_describe_environment` | Describe objects in the R session (skimr JSON for data frames). |
| files | `btw_tool_files_list`, `_read`, `_search`, `_write`, `_edit`, `_replace`, `_patch` | List, read, search, write and edit project files. |
| git | `btw_tool_git_status`, `_diff`, `_log`, `_commit`, `_branch_list`, `_branch_create`, `_branch_checkout` | Git operations. |
| github | `btw_tool_github` | GitHub API calls (endpoint allowlist). |
| ide | `btw_tool_ide_read_current_editor` | Read the RStudio/Positron editor. |
| pkg | `btw_tool_pkg_document`, `_check`, `_test`, `_coverage`, `_load_all` | Package development; `_load_all` uses `callr::r()`. |
| run | `btw_tool_run_r` | Run R code in the **global environment**, no sandbox. Off by default (`btw.run_r.enabled` / `BTW_RUN_R_ENABLED`). Experimental. |
| sessioninfo | `btw_tool_sessioninfo_platform`, `_package`, `_is_package_installed` | Session and package info. |
| skills | `btw_tool_skill` | Load a skill's `SKILL.md` and list its resources. |
| web | `btw_tool_web_read_url` | Read a web page as Markdown (uses chromote). |

Deprecated aliases still accepted (with warnings): groups `session`, `search`; old names such as `btw_tool_files_read_text_file`.

Tool selection: `btw_tools("docs", "skills")` accepts group names, full tool names, or names without the `btw_tool_` prefix.

### 1.3 Feature checklist

| Feature | Present? | Where / how |
|---|---|---|
| Subagents | Yes | `R/tool-agent-subagent.R`. Each call builds a new ellmer chat with btw's `inst/prompts/btw-subagent.md` system prompt and the requested tools, runs `chat$chat(prompt)`, returns `<subagent-response session_id="...">` text. |
| Custom agent definitions | Yes (since 1.2.0, `agents/` folder since 1.4.0) | Markdown + YAML frontmatter. See 1.4. |
| Agent nesting | Built-in subagent: **no**. `subagent_client()` aborts with "Subagents cannot spawn other subagents" and `subagent_disallow_recursion()` strips the tool. Custom agents: the default tool set excludes `^btw_tool_agent_` tools, but an explicit `tools:` list is resolved through `btw_tools()`, which includes discovered custom agents, and there is no recursion check in `custom_agent_client_from_config()`. So faculty -> postdoc nesting via explicit names looks possible (*inferred*, untested; nothing stops a loop). |
| Task delegation | Yes | `btw_task()` with `mode = "tool"` returns an `ellmer::tool()` from a task file with `{{ var }}` interpolation. |
| Skills | Yes (Agent Skills format) | `R/tool-skills.R`. See 1.5. |
| Project instructions | Yes | `btw.md` > `AGENTS.md` > `CLAUDE.md`, found by walking up to a project root marked by `DESCRIPTION`, `.git`, `.vscode`, `.here` or `*.Rproj`. User level: `~/.btw/btw.md` etc., or `~/.agents/AGENTS.md`. Frontmatter: `client`, `tools`, `options`; body goes into the system prompt; `<!-- HIDE -->` blocks are dropped. `path_btw` can be `list(project = , user = )`. |
| Memory | **No** long-term memory feature. There is chat history storage for `btw_app()` (RSQLite in btw's user cache, per project; `R/btw_chat_history_store.R`) and subagent sessions are kept in memory for the R session (`.btw_subagent_sessions` environment). |
| MCP server | Yes: `btw_mcp_server(tools)` wraps `mcptools::mcp_server()`. Skills are excluded from MCP by default. |
| MCP client | **Not in btw** (no call to `mcptools::mcp_tools()` in `R/`). mcptools itself is an Import and has a client, but btw does not wrap it. |
| Embeddable Shiny module | **No exported module.** `btw_app()` returns a full `shiny::shinyApp`. Internals use `shinychat::chat_server()` and an internal `moduleServer` for the status bar. What you can reuse in your own app: `btw_tools()`, `btw_client()`, `btw_agent_tool()`, `btw_skills_register_slash_commands(chat)` on any `shinychat::chat_server()` handle. |
| Tool approvals / permissions | **None interactive.** Controls are: which tools you register; `btw.subagent.tools_allowed` (errors if an explicit request goes outside it, filters otherwise); `btw_tool_run_r` opt-in. The `run_r` docs say plainly that neither shinychat nor ellmer let you review code before it runs. The skill `allowed-tools` field is only shown in the prompt, not enforced. |
| Async | **None in the agent code.** No `promises`, `coro`, `mirai`, `future` or `ExtendedTask` in `R/`. Subagents call the blocking `chat$chat()`. `btw_app()` streams through shinychat (shinychat handles the async stream; *inferred* from use of `chat$client$stream()` in `btw_slash_skill_handler`), but each tool call, including a subagent run, executes inside the app's R process. `callr` is used only by `btw_tool_pkg_load_all`. |

### 1.4 Custom agent file format (verified from `R/tool-agent-custom.R` and `vignettes/custom-agents.Rmd`)

```yaml
---
name: weighting_postdoc          # required; becomes btw_tool_agent_weighting_postdoc
title: Weighting postdoc          # optional display name
description: Checks nonresponse adjustment and calibration choices.  # read by the parent model
client: anthropic/claude-sonnet-5-5   # optional; else btw.subagent.client, then btw.client, then btw.md
icon: scale-balanced              # optional; shiny icon, raw <svg>, or pkg::icon
tools: [skills, docs, files_read] # optional; default = all non-agent btw tools
---
System prompt body. It is appended after btw's subagent prompt.
```

Discovery order: project `.btw/agents/*.md`, project `.btw/agent-*.md`, user `~/.btw/agents/*.md` (and `~/.config/btw/`, `tools::R_user_dir("btw")`), then `.claude/agents/*.md` (Claude Code files: `model`, `tools`, `permissionMode`, `skills` are ignored with a warning). Project beats user. A tool argument schema is fixed: `prompt` and optional `session_id`. There is no structured output, no per-agent skill list, and no per-agent temperature/effort field.

Per-agent model: yes (`client`). Per-agent tools: yes (`tools`). Per-agent skills: no; all agents with the `skills` tool see the same skill folders, which are read from options at the moment the tool is built (`btw.skills.paths` / `BTW_SKILLS_PATHS`). You could set that option around each agent's construction to give different skill sets (*inferred*).

### 1.5 Skills

- Format: a folder with `SKILL.md` (frontmatter `name`, `description` required; `license`, `compatibility`, `metadata`, `allowed-tools` allowed) plus optional `scripts/`, `references/`, `assets/`. Names: lowercase, digits, hyphens, max 64 chars; description max 1024 chars (`validate_skill()`).
- Discovery (lowest to highest priority): btw's own `inst/skills` (ships `skill-creator`), **any attached package's `inst/skills/`**, user `~/.btw/skills`, project `.btw/skills/` or `.agents/skills/`. `btw.skills.paths` replaces the user and project folders.
- Loading: the skill list goes into the system prompt as compact YAML entries; the model calls `btw_tool_skill(name)` to load the body and resource listing; `btw_tool_skill("")` lists skills.
- Writing: `btw_task_create_skill()` (an interactive LLM task) and `btw_skill_install_*()` to copy skills in.
- Useful for SurvAI: put your course-derived skills in a small R package's `inst/skills/` or in the app's `.btw/skills/`, then attach it. The commons agent skill itself (`commons/inst/skills/commons`) is an Agent Skill btw could load.

### 1.6 Dependencies that matter

Imports: `ellmer (>= 0.4.2)`, `mcptools`, `S7`, `frontmatter`, `fs`, `skimr`, `rmarkdown`, `rstudioapi`, `clipr`, `pkgsearch`, `dplyr`, `commonmark`, `xml2`, `jsonlite`, `withr`, `cli`, `rlang`, `sessioninfo`, `brio`, `lifecycle`.
Suggests that matter here: `shiny`, `shinychat (>= 0.4.0)`, `bslib (>= 0.11.0)`, `RSQLite` (history), `callr`, `processx`, `chromote`, `evaluate` (run_r), `diffviewer`.

---

## 2. commons

### 2.1 What a "commons agent" is

`agent()` returns an R6 subclass of `ellmer::Chat` (class `Commons`) whose system prompt and tools are set by commons from a `commons()` object. The commons object gathers three things:

| Layer | Built with | Contents | Role |
|---|---|---|---|
| Data sources | `data_source(..., tables, exclude, dictionary)` | Named data frames (loaded into in-process DuckDB), a pins board (also DuckDB), or a DBI connection (queried as-is) | What the agent may query |
| Semantic layer | `semantic_layer(...)` of `measure()` objects or paths to `.R` files with `@measure` functions; plus dictionary `definitions`; plus Snowflake semantic views / Databricks metric views | **Trusted calculations** |
| Context layer | `context_layer(files)` of Markdown/text files, plus prose fields of the dictionary | Retrieved background (BM25 full-text search via `ragnar`, `type = "fts"`) |

Plus `instructions` (string or file) that go at the end of the system prompt under "## Additional instructions".

Signatures (verified):

```r
commons(..., data_sources, semantic_layer = NULL, context_layer = NULL, instructions = NULL)
agent(client, commons, ..., mode = c("normal", "trusted only"),
      network = c("none", "full"), log = FALSE, share_with = NULL)
data_source(..., tables = NULL, exclude = NULL, dictionary = NULL)
semantic_layer(...)
measure(name, description, fn, arguments = list(), title = NULL)
context_layer(files = character())
commons_app(client, ...)                 # local / single-user
commons_server(id, client, ...)          # in your own server(); one agent per session
commons_theme(..., preset = "shiny")     # bslib theme carrying commons JS/CSS
trajectory_read(source = NULL, ..., n = NULL, from = NULL, to = NULL)
```

The `commons()` object also works **without a model**: `$search(query)`, `$measure(name, arguments)`, `$metrics(metrics, dimensions, filters, where, arguments, source)`, `$calculation(name, arguments, source)`, `$context(query)`, `$describe(table, source)`, `$run_sql(query, source)`. That is a clean API for SurvAI_EstimatoR's non-chat code paths and for reports.

### 2.2 Measures (trusted R calculations)

- Inline: `measure("name", "description", function(...) ..., arguments = list(x = ellmer::type_string("...")))`. `measure()` is a thin wrapper over `ellmer::tool()`.
- From files: roxygen block with title, description, `@return`, and `@param name \`type\` text` where type is `string`, `integer`, `number`, `boolean`, `enum[a, b]` or an array like `string[]`; tag `@measure`. `@provenance` tags (source permalink) are kept out of the model's view.
- Arguments documented with `@param` (or listed in `arguments`) are **supplied by the model**. Undocumented arguments are **injected by commons**: an argument named after a data source gets that source's DBI connection; others keep their default (e.g. `board = pins::board_connect()`); no default means `commons()` errors.
- A measure may return a data frame, a ggplot or a gt table (both get special display), or an `ellmer::ContentToolResult` with `extra$display` and `extra$data`.
- Measures run in the **app's own R process** (`run_measure()` calls `do.call(td, ...)` in `R/tools.R`), so they need no worker.

### 2.3 Data dictionary (`data-dict.yaml`)

Fields commons reads (`R/data-dictionary.R`): dataset `name`, `description`, `details`, `glossary`; `tables[].name/description/details/columns/definitions`; `columns[].name/type/description/details/nullable/units/constraints/values/range/examples`; `relationships[].join/cardinality/description`. A file with no top-level `tables` is refused. Other keys are kept in the parsed list but not used in prompts (*inferred* from `as.list(tables[[name]])`; not checked on every path).

`definitions` (table level): `name`, `expr` (data-dict expression language), optional `label`, `description`, `details`. Kind is inferred: aggregate or constant expression = **metric**, row-level Boolean = **filter**, other row-level = **derived value**. Compiled to SQL for DuckDB, Snowflake or Databricks only (other DBI backends with definitions make `data_source()` fail). Metrics called through `call_metrics` are Trusted; definitions written into custom SQL as `{{name}}` tokens are still custom SQL (Cited/Untrusted).

How content reaches the model: dataset descriptions and as many glossary terms as fit go into the system prompt; a table's full entry arrives on first touch; prose is indexed for `search_context`.

### 2.4 Semantic / metric views

Snowflake semantic views and Databricks metric views are imported as native trusted metrics and dimensions (`R/catalog-snowflake.R`, `R/catalog-databricks.R`, `R/semantic-models.R`). The source's identity (principal, namespace, Snowflake roles) is snapshotted, and trusted calculations are refused after it changes. Not relevant unless survey data sits in those warehouses.

### 2.5 Provenance: two paths, three outcomes

| Path | Tools that run | Tag on the tool result | Outcome |
|---|---|---|---|
| Happy path | `call_measure`, `call_metrics`, `call_calculation` | `A` (`R/tools.R` lines 578, 655, 746, 777, 846; `R/pool.R`; `R/semantic-calculations.R`) | **Trusted** (green check-shield) |
| Fallback | `run_sql`, `run_r` | `B` (`R/tools.R` line 1011; `R/run-r.R` lines 154, 168) | **Cited** (blue quote-mark) if any `<citation>` quote verifies, otherwise **Untrusted** (yellow exclamation) |
| No data tool used | - | none | No marker |

Rules (`derive_provenance_tag()` in `R/provenance.R`, pinned by `tests/shared/provenance.json`): any `B` in the exchange beats `A`; `B` + verified citation = Cited; `B` without = Untrusted; only `A` = Trusted.

Citation verification (`R/citations.R::match_citation`): the quote is normalized and must appear **verbatim** in the citable corpus (dictionary prose, measure definitions, definition text, context excerpts, dictionary entries appended to `run_sql`). Quotes under 10 characters are rejected. Only the quote is checked; the model's explanation is not.

Display: computed at the end of `stream_async()` (`R/agent.R` ~lines 511-545) and appended as a `<shiny-aside>` element; recorded as an OpenTelemetry `commons_provenance` span when `log = TRUE`. **Not computed in `$chat()`.** In `mode = "trusted only"`, no markers are shown at all.

### 2.6 Prompts and tools the agent gets

- System prompt: `prompts/system-prompt.md` (Jinja-style template, same file for R and Python). It tells the model to prefer trusted calculations, search context and describe tables before SQL, explains the `<citation>` grammar, bans announcing tool calls, asks for plain-language uncertainty for non-coders, then lists tables, dictionary context, glossary, definition index and your instructions.
- Tools registered only when earned (`build_commons_tools()`): `search_pool`, `call_measure`, `call_metrics`, `call_calculation`, `search_catalog`, `search_context`, `describe_table`, `run_sql` (read-only SELECT), `run_r` (sandboxed worker), `edit_artifact` (Quarto documents), `load_skill`. The docs say these tools are private and may change.
- Built-in model-facing skills: `prompts/skills/trust-system` (explains the markers) and `prompts/skills/artifacts` (writing documents). **No user skills**: `builtin_skills()` reads only commons' own folder.

### 2.7 The shipped developer skill (`pkg-r/inst/skills/commons/`)

An Agent Skill for coding agents (Claude Code, Codex, Posit Assistant) that build commons agents. `SKILL.md` points to references: `onboarding.md`, `data-dictionaries.md`, `extracting-from-artifacts.md` (turn trusted apps, reports and scripts into measures, definitions and context, with provenance), `evaluation.md`, `reviewing-trajectories.md`, `reproducing-from-trajectories.md`, `iterating-from-trajectories.md`. It sets a project layout (`app.R`, `agent.R`, `deploy.R`, `dictionaries/`, `measures/`, `context/`, `instructions.md`) and a provenance string format (`<repo-url>@<sha> <path>#L<start>-L<end>` or a permalink). This maps well onto turning JPSM course code into measures.

### 2.8 Evaluation tooling

The skill's `evaluation.md` prescribes **vitals** (Suggests): `vitals::Task$new(dataset, solver = vitals::generate(), scorer = ..., epochs, name)` then `task$eval(solver_chat = agent)`; view logs with `task$view()` / `vitals::vitals_view()`; read with `vitals::vitals_log_read()`. It asks for question categories (numeric/tabular, nuanced, unanswerable), executable targets, custom scorers when the trusted/untrusted path matters, held-out questions, a cost estimate with explicit user approval before any run, and review in `evals/review.md`. Trajectory logging: `agent(log = TRUE)` via OpenTelemetry, needs Connect >= 2026.09.0; read back with `trajectory_read()`. Worked example: posit-dev/devrel-agent (not opened here).

### 2.9 Backends

| Feature | DuckDB (data frames, pins) | Snowflake | Databricks | Other DBI |
|---|---|---|---|---|
| SQL | Yes | Yes | Yes | Yes |
| `definitions` | Yes | Yes | Yes | No |
| Native semantic layer | No | Semantic views | Metric views | No |

(table from `?data_source`). The in-process DuckDB has extension loading and filesystem access turned off.

### 2.10 Does it restrict model-written code?

- SQL: only read-only `SELECT`; write/DDL statements are rejected before reaching the database.
- R: `run_r` runs in a separate `callr::r_session` worker that reads no startup files (so `.Renviron` keys stay out), has its own temp folder, cannot signal the app process, returns plots as image data, and is sandboxed by the OS: Linux needs seccomp plus Landlock or unprivileged user namespaces; macOS uses Seatbelt. Network is off by default (`network = "none"`). On other hosts (Windows) `agent()` aborts unless you opt into "best-effort R guardrails" with `options(commons.allow_unsafe_fallback = TRUE)`, which the docs say is not a security boundary.
- Measures and helpers: their source is visible in the worker; their environments, connections and credentials are not.

### 2.11 Dependencies and constraint conflicts

Imports: `ellmer (>= 0.5.1)`, `shinychat (>= 0.5.1)`, `bslib (>= 0.11.0)`, `duckdb (>= 1.5.4.2)`, `DBI`, `ragnar`, **`callr (>= 3.8.0)`, `processx`, `promises (>= 1.5.0)`, `later`, `coro`**, `R6`, `S7`, `httr2`, `evaluate`, `knitr`, `roxygen2`, `ragg`, `sass`, `filelock`, `highr`, `bsicons`, `htmltools`, `commonmark`, `jsonlite`, `yaml`, `cli`, `rlang`, `lifecycle`, `utils`. Compiled code: `src/sandbox.c` (`useDynLib`). Suggests: `vitals`, `pins`, `odbc`, `otel`/`otelsdk`, `rsconnect`, `gt`, `ggplot2`, `dplyr`, `dbplyr`, `shiny`, `shinytest2`.

| Constraint | Conflict? |
|---|---|
| No parallelism packages | `future`, `furrr`, `parallel`, `mirai` are not used. But `promises`/`later`/`coro` are hard Imports; `stream_async()` is a `coro::async_generator`, and the default `tool_mode = "concurrent"` lets ellmer run tools concurrently (*inferred*: ellmer's concurrent mode is promise-based, not multi-process). |
| No extra R processes | **Conflicts in normal mode**: `run_r` worker (`callr::r_session$new`, created lazily on first `run_r`), document knitting worker (`artifact-knit.R` -> `new_r_worker`), pins prewarm (`callr::r_bg`). **Avoided** with `mode = "trusted only"` plus data-frame sources (no pins). |
| Plain `app.R` folder on Connect | Supported: docs show `page_chat(..., theme = commons_theme())` plus `commons_server("chat", agent)` in `server`. The docs recommend a `DESCRIPTION` listing packages the agent's code might use; with trusted-only mode that is not needed. Context index cache goes to Connect's persistent content directory if available. Sharing needs a Connect Visitor API Key integration. |
| Model call blocks the process | Shiny path streams with promises. Measures run synchronously in the app process. |

Maturity: experimental, 0.2.x, API changed in 0.2.0 (`commons()` split into `commons()` + `agent()`), model-facing tools explicitly unstable. README says `install.packages("commons")` works (CRAN availability *not verified*).

### 2.12 pkg-py differences

Same contracts (shared prompts in `prompts/`, shared JSON fixtures in `tests/shared/`). Python uses `run_python` instead of `run_r` and chatlas instead of ellmer. R-only today: Quarto documents with `edit_artifact`, and sharing to Connect (`pkg-py/docs/03-feature-parity.qmd`).

---

## 3. Fit analysis (analysis, not verified behaviour)

### 3.1 Which parts fit which tool

| Need | SurvAI_Expert (knowledge Q&A) | SurvAI_EstimatoR (runs estimates) |
|---|---|---|
| Faculty/postdoc/student delegation | **btw** custom agents | btw, but keep the estimator itself flat |
| Course-grounded procedures ("how to rake", "Kish deff") | **btw skills** (`SKILL.md` + references) | btw skills for the method write-up |
| Retrieval over the coursework store | Neither replaces your store. commons `context_layer()` is BM25 over Markdown, rebuilt from files; btw has no retrieval. Keep your own store and expose it as a custom `ellmer::tool()`. | Same |
| Trusted numeric answers with a visible trust marker | Not needed | **commons measures** |
| Refuse to improvise estimates | - | `agent(mode = "trusted only")` |
| Run on Connect without extra processes | btw: yes (do not register `pkg`/`run`) | commons: only in trusted-only mode |
| Evaluation | vitals works with any ellmer chat | commons skill's eval method + vitals |

### 3.2 Survey estimators as commons measures

Yes, this fits the design well. A measure is just an R function, so it can call `survey::svydesign()`/`svrepdesign()` and `svymean()`, `svytotal()`, `svyratio()`, `svyby()`, `calibrate()`/`rake()`, `deff = TRUE`, then return a data frame (estimate, SE, CI, deff, n) or a gt table. Each call is tagged `A` and shows **Trusted**. Anything the model computes itself through `run_sql`/`run_r` is tagged `B` and shows Cited or Untrusted, which is exactly the split you want.

Practical points:

1. **The injected object is a DBI connection, not a design.** For data-frame sources the measure receives the DuckDB connection; it must `DBI::dbReadTable()` (or `dplyr::tbl() |> collect()`) and build the design inside the measure. Better: build the design once at app start and inject it through an argument default (`design = get_design("nhis")`), since non-source undocumented arguments keep their defaults. Then the model never touches weights, strata or PSU.
2. **Constrain model-supplied arguments** with `enum[...]` (variable, domain, estimator, variance method), so the model picks from approved choices rather than writing code.
3. **Generic vs specific measures.** A few generic measures (`weighted_mean(variable, domain)`) give flexibility; many specific ones (`smoking_prevalence_by_region`) give tighter trust. The commons philosophy favours the second for frequent questions.
4. **Data-dict has no survey-design roles.** You need to add: role per column (`weight`, `strata`, `psu`, `fpc`, `replicate_weight`), replicate method (`JK1`, `BRR`, `bootstrap`, `Fay` rho, scale/rscales), nesting, lonely-PSU rule, universe/skip-pattern conditions, missing codes, domain variables, and the population totals for calibration. Options: (a) a sibling `design.yaml` read by your own code and by measures; (b) extra keys in data-dict, which commons appears to keep but not use (*inferred*); (c) prose in `details` so the agent can read and cite it. (a) plus (c) seems safest: code enforces the design, prose explains it and is citable.
5. **Definitions can't do design-based variance.** `SUM(w*y)/SUM(w)` works as a weighted point estimate in SQL, but an SE needs R measures.
6. **Untrusted path in EstimatoR.** If you allow normal mode, model-written R in the sandbox could still call `survey`, but it would be marked Untrusted, and you break the no-extra-process rule. Trusted-only mode is the cleaner fit.

### 3.3 Three-tier hierarchy with btw

What works:
- Faculty = custom agent per TSE arm (representation, measurement, found data), each with its own `client`, `tools` and system prompt.
- Postdocs = custom agents per error source (coverage, sampling, nonresponse, adjustment, validity, measurement error, processing, and so on).
- Doctoral students = narrow agents with skills (`btw_tool_skill`) and your store-retrieval tool.
- Reviewer = a separate agent the parent calls last with the child memos pasted into its prompt (the vignette's `fact_checker` pattern).

What is awkward or impossible:
- **Blocking.** Each level is a synchronous `chat$chat()`. A three-level tree with fan-out can take minutes, and on Connect the whole R process is busy (other users' sessions in that process wait). Under your rule there is no way around this short of fewer calls, cheaper models for students, or more Connect processes (a Connect setting, not R code).
- **Nesting is not designed for.** Only the built-in subagent has a recursion guard, and it forbids nesting outright. Custom agents nesting via explicit names is *inferred* to work but is not tested or documented; cycles are not prevented.
- **No shared state.** Siblings never see each other; the parent must copy memos into prompts. There is no structured output contract, so "report upward" is free text.
- **No approval gate or audit trail beyond the tool-result display.** The subagent result does carry provider, model, tokens and the full conversation (`BtwSubagentResult@extra`), which you could log.
- **Global, process-wide state.** Configuration is through R options (`btw.subagent.*`), and subagent sessions are stored in a package-level environment shared by every Shiny session in the process. Session ids are `adjective_noun` words, so one user's model could in principle resume another user's subagent session if it guessed an id (*inferred* risk).
- **File discovery on Connect.** Agents and skills are found by walking up to a project root marked by `DESCRIPTION`, `.git`, `.vscode`, `.here` or `*.Rproj`. A plain `app.R` bundle may need one of those files (an `.Rproj` or `.here`), or you build tools explicitly with `btw_agent_tool(path)` (*inferred*).
- **btw is aimed at R developers.** Most groups (files, git, pkg, ide, run) are wrong for end users; you would register only `agent`, `skills`, maybe `docs` and your own tools.

A simpler option worth weighing: keep the hierarchy as **data** (YAML roster of faculty/postdocs/students, their prompts, skills and reporting lines) and run it with plain ellmer tools you write, using btw only for skills and agent-file parsing. That gives you control over sequencing, review and logging.

### 3.4 Using commons and btw in one app

- Versions: btw needs `ellmer >= 0.4.2`, `shinychat >= 0.4.0`; commons needs `ellmer >= 0.5.1`, `shinychat >= 0.5.1`. The commons minimums satisfy both.
- Names: no overlap in exports. Both register skills in different ways (btw: folders; commons: built-in only).
- Design: they are separate harnesses. A commons agent is an `ellmer::Chat`, so a btw parent could call it through a custom `ellmer::tool()` that runs `agent$chat(prompt)`. But the trust marker is only derived inside `stream_async()`, so you would need to rebuild it from the `commons_tag` values in the turns (internal helpers `collect_appended_tags()` and `derive_provenance_tag()` are not exported). Showing the commons agent directly in its own chat panel with `commons_server()` keeps the markers.
- Suggested split: SurvAI_Expert = btw-style hierarchy for knowledge; SurvAI_EstimatoR = a commons agent in trusted-only mode with survey measures; the two share the coursework store and a `design.yaml` convention, and could share one Connect app with two chat panels.

### 3.5 Risks of building on them now

| Risk | btw | commons |
|---|---|---|
| Lifecycle | Stable core (1.x on CRAN); `btw_tool_run_r` experimental; agent features new in 1.2-1.4 | Experimental, 0.2.x; model-facing tools explicitly private and changeable |
| API churn | Tool renames in 1.2.0 (with aliases); history storage switched duckdb -> RSQLite in 1.5.0 | `commons()` split into `commons()`+`agent()` in 0.2.0; definitions logic is a temporary port until a data-dict R package exists (AGENTS.md, issue #115) |
| Licence | MIT | MIT |
| Missing features | No reviewer/approval, no async delegation, no memory, no embeddable module, no MCP client | No survey design semantics, no user skills for the agent, no variance-aware definitions; provenance only in streaming path |
| Deployment | Fine on Connect if dev-tool groups are not registered | Compiled C code; normal mode needs a Linux host with seccomp + Landlock/userns; OTel logging needs Connect >= 2026.09.0; context search needs DuckDB `fts` (may download an extension at runtime, *inferred* from the `commons()` docs about MCP Console) |
| Windows dev box | Fine | Normal mode errors without `commons.allow_unsafe_fallback`; trusted-only mode avoids the worker |

---

## 4. Wiring sketches (UNTESTED SKETCH - nothing below was run)

Only functions verified in the local source are used; the file that defines each is noted.

### (a) One commons agent with two survey measures

```r
# UNTESTED SKETCH
library(commons)   # agent(), commons(), data_source(), semantic_layer(), measure()
                   # defined in R/agent.R, R/commons.R, R/data-source.R, R/measures.R

nhis_df <- readRDS("data/nhis_subset.rds")       # your data, loaded at app start

# Built once; injected through an argument default so the model never sees it.
nhis_design <- survey::svydesign(ids = ~psu, strata = ~stratum, weights = ~wt,
                                 nest = TRUE, data = nhis_df)

weighted_mean_m <- measure(                       # R/measures.R
  "weighted_mean",
  "Design-based mean of a variable with Taylor-series SE and design effect.",
  function(variable, design = nhis_design) {
    est <- survey::svymean(stats::as.formula(paste0("~", variable)),
                           design, na.rm = TRUE, deff = TRUE)
    data.frame(variable = variable, estimate = coef(est),
               se = survey::SE(est), deff = survey::deff(est))
  },
  arguments = list(
    variable = ellmer::type_enum(c("bmi", "age"), "Variable to estimate.")
  )
)

domain_mean_m <- measure(
  "domain_mean",
  "Design-based mean of a variable within each level of a domain.",
  function(variable, domain, design = nhis_design) {
    survey::svyby(stats::as.formula(paste0("~", variable)),
                  stats::as.formula(paste0("~", domain)),
                  design, survey::svymean, na.rm = TRUE)
  },
  arguments = list(
    variable = ellmer::type_enum(c("bmi", "age"), "Variable to estimate."),
    domain   = ellmer::type_enum(c("region", "sex"), "Domain variable.")
  )
)

cmn <- commons(                                   # R/commons.R
  data_sources = list(nhis = data_source(nhis = nhis_df,
                                         dictionary = "dictionaries/nhis.yaml")),
  semantic_layer = semantic_layer(weighted_mean_m, domain_mean_m),
  context_layer  = context_layer(c("context/nhis_design.md")),
  instructions   = "instructions.md"
)

est_agent <- agent(ellmer::chat_anthropic(), cmn, mode = "trusted only")  # R/agent.R
# No run_sql / run_r / documents, so no worker process.

# Without a model (e.g. in EstimatoR's non-chat code):
cmn$measure("domain_mean", list(variable = "bmi", domain = "region"))

# In app.R (pattern from ?commons_server, R/chat.R):
# ui <- shinychat::page_chat("Estimator", id = "chat", theme = commons_theme())
# server <- function(input, output, session) {
#   a <- agent(ellmer::chat_anthropic(), cmn, mode = "trusted only")
#   commons_server("chat", a)
# }
```

Open question for (a): with a measure default that refers to `nhis_design`, the `semantic_layer` docs recommend writing defaults as calls (e.g. `design = load_design("nhis")`) rather than references to outside variables; follow that in real code.

### (b) One btw-style specialist agent with a skill

Files in the app folder (plus an `.Rproj` or `.here` file so btw finds the project root):

```text
.btw/agents/nonresponse_postdoc.md
.btw/skills/nonresponse-weighting/SKILL.md
.btw/skills/nonresponse-weighting/references/surv625_week6.md
```

`.btw/agents/nonresponse_postdoc.md` (format from `R/tool-agent-custom.R`):

```yaml
---
name: nonresponse_postdoc
title: Nonresponse postdoc
description: Answers questions on nonresponse bias and weighting adjustments, grounded in JPSM coursework.
client: anthropic/claude-sonnet-5-5
tools: [skills]
---
You specialise in nonresponse error. Load the nonresponse-weighting skill before answering.
Cite the course reference you used. Return a short memo: answer, sources, open doubts.
```

`.btw/skills/nonresponse-weighting/SKILL.md` (fields from `validate_skill()` in `R/tool-skills.R`):

```yaml
---
name: nonresponse-weighting
description: Weighting-class and propensity adjustments for unit nonresponse, as taught in JPSM courses.
---
Steps ... (see references/surv625_week6.md)
```

### (c) A parent chat delegating to it

```r
# UNTESTED SKETCH
library(btw)
faculty <- btw_client(                                # R/btw_client.R
  client = ellmer::chat_anthropic(),
  tools  = c("agent", "skills")                       # agent group includes btw_tool_agent_nonresponse_postdoc
)
faculty$chat("A student asks whether raking fixes nonresponse bias in a web panel.")
# The model decides to call btw_tool_agent_nonresponse_postdoc(prompt = ...);
# that runs a separate, blocking chat and returns <agent-response ...> text.

# Explicit registration instead of discovery:
tool <- btw_agent_tool(".btw/agents/nonresponse_postdoc.md")   # R/tool-agent-custom.R
chat <- ellmer::chat_anthropic()
chat$register_tool(tool)

# In Shiny: chat <- shinychat::chat_server("chat", client = faculty)
#           btw_skills_register_slash_commands(chat)            # R/tool-skills.R
```

A faculty-to-postdoc-to-student chain would put `tools: [btw_tool_agent_<student>]` in the postdoc file (resolution through `btw_tools()` in `flatten_and_check_tools()`, `R/btw_client.R`); this is *inferred* to work and should be tested before relying on it.

---

## Sure of / Inferred / Not verified

**Sure of (read in source)**
- All exported names and signatures listed above (both NAMESPACE files).
- btw's built-in subagent cannot spawn subagents; subagent and custom-agent runs call blocking `chat$chat()`; no async code in btw's agent path; no approval mechanism; skill `allowed-tools` is not enforced.
- btw agent file fields (`name`, `description`, `title`, `icon`, `client`, `tools`) and discovery locations; skill discovery order and validation rules.
- commons provenance rule (A/B -> Trusted/Cited/Untrusted), which tools tag A or B, verbatim-match citation check with a 10-character minimum, provenance computed only in `stream_async()`.
- commons `run_r` uses `callr::r_session`, docs knit in a worker, pins prewarm uses `callr::r_bg`; trusted-only mode creates no worker or document store; normal mode aborts on Windows without `commons.allow_unsafe_fallback`.
- commons measures run in the app process; undocumented arguments are injected (source connection or default).
- data-dict fields commons reads; no survey-design roles; definitions compile only for DuckDB/Snowflake/Databricks.
- Both MIT; version numbers; commons marked experimental.

**Inferred**
- Custom btw agents can nest by listing another custom agent in `tools:`; no loop guard.
- btw subagent sessions are shared across Shiny sessions in one R process, with guessable ids.
- Per-agent skill folders achievable by setting `btw.skills.paths` around tool construction.
- A plain `app.R` bundle on Connect may need an `.Rproj`/`.here`/`DESCRIPTION` for btw to find `.btw/`.
- Unknown data-dict keys are kept but ignored.
- shinychat streams asynchronously; ellmer "concurrent" tool mode is promise-based, not multi-process.
- DuckDB `fts` extension may be downloaded at runtime for context search.

**Not verified**
- Whether commons 0.2.x is on CRAN (README says so).
- Runtime behaviour of any sketch above; nothing was executed.
- The devrel-agent evaluation repository (external, not opened).
- How Connect's runtime handles commons' compiled sandbox code on your server.
