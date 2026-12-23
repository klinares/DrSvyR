# 07 - Evidence for a trustworthy multi-agent harness, and the R / Posit stack today

Researcher beat: web evidence on multi-agent design, trust mechanisms, the R/Posit tooling, Posit Connect, and model tiering.
Research date: 2026-12-21. Web search and fetch both worked. Each claim says whether I **fetched** the page today, saw it only in a **search snippet**, or have it **from memory, not verified today**.

---

## TL;DR (most decision-relevant first)

1. **Multi-agent is a cost multiplier that pays off only for breadth-first, parallel work.** Anthropic's own research system used about 15x the tokens of a chat (agents alone use about 4x). Its Opus-lead/Sonnet-worker setup beat single-agent Opus by 90.2% on an internal research eval, but the same post says domains with shared context and many dependencies fit poorly. A survey-methodology question usually has one dependent chain (design, then error source, then estimator, then caveat). That is the shape where Anthropic's Dec 2026 cost guide found that a **single strong model at lower effort beat orchestrator plus workers in every case measured**.
2. **Expert personas do not make answers more accurate.** Zheng et al. (EMNLP Findings 2024) found persona system prompts have "no or small negative effects" on objective tasks. A "professor of nonresponse" prompt adds nothing by itself. What specializes an agent is the **retrieval scope, skills, tools and trusted calculations** it has. The department metaphor should be an organizing and UI idea, not a prompting technique.
3. **The trust gains with evidence behind them are external checks, not more layers of LLMs.** These are: execution of code (PAL: +15 points absolute on GSM8K over chain-of-thought), deterministic trusted calculations with provenance labels (commons does this today), verified citations, abstention, and a separately prompted skeptical evaluator with a rubric and hard thresholds.
   - Self-correction without external feedback does not work (Huang et al., ICLR 2024).
   - Debate does not beat self-consistency at equal compute.
   - Same-model judges show self-preference, and the error is worst when the judge is itself wrong on that item.
4. **Every tier is a lossy hop.** In MAST (1,642 traces, 7 frameworks), about 44% of failures were system-design or specification failures, about 32% inter-agent misalignment and about 24% verification failures. Better role specs fixed at most about 15.6%. A three-tier hierarchy multiplies hops, and therefore telephone-game loss.
5. **The R stack can already do most of this in one process.**
   - ellmer 0.5.2 has `parallel_chat()` and `parallel_chat_structured()` (concurrent requests, `max_active`, `rpm`), `batch_chat()` (50% off, up to 24 h), `chat_async()`/`stream_async()` returning promises, and `cache=` for Anthropic.
   - btw 1.5.x has subagents (`btw_tool_agent_subagent()`), custom agents from markdown files (`btw_agent_tool()`, `.btw/agents/`), and Agent Skills (`btw_tool_skill()`).
   - commons 0.2.1 (CRAN 2026-12-14) supplies the Trusted / Cited / Untrusted provenance outcomes and a "trusted only" mode.
   - vitals 0.4.x supplies evals.
   - Connect 2026.12 has an AI Gateway with per-user and per-content dollar budgets (Early Access, Enhanced/Advanced tiers), and MCP servers are a content type.
6. **Minimal first version:** one router, three "faculty" skill bundles (Representation, Measurement, Found data), one trusted-calculation path (commons), one independent reviewer call with a rubric, and abstention. Postdocs and students start as skills and tools, not as separate agents. Add agents only where a vitals eval shows a gain per dollar.

---

## 1. Design evidence: multi-agent / hierarchical vs single agent with tools and skills

### 1.1 Anthropic, "Building effective agents" (published 2024-12-19; fetched)
- **Claim:** Find "the simplest solution possible" and add complexity only when it demonstrably improves outcomes. The post separates **workflows** (predefined code paths) from **agents** (the LLM directs its own process). It names five patterns: prompt chaining, routing, parallelization (sectioning or voting), orchestrator-workers, and evaluator-optimizer.
- **Evidence:** Practitioner experience across customer deployments; there are no quantified benchmarks.
- **Bearing on a 3-tier hierarchy:** The department maps onto **routing** (question to TSE arm), with **orchestrator-workers** only when subtasks are unpredictable and **evaluator-optimizer** when "clear evaluation criteria" exist. The post warns that frameworks hide prompts and responses, which argues for staying close to ellmer primitives.

### 1.2 Anthropic, "How we built our multi-agent research system" (2025-06-13; fetched)
- **Claims and numbers:**
  - Multi-agent (Opus 4 lead, Sonnet 4 subagents) beat single-agent Opus 4 by **90.2%** on an internal research eval.
  - **Token usage explained 80%** of variance on BrowseComp. Tokens, tool calls and model choice together explained 95%.
  - Agents use about **4x** the tokens of chat. Multi-agent systems use about **15x**.
  - Parallel subagents cut research time by up to 90% on complex queries.
  - Scaling rule: simple fact-finding uses 1 agent and 3-10 tool calls; comparisons use 2-4 subagents with 10-15 calls each.
  - Early failures included spawning 50 subagents for simple queries, endless searching, and duplicated work from vague delegation.
  - Evaluation started with about 20 queries. They used one LLM-judge call with a rubric (factual accuracy, citation accuracy, completeness, source quality, tool efficiency) giving a 0-1 score plus pass/fail. Human testers caught a preference for SEO content farms over authoritative sources.
  - Synchronous execution means the lead waits on the slowest subagent.
- **Bearing:** Much of the gain is **more tokens spent in parallel on breadth**. The post says shared-context, high-dependency domains fit poorly. With a budget of about 14 calls per question and one blocking R process, the 15x pattern is out of reach. Copy the **delegation contract** instead: objective, output format, sources and tools, and boundaries. Copy the small rubric-graded eval too.

### 1.3 Anthropic, "Effective context engineering for AI agents" (2025-09-29; fetched)
- **Claims:**
  - Recall degrades as the window fills ("context rot"; a finite attention budget).
  - Prefer just-in-time retrieval via lightweight references.
  - For long tasks, use compaction, structured notes, and **sub-agents that return condensed summaries, often 1,000-2,000 tokens**.
