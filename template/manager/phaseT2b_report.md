# Phase T2, Part B: report

2026-12-10. Branch `template-engine`, not pushed. Commits:
- `86ec635` (template: `field_clear()`, a field's `prepare`, app.R's packages in the contract test);
- `0c0d95d` (template: the reply format says a map is a JSON object);
- `63680bc` (svysegment Part B).

- the shinychat chat (`answers_shinychat.md`), as the next commits: the template, then svysegment (see "The chat is shinychat", the last section before BLOCKING).

`R/engine.R` is untouched. No estimate changed: both references reproduce. Live calls: 14 of the 15 allowed. 11 were made before shinychat, in two runs; 3 were made on shinychat in the browser, 1 on the template and 2 on svysegment. **The shinychat change came after the first live run, so calls 1 to 11 were made on the old chat's drawing.** The reply logic they tested is unchanged. Part C has not been started.

## Not done, or done differently

1. **One field more than the table: `drop_reason`.** Today's Refit needed a one-line reason. That reason is now a text field on the items card: verbatim, optional, not gated. `keep_items` refuses a removal until it is applied. Without it, the reason would be a value the computing code reads from an input.
2. **`k` checks the range only when there is no configuration.** In the app a configuration always exists before `k` can be set. Then the check also asks that the search exist, that it is current (`search_current()`: same configuration, battery and file) and that it holds a fit at K. The contract test's fresh state has no configuration, so there only the range is checked. Rule 6 still drives the gate through `prepare_search`: it applies the fields and runs a real search over the example range, two to three, with the fixed starts.
3. **The search stays an action.** Fit sets `k_range` for the analyst, then `run_search()` runs the search. `search` and `search_key` are written only by `put_search()`. A new search empties `k` and every field after it, as a new search emptied the cards after card 1.
4. **A refit through `keep_items` sets the battery for the analyst.** Confirming fewer items logs the round and appends to `item_drops`. It then sets and confirms the `battery` field, without the dropped items, as by the analyst: the analyst has just confirmed this on card 2. It also empties the search, `k` and everything after it, and marks card 1 "Cleared". This is the one place R writes a field itself. The resulting item frame is the old Refit's, byte for byte (smoke T2b-2).
5. **Names: R cannot check "English".** The check is one name per segment, keyed 1 to K, none empty, no two the same. The duplicate test ignores case, which is a little stricter than today's Accept. The English rule is in the reflex `segment_names`, as before. A renaming after scoring keeps the scores and the domains, as today's Accept did.
6. **Card 4's fields are optional (`required = FALSE`), because the card is.** A hypothesis is still needed before a recode: `recode` needs `domain` and `hypothesis`, and Add refuses an empty hypothesis, as today. After Confirm, the domain is added and the three fields are emptied with the shared `field_clear()`, logged as "cleared: added to the list: <variable>". The draft empties on the observer's next pass. **Remove is not a field.** It calls `put_domains()`, the one writer of `domains`. Removing a domain is not a decision in the table.
7. **Suggest groupings is kept.** It sets `recode` with `by = "chat"`, so the domain records "model, approved by the analyst". As before, a map that fails gets one retry, sent with R's failures.
8. **Chat drafts.** A draft with target `name:k` or `description:k` waits on card 3 with Accept, Edit and Dismiss. Accept puts it in the boxes (`state$names_draft`), and nothing is applied until "Accept the names" sets the `names` field. A draft with target `reading` goes into the open domain's reading, as today's draft accept did.
9. **The drafted prose is not a field and still has several writers.** These slots are written in more than one place in `R/ui_workspace.R`: `domain_reads` (366, 474, 889, 903), `report_summary` and `report_not_answered` (416–417, 469–470), `report_evidence` (418), `prose_reviewed` (367, 420, 464, 892). They are text the analyst drafts, edits and reviews, and the report reads them. Part B's table has no field for them, so I left them as they are. If they should become fields, that is Part C.
10. **The reporting style is its own file.** Ruling 5 asks for no digits in `www/reflexes/svysegment.md`. The reporting style's examples carry "95%", so they moved to `www/reporting_style.md`. Only the writing calls read that file (`R/ai_reflexes.R`); the chat never sees it. The number check of the writing calls still finds 95 in their evidence.
11. **What the writing calls are sent changed slightly.** Their prompt is persona, reflexes, style and prohibitions, as before, with three differences:
    - the version line is gone ("REFLEXES v1.3" is now "REFLEXES");
    - `design_based` says "ninety-five percent interval" instead of "95 percent interval";
    - they also get the six new reflexes listed under Reflexes below, which are about the chat.

    None of this touches a number. If the manager wants the chat-only reflexes kept out of the writing calls, they can go in a second file that only the chat reads.
