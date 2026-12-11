# Phase T2, Part C: report

2026-12-10. Branch `template-engine`, not pushed. Template commits, each with its smoke test passing:
- `41b15b6`: an applied value set again changes nothing; R as a setter; chat errors end in a message; `.ws-msg` removed. Commits `answers_T2b.md` unedited.
- `922695a`: a field's `chat_check`.
- `cdb7a4c`: contract rule 6 proposes a field with a `chat_check` as the analyst.

The svysegment commit and this report follow. `R/engine.R` is untouched. No estimate changed: both references reproduce (Tests below). Live calls: 2 of the 4 allowed, both to show `every_part_is_stated`. Part T3 has not been started.

## Not done, or done differently

1. **The root `CLAUDE.md` row for svysegment is not updated.** DESIGN section 11.6 says the root `CLAUDE.md` rows are written only on Kevin's own word, and this request came from the manager session, not from Kevin. The row is out of date in two places:
   - "13 files … ui_shell" should list the files below;
   - "svysegment, QuestionR and SurvAI_Expert still use the earlier `ui_shell.R`" is no longer true of svysegment.

   Proposed text for the `svysegment/R/` row, for Kevin to apply or reword:

   > `svysegment/R/` | 19 files of function definitions only, plus the empty `_disable_autoload.R`. Shared, the template's bytes: chat, fields, llm, report, shell. Its own: ai_reflexes, apply_svysegment, core, data, engine, fields_svysegment, llm_svysegment, model, plots, report_bundle, results, ui_data, ui_help, ui_workspace. Sourced flat, alphabetically, by `app.R`

   In the template row, "svysegment, QuestionR and SurvAI_Expert still use the earlier `ui_shell.R`" would become "QuestionR and SurvAI_Expert still use …".
2. **The report is one page, not tabs.** `report_html()` draws a title, then each section as a heading and body, then the decision log and the limits. So today's nine tabs are now nine sections, in the same order and with the same content. The tables are still filled in the browser from the payload, and the estimator toggle and the CSV buttons work as before. The tab bar and its script are removed (`REPORT_TABS` became `REPORT_SECTIONS`; `tab_section()` is gone).
   - Two sections are retitled. "Domains" is now "Domain estimates", the heading that tab already had. "Decisions" is now "Decisions, with the evidence on screen", so it is not confused with the decision log `report_html()` adds after it.
   - The report's styles and the file-and-date line moved into the Summary section's body. The payload and `REPORT_JS` sit at the end of the last section, after every table they fill.
   - The page is 860 pixels wide, `report_html()`'s width; it was 1,080. Wide tables scroll inside their box as before.
3. **`every_part_is_stated` is in `svysegment_chat.md`, not `svysegment.md`.** The manager's file asked for `svysegment.md`, but ruling 2 keeps chat-only reflexes out of the writing calls, and this one is about setting fields. The chat reads both files, so it gets the reflex either way. The wording is exactly as given.
4. **The quota check needed a shared change.** A field's `check` is not told who set the value, so a check that applies only to the chat could not be written in the tool. Two changes to the shared files:
   - `fields.R` gains an optional part, `chat_check(value, state)`. It runs after the field's check and only when `by = "chat"`. The template's smoke test shows it refusing the chat and not the analyst.
   - Contract rule 6 used to propose every gated field as the chat. On a fresh state the quota check would refuse that, and the rule would fail. It now proposes a field that has a `chat_check` as the analyst. The gate it drives is the same either way.
5. **"Setting a value identical to the applied one does nothing"** compares the values themselves, and also as `format_value()` writes them, so `"3"` and `3`, or a map's list and its vector, count as the same. It applies only to a confirmed field that is not stale. A value re-proposed while a different one awaits Confirm is set as before.
6. **The `.ws-msg` rules are removed from the shared stylesheet,** and so is the old chat's `.ws-chat` button rule, which nothing draws either. svysegment's chat drafts on cards 3 and 4 used `.ws-msg`, so they now use svysegment's own class `.seg-draft` in a new `www/svysegment.css`, scoped to its tab (contract rule 5).
7. **No live call shows the R check refusing a design.** In the live run the model asked about quota first, as the reflex says, so R never had to refuse. The smoke test shows the refusal (T2a-2).

## Shared files changed (in `template/` first; template smoke test: 101 checks, all pass)

