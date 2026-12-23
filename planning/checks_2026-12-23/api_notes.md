# API cheat-sheet for the harness build (23 December 2026)

Marks: **[run]** ran here with no model; **[read]** read in installed source or help; **[unsure]** not established.
Versions [run]: R 4.6.1, commons 0.2.1, ellmer 0.5.2, btw 1.5.1, shinychat 0.5.1, httr2 1.3.0, survey 4.5; S7 1.0.1 only through the side library.

Every script that loads btw or shinychat (and, to be safe, commons) starts with
`.libPaths(c("C:/Users/keval/AppData/Local/R/win-library/4.6-s7fix", .libPaths()))`.
Rscript is not on the Git Bash PATH: `C:/Program Files/R/R-4.6.1/bin`.

## 1. commons

Signatures [run]:
```r
measure(name, description, fn, arguments = list(), title = NULL)   # returns an ellmer::ToolDef
semantic_layer(...)
data_source(..., tables = NULL, exclude = NULL, dictionary = NULL) # dictionary = path to yaml
commons(..., data_sources, semantic_layer = NULL, context_layer = NULL, instructions = NULL)
agent(client, commons, ..., mode = c("normal","trusted only"), network = c("none","full"), log = FALSE, share_with = NULL)
context_layer(files = character())
```
- [run] Exact argument: `mode = "trusted only"`.
- [run] Typed arguments are ellmer types: `arguments = list(design_id = type_enum(c("a","b"), "..."), variable = type_enum(...))`. Bad enum values and missing required arguments are rejected. [read] A formal of `fn` not listed in `arguments` is hidden from the model (`type_ignore`); one named after a data source gets its connection injected.
- [run] Call with no model: `cm$measure("design_mean", list(design_id = "strat", variable = "api00"))`.
- [run] Design-based mean on `apistrat` (strata stype, weights pw, fpc) returned a data.frame with estimate 662.2874, se 9.408941, ci 643.7322 to 680.8425, df 197, n 200, design_id, script, version. All nine columns survive the direct call, and survive the agent path as a markdown table in `ContentToolResult@value`, with `@extra$commons_tag == "A"`. Numbers are formatted to about 7 significant figures there; take exact values from the R object, not the text. Return this shape, never a raw `svystat`.
- [run] A measure may return `ellmer::ContentToolResult(value, extra = list(prov = ...))`; `extra$prov` comes through. [read, 22 Dec run] `extra$data` is stripped.
- [run] `agent()` returns class `Commons`, `Chat`, `R6`. Trusted-only tools with measures only: `search_pool`, `call_measure`, `search_context`, `describe_table`, `load_skill`. [read] It builds a new chat from the client's provider and model, so tools and system prompt set on `client` are dropped (use `commons(instructions=)`). Tools registered on the agent afterwards would bypass the trusted-only lock.
- [run] The model calls `call_measure(name, arguments)`, where `arguments` is a JSON **string**.
- [run] `a$on_tool_result(function(result) ...)` receives the `ContentToolResult`: a hook for the call log.
- [run] `data_sources = list()` is an error. A dummy frame such as `list(survey = data_source(design = data.frame(design_id = "none")))` works, and measures close over the microdata. This keeps microdata out of commons altogether (recommended: judgement).
- [run] `describe_table` showed column names and types only, not row values; a factor column shows its levels (`ENUM('E','H','M')`).
- [run] **Errors leak.** A measure that did `stop("... SECRET123")` sent that text to the model in the next request. Every measure must `tryCatch` and return a fixed, data-free message.

### Data dictionary
- [run] Minimal shape that loaded:
```yaml
$version: 0.1.0
tables:
- name: apistrat
  columns:
  - name: api00
    type: number(quantity)
    description: API score 2000
```
[read] The only key the loader demands is top-level `tables`.
- [run] A table with `definitions:` loads and adds a `call_metrics` tool (trusted estimates with no design). Detector, run on list form and name-keyed form:
```r
has_defs <- function(path) any(purrr::map_lgl(yaml::read_yaml(path)$tables, \(t) length(t$definitions) > 0))
```
Reject the dictionary before `data_source()`. Second guard: assert `"call_metrics"` is not in `names(agent$get_tools())`. [read] Warehouse semantic models can also add metric and calculation tools; not relevant to data frames.
- [read] `values`, `range` and `examples` in a column are shown to the model by `describe_table`. Never write `examples` from respondent data (free text, IDs); `range` is a min and max of real records, so decide that deliberately.

### Context layer and DuckDB extensions
- [read] Data-frame sources: commons makes its own DuckDB connection with a temp extension directory, then sets autoinstall and autoload off. No INSTALL statement in commons. [run] Frame sources, agent and measure calls ran.
- [read] The context store is a ragnar BM25 index, and ragnar runs `INSTALL fts; LOAD fts;` when building it (and `INSTALL fts; INSTALL vss;` on connecting to a cached one). `options(commons.context_cache = FALSE)` avoids the cached file but the in-memory build still runs INSTALL.
- [run] Here `fts` and `vss` are already in `~/.duckdb` for 1.5.5, so INSTALL would not download on this machine; on a new server it would. I did not run that path.
- [read] A store is built only if there is prose: `context_layer()` files, or a dictionary's top-level `details`, a table `description`/`details`, `glossary` or definitions. [run] With a dictionary holding **only column descriptions** and no context layer, ragnar was never loaded and `search_context` answered "No context layer is configured". [read] Dictionary top-level `description` alone goes into the system prompt, not the store. Recommendation (judgement): use only column descriptions.

