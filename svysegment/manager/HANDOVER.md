# svysegment hand-over

For Kevin. The branch is `phone-workspace` and has not been pushed.

## 1. What changed since the app you knew

1. **Phone surveys.** Design asks how the sample was drawn:
   - strata and sampling units in the file;
   - a phone survey with an interviewer ID;
   - only a weight.

   A box marks a quota or opt-in sample. The intervals, and every word about them, follow
   that choice.
2. **One Workspace page** replaces the six tabs from the search to the domains. It has a
   status strip and four cards (how many segments, items, names, compare groups), each
   locked until the one before is decided. A change on an earlier card clears the later
   ones and says why.
3. **Intervals for the chosen count only.** Card 1 compares the counts on point estimates;
   the replicate intervals are computed once you press Use.
4. **Domains are added on card 4**, after the model is frozen, each with a hypothesis
   written first. Recodes are checked by six rules before Apply.
   - **Excluding a category is an explicit choice.** The excluded respondents stay in the
     design, carried as missing.
   - **"Not stated"** is shown with its count but not tested.
5. **A chat** sits beside the cards. It explains, points to a card and row, and drafts
   names, readings and recodes for you to accept. It cannot press any button. Every
   number in it is checked against the facts R gave it.
6. **The automatic readings are gone**: the read-back of the plan, the search reading and
   the diagnostics reading. The naming draft, the recode suggestion, the domain reading
   and the report summary stay.
7. **One download.** The report is the only file that leaves. Download first opens a
   review of every drafted paragraph, and unreviewed ones are marked in the report.
8. **The report also states:**
   - each domain's hypothesis and recode;
   - how many variables were examined;
   - any items dropped, with the reason;
   - for phone designs, the interviewer workload.
9. **Under a quota**, the intervals are called "model-based" everywhere a reader sees them.
   The data and the CSV keep the internal name "Design-based".
10. **Removed:** the scored respondent file, the data dictionary (data-dict.yaml), and the
    `yaml` package.

## 2. Packages

```r
install.packages(c(
  "shiny", "bslib", "survey", "haven", "ggplot2", "purrr", "stringr",
  "tibble", "tidyr", "dplyr", "base64enc", "clue", "digest", "ellmer", "fs",
  "janitor", "jsonlite", "knitr", "matrixStats", "MetBrewer", "readr",
  "rlang", "viridis"))
```

- **Removed:** `yaml`.
- **Not added:** `shinychat`; the chat is plain Shiny.
- **`ellmer` brings `httr2` and `S7`**, which the app calls directly. Versions here:
  ellmer 0.4.2, shiny 1.14.0, bslib 0.12.0, R 4.6.1.

## 3. Connect settings

- **Max connections per process = 1.** The model search blocks its R process for
  minutes; with one connection per process it holds up only the analyst who started it.
- **Max processes:** as many as the server's memory allows. Each process holds one survey,
  its replicate design and the fitted models.
- **Timeouts:** make sure the connection timeouts are longer than your longest search.
  - On the demo the full search takes about 2 to 2.5 minutes on this laptop. For a few
    hours on 2026-12-09 the same code took 7 minutes, because the machine had slowed.
  - Time it once on the server.
- **The key:** set the key variable named in `WISE_LLM_WORK$key_var` as an environment
  variable on the content, if `key_source = "server"`.

## 4. What to set at work