- **Bearing:** The main reason to give a "postdoc" its own context is to **keep raw retrieved passages out of the supervisor's context**. That is a context-hygiene benefit, not an expertise benefit. Every summary hop also loses detail, so the summary must carry citations and chunk IDs, not prose alone.

### 1.4 Anthropic, Agent Skills announcement (2025-10-16; open standard 2025-12-18; fetched) and agentskills.io spec (fetched)
- **Claims:**
  - A skill is a folder with `SKILL.md` (required YAML frontmatter `name` of 64 characters or fewer, `description` of 1,024 characters or fewer) plus optional `scripts/`, `references/` and `assets/`.
  - Progressive disclosure: about 100 tokens of metadata are always loaded, the body (under 5,000 tokens recommended, under 500 lines) loads on activation, and resources load on demand.
  - Deterministic scripts are recommended where code is more reliable than generated text.
  - Security caveat: install only trusted skills and audit their scripts.
- **Bearing:** Skills are the cheap way to give **one** agent many specialties: one skill per error source, each pointing to its course references. This is the natural home for "postdoc" and "student" expertise before you pay for separate agents. btw already reads this format.

### 1.5 Claude Code subagents docs (code.claude.com/docs/en/sub-agents; fetched; no date on page)
- **Claims:**
  - Subagents get a separate context, custom prompt, restricted tools and a per-agent `model`. Only their summary returns.
  - They can nest up to three layers by default.
  - Use the main conversation when phases share context or latency matters.
  - Each subagent "starts fresh" and may need time to gather context.
  - Many detailed subagent results can flood the parent.
- **Bearing:** A three-tier hierarchy is mechanically supported, but the docs' own advice argues against it when phases share context, which survey questions usually do.

### 1.6 Newer Anthropic posts
- **"Effective harnesses for long-running agents"** (2025-11-26; search snippet only): fresh sessions have no memory, so the harness keeps progress notes. Relevant if the estimation tool runs multi-step jobs.
- **"Harness design for long-running application development"** (2026-03-24; fetched):
  - Separating generator and evaluator is "a strong lever". Agents "reliably skew positive when grading their own work".
  - Tuning a standalone skeptical evaluator is more tractable than making the generator self-critical.
  - The evaluator uses hard thresholds per criterion and actually exercises the artifact (via Playwright).
  - **Cost:** a solo agent took 20 min and $9; the full harness took 6 h and $200 (over 20x).
  - Every harness component encodes an assumption about what the model can't do, and goes stale as models improve. Remove components one at a time to find which are load-bearing.
- **"Scaling Managed Agents: decoupling the brain from the hands"** (2026-04-08; fetched): separates an append-only session log, a stateless harness and a sandbox. One harness workaround (context resets for Sonnet 4.5 "context anxiety") became unnecessary on Opus 4.5. **Lesson:** keep an event log of every agent step, which gives provenance and replay.
- **"A harness for every task: dynamic workflows in Claude Code"** (2026-06-02; fetched):
  - It names three single-context failure modes: agentic laziness (35 of 50 items then a false "done"), **self-preferential bias** in verification, and goal drift through lossy compaction.
  - Its patterns include classify-and-act, fan-out-and-synthesize, **adversarial verification against a rubric**, generate-and-filter, tournament (pairwise judging is more reliable than absolute scoring), and loop-until-done.
  - Example runs used 482k tokens (14 agents) and 1.1M tokens (22 agents).
  - Parallelism and specialization "have to earn their coordination cost". "Most traditional coding tasks do not need a panel of 5 reviewers."
  - It reports no accuracy benchmarks.
- **"Optimizing for cost and intelligence"** (platform.claude.com docs; fetched 2026-12-21): see section 5. Its key finding is that orchestrator-plus-workers did not fit "a single dependent chain, or work that fits in one context". There, the orchestrator's model alone at lower effort won in every case measured.

### 1.7 Academic work
- **MAST, "Why Do Multi-Agent LLM Systems Fail?"** (Cemri et al.; arXiv 2503.13657, v3 2025-10-26, NeurIPS 2025 Datasets and Benchmarks; fetched)
  - Builds 14 failure modes in 3 categories from 150 traces (kappa 0.88), then annotates 1,642 traces across 7 frameworks.
  - **Prevalence:**
    - System design: step repetition 15.7%, termination unawareness 12.4%, disobeying the task spec 11.8%.
    - Inter-agent misalignment: reasoning-action mismatch 13.2%, task derailment 7.4%, failure to ask for clarification 6.8%.
    - Verification: incorrect verification 9.1%, no or incomplete verification 8.2%, premature termination 6.2%.
    - My sums by category: about 44% design, 32% misalignment, 24% verification.
  - Better role specs or prompts gave at most a +15.6% gain, and completion rates stayed low. Verifiers help, but are "not a silver bullet", and many do only superficial checks.
  - **Bearing:** Each supervisor tier adds misalignment surface. Verification has to be substantive, such as running the code or checking the quote, not "looks fine".
- **Persona prompting:** Zheng et al., "When 'A Helpful Assistant' Is Not Really Helpful", Findings of EMNLP 2024 (arXiv 2311.10054; search snippets plus ACL Anthology listing). Across 162 roles and 4 model families, personas in system prompts did not improve objective accuracy (no or small negative effect), effects looked largely random, and auto-selecting the best persona was unreliable. A Wharton "Prompting Science" report reached a similar conclusion for factual work (search snippet only; date not confirmed). **Bearing:** "faculty" titles are labels. Specialization has to come from what each agent can retrieve and run.
- **Self-correction and debate:** Huang et al., "Large Language Models Cannot Self-Correct Reasoning Yet" (arXiv 2310.01798; ICLR 2024; search snippets). Without external feedback, self-correction does not help and sometimes hurts. Multi-agent debate with 3 agents x 2 rounds (6 calls) scored below **self-consistency with 6 samples on GSM8K (83.2% vs 85.3%)**. A 2025 follow-up, "If Multi-Agent Debate is the Answer, What is the Question?" (search snippet), says debate fails to reliably beat chain-of-thought or self-consistency. **Bearing:** a "committee of postdocs debating" is an expensive way to get majority voting.
- **LLM-as-judge:**
  - Zheng et al., MT-Bench / Chatbot Arena (NeurIPS 2023; arXiv 2306.05685; search snippet): GPT-4 judges reach **over 80% agreement with humans**, the human-human level. Documented biases are position, verbosity, self-enhancement and limited reasoning.
  - "Do LLM Evaluators Prefer Themselves..." (arXiv 2504.03846, 2025; search snippet): **harmful self-preference persists when the evaluator is wrong as a generator, and is stronger in stronger models**. Long chain-of-thought verdicts mitigate it.
  - Wataoka et al. (arXiv 2410.21819): self-preference tracks low perplexity, i.e. familiarity with one's own style.
  - "Are LLM Evaluators Really Narcissists?" (arXiv 2601.22548; search snippet): much measured self-preference may be judge uncertainty, so gold labels are needed to separate them.
  - **Bearing:** a same-model reviewer that shares the author's context is the weakest form of review.
