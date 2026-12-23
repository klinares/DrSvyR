# 14 · Suite structure, landing page, key handling and report export: feasibility

Written 21 December 2026, read-only research. No model call was made, no repository was changed, and no secret file was opened. This file is the only file written.

How each claim is labelled:

- **[file]** verified in the file and line named (`path:line`, paths under `D:\repos\DrSvyR\` unless given in full)
- **[run]** checked by running R or a command on this machine on 21 December 2026
- **[doc]** from public documentation, with the URL
- **[inference]** my own reasoning, not verified

Secret files, by presence only: `D:\repos\api-keys.csv` is present. `D:\repos\hf_token.txt` is present. `SurvAI_Expert\.Renviron` and `DrSvyR\.Renviron` are absent. `OneDrive\Documents\.Renviron` is present. None was opened.

---

## 0. The answer in brief

1. **Do not pass a typed API key from one Connect content item to another.** No channel between separate content items is safe for a secret. The URL is logged. Browser storage and cookies are shared by every content item on the same Connect host. The server-side options mean storing users' keys on disk. A landing page can collect the key only if the landing page and the tools are **one Shiny app**, because the key lives in that app's R process (`.app_keys`, `R/llm.R:23`).
2. **Recommended structure: a static landing site plus four separate Shiny apps (option d).** The landing explains the tools, presents the Total Error Framework and routes the user with three or four clickable questions. It never takes a key. Each tool keeps its own key box, as now, or uses a server key at work (`WORK_LAUNCH.md:139-144`). This keeps every tool inside the template contract. It keeps the 540 MB library out of EstimatoR's processes, and it keeps respondent data out of the process that runs the library chat. Organise the tools as one suite through a shared template, a shared theme, one suite version stamp, cross-links and non-secret hand-off parameters, not by merging them into one app.
3. **Route with deterministic questions first and use the chat only as a fallback.** A clickable router costs no model calls, can be tested completely, and is predictable. A chat intake costs about 3 to 6 calls per user ([inference]). It would also repeat the interview each tool already runs, and its accuracy can only be measured with paid runs.
4. **Haiku 5.5 is adequate for routing, but it has been tested only on ExpeRt answers, and it is not a work model.** The work profile uses Gemma 4, Sonnet 5.5 and Opus 5 (`SurvAI_Expert/app.R:49`). Results with Haiku at home will not transfer to work.
5. **Modern look: change `app_theme()` and `www/drsvyr.css` in `template/` and copy them to every tool.** Use the website's palette and the Inter typeface, bundled in `www/fonts/` (chaRt already ships Inter). Byte identity is kept as long as the change is made in the template first. Every tool must then be re-tested. Keep one dark theme and no dark-mode switch: the figures are drawn as dark PNGs (`template/R/shell.R:179-209`).
6. **EstimatoR's report: build it with `htmltools::save_html()`, not with Quarto or rmarkdown.** Use inline SVG figures from ggplot2 with svglite, and HTML tables. Add ggiraph only where interaction earns its weight, with its JavaScript inlined as chaRt does. The fallback uses only packages the suite already uses: ggplot2, PNG figures embedded as base64, and htmltools tables. Whether Quarto or pandoc exists on work Connect is unknown, and the chaRt probe was built to answer that question but has never been published there.

---

## 1. How the API key is handled today

### 1.1 The facts

| Question | Answer | Evidence |
|---|---|---|
| Where is the key entered? | In a `passwordInput` in the "Your API key" card on Start here, drawn by the shared `mod_key_ui()` | [file] `template/R/llm.R:61-79`. Placed on Start here by `template/app.R:78` and `SurvAI_Expert/app.R:253` |
| Where is it stored? | In a process-level environment, `.app_keys`, keyed by the Shiny `session$token`. It is held in memory and never written to disk | [file] `template/R/llm.R:22-23`, `:97` (`assign(token, k, envir = .app_keys)`) |
| How long is it kept? | For the session only. It is removed when the session ends or when the user presses "Forget it". The input box is cleared right after saving | [file] `llm.R:98` (`updateTextInput(... value = "")`), `:101-104`, `:107-108` (`onSessionEnded`) |
| Which key is used, the session's or the server's? | `key_in_force(token)` returns the pasted key. It falls back to the environment variable `APP_LLM$key_var` only when `SERVER_KEY` is TRUE in `globalenv()` | [file] `llm.R:32-34` |
| SurvAI's profiles | `SERVER_KEY <- PUBLIC \|\| isTRUE(...$server_key)`. Only the `haiku` and `public` profiles use the server key. `work` and `test` take the pasted key | [file] `SurvAI_Expert/app.R:155`, `:83-84` (haiku, `server_key = TRUE`), `:71-76` (work, no `server_key`) |
| Server-key copies | Behind a password (`SURVAI_PASSWORD`). With the full library and no password set, nothing runs | [file] `SurvAI_Expert/app.R:156-157`. `SurvAI_Expert/R/tool_survai.R:55-91` |
| Validation call | Shared: the endpoint's model list (`ellmer::models_anthropic` or `models_openai`). No prompt, no tokens, and it checks that the configured model is listed | [file] `llm.R:43-57` |
| SurvAI's validation | Refuses Anthropic keys (`^sk-ant-`) in words. For OpenRouter it calls `GET /key` (200 or 401) and then `/models`. Otherwise the shared check runs | [file] `SurvAI_Expert/R/tool_survai.R:106-140` |
| What is logged | Nothing about the key. Error texts have the key replaced by `[key]` before they are shown | [file] `llm.R:52`, `:155`. `SurvAI_Expert/R/ui.R:266`. `tool_survai.R:132` |
| Other logging | `message()` calls in retrieval print exception text to stderr, which Connect keeps in its logs. `retrieve.R:264` prints `conditionMessage(e)` from a failed rerank. httr2 errors do not normally include the Authorization header, but these paths do not redact the key either | [file] `SurvAI_Expert/R/retrieve.R:235,260,264`. Header content: [inference] |
| Call counting | Per session token, in memory (`.sessions$calls[[token]]`). With a daily cap, the counts are also appended to a file in `dirname(tempdir())` | [file] `SurvAI_Expert/R/ui.R:157-181` |

**At work, is the key a server environment variable anyway? No, not by default.** `MODEL_PROFILES$work` names `key_env = "SURVAI_WORK_API_KEY"`, but that variable is read only:

- by the console and build scripts (`profile_key()`, `SurvAI_Expert/R/pipeline.R:47`), and
- by a session when `server_key = TRUE`.

The comment at `SurvAI_Expert/app.R:29` says so: "in the app the key pasted on Start here is used instead". The work launch guide makes each user pasting their own key the default. A server key is option two, and it needs a code change plus a password (`WORK_LAUNCH.md:139-144`; also `WORK_GUIDE.md:278-281`).

### 1.2 What changes if a landing page collects the key

- **Inside one Shiny app (options a and c):** almost nothing changes. Every module of the session shares `session$token`, so a key saved on the landing page is the key in force for all four tools. Today's model is kept: memory only, session only, redacted, model-list check. This is the only structure in which "the landing page collects the key" is both literally possible and safe.
- **Across separate content items (options b and d):** the key cannot follow the user. Each Connect content item is its own set of R processes, so each has its own `.app_keys` ([file] `llm.R:23` is process-local; [doc] [Connect process management](https://docs.posit.co/connect/admin/process-management/index.html)). See section 2.2.
- **For the contract:** the key box is part of the shared Start here (`START_HEADINGS[2]`, `template/R/shell.R:74`; `DESIGN.md:89-90`), and Start here is required in every tool (contract rule 3, `template/tests/contract.R:19`). A tool that drops its key box because "the landing page has it" breaks the contract.

---

## 2. Structure options

### 2.1 The four options

| | (a) One app: landing + four tools as modules/pages | (b) Five Shiny apps linked by URL | (c) One app that lazy-loads a tool on entry | (d) Static landing site + four Shiny apps |
|---|---|---|---|---|
| **Key** | Typed once on the landing page, kept in `.app_keys[[token]]`, seen by every tool. Safe | Cannot cross safely (2.2). Each tool asks for it, or uses a server key | As in (a) | The landing has no server and takes no key. Each tool asks for it, or uses a server key |
| **Intake answers** | In the session's `reactiveValues`: free text is fine and never leaves the server | Coded values in the query string only (`?goal=estimate&stage=collected`), read with `session$clientData$url_search`. No free text | As in (a) | As in (b). The landing's router runs as JavaScript in the page |
| **Memory per process** | ExpeRt loads the library at startup, about 540 MB per process (`SurvAI_Expert/app.R:233`; `WORK_GUIDE.md:103-104`). Every process pays it, even one that only runs EstimatoR | ExpeRt about 540 MB. The others are smaller (not measured). The landing is small, but it is one more R process | Pays the 540 MB only once a session has entered ExpeRt in that process. The memory then stays, because processes are reused and R rarely returns memory to the system ([inference]) | ExpeRt about 540 MB. The others are smaller. The landing uses no R process at all |
| **Connect units** | 1 | 5 | 1 | 1 static item + 4 Shiny items |
| **Runtime settings** | One setting for everything. Max connections per process = 1 is needed because a question blocks its process (`WORK_LAUNCH.md:146`). With that setting, N users need N processes of 540 MB or more | Set per tool, which is good: EstimatoR can be sized apart from ExpeRt | As in (a) | As in (b). The static item has no runtime |
| **Template contract** | **Breaks it.** Rule 2 requires three pages: Start here, the tool's own tab, Methodology (`contract.R:18`; `DESIGN.md:69-81`). Rule 4 forbids `page_navbar()` outside the shared files (`contract.R:20`). A new "suite shell" contract would be needed in the template, and it would affect every tool | Kept. Each tool keeps its three pages. The landing is "not a tool", like `chaRt/probe/` and `inteRn/` (`CLAUDE.md:20-21`) | Breaks it, as in (a) | Kept, as in (b). The landing is a website, not a template tool |
| **Access control** | One access list for everything. ExpeRt's private documents require a restricted list (`WORK_LAUNCH.md:21-22, 145`), so EstimatoR inherits that restriction, and respondent data shares a process with the library chat (`04_expert_and_estimator.md:24-27`) | Five lists to keep in step, but each matches the tool's own risk | As in (a) | Four lists plus one for the landing, which could be broad |
| **Failure modes** | One bad deploy takes down all four tools. A long EstimatoR or EvaluatR computation blocks its process. One call cap for everything. Smoke tests and references per tool no longer apply as written. The whole bundle is about 117 MB or more (`WORK_LAUNCH.md:130`) | Version skew between tools. Broken links when a content URL changes. The user may have to paste the key up to four times. The call cap is counted per app | As in (a), plus the first entry into ExpeRt waits for the library to load (about 2 s, `WORK_GUIDE.md:103`), and code is sourced into `globalenv()` while sessions are running, which risks name clashes (`CLAUDE.md:38-46`) | As in (b), but the landing cannot fail at run time. It cannot hold a model-driven chat, because that would need a server, or a key in the browser, which is not acceptable |

Two notes on the table:

- **What (c) does not fix.** Lazy loading saves memory only for processes that never serve ExpeRt. It still breaks the contract. It also adds the riskiest pattern: sourcing tool code into a running process.
- **A useful variant of (b).** The landing could itself be a template tool. Start here would hold its key box, the tool's own tab would be "Find your tool" (the Total Error Framework atlas and the router), and Methodology would stay as is. That meets the contract, but the key it collects still cannot reach the other apps, so the key box there would be pointless. Static (d) is better.

### 2.2 What can and cannot cross between separate Connect content items

| Channel | Crosses? | Safe for the key? | Why |
|---|---|---|---|
| **URL query string** | Yes | **Never** | URLs end up in Connect's and proxies' access logs, browser history and bookmarks, and in Referer headers ([inference]; standard web behaviour). Use it only for coded, non-secret routing values |
| **localStorage** | Yes, across every content item on the host | **No** | localStorage is scoped to the origin (scheme, host, port) and not to the path ([doc] [MDN localStorage](https://developer.mozilla.org/en-US/docs/Web/API/Window/localStorage)). Connect serves every content item from the same host, under `/content/<guid>/` ([inference]: standard Connect URL layout, not confirmed in a doc this session). So JavaScript in **any** content item on that Connect server, by any publisher, can read it. It also persists on disk in the browser profile |
| **sessionStorage** | Only within the same tab and origin | No | Same-origin exposure as localStorage, and it does not follow a link that opens a new tab ([inference]) |
| **Cookies set by JavaScript** | Yes | **No** | They cannot be HttpOnly when written by script, so any same-origin script can read them. With `path=/` they are also sent to every content item. Connect's own session cookies (`rsconnect`) are HttpOnly and hold no application secret ([doc] [Connect embedding and cross-origin](https://docs.posit.co/connect/admin/security/embedding-cors/index.html)) |
| **Connect environment variables (Vars)** | Per content item. Set by the publisher or admin. The same for every viewer | Yes, for a **server key** | This is exactly the `server_key` pattern (`WORK_LAUNCH.md:141-144`). It is one key for everyone, so every call is billed to it and counts against its cap. Each content item needs the variable set separately |
| **Connect authentication and `session$user` / `session$groups`** | Yes: every app sees the same identity | Not a secret channel | Connect reports the viewer's user name and groups to Shiny through a credentials header ([doc] [Connect advanced user/group topics](https://docs.posit.co/connect/admin/appendix/advanced-user-group/); [doc] [Shiny permissions article](https://shiny.posit.co/r/articles/share/permissions)). Useful for per-person call caps and logs. No tool reads it today ([run] grep: no `session$user`, `url_search`, `localStorage` or `document.cookie` anywhere in DrSvyR) |
| **Server-side shared storage (a file, pins, a database)** | Only if the content items share a disk path. Connect runs content as unprivileged users inside an "unshare" environment, so a shared `/tmp` is not guaranteed ([doc] [process management](https://docs.posit.co/connect/admin/process-management/index.html)) | No | It would store users' keys at rest. The token that retrieves the key would then travel in the URL and act as a bearer secret itself. pins is not installed ([run]) |
| **Shiny bookmarking** | No: bookmarks are per app | n/a | Not used by any tool |
| **Connect OAuth integrations** | Yes. Connect gives each content item a per-viewer token | **The right pattern, if the work endpoint supports OAuth** | An admin configures a custom OAuth 2.1 integration. The app gets the viewer's token through `connectapi::get_oauth_credentials()` ([doc] [Connect OAuth integrations](https://docs.posit.co/connect/user/oauth-integrations/index.html); [doc] [connectapi reference](https://pkgs.rstudio.com/connectapi/reference/get_oauth_credentials.html)). connectapi is **not installed** here ([run]). It is a new package, and the endpoint would have to support OAuth. Neither is known |

**Is passing a user-typed key between apps safe at all?** No. Every channel that crosses content items is one of three things: logged (the URL), readable by other publishers on the same host (browser storage and cookies), or a store of users' keys at rest (server-side files).

**The least-bad patterns, in order:**

1. **At work, use one key per content item, held by the server.** Put the key in Connect Vars with `server_key = TRUE`, turn on Connect authentication, keep the access list tight, and cap calls per person using `session$user`, not the session token. No user types a key, so the landing page has nothing to collect. This is already a documented option (`WORK_LAUNCH.md:141-144`). The open question is who pays and whose cap applies (README decision 1).
2. **Each tool asks for the key itself; the landing explains and routes.** This is the status quo. It costs the user one paste per tool per session, and nothing new has to be proven secure. **Yes, this is better** than any scheme that ferries the key.
3. **If typing the key once is a must, use one app (a)**, and accept a new contract and the memory and access consequences above.
4. Later, OAuth integrations, if the endpoint and the admin support them.

At home with the `haiku` profile the question goes away: that profile already runs on the server's key behind a password (`SurvAI_Expert/app.R:60-63, 83-84`). "At home I will use Haiku 5.5" and "the landing page collects the key" therefore pull in opposite directions. For the haiku profile there is no key to collect.

---

## 3. The intake interview and routing

### 3.1 What a chat intake costs

- **Calls.** One model call per user turn is the template's pattern ([inference] from the interview design, `DESIGN.md` section 18). A 3 to 5 turn intake plus a final classification therefore costs about **3 to 6 calls per user** ([inference]). That is small next to ExpeRt's agent mode, at up to 14 calls a question (`SurvAI_Expert/R/ui.R:186-188`; `WORK_LAUNCH.md:53-55`). It is not small if the 300-calls-per-4-hours cap (`WORK_GUIDE.md:91-93`) is shared by everyone on one key, and that is still unanswered (README decision 1).
- **Where it runs.** If the landing is static (option d), a chat intake is impossible without putting a key in the browser. So a chat intake forces the landing to be a Shiny app.
- **Repeated work.** Every template tool already interviews the user and fills its fields through the chat (`template/app.R:5-8`; `DESIGN.md` section 18). A chat router followed by the tool's own interview asks the user twice, unless the answers are handed over. They can be, safely, only as coded values in the URL (section 2.2). Even then a handed-over value can only be **offered** to the tool's interview. Contract rules 6, 7 and 14 forbid applying a value without the analyst's Approve (`contract.R:22-30`).

### 3.2 A deterministic router instead

Three or four clickable questions, answered in the landing's own JavaScript or in Shiny without a model:

1. **Where are you?** Planning or designing / writing or testing questions / data collected / estimates needed.
2. **Do you have a data file to analyse here?** Yes / No.
3. **What do you need?** Advice or an explanation / to review or write questionnaire items / to measure the quality of the data (bias, variance, nonresponse, measurement) / population estimates with a report.
4. Only for borderline answers: **Is it about one question wording, or about the whole survey?**

A decision table maps the answers to a tool. "Not sure" goes to ExpeRt, whose job is already to advise on a described situation (`CLAUDE.md:22`). ExpeRt can then link onward to the right tool.

| | Chat router | Deterministic router |
|---|---|---|
| Model calls | About 3 to 6 per user | 0 |
| Testable at home | Only with recorded replies, which say nothing about accuracy on new wordings. Paid tests at home are not allowed (memory: "SurvAI: no paid tests at home") | Completely: enumerate every path |
| Misrouting | Plausible on overlapping requests (examples below) | Only where the decision table is wrong. Fix the table |
| Explainability | "The model decided" | Every route is a rule a reviewer can read |

### 3.3 Where misrouting is likely

These are the boundary cases a test set must contain ([inference]):

- "Only 12% answered. Can I use the results?" goes to ExpeRt for advice, or to EvaluatR for nonresponse-bias indicators if a data file and frame variables exist.
- "Are my weights OK?" goes to EvaluatR (weight diagnostics) or to EstimatoR (it already checks the declared design, `04_expert_and_estimator.md:73-85`).
- "Is my question on income biased?" goes to QuestionR (wording review) or to EvaluatR (measurement bias, which needs validation data).
- "What sample size do I need?" goes to ExpeRt. EstimatoR version 0 has no sample-size feature (`04:69`).

### 3.4 How to test routing accuracy

- Write 120 to 200 labelled requests **before** building, spread across the four tools, with at least 30% boundary cases. Have a second person label 40 of them, to measure how much two people agree on the "right" tool. If people disagree, the target is ill-defined, not the router.
- Report a 4×4 confusion matrix, overall accuracy with a Wilson interval, and accuracy on the boundary cases alone. At n = 200 and 90% accuracy, the 95% interval is about 85% to 93%. At n = 100 it is about 83% to 94% ([inference], Wilson arithmetic, in the spirit of the sample-size table in `07_red_team_review.md:68-72`).
- Fix the pass mark first, for example at least 90% overall and at least 80% on boundary cases, with no request ever sent to EstimatoR without a data file.
- The deterministic router is tested free at home. A chat router is tested only at work on work models, in a window Kevin opens (WORK_GUIDE step 8b).

### 3.5 Is Haiku 5.5 adequate?

Evidence, from [file] `SurvAI_Expert/tests/model_compare.md:3-21`:

- On 24 gold ExpeRt questions, Haiku 5.5 was 96% correct in course words and 92% in plain words. Sonnet 5.5 was 92% and 100%. Cost was $0.0056 against $0.0849 a question.
- The file itself says differences under about 15 points may be chance (`:18`). The judge was Sonnet 5.5, which may favour answers like its own (`:19`).
- Not tested: the advice cases, the chat's short replies, and the default (non-agent) search (`:21`).
- Gemma 4 31B fell to 62% in plain words (`:10`).

What this means:

- **Routing** is a four-way classification. Haiku is very likely adequate ([inference]), but the deterministic router makes the question moot.
- **ExpeRt answers:** the evidence supports Haiku, within the limits above.
- **QuestionR** (item review and writing, measurement error), **EvaluatR** (interpreting quality indicators) and **EstimatoR** (interpreting estimates): **no evidence.** Haiku was never run on them. QuestionR's gold tests run on Sonnet 5.5 (`QuestionR/app.R:21`; `CLAUDE.md:19`).
- **Home and work are different model sets.** Work uses Gemma 4, Sonnet 5.5 and Opus 5 (`SurvAI_Expert/app.R:49`), and Haiku is not among them. A quality gate passed with Haiku at home is no evidence for work. Each gate must run per profile.
- **A policy conflict to resolve:** using Haiku at home means paid OpenRouter calls at home. Any Haiku evaluation contradicts the standing "no paid tests at home" rule. Kevin needs to rule on this.

---

## 4. A more modern look inside the constraints

### 4.1 What is installed

[run] R 4.6.1:

| Package | Version | Notes |
|---|---|---|
| shiny | 1.14.0 | |
| bslib | 0.12.0 | Exports `page_navbar`, `card`, `value_box`, `layout_columns`, `layout_column_wrap`, `navset_card_tab`, `accordion`, `tooltip`, `popover`, `toast` / `show_toast`, `input_dark_mode` (arguments `id`, `mode`), `toggle_dark_mode`, `bs_theme`, `font_face` (`family`, `src`, `weight`, `style`, `display`, ...), `font_google` (`local`, `cache`, ...), `font_link` |
| sass | 0.4.10 | |
| shinychat | 0.4.0 | Exports `chat_ui` (`messages`, `greeting`, `placeholder`, `icon_assistant`, `enable_cancel`, `footer`), `chat_append`, `chat_append_message`, `markdown_stream`, `chat_restore`, `chat_mod_ui` / `chat_mod_server`, `update_chat_user_input` |
| ellmer | 0.4.2 | |
| bsicons | not installed | |
| thematic | not installed | |
| fontawesome | 0.5.3 | |

### 4.2 What the current shell does

- **Theme:** "Cobalt Next Minimal", dark (`bg #0f1c23`), Bootstrap 5 with `preset = "shiny"` and **system fonts only, so nothing is fetched from the internet** ([file] `template/R/shell.R:11-23`).
- **No light/dark switch** ([file] `shell.R:4-5`).
- **Bar:** `page_navbar` with the three pages, a Source code button and the chat docked as a right sidebar (`shell.R:44-65`).
- **Figures:** PNGs drawn on the dark panel colour `#162934`, and redrawn on white for reports (`shell.R:170-209`).

### 4.3 The website's look, for inspiration

- Dark slate background `#1a2130`, coral accent `#f08a62`, a gradient, the Inter typeface, 1120 px content width, a sticky blurred top bar ([file] `D:\repos\klinares.github.io\assets\theme.scss:3-60`).
- **It loads Inter from Google Fonts** (`theme.scss:3`) and MathJax from jsdelivr ([run] grep). Both are CDN requests, which must not happen at work.
- The Total Error Framework atlas is plain JavaScript (`assets/methods.js`, about 70 KB) with tabs for TSE, TEF, BDTE, TED-On, TEM, Total Twitter Error, Silicon Samples and a crosswalk ([file] `methods.qmd:229-236`). That page could be reused almost as is on a static landing site.

### 4.4 Fonts and CDNs at work

- Assume outbound internet is blocked.
- `font_google()` defaults to `local = TRUE`, which **downloads the files when the app starts or the document renders** ([doc] [bslib font_face reference](https://search.r-project.org/CRAN/refmans/bslib/html/font_face.html)). On a server without internet, that fails or falls back.
- Use `bslib::font_face(family = "Inter", src = "url('fonts/Inter-Regular.ttf')")` with the files in `www/fonts/`. Shiny serves `www/` at the site root, so this needs no `addResourcePath()`, which rule 5 forbids (`CLAUDE.md:50-51`). bslib's own docs point to `addResourcePath()` for non-Google fonts. Under rule 5, a `www/` subfolder does the same job ([inference]).
- **There is a precedent:** chaRt already ships `Inter-Regular/SemiBold/Bold.ttf`, Source Serif 4 and Barlow Condensed in `chaRt/www/fonts/` ([run] find), and inlines them in its exported pages (`chaRt/R/ui.R:894, 3488-3508`). Inter is under the SIL Open Font License, which allows bundling ([inference]).
- For formulas, keep KaTeX, which is installed locally (katex 1.5.0, already in `SurvAI_Expert/app.R:184`). Do not use MathJax from a CDN.

### 4.5 What would have to change

| Change | Where | Does it break "engine files byte-identical"? |
|---|---|---|
| Palette and typeface in `app_theme()` (`bg`, `fg`, `primary`, `font_face`) | `template/R/shell.R:13-23`, then copied | No, **if** it is made in `template/` first and copied to every tool. Contract rule 1 compares md5 sums with the template (`contract.R:14-17, 115`). It does mean **every tool changes at once**: svysegment, QuestionR, chaRt and SurvAI_Expert. Each needs its smoke test re-run and a visual check |
| Bar styling, cards, spacing, hero headers | `template/www/drsvyr.css`, then copied | Same as above |
| Value boxes and richer layouts inside a tool | The tool's own tab and `www/<tool>.css`, scoped under `.app-tool-<tool>` | No. Rule 5 already allows this (`contract.R:21`) |
| Font files | `www/fonts/` in each tool | No, but it is a new asset per tool. Consider adding it to the contract's list of shared files |
| Plot colours (`APP_PLOT_*`) to match the new palette | `shell.R:179-185` | Shared, as above. It changes every tool's figures |
| A dark-mode switch (`input_dark_mode`) | shell | **Not recommended.** Figures are PNGs drawn for dark (`shell.R:172-174`), so in light mode they would keep dark backgrounds unless every plot re-renders on the mode input. That is a change in every tool's server ([inference]). The website itself is dark only |
| A landing-style "hero" page inside a tool | Not allowed. Start here is four fixed cards of at most 70 words (`shell.R:72-92`; `DESIGN.md:83-94`) | That is why the landing belongs outside the contract (option d) |

---

## 5. EstimatoR's exported HTML report

### 5.1 The routes

| Route | Needs | On work Connect | Verdict |
|---|---|---|---|
| `rmarkdown::render()` to `html_document(self_contained = TRUE)` | pandoc | Unknown. Connect normally supplies pandoc to R Markdown content through `RSTUDIO_PANDOC` ([doc] [rmarkdown pandoc source](https://rdrr.io/cran/rmarkdown/src/R/pandoc.R)). **Whether a Shiny process gets it is not documented.** [run] Here, `rmarkdown::pandoc_available()` is FALSE under `Rscript --no-init-file`: pandoc exists only inside Quarto's folder | Not the main route |
| `quarto::quarto_render()` or the quarto CLI | The Quarto CLI (which bundles pandoc), and the quarto R package for the R call | Quarto on Connect is optional, admin-installed and enabled by `Quarto.Enabled` ([doc] [Connect Quarto admin](https://docs.posit.co/connect/admin/quarto/index.html)). Nothing says a running Shiny process can call it. [run] Here: Quarto CLI 1.5.57 at `C:\Program Files\Quarto`, with pandoc in `bin/tools`; the quarto R package is **not installed** | Possible only after the chaRt probe proves it. chaRt planned this route and measured 3.7 s and about 4.8 MB with plotly (`chaRt/DESIGN.md:329-332`), but the probe has **never been published at work** (`chaRt/STATUS.md:81-83`) |
| `htmltools::save_html()` with everything inlined | htmltools only | Works anywhere R runs. It is what the shared `report.R` already does (`template/R/report.R:18`), as do SurvAI (`tool_survai.R:316`) and chaRt | **Recommended.** chaRt rejected `htmlwidgets::saveWidget(selfcontained = TRUE)` because it needs pandoc, and inlines widget JavaScript itself (`chaRt/R/ui.R:3067-3078`) |

### 5.2 Tables and figures

[run] sizes measured from the installed packages:

| Option | Installed here | Self-contained size | Accessibility | Already used in DrSvyR | Plausible on an approved list |
|---|---|---|---|---|---|
| **ggplot2 → inline SVG via svglite** | ggplot2 4.0.3, svglite 2.2.2 | Small (tens of KB per chart, [inference]). No JavaScript | Real text in the SVG. Can carry `role="img"`, `<title>` and `<desc>`. Prints crisply | ggplot2 everywhere. svglite optional in chaRt (`chaRt/R/ui.R:3072`) | ggplot2 yes. svglite likely: common Posit package, but [inference] |
| **ggplot2 → PNG as base64** | ragg 1.5.2 | Roughly 50 to 300 KB per chart at report resolution ([inference]) | Needs alt text. Blurs when zoomed | svysegment (`svysegment/R/results.R:1250`), template, chaRt | Yes. The suite already relies on it |
| **gt**, `as_raw_html(inline_css = TRUE)` | gt 1.3.0 | Small. HTML and CSS only, no JavaScript, no pandoc | Real `<table>` with headers. Good | **No tool uses it** | Likely: common Posit package, but [inference]. It is a new package and needs a ruling |
| reactable | 0.4.5 (+ reactR 0.6.1) | `reactable.js` is 156 KB, plus React | ARIA support. Needs JavaScript. Sorting and filtering | None | Uncertain |
| **ggiraph** | 0.9.7 | `girafe.js` is 120 KB, plus SVG | SVG with tooltips. Keyboard access limited | chaRt (`APP_PACKAGES`) | Fairly likely, since chaRt lists it, but chaRt is not deployed at work |
| plotly | 4.12.1 | `plotly-latest.min.js` is **3,492 KB** | Weak for screen readers | chaRt (2 references) | Uncertain |
| echarts4r | **not installed** | About 1 MB of echarts. Canvas-based | Weak: canvas | None | Unknown |
| DT | 0.34.0 | Package folder 5.6 MB | Moderate | None | Common |

### 5.3 Recommended stack

- **Shell:** `htmltools::save_html()`, in a tool-owned file such as `R/report_estimator.R`. SurvAI builds its own report this way already, so this follows precedent. Inline the CSS, and the Inter font as base64 as chaRt does.
- **Figures:** ggplot2 drawn to **inline SVG with svglite**, in a printable light theme.
- **Tables:** **gt**, with `as_raw_html(inline_css = TRUE)`.
- **Interaction:** ggiraph only for one or two charts where hover truly helps, with `girafe.js` inlined as chaRt does. Never with respondent-level points: chaRt's disclosure warning applies (`chaRt/R/ui.R:3086`).
- **Not used:** plotly, echarts4r and DT. They are too heavy, too inaccessible, or not installed.

### 5.4 Fallback with only packages the suite already uses

htmltools pages, ggplot2 figures embedded as PNG via `base64enc` or `jsonlite::base64_enc`, and tables built with `htmltools::tags$table` as `report_html()` does (`template/R/report.R:10-17`). This needs no new package.

[run] What the suite already uses, as `pkg::` calls and `APP_PACKAGES`:

| Tool | Packages |
|---|---|
| template | purrr, shiny, utils, bslib, rlang, ggplot2, shinychat, htmltools, ellmer, tibble, jsonlite, httr2, S7 |
| SurvAI_Expert | adds pdftools, stringr, digest, DBI and duckdb (build and tests only), later, xml2, curl, knitr, katex, promises, dplyr, commonmark, openssl |
| QuestionR | adds dplyr, later, promises, digest, stringr, askpass |
| chaRt | adds ggiraph, svglite, ragg, systemfonts, png, readr, readxl, zip, yaml, farver, colorspace, scales, MetBrewer, paletteer, plotly, quarto (probe only), knitr, V8, sass |
| svysegment | adds **survey**, haven, fs, readr, tidyr, matrixStats, janitor, clue, base64enc, viridis, MetBrewer, knitr |

**Not verified:** which of these are on the work approved list. Only SurvAI's work launch is documented, and even there it is unclear whether a deploy has happened. EstimatoR needs **survey** at run time. svysegment uses it, but its approval at work is unconfirmed (`04_expert_and_estimator.md:180`).

### 5.5 Report content rules, from the existing plan

- R computes every number. The model receives only result tables.
- Each number is tagged Computed, Cited or Unverified (`04:89-95`).
- `unknown_numbers()` (`template/R/llm.R:288-298`) must be tightened before it can gate the interpretation text. It reads "4,721" as two numbers (`04:133`).
- One model call per variable of interest, or one for all. Show the estimate of calls before the user presses Export.

---

## 6. Ways this expansion could be infeasible or indefensible, ranked

| # | Risk | Why it matters | Mitigation, or the test that settles it |
|---|---|---|---|
| 1 | **Carrying a typed key from the landing to the tools** | No safe channel exists between content items (2.2). A localStorage or cookie scheme exposes keys to every publisher on the Connect host | Do not build it. The landing explains and routes. Tools take the key themselves, or use a server key with Connect authentication. If a single key entry is required, use option (a) and a new contract |
| 2 | **The scope of the 300-calls-per-4-hours cap is unknown**, and the in-app count is per session token | Four apps count separately, and reloading the page starts a new token and a fresh count (`SurvAI_Expert/R/ui.R:179-181`). That is not a per-person cap. If the 300 is per key, a team shares it | Ask the endpoint's owner: per person or per key, and do embeddings count? Key the counter on `session$user` (Connect authentication). Show the calls before every multi-call step |
| 3 | **The approved package list at work** (survey, gt, svglite, ggiraph, lavaan, lme4, psych, mirt) | EvaluatR and EstimatoR rest on packages no deployed tool has proven at work | Publish one probe app at work that lists `installed.packages()` and tries a render, extending `chaRt/probe/app.R`. Decide the stack only after |
| 4 | **EvaluatR claims to measure measurement bias and variance from ordinary data** | This is not identified without a design for it: reinterviews, interpenetrated interviewer assignment, multi-trait multi-method or split-ballot experiments, validation records, or benchmarks. A tool that outputs "bias" from one cross-section is indefensible ([inference], standard TSE methodology) | A closed list of designs, each with the inputs it requires. Refuse when they are missing. Label outputs as **indicators** (R-indicators, interviewer ICC, reliability) unless a gold standard exists. Known-answer tests on simulated data with planted bias |
| 5 | **Model-written interpretations in the EstimatoR report** | Unsupported claims or numbers in a professional document carry the office's name | R writes every sentence that holds a number, from templates. The model writes connective prose only. A tightened `unknown_numbers()` gate. Hand-code 30 reports against a rubric fixed in advance. Wait for the work skill for population-inference reports |
| 6 | **Home models are not work models** | Haiku 5.5 at home versus Gemma 4, Sonnet 5.5 and Opus 5 at work (`SurvAI_Expert/app.R:49`). Gates passed at home do not transfer | Every gate runs per profile. Paid gates run at work. Rule on paid Haiku runs at home (3.5) |
| 7 | **Misrouting between overlapping tools** | ExpeRt, EvaluatR and EstimatoR overlap on nonresponse, weights and bias (3.3) | A deterministic router, a 120 to 200 case labelled set with an agreement check, a pass mark fixed first, and "not sure" going to ExpeRt |
| 8 | **One app's memory, blocking and mixed data** (if option a or c) | About 540 MB per process for everyone. Max connections = 1. Respondent data in the same process as the library chat | Choose (d) or (b). If (a) is kept, measure memory on Connect and set Max processes from it |
| 9 | **Restyling the shared shell changes every tool** | Byte identity forces svysegment, QuestionR and chaRt to change too | Bump the template version. Re-run every smoke test and take screenshots in Chromium and WebKit separately. Kevin approves a static mock-up first |
| 10 | **CDN assets blocked at work** | The website uses Google Fonts and MathJax from a CDN. `font_google()` downloads at run time | Bundle Inter in `www/fonts/` (copy chaRt's files) and use KaTeX locally. Test: open the app with the network disconnected and confirm no external request in the browser's network tab |
| 11 | **Quarto or pandoc missing on Connect** | Any rmarkdown or Quarto report route fails at download time | Use htmltools (5.3). The probe settles whether Quarto works |
| 12 | **Disclosure in the exported HTML** | The file leaves the server. Interactive widgets embed row values (`chaRt/R/ui.R:3086`). Suppression on counts alone does not stop differencing (`04:97`) | Aggregates only, cell suppression in R, no row-level widgets, and the office's disclosure rules before restricted data |
| 13 | **Different audiences on one access list** | ExpeRt holds private documents. EstimatoR and EvaluatR hold respondent data | Separate content items, each with its own list. Document who may see what |
| 14 | **Renaming and expanding QuestionR into SurvAI_QuestionR** | Breaks its Connect URL, its tests and its checksummed reflexes (`CLAUDE.md:19`). "Measurement error" beyond wording (mode, interviewer) is new scope without gold tests | New folder or new content; keep the old one until the new one passes. New gold cases for each added skill before switching it on |
| 15 | **Connect request and idle timeouts for long computations** | Unknown at work. Agent mode takes up to about 2 minutes (`WORK_LAUNCH.md:53-55`) | Ask the admin. Time the longest EstimatoR and EvaluatR job on Connect. Stage long work one button press at a time |
| 16 | **Hand-off between tools loses context** | Users re-enter their design or their question | Coded, non-secret URL parameters offered to the receiving tool's interview for Approve. Never free text, never a value applied silently |
| 17 | **A static landing deployed as "quarto" content** | rsconnect treats content with Quarto metadata as Quarto, which needs Quarto on the server ([doc] [rsconnect deployApp](https://search.r-project.org/CRAN/refmans/rsconnect/html/deployApp.html)) | Deploy the rendered folder as plain static HTML with explicit `appFiles` ([doc] [Connect static HTML](https://docs.posit.co/connect/user/publishing-cli-html/index.html)). Test once at work |
| 18 | **Framework content on the landing page cited loosely** | The component lists of the Total Error Framework and TED-On were fetched without page numbers (`README.md:57`). A methodologist audience will check | Cite each framework's article with page or figure numbers. Kevin reviews before publishing |
| 19 | **Accessibility of a dark, gradient-heavy landing and report** | Contrast and keyboard use | Check contrast ratios on every text colour, test keyboard-only, give every SVG a title and description. The report is light by design |
| 20 | **Version skew among five deployments** | Tools copy shared files. One may lag | A suite version stamp shown on each tool's Methodology page, and a release checklist that redeploys all four |

---

## 7. What I could not verify

- Whether work Connect serves content from one origin. That is standard, but I found no doc page that states it for localStorage.
- Whether Quarto or pandoc is reachable from a running Shiny process on work Connect.
- Connect's websocket, read and idle timeouts at work (the process-management page does not list read or connection timeouts).
- Whether the work endpoint supports OAuth.
- The approved package list.
- Memory per process for any tool other than SurvAI on Windows.
- Whether the 300-call cap is per person or per key.
- Whether any DrSvyR tool is deployed at work today.
- Haiku 5.5's performance on QuestionR, EvaluatR or EstimatoR tasks.
- Whether httr2 errors on the retrieval path could ever contain the key.
- The sizes of ggplot2 SVG and PNG figures in a real report (estimated, not measured).