| File | Change | Ruling |
|---|---|---|
| `R/fields.R` | `field_set()`: a value identical to the applied one returns `character(0)` with the note `ALREADY_APPLIED` ("That is already applied."); nothing is written, withdrawn or logged. The hand-filling module shows the note. | 3 |
| `R/fields.R` | `field_set(..., by = "R", why)` and `field_confirm(..., by = "R", why)`. The slot keeps `why`; the log's event reads "…; set by R: why" and "confirmed; set by R: why". The card's who-line, via the new `field_setter()`, reads "(set by R: why)". | 4 |
| `R/fields.R` | The optional part `chat_check`, run only on a value the chat sets; `fields_problems()` names one that is not a function. | quota |
| `R/chat.R` | A `set` whose value is already applied gets the note "That is already applied. Nothing was changed." | 3 |
| `R/chat.R` | The message handler's work is in `answer()`, called inside `tryCatch()`. Any error ends in one message: `CHAT_R_ERROR`, "Something went wrong in R, so nothing was changed: ", then the error's first line, escaped like every message. | 5 |
| `www/drsvyr.css` | `.ws-msg` (three rules) and `.ws-chat .btn-outline-*` removed. | 7 |
| `tests/contract.R` | Rule 6 proposes a field with a `chat_check` as the analyst. | quota |
| `tests/smoke.R` (template) | Checks for each of the above. The "After results" check now sets a refused value: setting `wt` again would now log nothing. | |

svysegment's copies of `R/fields.R`, `R/chat.R`, `www/drsvyr.css` and `tests/contract.R` are the template's bytes (`cmp`).

## svysegment

- **`every_part_is_stated`**, word for word as given, in `www/reflexes/svysegment_chat.md`.
- **The R check behind it** is `check_design_chat()` in `R/fields_svysegment.R`, the design field's `chat_check`. It refuses a design the chat sets unless the analyst has typed "quota", "opt-in", "volunteer" or "probability", in any case, in the chat this session. The reason is "The analyst has not said whether respondents were chosen by quota. Ask them." The comment says the check is crude. By hand it does not apply.
- **The quota part beside Confirm.** The design card's evidence opens with its own line: "**Quota or opt-in selection: no.** Intervals will be called design-based." Under a quota it reads "yes" and "model-based". It shows on a proposal and on a confirmed design.
- **Ruling 2.** The chat-only reflexes are now in `www/reflexes/svysegment_chat.md`: `rankings_stay_rankings`, `decisions_are_asked_for`, `proposing_clears`, `the_search_is_pressed`, `recode_as_listed`, `draft_targets` and `every_part_is_stated`. `R/ai_reflexes.R` reads `svysegment.md` only.
  - **Confirmed:** I built the writing prompt from Phase 4g's files (`d481ee8`: `R/ai_reflexes.R` and `www/ai_reflexes.md`) and from today's. With "REFLEXES v1.3" replaced by "REFLEXES" and "its 95 percent" by "its ninety-five percent", the two are identical.
  - Getting there needed one more change. `www/reporting_style.md` now holds Phase 4g's Reporting style section byte for byte. Its explanation moved into an HTML comment, which is not sent; before, its first paragraph was sent.
- **Ruling 4.** A refit's battery is set and confirmed with `by = "R"` and the reason "the items kept changed on card 2" (`R/apply_svysegment.R`). Smoke T2b-2 checks the slot and the log.
- **Rulings 1, 6 and 8:** nothing to do.

## Part C: the report and the count

- **The report** (`build_report_html()`, `R/report_bundle.R`) is drawn by `report_html()`. It has today's content as sections (item 2 above), then the decision log with "After results", then the Methodology limits.
- **The limits** are the two paragraphs Methodology shows: what the tool does not address, and what was not tested. They are now constants in `R/ui_help.R`, `SEG_NOT_ADDRESSED` and `SEG_NOT_TESTED`, and `METHOD_LIMITS` holds both. `method_page()` uses the constants, so the Methodology page is unchanged.
- **`svysegment/manager/HANDOVER.md`** is updated for T2:
  - the branch;
  - three new items in "What changed": fields and Confirm, the shared chat, the report through `report_html()`;
  - the package line, with shinychat;
  - the work settings, now `APP_LLM` in the shared `R/llm.R`, with the four reflex files;
  - what was tested;
  - both click-throughs, rewritten for the cards and their buttons, including the quota line and a refit set by R;
  - two limits.

  `SVYSEGMENT_LLM` and `WISE_LLM_WORK` are gone from it.

**Lines of `app.R` plus `R/*.R`:**