- **Verification by execution:** PAL, Gao et al. (ICML 2023; arXiv 2211.10435; search snippets) offloads computation to a Python interpreter, giving **+15 points absolute top-1 on GSM8K over PaLM chain-of-thought (v2; v1 reported +8)** and +40 on GSM-HARD. **Bearing:** design effects, variance estimates and response rates should be computed by R (survey, srvyr, commons measures), never stated by the LLM.

---

## 2. Trust mechanisms: what has evidence

| Mechanism | Evidence | Strength | How to use here |
|---|---|---|---|
| Retrieval grounding with citations | Liu, Zhang and Liang, "Evaluating Verifiability in Generative Search Engines" (Findings EMNLP 2023): only **51.5%** of generated sentences were fully supported by their citations, and **74.5%** of citations supported their sentence. Fluent answers looked trustworthy anyway. | Strong, and a negative result: citations alone are not grounding. | Verify every quote: the cited span must exist in the retrieved chunk (string match or entailment). commons' "Cited" outcome already requires a supporting quote that verifies against a source. |
| Deterministic trusted calculations with provenance | commons: Trusted / Cited / Untrusted / no outcome, **derived from agent behaviour, not self-reported**; "trusted only" mode (CRAN vignette, fetched). PAL for execution. | Design-level (commons) plus experimental (PAL). | The estimation tool's core: vetted `@measure` R functions for weighted means, totals, design effects and response rates (AAPOR), with provenance shown in the UI. |
| Verification by running code | PAL; Anthropic harness post (the evaluator exercises the artifact); MAST (superficial verifiers fail). | Strong. | The reviewer re-runs the R code or checks the output object, not just the text. |
| Independent reviewer with rubric | Anthropic harness post (standalone skeptical evaluator with hard thresholds); dynamic workflows (adversarial verification, one checker per claim); research-system post (rubric judge). | Moderate. Practitioner evidence. | One reviewer call per answer, with a rubric covering citation support, TSE arm correctly identified, computation provenance, and abstention when needed. Give it an "Unknown" option. |
| Structured outputs with validation | ellmer `chat_structured()` errors on truncated or incomplete responses (0.4.2); `parallel_chat_structured()` reports parse failures; dynamic workflows use `schema` on every agent. | Engineering, not accuracy evidence. | Every inter-agent message is a typed object (claims[], citations[], computations[], confidence, abstain). This blunts the telephone game. |
| Abstention | OpenAI, "Why language models hallucinate" (2025-09-05): accuracy-only scoring rewards guessing. A model that abstained 52% of the time had a similar error profile, but scored slightly lower on accuracy than one abstaining 1%. Anthropic evals post: give judges an "Unknown" option. commons "trusted only" reports unanswerable questions. | Moderate. | Score your evals to reward "the data cannot answer this" and penalize confident errors. |
| Human-in-the-loop checkpoints | "Building effective agents" (human checkpoints in agent loops); research-system post (human testers caught what automation missed). | Practitioner. | For the estimation tool, the analyst confirms the design specification (strata, PSU, weights) before estimates run. |
| Evaluation suites | Anthropic "Demystifying evals for AI agents" (2026-01-09; fetched): start with **20-50 tasks drawn from real failures**; code-based, model-based and human graders; grade outcomes, not paths; use **pass^k** for reliability (75% per trial gives about 42% over 3 trials); calibrate LLM judges against human experts. | Practitioner, consistent across Anthropic posts. | vitals with a golden set per TSE arm, graded by `model_graded_qa()` plus deterministic `detect_*` scorers. |

**Correlated errors with same-model, same-context reviewers.** Sources agree this is weak:
- Anthropic: agents "reliably skew positive when grading their own work".
- Dynamic workflows: self-preferential bias is a named failure mode.
- arXiv 2504.03846: harmful self-preference is strongest where the judge is itself wrong.
- Huang et al.: no gain from self-correction without external feedback.

Mitigations with some support:
- **different context**: the reviewer sees the question, the cited chunks and the code output, not the author's reasoning;
- **different model**, e.g. Opus reviews Sonnet, or the reverse;
- **external signals**, such as quote verification and code execution;
- **pairwise rather than absolute judgments**;
- **calibrating the judge on human-graded golden items**.

Using a different model family is my suggestion; I found no study quantifying the cross-family gain in this domain (not confirmed).

---

## 3. The R / Posit stack today (checked 2026-12-21)