| Setting | Where | What |
|---|---|---|
| Endpoint | `R/llm.R`, `WISE_LLM_WORK$base_url` | The work server's base URL, ending where Anthropic's does (before `/messages`) |
| Format | `WISE_LLM_WORK$format` | `"anthropic"` if the server speaks the Messages API, `"openai"` if it is OpenAI-compatible |
| Model ids | `WISE_LLM_WORK$pm`, `$worker` | Exactly as the server names them; a wrong id fails every call with "model not found" |
| Key variable | `WISE_LLM_WORK$key_var` | The environment variable holding the key |
| Key source | `WISE_LLM_WORK$key_source` | `"server"` (one key on the server) or `"analyst"` (each analyst pastes their own on Start here) |
| Cache | `WISE_LLM_WORK$cache` | `"none"` if the server rejects prompt-caching instructions |
| Marking | `app.R`, `APP_CLASSIFICATION` | The banner on every screen and in the report |
| Key help | `R/llm.R`, `KEY_INSTRUCTIONS` | Four TODO lines shown beside the key box: where to get a key, how, which models, who pays |
| Logo | `app.R`, `APP_LOGO`, `APP_OFFICE`; the file in `www/logo/` | Optional |

Leave `SVYSEGMENT_LLM` unset at work. `test` points the app at OpenRouter; `sonnet` keeps
the work settings and uses Claude Sonnet 5.5 (`claude-sonnet-5-5`).

## 5. What was tested, and what was not

**Tested:** `Rscript --no-init-file tests/smoke.R` from inside `svysegment/`, with no model
calls. It checks:

- **The references:** both saved references are reproduced, so the estimates are the same
  as before Phase 1.
- **The design checks:** the three design kinds and their checks.
- **The recode rules:** each of the six rules, exclusion, and the Not stated exemption.
- **The search key and the card lock.**
- **The chat:**
  - its facts on every card;
  - its reply checks;
  - a full Workspace drive with the model stubbed: a message on each card, a drafted name
    accepted, and a recode proposal taken through Apply.
- **The report's sections and the quota wording.**
- **Start here.**

**Not tested:**

- **The work endpoint and the work server:** no call has been made to either.
- **The model.** Claude Sonnet 5.5 (`claude-sonnet-5-5`) is the only model; `SVYSEGMENT_LLM`
  may be unset, `work` or `sonnet`, and all three mean the same settings. The chat was run
  against it twice on 2026-12-09 (`manager/phase4d_report.md` and
  `manager/live_run2_report.md` have every reply): in the first run one reply was cut off at
  the 1,500-token ceiling; in the second, at 4,000, none was. On 2026-12-10
  `tests/llm_check.R` ran again (11 calls, every check passed first time). It has not been
  run through the work endpoint. Before use, run `Rscript --no-init-file tests/llm_check.R`
  (up to 15 calls) and read every reply.
- **A real phone file:** the interviewer design was tested with the demo's sampling units
  standing in for interviewer IDs.
- **The wording of chat replies** beyond the replies read in those runs. The sentence asking
  for drafted names in English (Phase 4g) has not been seen by a model.
- **The page in a browser:** on 2026-12-10 design A below was driven in a browser with
  Sonnet 5.5: Setup, all four cards, the chat docked on the right, and the review window of
  *Download report*. The report file itself was not downloaded, and design B has not been
  driven in a browser.

## 6. Click-through on the demo (needs a key for the chat steps)

### A. Documented design

The app has four pages across the top: Start here, Setup (its steps 1 to 4 are pills),
Workspace and Methodology. The chat is docked on the right.

1. Start here: paste a key in the key box; its status line should say the model is available.
2. Setup, 1. Project: press *Use the demonstration survey*.
3. 2. Design: keep "Strata and sampling units are in the file" with idnum, estratopri, upm
   and wt. Press *Check design*.
4. 3. Items: choose pol1, anestg, soct2, idio2, sd2new2 and sd5new2. Press *Summarise*, then
   *Use this battery and continue*.
5. 4. Review: press *Approve and write the configuration*. You land on the Workspace.
6. Card 1: leave 2 to 10 and press *Fit*.
7. In the chat on the right, press the suggestion "Which count should I use?". The reply should leave
   the choice to you. The strip's model calls go up by one.