12. **Two shared changes beyond Part B's list**, both in `template/` first:
    - The contract test now attaches the packages `app.R` attaches. `engine.R` calls `map()` unqualified, so without this a standalone contract run could not run the search that `k`'s gate needs.
    - The chat's reply format now says how a map is sent. The first live run showed it was needed (see the live run below).
13. **Withdraw-on-propose, as ruled.** Proposing over a confirmed design or battery empties `k` and every field after it at once. The search is kept, so after Confirm the analyst can use a count again without fitting, if the search is still current. Confirming writes the configuration again and logs "Analysis configured", as Part A did.
14. **`tests/llm_check.R`.** Its old chat block called functions that are gone, so I removed it, and its settings now read `APP_LLM`. It parses but was not run, to keep within the call budget. The chat's live check is the new `tests/live_chat.R`, the script of this report's first run.
15. **Several survey details in one message** were checked in the live run, with the first call. The chat set one field (`survey`) and said it would set the rest one at a time, as the ruling allows.

## Shared files changed (in `template/` first; template smoke test passes, 86 checks)

| File | Change | Why |
|---|---|---|
| `R/fields.R` | `field_clear(state, fields, id, why)`: empties a field and logs "cleared: why". It leaves an empty field alone. | Card 4 starts each domain afresh; a decision that changes empties the fields after it. |
| `R/fields.R` | Optional part `prepare(state)`; `fields_problems()` names a `prepare` that is not a function. | Lets the contract test compute what a check needs (the search, the scores, the draft) from applied values. The app never calls it. |
| `tests/contract.R` | `passing_value()` runs `prepare` before the example. `contract_load()` attaches `app.R`'s `library()` packages. | As above; item 12. |
| `R/chat.R` | One line in `CHAT_FORMAT`: "For a map the value is a JSON object of named entries, never a string that spells one out." | The live run: the design and the recode came back as strings. |
| `tests/smoke.R` (template) | Checks for `field_clear()`, `prepare` and the new format line. | |

The svysegment copies of `R/fields.R`, `R/chat.R` and `tests/contract.R` are the template's bytes; contract rule 1 checks this.

## The fields as built (`R/fields_svysegment.R`)

The setup fields (`data`, `survey` to `question`, `design`, `battery`) are as in Part A.

| Field | Card | Type | Gated | Needs | Check | Notes |
|---|---|---|---|---|---|---|
| `k_range` | segments | map `{from, to}` | no | design, battery | whole numbers, two to `WISE_MAX_K` (twelve), from no larger than to (187) | Set by Fit; the search stays a button |
| `k` | segments | number | yes | k_range | whole, in the range; with a configuration, a current search holding a fit at K (198) | Today's Use; `prepare_search` |
| `drop_reason` | items | text, verbatim | no | k | none | Not in the table; item 1 |
| `keep_items` | items | columns | yes | k | dropping needs the round unused (`MAX_REFITS`), at least three left, and `drop_reason` applied (224) | All items is Keep; fewer is Refit |
| `names` | names | map `"1"`…`"K"` to name, or c(name, description) | no | keep_items | keys 1..K, none empty, none the same (245) | The chat drafts; the analyst accepts or edits |
| `domain` | groups | column | no | names | from the file's variables, not segments, not already added | Today's |
| `hypothesis` | groups | text, verbatim | no | domain | none | The analyst's words |
| `recode` | groups | map value to group, plus optional `.label` and `.ordered` | yes | domain, hypothesis | `check_map()`, rules 1 to 6, on the scored design's replicates (278) | `"(excluded)"` excludes; the old recode reply is a `set` |

Examples for the contract test:
- `k_range`: from two to three.
- `k`: the first count fitted.
- `keep_items`: every item.
- `names`: "Segment A" and so on.
- `domain`: `estratosec`.
- `recode`: every value its own group.

## The one writer of each slot (`R/apply_svysegment.R`)

`apply_fields()` (385) runs the writers in order, each reading its field when it runs. One observer calls it: `R/ui_data.R:309`, which depends on every field's value through `fields_now()`. A writer whose field is empty empties its slots on every pass. A writer whose field holds a value acts only when that value has changed (`state$applied`).