| Package | Version (date) | What it does | Harness-relevant features | Link |
|---|---|---|---|---|
| **ellmer** | **0.5.2** (CRAN 2026-11-10; test fix only) | LLM chat client for R | `parallel_chat()`, `parallel_chat_text()` and `parallel_chat_structured()` (0.2.0+; `max_active` = 10, `rpm` = 500, `on_error` of return, continue or stop); `batch_chat()` and `batch_chat_structured()` (OpenAI, Anthropic, Gemini, Groq; **50% cheaper, up to 24 h**, state stored in a `.json` file, `wait = FALSE`); `chat_async()` and `stream_async()` return promises, with `tool_mode = "sequential"` or `"concurrent"`; `stream_controller()` to cancel (0.4.1); `tool()`, `tool_context()` (0.5.0), `tool_reject()`, `on_tool_request()` / `on_tool_result()` callbacks; `chat_structured()` and `type_*()`, plus `type_from_schema()`; `chat_anthropic(cache = "5m")` default (0.4.0), and `chat_aws_bedrock(cache = "auto")` (0.4.1); OpenTelemetry `invoke_agent` spans (0.4.1). **No subagent, skills or MCP features of its own.** Do not run concurrent operations on one Chat object (it corrupts history); make one Chat per concurrent task. | https://ellmer.tidyverse.org/news/ |
| **shinychat** | **0.5.1** (CRAN 2026-12-11) | Chat UI for Shiny | Tool-call display (0.3.0; condensed activity rows with drill-down in 0.5.0); streaming (`markdown_stream()`, `chat_append()` takes a stream and returns a promise); `chat_restore()` for bookmarking; `chat_ui()` and `chat_server()` (the `chat_mod_*` functions soft-deprecated in 0.5.0). Tool calls appear automatically with `chat_app()`/`chat_server()`. With `chat_append()` you need `$stream_async(stream = "content")`. **The changelog and tool-UI article do not address a fully synchronous server.** Streaming display is designed around `stream_async`. | https://posit-dev.github.io/shinychat/r/news/ |
| **ragnar** | **0.4.0** (dev/latest; last dated CRAN release 0.3.1, 2026-09-10) | RAG store on DuckDB | `ragnar_store_create(version = 2)`, `ragnar_retrieve()` (vector of queries, `filter`), `ragnar_retrieve_vss()` and `ragnar_retrieve_bm25()`, `ragnar_register_tool_retrieve()` (tool named `search_{store@name}`, no repeated chunks), `mcp_serve_store()` (0.3.0), `read_as_markdown(origin = )`, `ragnar_store_audit()` and `ragnar_store_sync()` (0.4.0). Origins give citation anchors. | https://ragnar.tidyverse.org/news/ |
| **btw** | **1.5.1** (dev; CRAN 1.5.0, 2026-09-09) | Context and tools for R plus a chat app | **Subagents:** `btw_tool_agent_subagent()` (1.2.0; isolated chat, restricted tools, resumable with `session_id`). **Custom agents:** `btw_agent_tool(path)`, `.btw/agents/*.md` (frontmatter `name`, `description`, `tools`, `client`), and a vignette (1.5.1). **Per-agent model:** `client` field, or the `btw.subagent.client` option. **Skills:** `btw_tool_skill()`, `btw_skill_install_github()`, `btw_skill_install_package()`, `btw_skill_install_project()`, `btw_task_create_skill()`, `btw_skill_prompt()`, and `btw.skills.paths` / `BTW_SKILLS_PATHS`. `btw_mcp_server()`. Subagents see **only their instructions, tools and prompt**; the parent must pass material explicitly. The vignette shows sequential calls; **parallel subagents are not documented** (not confirmed). Nesting is not documented in the vignette. "Do not edit files" in an agent prompt is a request, not a sandbox. | https://posit-dev.github.io/btw/news/ , https://posit-dev.github.io/btw/articles/custom-agents.html |
| **commons** | **0.2.1** (CRAN 2026-12-14; "highly experimental") | "Implements trustworthy large language model agents" for data analysis | Semantic layer (roxygen `@measure` R functions, `data-dict.yaml` definitions, Snowflake/Databricks metric views) plus context layer (markdown). **Provenance outcomes derived from behaviour:** Trusted (a trusted calc ran), Cited (custom code with a verified supporting quote), Untrusted, or none. `agent(mode = "trusted only")`. `data_source()`, `semantic_layer()`, `context_layer()`, `commons()`, `agent()`, `commons_app()`, `commons_server()` and `commons_theme()` for multi-user apps, `agent$prewarm()`. Vignettes on security and governance, reproducing an analysis from trajectories, and sharing a commons across projects. Imports ellmer 0.5.1 or later, shinychat 0.5.1 or later, ragnar, duckdb, callr, processx, promises and later. Ships an agent skill for building and evaluating commons agents. On Connect, sharing needs a Visitor API Key integration. | https://cran.r-project.org/package=commons , https://posit-dev.github.io/commons/r/ |
| **mcptools** | **1.0.3** (CRAN 2026-09-18) | MCP server and client for R | `mcp_server()` (stdio or `type = "http"`; can run as a Connect R API engine; `structuredContent`; ellmer tool annotations); `mcp_session()`; `mcp_tools()` connects ellmer to remote Streamable HTTP MCP servers with headers or OAuth 2.1 (1.0.0+). Deploy to Connect with `rsconnect::deployAPI(".", contentCategory = "mcp")` (mcptools 1.0.0 post, 2026-07-06; search snippet). | https://posit-dev.github.io/mcptools/news/ |
| **vitals** | **0.4.1** (dev; CRAN 0.4.0, 2026-09-02) | LLM evaluation (Inspect-style) | `Task$new()`, `$eval()`, `$get_samples()`; solver `generate()` (wraps `parallel_chat()`) and `generate_structured()`; scorers `model_graded_qa()`, `detect_match()`, `detect_pattern()`; `vitals_view()`, `vitals_log_read()` (0.4.0); agent solvers `claude_code()` and `codex()` in Docker (0.4.0). Logs record tool schemas and errors. Epochs not shown on the NEWS page (not confirmed today). | https://vitals.tidyverse.org/news/ |
| **querychat** | **0.4.2** (dev; CRAN 0.4.1, 2026-09-30) | Natural-language to SQL over data frames or DBI | `QueryChat$new()` and methods; `querychat_app()`; tools "filter", "query" and "visualize" (ggsql); editable SQL panel (transparency); pins boards as data sources; `data_dict` YAML; multiple tables (0.4.0). | https://posit-dev.github.io/querychat/r/news/ |
| **gander / chores** | gander 0.2.0 (CRAN 2026-03-08, experimental); chores 0.3.0 (2025; latest not confirmed) | IDE helpers | Not harness components. No superseded notice found (not confirmed). | https://cran.r-project.org/package=gander |
| **Posit Assistant** | GA per Posit AI docs (April 2026). Default in Positron as of 2026.07. Enterprise BYOK preview in RStudio/Positron Pro. | IDE agent (successor to Positron Assistant and Databot) | An authoring aid for the builder, not a deployable harness component. Sources conflict on GA timing (search snippets only). | https://docs.posit.co/posit-ai/whats-new/ , https://positron.posit.co/assistant |