8. Type 3 and press *Use*.
9. Card 2: ask the chat "Where are the ranks?". It may open card 2 and mark a row.
10. Press *Keep these items*.
11. Card 3: press "Draft a name for the first segment." in the chat, then *Accept* on the
    draft. The first name box fills.
12. Name the others and press *Accept the names*.
13. Card 4: choose estratosec, write a hypothesis and press *Add*.
14. **A refused recode:** tick "The values are in order", type "Mixed" in the first and
    third boxes and "Middle" in the second, and press *Check the recode*. Rule 3 refuses it.
15. **An exclusion:** put the names back, tick "Exclude from this comparison" on Pequeña,
    and press *Check the recode*. The table shows "(excluded)". Press *Apply*.
16. Add etid with a hypothesis and ask the chat "Propose a grouping of these values." The
    boxes fill; if the chat says it cannot, write the groups yourself. Press *Check the
    recode*, then *Apply*.
17. Add q2 with a hypothesis, enter cut points `-Inf, 29, 44, 59, Inf` and bands
    `16-29, 30-44, 45-59, 60+`, then *Check the recode*, *Apply*, and *Remove* on its row.
18. Open estratosec's row and ask the chat "What does this comparison show?".
19. Press *Download report*. The review window lists the drafted paragraphs. Edit one, tick
    *Reviewed* on it, and press *Save and check*.
20. Press *Download report* in the window and open the file. Check:
    - the hypotheses;
    - "How the groups were compared", with 3 variables examined, the excluded value and its
      count, and "proposed by the model";
    - "[Drafted by AI, not reviewed.]" on every paragraph you did not tick.

### B. Interviewer design with the quota box

1. Reload the page and press *Use the demonstration survey*.
2. Setup, 2. Design: choose "Phone survey with an interviewer ID". Set Interviewer to upm (a
   stand-in), Respondent id to idnum and Weight to wt.
3. Tick "Respondents were selected by quota, not at random", and press *Check design*. The
   checks list the interviewers and their workload.
4. Items and Review as in A, steps 4–5. The strip says "delete-one-interviewer jackknife, …,
   model-based".
5. Card 1: *Fit* on 2 to 4 to save time, then *Use* 3.
6. **Card 2, the one removal:** untick sd5new2, give a reason and press *Refit*.
7. Fit and Use 3 again on card 1, then *Keep these items* on card 2.
8. Card 3: name the segments and accept them.
9. Card 4: add estratosec with a hypothesis, check and apply it.
10. Open the evidence under card 4: the help texts and the table say "model-based".
11. Ask the chat "Why can a difference be tested on another estimator?". The reply should
    say "model-based" and never "margin of error".
12. *Download report*, leave everything unticked, and download. Check:
    - the interviewer workload table;
    - "Changes to the battery", with sd5new2 and your reason;
    - the toggle reading "Model-based";
    - the note that the data keep the name Design-based;
    - every drafted paragraph marked.

## 7. Known limits

- **Weighting adjustments are treated as fixed.** The replicates reuse the final weights;
  they do not redo raking or nonresponse adjustment, so the intervals leave out the
  variance those adjustments add.
- **Interviewer clustering is not sample clustering.** On a phone survey the
  delete-one-interviewer jackknife reflects how answers cluster by interviewer and the
  weights. It does not reflect a sampling design the file does not record.
- **Weight-only files** get random groups, which reflect the weights' variability and
  nothing about clustering.
- **Quota and opt-in samples** get model-based intervals: they hold only if the weights
  remove the selection.
- **Tests are not adjusted across the variables examined.** Pairs within a variable are
  Holm-adjusted. The report states how many variables were examined so a reader can judge.
- **The number check catches a figure that R never computed.** It cannot catch a true
  figure used in a wrong sentence, so the analyst must read what the chat says beside the
  card it is about, and the review step is there for the report's drafted paragraphs.
- **The chat has no memory beyond the last exchange**, and sees only the open card's facts.
- **The full search blocks its R process** for minutes; see the Connect settings.