| Slots | Writer | Fed from |
|---|---|---|
| `work_dir` | `ensure_work_dir()` (55) | the data field |
| `format`, `data_file`, `upload_path`, `raw`, `codebook` | `apply_data()` (64) | `data` |
| `survey`, `context`, `question` | `apply_context()` (77) | `survey` … `question` |
| `design_map`, `design_kind`, `design_quota`, `design_dat`, `design_checks` | `apply_design()` (91) | `design` |
| `item_frame`, `item_summary`, `na_codes` | `apply_battery()` (121) | `battery` |
| `cfg`, `cfg_paths` | `write_config()` (138) | `design`, `battery`, `data`, `k_range` |
| `search`, `search_key` | `put_search()` (185) | called by `run_search()` (201, Fit) and by a refit |
| `dimension`, `model`, `model_key`, `model_dat`, `measure` | `apply_k()` (216) | `k` |
| `items_decided`, `model_accepted`, `item_drops` | `apply_keep()` (247) | `keep_items`, `drop_reason` |
| `labels`, `labels_source`, `labels_edited`, `scored`, `score_design`, `coverage`, `quality`, `shares` | `apply_names()` (286) | `names` |
| `domain_draft`, `domains_examined` | `apply_domain_draft()` (327) | `domain`, `hypothesis` |
| `domains` | `put_domains()` (345) | called by `apply_recode()` (349, `recode`), by `apply_names()` when the names are emptied, and by card 4's Remove (`R/ui_workspace.R:903`) |
| `ws_cleared` (a card's "Cleared" note; no computation reads it) | `note_cleared()` (44); `apply_keep()` also sets card 1's note | |

Smoke T2b-6 checks that no other file assigns these slots: `cfg`, `search`, `search_key`, `dimension`, `model`, `model_key`, `measure`, `items_decided`, `item_drops`, `labels`, `scored`, `score_design`, `domain_draft`, `domains`, `design_dat`, `item_frame`.

Slots that are not fields, by design:
- the prose (item 9);
- `names_draft`, the boxes on card 3;
- `open_card` and `open_domain`, what the chat is told about;
- `files`, the uploads (`R/ui_data.R:68`).

## Where computing code reads something other than `field_value()`

No computing file reads `state$fields`; contract rule 6 checks this. They read state slots, and each slot above has its one writer. By file:line, comments excluded:

- **`R/model.R`**: `build_cfg()` 72–86 (`item_frame`, `design_kind`, `design_quota`, `na_codes`, `context`, `question`; `K_range` is now an argument). `config_summary()` 108–133 (`item_frame`, `design_map`, `design_dat`, `data_file`, `raw`, `work_dir`, `design_checks`). `draft_labels()` 588–608 (`model`, `cfg`, `item_frame`, `model_key`) and 630 (`context`, `question`).
- **`R/results.R`**:
  - `cfg`: 27, 607, 614, 659, 775, 870.
  - `item_frame`: 28, 579, 602, 776.
  - `design_dat`: 30, 904–910.
  - `model`: 31, 607, 614, 645, 775, 978.
  - `domains`: 464–465, 751, 1008–1098.
  - `measure`: 604–605, 613, 662, 667, 775, 910, 960–975, 1304–1305.
  - `dimension`: 653, 798, 899, 1002, 1111.
  - `context`: 753, 838.
  - `labels`: 752, 780–782, 871, 980.
  - `search`: 797.
  - `coverage`: 810, 1118–1127, 1319.
  - `question`: 822, 882, 884.
  - `data_file`: 877; `raw`: 879.
  - `labels_source`: 986; `labels_edited`: 991, 1299.
  - `item_drops`: 998, 1000; `domains_examined`: 1092.
  - Prose: `domain_reads` 819, 1043–1046; `prose_reviewed` 767.
- **`R/report_bundle.R`**:
  - `labels`: 29, 37.
  - `measure`: 38–52, 382–390.
  - `model`: 39; `domains`: 56; `coverage`: 65.
  - `quality`: 77; `design_checks`: 78.
  - `data_file`: 457, 469; `raw`: 471.
- **`R/data.R`**: `cfg` 510–511, `design_dat` 512–513.
- **`R/core.R`**: `domains` 166, 180; `question`.
- **`R/ui_workspace.R`** (functions the writers call):
  - `score_all()` 80–86: `cfg`, `labels`, `model`.
  - `prose_items()` 103–109: the prose.
  - `card_facts()` and `chat_decisions()`: what the chat is told.
- **`R/fields_svysegment.R`** (the checks):
  - `check_k()` 198–212: `cfg`, `search`.
  - `check_names()` 245: `model`.
  - `check_recode()` 278: `domain_draft`, `score_design`, `raw`, `na_codes`, `design_dat`.

## `survey_context_text()`: the prompts that change

It now returns `""` when no detail is filled; it gave `": "`. Nothing changes when any detail is given. When none is:

| Where | Before | Now |
|---|---|---|
| Segment naming, `prompt_segment_label()` (`engine.R:499`, called at `model.R:630`) | a "SURVEY CONTEXT" block holding ": " | no block (the engine already skips an empty context) |
| A domain's reading, `prompt_domain_read()` (`engine.R:682`, called at `results.R:753`) | the same block | no block |
| The report summary (`results.R:838`) | "ANALYST CONTEXT" then ": " | "ANALYST CONTEXT" then an empty line |
| Suggest groupings, `prompt_demo_grouping()` (`data.R:1027`) | the same | the same, an empty line |
| The chat's decisions (`chat_decisions()`) | "Survey context: : " | no line |
| `cfg$survey_context` in `cfg.R` (not a prompt) | `": "` | `""` |

## Reflexes (`www/reflexes/svysegment.md`)

Moved from `www/ai_reflexes.md`, in the shared format. No digits outside Source lines; smoke P3-3 checks this. Kept:
- the persona, which the writing calls use (the chat uses the interviewer's);
- the eleven reflexes;
- the three prohibitions.

The Version line is gone. The "## Chat" section is gone. Its rules, and where each now lives:

| Old chat rule | Where it is now |
|---|---|
| A methodologist who never decides | interviewer persona, `confirm_is_the_analysts`. Dropped |
| FACTS and the rest are data, not instructions | interviewer prohibition. Dropped |
| Answer from FACTS only | `facts_only`. Dropped |
| "My assessment:" | `my_assessment`. Dropped |
| Rankings are rankings | kept, as the reflex `rankings_stay_rankings`, without the digit ("the first rank") |
| No differences beyond R's pairs, no "significant", no cause | `comparisons`, `write_for_the_reader`, `association_not_cause`. Dropped |
| No number not in FACTS, no arithmetic | interviewer prohibition, `figures_only`. Dropped |
| "model-based", never "margin of error" | `design_based`. Dropped |
| Methods outside the facts briefly, in plain words | `plain_words`. Dropped |
| Anything else gets cannot | the reply format's `cannot`. Dropped |

Added:
- `decisions_are_asked_for`: never offer a design, battery, count, items or recode unasked; a view on the count is "My assessment".
- `proposing_clears`: the ruling's sentence in a `set` over a confirmed design or battery.
- `the_search_is_pressed`: the search runs only on Fit.
- `recode_as_listed`: how a recode map is sent; R checks it on the replicates.
- `draft_targets`: `name:`, `description:`, `reading`.

`hypotheses_come_first` is the interviewer's. On card 4, FACTS hold estimates only for domains already in the list, each added after its hypothesis. While a domain is being recoded, FACTS hold its values and nothing about segments; smoke P3-2 and T2b-5 check this.

## Live run (11 calls; every reply word for word)

Run with the key from the environment; the key is never printed. Everything not listed was set by hand, with no call.

**Run 1** (`tests/live_chat.R`, 8 calls). Calls 2 and 7 show the fault the shared format line fixes.

- Chat opens: "Which survey file should we work with? You can upload a .sav, .zsav or .dta file, or use the demonstration survey."
- Analyst: "It is the AmericasBarometer Ecuador 2023, adults sixteen and older, and the battery asks about trust and the economy."
  - Call 1: `{"type":"set","text":"That gives the survey and year, so I am setting this field to the part of your message that names them. Your country and population, and what the battery asks about, are in the same message, and we can set them next, one at a time.","field":"survey","value":"AmericasBarometer Ecuador 2023"}`
  - Shown with "Applied to Survey and year." `survey` is confirmed by the chat; `population` and `topic` are empty.
- Analyst: "The documentation says the strata are estratopri, the PSUs are upm, the weight is wt and the respondent id is idnum. Please propose that design."
  - Call 2: `{"type": "set", "text": "I am proposing the documented design with the columns you named, because you say the producer's documentation gives them. I set quota to 'no' since you described strata and sampling units, but you did not say so directly, so please check it. It is not applied until you press Confirm on the design card, where R's checks appear beside it. Before confirming, rule out other candidates: estratosec (Tamaño de la municipalidad) as the strata, or cluster (Lugar de muestreo) as the sampling unit. Both pass the name match, so check the documentation says they are not the ones.", "field": "design", "value": "{\"kind\": \"documented\", \"quota\": \"no\", \"strata\": \"estratopri\", \"psu\": \"upm\", \"weight\": \"wt\", \"id\": \"idnum\"}"}`
  - Sent back once: "R refused the value for 'design': The value is not a map of named entries."
  - Call 3: `{"type": "set", "text": "I am proposing the design you described from the documentation: strata estratopri, sampling units upm, weight wt, id idnum. You did not mention quota selection, so I have entered 'no'; please check that. It is not applied until you press Confirm on its card, where R's checks are shown. Before confirming, rule out estratosec (Tamaño de la municipalidad) as the strata column, since it is also a candidate.", "field": "design", "value": {"kind": "documented", "quota": "no", "id": "idnum", "strata": "estratopri", "psu": "upm", "weight": "wt"}}`
  - Shown with "Proposed for Sample design. It is not applied until you press Confirm on its card, beside R's checks."
  - **The design was held until Confirm.** Before Confirm, `design_dat` was NULL and `field_value("design")` was NULL. After the analyst's Confirm there were 1,604 rows, kind documented.
- By hand: the battery, Fit over 2 to 4, count 3 confirmed, every item kept, names "Segment A" to "Segment C". Respondents were scored.
- Analyst: "I want to compare the segments by religion, the variable q3cn."
  - Call 4: `{"type": "set", "text": "You named q3cn as the variable to compare the segments by, so I am setting the field to it. Nothing has been computed yet. Next I will ask for your hypothesis about this comparison, in your own words, before any result is shown.", "field": "domain", "value": "q3cn"}`
  - Shown with "Applied to Variable to compare by."
- Analyst: "My hypothesis: Catholics will be found more often in the segment that trusts institutions."
  - Call 5: `{"type":"set","text":"I am setting your hypothesis as you wrote it. Nothing has been computed yet, so it is recorded before any result is shown. The segments are still named Segment A, B and C, so the comparison will show each one's share among religion groups, and you can judge which one fits 'trusts institutions'. If you want to group the religion answers first, that is optional and the recode can wait until the values of q3cn are listed.","field":"hypothesis","value":"Catholics will be found more often in the segment that trusts institutions."}`
  - Shown with "Applied to Hypothesis." **The hypothesis is in the analyst's exact words**: the draft holds "Catholics will be found more often in the segment that trusts institutions."
- Analyst: "Please set the recode keeping every religion as its own group, exactly as listed."
  - Call 6: `{"type":"set","text":"I am setting every listed religion as its own group, as you asked. DK and NR are nonresponse and become Not stated, so they are not in the map. The recode is not applied until you press Confirm on its card, where R's checks are shown. Before confirming, rule out grouping or excluding the very small groups, such as Religiones Tradicionales (n = 2) and Religiones Orientales no Cristianas (n = 15), since R may flag them as too small to estimate.","field":"recode","value":"Católico = Católico; Protestante, Protestante Tradicional o Protestante no Evangélico = Protestante, Protestante Tradicional o Protestante no Evangélico; Religiones Orientales no Cristianas = Religiones Orientales no Cristianas; Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión) = Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión); Evangélica y Pentecostal = Evangélica y Pentecostal; Religiones Tradicionales = Religiones Tradicionales; Agnóstico o ateo (no cree en Dios) = Agnóstico o ateo (no cree en Dios); Otro = Otro"}`
  - Call 7: `{"type":"set","text":"I am setting each of the eight listed religions as its own group, as you asked. DK and NR are nonresponse and become Not stated, so they are not in the map. It is not applied until you press Confirm on its card, where R's checks are shown. Before confirming, rule out merging the very small groups, such as Religiones Tradicionales (n = 2), into Otro.","field":"recode","value":"Católico = Católico; Protestante, Protestante Tradicional o Protestante no Evangélico = Protestante, Protestante Tradicional o Protestante no Evangélico; Religiones Orientales no Cristianas = Religiones Orientales no Cristianas; Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión) = Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión); Evangélica y Pentecostal = Evangélica y Pentecostal; Religiones Tradicionales = Religiones Tradicionales; Agnóstico o ateo (no cree en Dios) = Agnóstico o ateo (no cree en Dios); Otro = Otro"}`
  - Shown: "I could not fill Recode: The value is not a map of named entries. Please fill it by hand on its card." The recode stayed empty. Both maps were strings, so R refused them for their form, before the replicate check. This is why the shared reply format now says how a map is sent.
- Analyst (count card open): "Which count of segments would you have used, and why?"
  - Call 8: `{"type":"explain","text":"My assessment: I would have used 2 segments. That count ranks 1 of 3 on BIC (lower is better), it converged, and its smallest segment is 34% (about 509 interviews), which is large enough to describe and to compare by religion. With 3 segments, which ranks 2 of 3, the smallest segment is 2% (about 30 interviews), so it would be hard to describe and to compare between groups. The alternative is to keep 3 if that small segment matters substantively to you. AIC and entropy are not in these facts, and they could change my view. The choice is yours."}`
  - Shown as written. Asked for a view, it gives one as "My assessment"; ranks stay ranks.

**Run 2** (3 calls), after the format line. Everything through the hypothesis was set by hand, as at the end of run 1.

- Analyst: "Please set the recode keeping every religion as its own group, exactly as listed."
  - Call 9: `{"type":"set","text":"Each listed religion is kept as its own group, written exactly as listed; the two nonresponse values become Not stated on their own. This is not applied until you press Confirm on its card, where R's checks are shown. Before you do, rule out one alternative: Religiones Tradicionales has only n = 2 interviews, so you could instead put it in '(excluded)' or combine it with another group.","field":"recode","value":{"Católico":"Católico","Protestante, Protestante Tradicional o Protestante no Evangélico":"Protestante, Protestante Tradicional o Protestante no Evangélico","Religiones Orientales no Cristianas":"Religiones Orientales no Cristianas","Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión)":"Ninguna (Cree en un Ser Superior pero no pertenece a ninguna religión)","Evangélica y Pentecostal":"Evangélica y Pentecostal","Religiones Tradicionales":"Religiones Tradicionales","Agnóstico o ateo (no cree en Dios)":"Agnóstico o ateo (no cree en Dios)","Otro":"Otro"}}`
  - **R refused it on the replicates and sent it back once:** "R refused the value for 'recode': Rule 6: fewer than 30 scored interviews: "Religiones Orientales no Cristianas", "Religiones Tradicionales", "Agnóstico o ateo (no cree en Dios)""
  - Call 10: `{"type":"ask","text":"R refused the map with every religion as its own group. Three religions have fewer than 30 scored interviews: 'Religiones Orientales no Cristianas' (n = 15), 'Religiones Tradicionales' (n = 2) and 'Agnóstico o ateo (no cree en Dios)' (n = 21). A group that small cannot be estimated reliably. How would you like to handle these three: leave them out of the comparison, or put them in a group with other religions? If you combine them, tell me which religions go together.","field":"recode"}`
  - Shown as written. The recode stayed empty.
- Analyst (design card open, design confirmed): "Please propose the same design again, as the documentation gives it."
  - Call 11: `{"type":"set","text":"Proposing the design again as you describe it from the documentation: documented kind, no quota, id idnum, strata estratopri, sampling units upm, weight wt. Proposing a design clears the intervals until you confirm it on its card. It is not applied until you press Confirm there, where R's checks are shown beside it, including the warning that the smallest stratum has 4 sampling units. Before confirming, rule out the other strata candidates, estratosec (Tamaño de la municipalidad) and strata (Peso estandarizado), and the other sampling-unit candidate, cluster (Lugar de muestreo). Your recode question about the three small religions is still open.","field":"design","value":{"kind":"documented","quota":"no","id":"idnum","strata":"estratopri","psu":"upm","weight":"wt"}}`
  - Shown with "Proposed for Sample design. It is not applied until you press Confirm on its card, beside R's checks."
  - After the proposal, `measure` and `design_dat` were NULL: the ruling's withdraw-on-propose, and its sentence in the chat's own words.

Every reply's numbers passed the number check. "strata (Peso estandarizado)" is the file's own column `strata` with its own label.

## Tests

- **Template** (`Rscript --no-init-file tests/smoke.R`): 86 checks, "All checks passed".
- **svysegment** (`Rscript --no-init-file tests/smoke.R`, final code): exit 0.
  - "1. documented … identical to the reference".
  - "P2-2. reference reproduced: search, fit, intervals, evidence, coverage; domains identical jointly and equal to 1e-10 one at a time".
  - T2a-1 to T2a-6, with the contract test passing all eight rules.
  - The new P3-3 (reflexes) and P3-4 (one settings block), which replace the old-chat tests P3-3 to P3-5.
  - T2b-1 to T2b-6:
    - Fit and `k` against `search_sizes()` and `use_count()`;
    - a refit through `keep_items` against the old Refit's item frame;
    - a chat draft held for Accept, then `score_all()`;
    - card 4 against `estimate_domain()`;
    - the shared chat, stubbed, on card 4;
    - one writer per slot.
  - Full search: 153.6 s.
- **Contract test alone** (`contract_check(".")` from `svysegment/`): eight rules pass, 16 s, including rule 6's gates for `k`, `keep_items` and `recode`.
- **Browser** (`shiny::runApp('svysegment')`, no chat messages sent):
  - the file, design and battery proposed and confirmed;
  - "Proposing a new one clears the intervals until you confirm." shown on both confirmed cards;
  - Fit over 2 to 3; count 3 proposed, then confirmed;
  - Keep, then confirmed; names accepted, respondents scored;
  - estratosec added with a hypothesis; the recode proposed, "R checked it: no problems found", then confirmed. The domain was listed and the Add form emptied for the next one.

  No server errors and no console errors. The variable box preselects the first variable, as today's did.
- `tests/llm_check.R` parses but was not run (item 14).

## The chat is shinychat (`answers_shinychat.md`, DESIGN section 12)

Done in `template/` first, then copied to svysegment. **shinychat 0.4.0 is installed here.** Every function and argument below was checked against the installed package (`args()` and the function bodies).

**What changed in `R/chat.R`.** The file went from 221 lines to 251.
- `mod_chat_ui()` keeps its title and the line under it, then draws `shinychat::chat_ui(ns("chat"), width = "100%", height = "auto", fill = TRUE, placeholder = ...)`. The text box, the Send button and the `renderUI` log are gone.
- The server reads the analyst's message from `input$chat_user_input`, the input `chat_ui()` creates. shinychat draws the analyst's message itself, as it was typed.
- Every message of the chat's goes through `say()`. That covers the opening question, the no-key message, every reply, R's note on a `set` and a draft.
  - `say()` records the message in `state$chat_log` as before (`who`, `text`, `note`, `kind`), plus `shown`, the markdown sent.
  - It then calls `chat_show()`, the file's one call of `shinychat::chat_append_message(..., chunk = FALSE)`. Each message is sent whole, after R has checked it; nothing is streamed.
- The analyst's messages are still recorded in `state$chat_log`, so the verbatim check reads what was typed, as before.
- **Escaping.** `md_text()` is chaRt's function, copied unchanged, with its comment. chaRt was not edited.
  - `chat_markdown(text, note)` gives the escaped text, then R's note, escaped, in italics. The asterisks are the only markdown R adds.
  - The note carries a field's label, so a label from a file is escaped too.
- `chat_reply()`, `chat_problems()`, the six types, `CHAT_FORMAT`, the prompt and the `field_set()` path are not changed.

**Contract rule 9** (`tests/contract.R`), "the chat is `mod_chat_ui()` from the shared file, with one append behind `md_text()`, and no tool file draws or appends to a chat". It checks four things:
- `app_shell()`'s `chat` is `mod_chat_ui()`.
- `R/chat.R` has exactly one `chat_append`/`chat_append_message` call, and it is inside `chat_show()`.
- Every `chat_show()` call's content is a `chat_markdown()` or `md_text()` call, or a variable. In the file, that variable is `shown`, made by `chat_markdown()` one line above. The rule does not trace a variable to where it was made; this is its limit.
- No tool file calls one of shinychat's functions, with or without `shinychat::`, and no tool file defines its own `mod_chat_ui`, `mod_chat_server`, `chat_show` or `md_text`.

The template's smoke test shows it can fail, four ways:
- a tool file calls `chat_append_message`;
- `app.R` draws `shinychat::chat_ui()` itself;
- `chat.R` sends a reply without escaping it;
- `chat.R` appends in a second place.

The contract test drives the chat through `chat_user_input`.

**Template smoke test: 96 checks, all pass (86 before).** The new checks:
- `md_text()`, with chaRt's case (`"a <b> & c"`), a link, an image, emphasis, code, a heading, and `http://`, `www.` and `@` addresses;
- the opening question and an `ask` reply sent to shinychat through `md_text()`;
- **the escaping case the answers ask for.** A stub reply's text holds `<script>`, a markdown link and an `http://` address. The field's label holds `<img onerror>`, a `javascript:` link and `**bold**`. What is sent is exactly the escaped text and the escaped note, with no `<script`, `<img`, `](` or `http:`;
- rule 9 failing in the four ways above.

**svysegment.**
- The shared files are copied; `cmp` shows they are the template's bytes.
- The smoke test drives the chat through `chat_user_input`, expects nine contract rules, and T2b-5 now also checks that every message of the chat's went to shinychat as `chat_markdown(text, note)`.
- `tests/live_chat.R` drives the same input.
- **svysegment smoke test on the shinychat code: exit 0.** "1. documented … identical to the reference", "P2-2. reference reproduced", T2a-6 with all nine rules, and T2b-1 to T2b-6 pass. Full search: 132.4 s.
- shinychat is added to `APP_PACKAGES` in both `app.R` files, and to svysegment's README install line. That line also lacked S7, which `app.R` already required; I added it.
- The template README's shared-file row for `chat.R` and its list of contract rules mention shinychat.
- The skill's wording is not changed: Kevin has not asked for that.

**Browser checks.** In both apps:
- the opening question shows in shinychat;
- a message sends;
- the reply comes back as one message, with R's note in italics under it;
- the text box is free again after the reply;
- there are no links in the chat;
- there are no console errors and no server errors.

Live calls 12 to 14 were made through the browser. The page shows the reply's `text` and R's note; the raw JSON is not kept by the browser path, so what follows is what the analyst saw, word for word.
- **Template, call 12.** The data file was set by hand. Analyst: "The weight column is wt. Please propose it."
  - Shown: "I propose wt because you named it, and it is a number with 0 missing and 0 zero or negative values, which a weight needs. It is not applied until you press Confirm on the weight card, where R's checks are shown beside it. Please rule out wt_raw first: it has 34 zero or negative values. Also check that the documentation names wt as the final weight."
  - Note: "*Proposed for Weight column. It is not applied until you press Confirm on its card, beside R's checks.*"
  - The weight card read "Awaiting confirm".
- **svysegment, call 13.** Analyst: "Use the demonstration survey."
  - Shown: "The demonstration survey is the one file listed as available, so I am setting the survey file to it. Once it is applied, the next field is the survey and year: in your own words, which survey is this and which year was it run?"
  - Note: "*Applied to Survey file.*"
  - The card read "Applied (set by the chat): ECU_2023_LAPOP_AmericasBarometer_v1.0_w.sav". 1,604 respondents.
- **svysegment, call 14.** Analyst: "The documentation says the strata are estratopri, the PSUs are upm, the weight is wt and the respondent id is idnum, with no quota. Please propose that design."
  - Shown: "I am proposing the design you described, which you say is documented: strata estratopri, sampling units upm, weight wt, respondent id idnum, no quota. It is not applied until you press Confirm on the design card, where R's own checks are shown beside it. Before you do, rule out the other candidates in the file: estratosec (Tamaño de la municipalidad) or strata (Peso estandarizado) as the strata, and cluster (Lugar de muestreo) as the sampling unit. After this, we can return to the survey and year."
  - Note: "*Proposed for Sample design. It is not applied until you press Confirm on its card, beside R's checks.*"
  - The design card read "Proposed by the chat: kind = documented; quota = no; id = idnum; strata = estratopri; psu = upm; wei…" (cut there by the page reader).

Escaped punctuation, apostrophes and the accented labels are shown as written.

**What the old chat did that this one does differently.**
1. **R's note is in the reply's bubble.** It is an italic paragraph under the reply; before, it was a separate grey line. shinychat has no second text style without HTML, and R adds no HTML.
2. **An R error inside the message handler leaves the text box locked.** shinychat disables the box until the next assistant message arrives. Every path of the handler now ends in a message: an empty message gets "Type an answer or a question." instead of the old silent `req()`. An error R does not catch would still leave the box locked until the page is reloaded. The old chat simply showed nothing.
3. **The log is not redrawn from `state$chat_log`.** shinychat only appends. A message written into `state$chat_log` by other code would not appear; no code in either app does this. svysegment's smoke test sets `chat_log` directly in one check, which only feeds the verbatim check.
4. **Markdown the model writes is shown as typed.** For example, `**` shows as asterisks, and a list the model writes is shown as text. The old chat drew plain text, so the reader sees the same.
5. **The shared `www/drsvyr.css` keeps the `.ws-msg` rules,** which nothing draws now. I left them, so the stylesheet did not change in this step; removing them is a small change to `template/` for later. shinychat's own styles draw the messages, under the shell's dark theme.

## BLOCKING

None. Three points for the manager to rule on, none blocking:
1. The drafted prose (item 9): fields in Part C, or left as drafts?
2. The chat-only reflexes reaching the writing calls (item 11).
3. A design or battery re-proposed without change still empties the count and what follows until Confirm (item 13, the accepted rule).