**Parallelism without future or mirai.**
- `parallel_chat()` returns all results together. Its docs say it is faster than sequential submission, but they **do not state** whether it uses concurrent HTTP in one process. From memory, not verified today: it uses httr2's parallel request machinery in a single process.
- `chat_async()` and `stream_async()` return promises. The ellmer vignette wraps chats in `shiny::ExtendedTask` and says async supports "multiple, concurrent chat sessions".
- Whether this works with promises alone, with no future or mirai, is **not stated on the pages I fetched (not confirmed)**. Shiny's non-blocking article only requires that the task function return a promise.
- **Practical reading:** inside one blocking question, `parallel_chat_structured()` is the documented way to fan out N postdoc calls at once without adding packages. ExtendedTask plus `stream_async()` keeps the session responsive.

---

## 4. Posit Connect for LLM apps

- **Runtime settings** (docs.posit.co/connect/user/content-settings/; fetched; no defaults or date on page): Max processes, Min processes, Max connections per process, and Load factor (0 = aggressive, 1 = conservative). Timeouts: Initial, Idle, Connection (0 means never, not recommended) and Read. Changes apply to new processes. **Implication:** a blocking R process serving a 14-call question stalls every other connection routed to it. Set max connections per process low (for example 1-3) and allow more processes, or make the chat async. This is my analysis; defaults not confirmed today.
- **Async Shiny** (shiny.posit.co/r/articles/improve/nonblocking/; fetched): `ExtendedTask` (Shiny 1.8.1 or later, per the promises docs snippet) keeps the session responsive. The task function must return a promise. Snapshot inputs via `invoke()`. Use `bslib::input_task_button()` with `bind_task_button()`. The article's example uses future, but says any method that returns a promise works. The mirai Shiny vignette says mirai is accepted wherever a promise is (search snippet).
- **Secrets:** Environment variables on the Runtime tab are obscured and encrypted at rest and in memory, and decrypted only at process start (fetched). On Connect Cloud, secrets are stored encrypted and exposed as environment variables (LLM Shiny R how-to; search snippet).
- **OAuth integrations and managed credentials** (search snippets of docs.posit.co/connect/admin/integrations/oauth-integrations/):
  - Integrations issue short-lived tokens, including a service-account type using client credentials.
  - Templates include OpenAI. An Anthropic integration exists for the AI Gateway.
  - AWS Bedrock is reached through AWS integrations, with caveats on Workload Identity.
- **AI Gateway** (docs.posit.co/connect/user/ai-gateway/, page version 2026.12.0; fetched):
  - Routes content requests to Anthropic, Amazon Bedrock (including Bedrock Mantle) and OpenAI.
  - **Dollar budgets per user and per content item** (day, week or month; UTC reset). Over budget, it either allows or returns 429. Notifications at 80% and 100%.
  - The request that crosses the limit still completes.
  - **Early Access; Enhanced/Advanced tier only.** No ellmer-specific instructions on the page.
  - **Relevance:** server-side cost caps that do not depend on app code.
- **Hosting MCP servers and APIs alongside apps:** MCP is a Connect content type with its own tab (Posit blog "Hosting MCP servers on Connect", June 2026, and docs.posit.co/connect/user/mcp-servers/; search snippets). The endpoint is usually `<content-url>/mcp`. Connect also ships a built-in MCP server at `/mcp/` with OAuth or API-key auth. Plumber APIs are standard Connect content (from memory, not verified today). **Option:** serve the shared store once via `ragnar::mcp_serve_store()` or an mcptools HTTP server, and let both apps call it.
- **Pins for sharing a store between two apps** (docs.posit.co/connect/user/pins/; fetched):
  - Use `board_connect(auth = "envvar")`. Deployed content gets `CONNECT_SERVER` and `CONNECT_API_KEY` automatically.
  - Every write creates a version. Content reads with the owner's access by default; there is a visitor API key option.
  - **"We recommend limiting pinned files to 500 MB."** Pins suit single-writer use, not concurrent writes.
  - Vanity URLs are not mentioned on that page. Connect vanity URLs exist (from memory, not verified today).
  - **Implication:** a DuckDB ragnar store published as a versioned pin (read-only in both apps, rebuilt by one scheduled job) fits this model, provided it stays under about 500 MB.
- **Bundle size:** On Connect Cloud, Free is 1 GiB and paid is 5 GiB at publish time (HTTP 413 if exceeded; GitHub publishing not affected). Runtime disk is 24 GiB. Enterprise gets up to 32 GB RAM and 8 CPUs per deployment (search snippets of docs.posit.co/connect-cloud/user/publish/ and a Posit blog post). The on-prem Connect bundle limit is admin-configured (from memory, not verified today; not confirmed).
- **Long-running requests:** Beyond the Connection and Read timeout settings above, I did not find a page on proxy limits for long single requests (not confirmed).

---

## 5. Model tiering, caching and batch

- **Anthropic "Optimizing for cost and intelligence"** (fetched 2026-12-21):
  - *Start with one model*, and sweep effort first. Add a second model only if it beats the single model's whole cost-score curve.
  - **Advisor pattern:** a cheap executor escalates to a strong advisor. It gave +1.7 points on a coding benchmark (at the edge of noise) for about **2.1x cost**, and helped only when the executor actually consulted. The advisor tool is beta and adds about 1,000 prompt tokens.
  - **Orchestrator pattern:** Opus 5.5 with Sonnet 5.5 subagents cost **about a third less** than one Opus session per part at a similar score, on fan-out work. It **does not fit a single dependent chain or work that fits in one context**; there, the orchestrator's model alone at lower effort won in every case measured.
  - **Retry-on-failure:** run at `low` effort and re-run failures at `high`. This matched all-`high` pass rates for about 40% lower cost on SWE-bench Pro, but needs a reliable failure signal.
  - Compare models on **cost per completed task**, not per token.
  - All results are Anthropic-internal and directional.
