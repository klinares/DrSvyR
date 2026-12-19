# SurvAI as a service for agents: a plan (2026-12-19, not built)

Goal: one place, on Posit Connect, that both people and agents (Claude Code first) use to find sound survey
methods: the same library, the same search and the same checks.

## One service, two front doors

- **People:** the Shiny app as it is (the chat, the report upload).
- **Agents:** an MCP endpoint on Connect. MCP over HTTP is JSON-RPC posted to one URL, so it can be a Connect
  API. Two ways to build it, to be checked before choosing:
  - an R API (plumber2) that answers the MCP methods (`initialize`, `tools/list`, `tools/call`) and calls the
    R functions directly; or
  - a small Python MCP server on Connect in front of an R REST API.
  Before relying on any package to serve MCP over HTTP, check that it does (some serve only stdio).
- Claude Code connects with a Connect API key:
  `claude mcp add --transport http survai <content URL> --header "Authorization: Key <key>"`.
  Who may connect is the content's access list on Connect. At work it runs on the internal Connect with the
  full store; the public copy, if any, gets the public store only.

## The tools: deterministic, no model calls

The agent that calls them (Opus or Sonnet in Claude Code) does the reasoning, so these cost nothing on Connect:

| Tool | Returns |
| --- | --- |
| `search_library(query, kind, k)` | passages, formulas or R code, hybrid search (`search_library()`) |
| `get_passage(id, around)` | a passage with the section around it |
| `get_formula(group_id)` | the stored LaTeX, symbols, conditions, the passages it occurs in |
| `get_code(id)` | the R example, its packages and functions |
| `check_answer(text, source_ids)` | R's checks: citations given, formulas from the library, functions that exist, code that parses |
| `find_concepts(text)` | later, with the concept graph: concepts, aliases, plain phrasings, linked material |

Two optional tools that do make model calls, under the app's call limits: `ask(question)` (the whole pipeline)
and `read_report(file)`.

## The harness inside the app

The app's own agent mode becomes a tool-calling loop over the same tools, so the app and Claude Code share
one tool layer:

- limits per question: calls, seconds, dollars and tokens (as `AGENT_MAX_*` now);
- a trace for every question (each tool call, its arguments, what it returned, the tokens), kept with the answer;
- the prompts in `www/pipeline/`, versioned with the code;
- the gate: `tests/models.R` and the plain-language questions (`tests/plain.csv`) decide which model runs the loop,
  and a model or prompt change is not deployed until it scores at least as well.

## Order

1. The model test (`tests/models.R`): which models can run the loop at all, and how well.
2. The tool layer as plain R functions with fixed inputs and outputs, tested with no model.
3. The MCP endpoint at work, on Connect, for Claude Code: read-only tools first.
4. The app's agent mode on the same tools, with traces.
5. The concept graph and generated questions (better retrieval in plain words), measured with `tests/plain.csv`.
