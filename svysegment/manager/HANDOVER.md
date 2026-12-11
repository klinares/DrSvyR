# svysegment hand-over

For Kevin. The branch is `template-engine` and has not been pushed. Updated at Phase T2
(2026-12-10), when svysegment moved onto the template's shared files; section 1's last
items say what that changed.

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
11. **Phase T2: the template's shared files.** The page is the shared shell (Start here, the
    Segments tab, Methodology), and every decision is a field (`R/fields_svysegment.R`):
    the file, the survey details, the design, the battery, the counts to fit, the count, the
    items kept, the names, and on card 4 the variable, the hypothesis and the recode. A value
    that changes an estimate waits for your **Confirm** on its card. Every slot the
    computing code reads is written in one place, `R/apply_svysegment.R`, from the applied
    fields.
12. **The chat is the shared interviewer** (`R/chat.R`), drawn by shinychat on every card. It
    asks for what the work needs and can fill a field, but never presses Confirm. It sets a
    design only once you have said how respondents were chosen (quota or not), and the
    design card states the quota part on its own line beside Confirm.
13. **The report** is built by the shared `report_html()` (`R/report.R`): one page with the
    same sections the tabs had, then the decision log (who set each value, whether you
    confirmed it, and whether a result had been shown by then), then the limits from the
    Methodology page. The tabs are gone; the tables, the estimator toggle and the CSV
    downloads work as before.

## 2. Packages

```r
install.packages(c(
  "shiny", "bslib", "survey", "haven", "ggplot2", "purrr", "stringr",
  "tibble", "tidyr", "dplyr", "base64enc", "clue", "digest", "ellmer", "fs",
  "janitor", "jsonlite", "knitr", "matrixStats", "MetBrewer", "readr",
  "rlang", "S7", "shinychat", "viridis"))
```

- **Removed:** `yaml`.
- **Added at T2:** `shinychat`, which draws the chat (0.4.0 here). Check that the work
  mirror's version has `chat_ui()` and `chat_append_message()`.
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
- **The key:** either each analyst pastes one on Start here, or set the variable named in
  `APP_LLM$key_var` as an environment variable on the content.

## 4. What to set at work

| Setting | Where | What |
|---|---|---|
| Endpoint | `R/llm.R`, `APP_LLM$base_url` | The work server's base URL, ending where Anthropic's does (before `/messages`) |
| Format | `APP_LLM$format` | `"anthropic"` if the server speaks the Messages API, `"openai"` if it is OpenAI-compatible |
| Model id | `APP_LLM$model` | Exactly as the server names Sonnet 5.5; a wrong id fails every call |
| Key variable | `APP_LLM$key_var` | The environment variable holding the key, if it is set on the server |
| Cache | `APP_LLM$cache` | `"none"` if the server rejects prompt-caching instructions |
| Marking | `app.R`, `APP_CLASSIFICATION` | The banner on every screen and in the report |
| Logo | `app.R`, `APP_LOGO`, `APP_OFFICE`; the file in `www/logo/` | Optional |

`R/llm.R` is a shared file: change it in `template/` and copy it to every tool, or the
contract test fails. Claude Sonnet 5.5 (`claude-sonnet-5-5`) is the only model; the earlier
`WISE_LLM` settings and the `SVYSEGMENT_LLM` variable are gone.