- **Research-system post** (2025): an Opus lead with Sonnet workers, and upgrading the model beat doubling the token budget.
- **Prompt caching** (platform.claude.com/docs/en/build-with-claude/prompt-caching; fetched):
  - Prefix order is tools, then system, then messages. Any change invalidates that level and everything after it.
  - Up to 4 breakpoints. Minimum 512 tokens for Opus 5.x, Sonnet 5.5/5.6 and Haiku 5.5.
  - 5-minute TTL by default (refreshed on read); 1-hour TTL optional.
  - Write costs 1.25x (5 min) or 2x (1 h). Read costs 0.1x, or **0.05x on Opus/Sonnet 5.5-5.6**.
  - **A cache entry is usable only after the first response begins, so parallel requests won't hit a cache that hasn't been written yet.** Warm it with one call before fanning out.
  - On Bedrock `bedrock-runtime`, automatic caching is unavailable; use explicit breakpoints.
  - ellmer: `chat_anthropic(cache = "5m")` by default; `chat_aws_bedrock(cache = "auto")`.
- **Batch:** a 50% discount on input and output (pricing page), stackable with caching. ellmer `batch_chat()`. Suited to offline work: rebuilding store summaries, nightly vitals runs, re-tagging chunks. Not suited to live questions.
- **List prices** (platform.claude.com/docs/en/about-claude/pricing, fetched 2026-12-21; USD per million tokens):

  | Model | Input | Output | Cache read |
  |---|---|---|---|
  | Opus 5.5 / 5.6 | $4 | $20 | $0.20 |
  | Sonnet 5.5 / 5.6 | $2 | $10 | $0.10 |
  | Haiku 5.5 (prompts up to 100k tokens) | $0.10 | $0.50 | $0.01 |

  - The batch rate is half of these.
  - Claude 4.7 and later use a tokenizer that produces about 30% more tokens for the same text.
  - Bedrock pricing differs; see the AWS pricing page. **Your work endpoint's pricing and model IDs may differ** from these list prices.
- **My arithmetic, illustrative only:** a 14-call question on Sonnet 5.5 at 20k input and 1k output per call costs about $0.70 uncached. With 15k of each prompt cached (skills plus instructions) it falls to about $0.30. The same question on Opus 5.5 costs twice as much.

---

## 6. Synthesis (my analysis)