## 2. ellmer

- [run] Tool: `tool(fun, description, arguments = list(x = type_number("...")), name = "double_it", convert = TRUE, annotations = list())`. The `.name`/`.description` forms are deprecated.
- [run] `chat$register_tools(list(t1, t2))`; also `register_tool()`, `set_tools()`, `get_tools()`.
- [run] Types: `type_object(.description, ..., .required = TRUE)`, `type_enum(values, description, required)`, `type_array(items, description, required)`, `type_string/number/integer/boolean`. Structured call: `chat$chat_structured("prompt", type = verdict)` returns an R list. OpenAI-compatible sends `response_format` of type `json_schema`; Anthropic (model claude-sonnet-5-6) sends `output_config$format`. [unsure] Whether the work models and base address accept `response_format` json_schema.
- Constructors [run, built with no call]:
```r
chat_anthropic(model = "claude-sonnet-5-6", base_url = NULL, credentials = NULL, params = NULL, echo = "none")
chat_openai_compatible(base_url = "https://.../v1", model = "...", credentials = function() Sys.getenv("..."))
```
  [read] Anthropic reads `ANTHROPIC_API_KEY` by default; ellmer's default Anthropic model is "claude-sonnet-5-5", so always pass `model`.
- **Testing with no model [run]**: no chat mock of ellmer's own was found (no such export), but `httr2::with_mocked_responses()` works. Real request building, tool loop, commons agent and structured parsing all ran on scripted replies:
```r
scripted <- function(replies) { i <- 0L; function(req) { i <<- i + 1L; httr2::response_json(body = replies[[i]]) } }  # req$body$data is the request, for assertions
client <- chat_openai_compatible("http://127.0.0.1:9/v1", model = "m", credentials = function() "test")
oa <- function(content = NULL, calls = NULL) list(choices = list(list(index = 0,
  finish_reason = if (is.null(calls)) "stop" else "tool_calls",
  message = purrr::compact(list(role = "assistant", content = content, tool_calls = calls)))),
  usage = list(prompt_tokens = 1, completion_tokens = 1, total_tokens = 2))
call <- list(list(id = "c1", type = "function", `function` = list(name = "call_measure", arguments = "<json string>")))
httr2::with_mocked_responses(scripted(list(oa(calls = call), oa("done"))), agent$chat("...", echo = "none"))
```
  Anthropic reply shape: `list(type="message", role="assistant", content=list(list(type="text", text=...)), stop_reason="end_turn", usage=list(input_tokens=1, output_tokens=1))`.
  Keep the dead base address so a missed mock fails to connect instead of reaching a provider.
- [run] **Streaming is not covered**: `$stream()` under this mock errors ("must be a streaming HTTP response"). [unsure] `stream_async` (what shinychat uses) and `chat_async` cannot be assumed testable this way.
- Judgement: also let the harness take a chat-constructor argument (`make_chat`), so a test or the work base address is injected in one place.

## 3. btw (side library)

- [run] Discovery from the working directory: `./.btw/skills/<name>/SKILL.md` and `./.agents/skills/<name>/SKILL.md` with front matter `name`, `description` were both found; `./.claude/skills` was not.
- [run] Skill tool: `btw_tools("btw_tool_skill")[[1]]`; call `name = "design-mean"` for the body plus a list of reference files, `""` for the listing. `btw_skill_*` installers are exported; listing and loading functions (`btw_skills_list`, `btw_skills_system_prompt`) are internal.
- [run] **A plain ellmer chat gets no skill list from the tool.** The tool description does not name the skills. [read] The listing is made by `btw:::btw_skills_system_prompt()`; the harness must put it (or its own list) into the system prompt. That is an internal function (judgement: call it, and pin the btw version).
- [run] btw's bundled `skill-creator` always appears. [run] `options(btw.skills.paths = "<dir>")` replaces the user and project folders (bundled skill stays). [read] Without it, user-level skill folders are searched too, and skills of attached packages are included.
- [run] Explicit list: `btw_tools("btw_tool_docs_help_page", "btw_tool_docs_package_help_topics", "btw_tool_skill", "btw_tool_files_read")`; these are `ellmer::ToolDef`s and `register_tools()` accepts them. Order returned is btw's own. Groups `"docs"`, `"skills"` also work.
- [run] Reference files are read with `btw_tool_files_read(path = ".btw/skills/.../references/x.md")`, relative to the working directory. That tool can read anything under the working directory, so (judgement) keep user data outside it.
- [run] The help-page tool **needs pandoc**: it failed under plain Rscript and worked with `Sys.setenv(RSTUDIO_PANDOC = "C:/Program Files/Quarto/bin/tools")`. Arguments `topic`, `package_name`. [unsure] pandoc on the work server.
- [read, 22 December runs; not re-run] `btw_client()` fails when called at the top level of a non-interactive script; it works inside a function.

## 4. shinychat 0.5.1 [read: exports and signatures only]

- Module pair: `chat_mod_ui(id, ..., messages, allow_attachments)` and `chat_mod_server(id, client, greeting, history, ...)`.
- Also: `chat_ui(id, ...)` with `chat_server(id, client, greeting, history, session)` (commons' `commons_server()` wraps `chat_server`); `page_chat()`, `chat_append()`, `tool_result_display()`.
- [unsure] No UI was run.

## Limits and open points

- No live model was called: tool choice, prompt following and structured output on real models are untested.
- The INSTALL/download behaviour of the context store is from source, not from a run on a clean machine.
- Nothing was tried on Posit Connect.