| | Lines |
|---|---|
| Phase 4g (`d481ee8`) | 8,324 |
| Now, in all | 8,986 |
| shared (`R/chat.R`, `R/fields.R`, `R/llm.R`, `R/report.R`, `R/shell.R`) | 1,088 |
| own (`app.R` and the other fifteen files of `R/`, `_disable_autoload.R` included) | 7,898 |

The own code is 426 lines shorter than Phase 4g's whole. The largest own files are `results.R` (1,345), `data.R` (1,047), `ui_workspace.R` (966), `model.R` (714) and `engine.R` (705, untouched).

## Live run (2 calls; every reply word for word)

Run with the key from the environment, never printed. The script is the scratch file `live_quota.R` (not committed), and it is `tests/live_chat.R`'s harness. The file and the survey details were set by hand; the open card is the design card.

- Analyst: "The documentation says the strata are estratopri, the PSUs are upm, the weight is wt and the respondent id is idnum. Please propose that design."
  - Call 1: `{"type": "ask", "text": "Thanks, I have the documented strata (estratopri), sampling units (upm), weight (wt) and respondent id (idnum). Before I propose the design, one part is missing: was any respondent chosen by quota, or did respondents volunteer to take part, or were they all selected by the documented sampling?", "field": "design"}`
  - The design field stayed empty. This is the message that, in Part B's calls 2 and 3, got quota "no" filled in.
- Analyst: "It was a probability sample, no quota. Please propose the design now."
  - Call 2: `{"type": "set", "text": "You said the design is documented, with no quota, so I propose strata estratopri, sampling units upm, weight wt and id idnum. It is not applied until you press Confirm on its card, where R's own checks appear beside it. Before confirming, rule out estratosec (Tamaño de la municipalidad) as the strata column, since it also matches that role and the documentation should settle which one applies.", "field": "design", "value": {"kind": "documented", "quota": "no", "id": "idnum", "strata": "estratopri", "psu": "upm", "weight": "wt"}}`
  - Shown with "Proposed for Sample design. It is not applied until you press Confirm on its card, beside R's checks." The design was proposed by the chat, and `design_dat` was NULL before Confirm.

## Tests

- **Template** (`Rscript --no-init-file tests/smoke.R`): 101 checks, "All checks passed". New since Part B:
  - already applied, by hand and through the chat;
  - R as a setter, with its log and who-line;
  - a `chat_check`;
  - an R error in the chat's handler, stubbed: three messages, the third "Something went wrong in R, so nothing was changed: R <failed> here", escaped.
- **svysegment** (`Rscript --no-init-file tests/smoke.R`): exit 0. Full search 141.6 s.
  - "1. documented … identical to the reference" and "P2-2. reference reproduced".
  - P2-6, P2-7, 2b-3 and 2b-4: the report's content, now through `report_html()`.
  - T2a-2 adds three checks: the chat's design refused with the quota reason until the analyst mentions quota; the design proposed once they have; the same design set again changing nothing, with nothing logged and nothing withdrawn.
  - T2a-6: the contract test, all nine rules.
  - T2b-2 adds a check: the refit's battery is set by R, with the log entry "confirmed; set by R: the items kept changed on card 2".
  - T2b-5 and T2b-6 pass as in Part B.
- **After that run, one change: `.limits`.** In the browser, the limits' line breaks showed (the report's `p{white-space:pre-line}`), so the limits now sit in a `div.limits` that reflows them. I then re-ran the smoke test's first 457 lines, through the report builds of P4: they pass, including both references. The full run was not repeated for this one change.
- **Browser** (`shiny::runApp('svysegment')`, no chat calls):
  - The report was built from the smoke test's own state with two domains, with a log entry set by R, and opened from the app's server. Sections in order: Summary through What was tested, then Decision log and Limits. All ten tables are filled from the payload, the domain list has its variables, the decision log shows "By R" and "After results", and there are no console errors.
  - On the design card, a design proposed by hand shows "**Quota or opt-in selection: no.** Intervals will be called design-based." above R's checks.
  - No server errors.

## `SurvAI_Expert/`

Its uncommitted changes are not mine, and I did not touch, stage or commit them. They are:
- modified: `R/llm.R`, `R/retrieve.R`, `R/ui.R`, `README.md`, `WORK_GUIDE.md`, `app.R`, `build/store.R`, `tests/check_env.R`, `tests/smoke.R`;
- new: `build/Dockerfile.public`, `build/public_bundle.R`, `www/reflexes/voice.md`.

They were already in the checkout when this session started, before any T2 work. They look like work on a public bundle of SurvAI_Expert. I believe they are Kevin's, or another session's working on SurvAI_Expert; I cannot tell which from here.

## BLOCKING

None.