What the models know and may say is in markdown, edited as documents:
`www/reflexes/interviewer.md` (shared: the chat's manner), `www/reflexes/svysegment.md`
(the subject, read by the chat and by every request that writes for the report),
`www/reflexes/svysegment_chat.md` (how the chat proposes and sets; the chat only) and
`www/reporting_style.md` (how the report's writing sounds; the writing requests only).

## 5. What was tested, and what was not

**Tested:** `Rscript --no-init-file tests/smoke.R` from inside `svysegment/`, with no model
calls. It checks:

- **The references:** both saved references are reproduced, so the estimates are the same
  as before Phase 1.
- **The design checks:** the three design kinds and their checks.
- **The recode rules:** each of the six rules, exclusion, and the Not stated exemption.
- **The search key and the card lock.**
- **The fields:** each card's decision set, refused, held until Confirm and applied, and
  compared with what the cards computed before (T2a and T2b checks).
- **The contract test:** the nine rules the template sets every tool (shared files
  unchanged, pages, fields and Confirm, the chat).
- **The chat:**
  - its facts on every card;
  - its reply checks, with the model stubbed: a refused value sent back once, the analyst's
    own words on the hypothesis, no respondent row or standard error in what it is given;
  - every message escaped before shinychat draws it.
- **The report's sections and the quota wording.**
- **Start here.**

**Not tested:**

- **The work endpoint and the work server:** no call has been made to either.
- **The model.** Claude Sonnet 5.5 (`claude-sonnet-5-5`) is the only model; `SVYSEGMENT_LLM`
  may be unset, `work` or `sonnet`, and all three mean the same settings. The chat was run
  against it twice on 2026-12-09 (`manager/phase4d_report.md` and
  `manager/live_run2_report.md` have every reply): in the first run one reply was cut off at
  the 1,500-token ceiling; in the second, at 4,000, none was. The shared chat was run
  against it on 2026-12-10 (`template/manager/phaseT2b_report.md` and `phaseT2c_report.md`
  have every reply). `tests/live_chat.R` is the chat's live check; `tests/llm_check.R` has
  not been run since T2. Neither has been run through the work endpoint. Before use, run
  them and read every reply.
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

The app has three pages across the top: Start here, Segments and Methodology. The chat is
docked on the right. Every card's control can be used by hand; the chat can fill the same
fields.

1. Start here: paste a key in the key box; its status line should say the model is available.
2. Segments, the survey card: choose the demonstration survey and press *Use this value*.
3. The design card: choose "Strata and sampling units are in the file" with idnum,
   estratopri, upm and wt, leave the quota box unticked, and propose it. R's checks appear
   beside *Confirm*, with the line "Quota or opt-in selection: no. Intervals will be called
   design-based." Press *Confirm*.
4. The battery card: choose pol1, anestg, soct2, idio2, sd2new2 and sd5new2, propose and
   *Confirm*. The configuration is written.
5. Card 1: leave 2 to 10 and press *Fit*. Ask the chat "Which count would you use?"; the
   reply should begin "My assessment" and leave the choice to you.
6. Choose 3, press *Use this count*, then *Confirm*.
7. Card 2: press *Keep these items*, then *Confirm*.
8. Card 3: press *Draft the names*, or ask the chat to draft one and *Accept* the draft;
   then *Accept the names*. Respondents are scored.
9. Card 4: choose estratosec, write a hypothesis and press *Add*.
10. **A refused recode:** tick "The values are in order", type "Mixed" in the first and
    third boxes and "Middle" in the second, and press *Check and propose this recode*.
    Rule 3 refuses it.
11. **An exclusion:** put the values back, exclude Pequeña, check and propose, then
    *Confirm*. The domain joins the list and the form empties for the next one.
12. Add etid with a hypothesis and press *Suggest groupings*; check and *Confirm*, or write
    the groups yourself.
13. Ask the chat, in your own words, to propose the design again without saying anything
    about quota. It should ask whether respondents were chosen by quota, and set nothing.
14. Press *Download report*. The review window lists the drafted paragraphs. Edit one, tick
    *Reviewed* on it, and press *Save and check*; then download and open the file. Check:
    - the hypotheses;
    - "How the groups were compared", with the variables examined, the excluded value and
      its count, and "proposed by the model";
    - "[Drafted by AI, not reviewed.]" on every paragraph you did not tick;
    - the decision log at the end, and the limits under it.

### B. Interviewer design with the quota box

1. Reload the page and choose the demonstration survey.
2. The design card: choose "Phone survey with an interviewer ID", with upm as the
   interviewer (a stand-in), idnum and wt. Tick the quota box and propose. The line beside
   *Confirm* reads "Quota or opt-in selection: yes. Intervals will be called model-based."
   The checks list the interviewers and their workload. *Confirm*.
3. The battery as in A. The strip says "delete-one-interviewer jackknife, …, model-based".
4. Card 1: *Fit* on 2 to 4 to save time, then use and confirm 3.
5. **Card 2, the one removal:** untick sd5new2, give a reason, press *Refit without the
   unticked items* and *Confirm*. The battery card says it was set by R because the items
   kept changed on card 2; card 1 says it was cleared.
6. Fit and use 3 again on card 1, then keep the items on card 2.
7. Card 3: name the segments and accept them.
8. Card 4: add estratosec with a hypothesis, check and confirm it.
9. Open the evidence under card 4: the help texts and the table say "model-based".
10. Ask the chat "Why can a difference be tested on another estimator?". The reply should
    say "model-based" and never "margin of error".
11. *Download report*, leave everything unticked, and download. Check:
    - the interviewer workload table;
    - "Changes to the battery", with sd5new2 and your reason;
    - the toggle reading "Model-based";
    - the note that the data keep the name Design-based;
    - every drafted paragraph marked;
    - in the decision log, the battery set by R.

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
- **The chat remembers the last three exchanges and the fields**, and sees only the open
  card's facts.
- **The quota check is crude:** the chat may set a design once you have typed "quota",
  "opt-in", "volunteer" or "probability" anywhere in the chat, whatever you said with it.
- **The full search blocks its R process** for minutes; see the Connect settings.