### Design rules
1. **Make the department a routing and UI metaphor, not a chain of command.** The default path is one strong agent per question with the relevant arm's skills loaded. Use the router to pick the arm. *(Building effective agents: routing, simplest first; cost-optimization guide: dependent chains favour a single model.)*
2. **Specialize by what an agent can see and run, not by persona.** Each faculty or postdoc is a ragnar `filter` scope, a skill folder and a tool set. Drop "You are Professor X." *(Zheng et al. 2024; Agent Skills spec.)*
3. **Postdocs and students start as skills and tools, and are promoted to subagents only with eval evidence.** Promote when (a) the work is breadth-first across independent error sources, and (b) a vitals eval shows a better score per dollar. *(Research-system post: 15x tokens, poor fit for interdependent tasks; harness post: remove non-load-bearing components.)*
4. **When you fan out, do it in one `parallel_chat_structured()` call with typed returns.** Each call gets an objective, output schema (claims, chunk_ids, quotes, computations, abstain flag), source scope and a call budget. Never use free-text memos between tiers. *(Research-system delegation lessons; MAST misalignment modes; dynamic workflows' `schema`.)*
5. **Numbers come only from R.** Every estimate, SE, design effect or response rate is produced by a vetted function (commons `@measure`, survey/srvyr) and labelled Trusted / Cited / Untrusted. *(commons provenance; PAL.)*
6. **Verify citations mechanically.** A quoted span must match the retrieved chunk text, and unmatched claims are flagged or dropped. *(Liu et al. 2023: 51.5% support; commons "Cited".)*
7. **Use one reviewer call, made independent on purpose.** Give it different context (question, cited chunks and code output only, not the author's reasoning), a written rubric with hard thresholds, an "Unknown" option, and preferably a different model from the author. Never ask the author to review itself. *(Harness post; arXiv 2504.03846; Huang et al.; Anthropic evals post.)*
8. **Make abstention a first-class outcome, and reward it in evals.** "The coursework and data cannot answer this" beats a confident guess. *(OpenAI 2025; commons "trusted only".)*
9. **Keep the budget and the logs outside the model.** Use a hard cap on calls per question in code, Connect AI Gateway budgets where available, and an append-only event log per question (inputs, retrieved chunk IDs, tool calls, outputs, provenance) for replay and audit. *(Managed Agents session log; AI Gateway; commons trajectories vignette.)*
10. **Let evals decide, not the org chart.** Build 20-50 golden questions per TSE arm from real coursework, plus "unanswerable" items. Use deterministic scorers where possible and an LLM judge calibrated on a human-graded subset. Track pass^k, and re-test whenever models change. *(Demystifying evals; research-system post; harness post on stale assumptions.)*

### Main ways a "department of agents" goes wrong
- **Cost blow-up:** about 15x tokens for multi-agent, and 20x or more in the long-running harness example. Each tier also re-reads context. A three-tier tree with 3 faculty, 2 postdocs each and 2 students each is already 3 + 6 + 12 = 21 calls before any review, above a 14-call budget.
- **Telephone-game loss:** each summary hop drops qualifiers and citations, which MAST calls information withholding, ignored input and derailment. Survey methodology lives in its qualifiers ("under MAR", "with finite population correction").
- **Rubber-stamp reviewers:** a same-model, same-context reviewer is positively biased, and most worst where the author is wrong. Supervisors who see only summaries cannot check anything.
- **Role-play without specialization:** different titles over the same model, store and tools produce correlated answers that look like consensus.
- **Unverifiable citations:** fluent, cited answers in which half the sentences are unsupported. Supervisors amplify this if they trust subordinates' citations without re-checking against chunks.
- **Latency in a blocking process:** sequential tiers multiply wall-clock time while the R process blocks other users.
- **Harness rot:** structure built around today's model weaknesses becomes overhead after the next model upgrade.

### Minimal first version
1. **A router**, one cheap structured call. It classifies the question into Representation / Measurement / Found data (or several), and into answerable from coursework, needs a calculation, or out of scope.
2. **A single answering agent on Sonnet-class**, given that arm's **skill** (agentskills.io format, readable by btw) and a ragnar retrieval tool filtered to that arm's courses. It returns a structured answer: claims, chunk IDs, verbatim quotes, any R computations, and an abstain flag.
3. **Optional fan-out:** only when the router tags two or more arms, run one `parallel_chat_structured()` call (one "postdoc" per tagged error source), and then make one synthesis call.
4. **A quote verifier in R** (no LLM): an exact or fuzzy match of each quote against its chunk.
5. **A trusted-calculation path for the estimation tool**, via commons `@measure` functions over survey/srvyr with "trusted only" as the default for estimates, and provenance badges in shinychat.
6. **One reviewer call on Opus-class**, with fresh context and a rubric. It can pass, send back for one revision, or force an abstention.
7. **Budget and log:** a hard call cap of about 6-8 per question in this design, so there is headroom under 14. Use the Anthropic `cache` setting with skills and instructions first in the prompt, warmed before any fan-out. Write a per-question JSON trace.
8. **vitals suite:** about 30 golden plus unanswerable questions per arm, run offline (with `batch_chat` where possible) at work, not at home. Use it to decide whether postdoc subagents earn their cost.
9. **Shared store:** one ragnar DuckDB store, rebuilt by a single writer and published as a versioned pin (or served as an MCP or API endpoint) read by both SurvAI_expeRt and SurvAI_EstimatoR.

---

## Source table

| # | Source | URL | Published / updated | How checked |
|---|---|---|---|---|
| 1 | Anthropic, Building effective agents | https://www.anthropic.com/engineering/building-effective-agents | 2024-12-19 | Fetched |
| 2 | Anthropic, How we built our multi-agent research system | https://www.anthropic.com/engineering/multi-agent-research-system | 2025-06-13 | Fetched |
| 3 | Anthropic, Effective context engineering for AI agents | https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents | 2025-09-29 | Fetched |
| 4 | Anthropic, Equipping agents for the real world with Agent Skills | https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills | 2025-10-16 (open standard 2025-12-18) | Fetched |
| 5 | Agent Skills specification | https://agentskills.io/specification | No date shown | Fetched |
| 6 | Claude Code subagents docs | https://code.claude.com/docs/en/sub-agents | No date shown | Fetched (first 100k characters) |
| 7 | Anthropic, Effective harnesses for long-running agents | https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents | 2025-11-26 | Search snippet |
| 8 | Anthropic, Harness design for long-running application development | https://www.anthropic.com/engineering/harness-design-long-running-apps | 2026-03-24 | Fetched |
| 9 | Anthropic, Scaling Managed Agents | https://www.anthropic.com/engineering/managed-agents | 2026-04-08 | Fetched |
| 10 | Claude blog, A harness for every task: dynamic workflows | https://claude.com/blog/a-harness-for-every-task-dynamic-workflows-in-claude-code | 2026-06-02 | Fetched (via redirect to claude.dev) |
| 11 | Anthropic, Demystifying evals for AI agents | https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents | 2026-01-09 | Fetched |
| 12 | Claude docs, Optimizing for cost and intelligence | https://platform.claude.com/docs/en/about-claude/models/optimizing-for-cost-and-intelligence | Accessed 2026-12-21 | Fetched (first 100k characters) |
| 13 | Claude docs, Pricing | https://platform.claude.com/docs/en/about-claude/pricing | Accessed 2026-12-21 | Fetched |
| 14 | Claude docs, Prompt caching | https://platform.claude.com/docs/en/build-with-claude/prompt-caching | Accessed 2026-12-21 | Fetched (first 100k characters) |
| 15 | Cemri et al., Why Do Multi-Agent LLM Systems Fail? (MAST) | https://arxiv.org/abs/2503.13657 | v3 2025-10-26; NeurIPS 2025 | Fetched (HTML v3) |
| 16 | Zheng et al., When "A Helpful Assistant" Is Not Really Helpful | https://aclanthology.org/2024.findings-emnlp.888/ | Findings EMNLP 2024 | Search snippet |
| 17 | Huang et al., LLMs Cannot Self-Correct Reasoning Yet | https://arxiv.org/abs/2310.01798 | ICLR 2024 (v2 2024-03-14) | Search snippet |
| 18 | Zheng et al., Judging LLM-as-a-Judge (MT-Bench) | https://arxiv.org/abs/2306.05685 | NeurIPS 2023 | Search snippet |
| 19 | Do LLM Evaluators Prefer Themselves... | https://arxiv.org/abs/2504.03846 | 2025 | Search snippet |
| 20 | Wataoka et al., Self-preference bias in LLM-as-a-judge | https://arxiv.org/abs/2410.21819 | 2024 | Search snippet |
| 21 | Are LLM Evaluators Really Narcissists? | https://arxiv.org/abs/2601.22548 | 2026 (preprint) | Search snippet |
| 22 | Gao et al., PAL: Program-aided Language Models | https://proceedings.mlr.press/v202/gao23f.html | ICML 2023 | Search snippet |
| 23 | Liu, Zhang and Liang, Evaluating Verifiability in Generative Search Engines | https://aclanthology.org/2023.findings-emnlp.467 | Findings EMNLP 2023 | Search snippet |
| 24 | OpenAI, Why language models hallucinate | https://openai.com/index/why-language-models-hallucinate/ | 2025-09-05 | Search snippet |
| 25 | ellmer NEWS | https://ellmer.tidyverse.org/news/index.html | 0.5.2, 2026-11-10 | Fetched |
| 26 | ellmer parallel_chat reference | https://ellmer.tidyverse.org/reference/parallel_chat.html | Accessed 2026-12-21 | Fetched |
| 27 | ellmer batch_chat reference | https://ellmer.tidyverse.org/reference/batch_chat.html | Accessed 2026-12-21 | Fetched |
| 28 | ellmer streaming and async vignette | https://ellmer.tidyverse.org/articles/streaming-async.html | Accessed 2026-12-21 | Fetched |
| 29 | shinychat NEWS and tool UI article | https://posit-dev.github.io/shinychat/r/news/index.html ; https://posit-dev.github.io/shinychat/r/articles/tool-ui.html | 0.5.1, 2026-12-11 | Fetched |
| 30 | btw NEWS and custom agents vignette | https://posit-dev.github.io/btw/news/index.html ; https://posit-dev.github.io/btw/articles/custom-agents.html | 1.5.1 dev; CRAN 1.5.0 2026-09-09 | Fetched |
| 31 | commons CRAN page and intro vignette | https://cran.r-project.org/web/packages/commons/index.html ; https://cran.r-project.org/web/packages/commons/vignettes/commons.html | 0.2.1, 2026-12-14 | Fetched |
| 32 | ragnar NEWS | https://ragnar.tidyverse.org/news/index.html | 0.4.0 dev; CRAN 0.3.1 2026-09-10 | Fetched |
| 33 | mcptools NEWS | https://posit-dev.github.io/mcptools/news/index.html | 1.0.3, 2026-09-18 | Fetched |
| 34 | vitals NEWS | https://vitals.tidyverse.org/news/index.html | 0.4.1 dev; CRAN 0.4.0 2026-09-02 | Fetched |
| 35 | querychat NEWS | https://posit-dev.github.io/querychat/r/news/index.html | 0.4.2 dev; CRAN 0.4.1 2026-09-30 | Fetched |
| 36 | gander CRAN | https://cran.r-project.org/web/packages/gander/index.html | 0.2.0, 2026-03-08 | Search snippet |
| 37 | Posit AI what's new and Posit Assistant | https://docs.posit.co/posit-ai/whats-new/ ; https://positron.posit.co/assistant | 2026 | Search snippet |
| 38 | Connect content settings (runtime) | https://docs.posit.co/connect/user/content-settings/ | No date shown | Fetched |
| 39 | Connect AI Gateway | https://docs.posit.co/connect/user/ai-gateway/ | Page version 2026.12.0 | Fetched |
| 40 | Connect OAuth integrations | https://docs.posit.co/connect/admin/integrations/oauth-integrations/ | Not shown | Search snippet |
| 41 | Connect pins | https://docs.posit.co/connect/user/pins/ | Not shown | Fetched |
| 42 | Connect MCP servers; Posit blog on hosting MCP servers | https://docs.posit.co/connect/user/mcp-servers/ ; https://posit.co/blog/hosting-mcp-servers-on-connect | June 2026 | Search snippet |
| 43 | Shiny non-blocking operations (ExtendedTask) | https://shiny.posit.co/r/articles/improve/nonblocking/ | Not shown | Fetched |
| 44 | Connect Cloud publish limits | https://docs.posit.co/connect-cloud/user/publish/ | Not shown | Search snippet |

---

## Verified today / From memory / Not confirmed

**Verified today (page fetched 2026-12-21)**
- **Anthropic engineering:** the 4x / 15x token multipliers, 90.2%, 80% variance, and 20-query eval (research system).
  - Simplest-first and the five patterns (Building effective agents).
  - 1,000-2,000 token subagent summaries (context engineering).
  - Generator/evaluator separation, self-grading leniency, and $9 vs $200 (harness design).
  - Session/harness/sandbox and stale harness assumptions (Managed Agents).
  - Self-preferential bias, the six patterns, and 482k / 1.1M token runs (dynamic workflows).
  - 20-50 tasks, pass^k, and judge calibration (evals post).
  - Skills progressive disclosure (Skills post and agentskills.io spec).
- **Claude Code subagents:** separate context, per-agent model, nesting to 3 layers.
- **Claude docs:** orchestrator pattern unfit for dependent chains, advisor about 2.1x cost, low-then-high retry about 40% cheaper; list prices; caching multipliers and the parallel-request cache caveat.
- **MAST:** prevalence figures and the +15.6% intervention ceiling.
- **Package versions and features:** ellmer 0.5.2, shinychat 0.5.1, btw 1.5.1/1.5.0, commons 0.2.1, ragnar 0.4.0/0.3.1, mcptools 1.0.3, vitals 0.4.1/0.4.0, querychat 0.4.2/0.4.1.
- **Connect:** runtime settings and encrypted environment variables; AI Gateway budgets (Early Access); pins with the 500 MB recommendation and versioning; Shiny ExtendedTask requirements.

**Search snippets only (seen today, primary page not opened)**
- Academic papers: persona study (Zheng et al. 2024); Huang et al. debate vs self-consistency numbers; MT-Bench over 80% agreement; self-preference papers; PAL +15 / +40; Liu et al. 51.5% / 74.5%.
- OpenAI abstention post.
- Posit products and Connect: Posit Assistant timeline; gander 0.2.0; Connect OAuth integrations; Connect MCP content type and `deployAPI(contentCategory = "mcp")`; Connect Cloud bundle limits; "Effective harnesses for long-running agents".

**From memory, not verified today**
- That `parallel_chat()` uses httr2 concurrent requests within a single R process.
- That Connect supports vanity URLs and hosts Plumber APIs as standard content.
- That the on-prem Connect bundle size limit is admin-configured.

**Not confirmed**
- Whether ellmer `chat_async()` with ExtendedTask needs no future or mirai.
- Whether btw subagents can run in parallel or nest.
- How shinychat behaves with a fully synchronous server.
- Default values of Connect runtime and timeouts, and proxy limits on long requests.
- vitals epochs.
- chores' current version.
- Any quantified gain from cross-model-family reviewers in this domain.
- Your work endpoint's model IDs and prices.
