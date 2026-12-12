# Phase T5 Part C: the report, the live run, the documents

Branch `template-engine`, after T5 Part B (`129832d`). Not pushed. `template/manager/answers_T5b.md`
is committed with the first Part C commit.

## Not done, or done differently

- **"How many orders were late?" was not answered with a chart.** The file has no column that says
  an order was late. The model (chaRt's own chat turn) asked which threshold to use and offered three
  suggestions; it drew nothing. It wrote no figure, which was the other half of the requirement. Its
  reply is below, word for word (call 5). Nothing was changed for it: making the turn draw a chart
  here would change a request of the chat call.
- **"Apply the weights"** got "No column in this file holds weights, and a weighted average is not
  offered." That says no weights are applied, but in terms of this file. It is not the sentence the
  Methodology page gives ("chaRt does not apply survey weights"), and with a weight column in the
  file it might read differently. Untested here.
- **The live run is ten calls, not fifteen**, and it did not go through a browser. It drove the real
  server with `shiny::testServer()` on the app, pressing the same inputs a browser sends. The key
  was handed to the session as the key box's Save does, so the key box's own check (a list of
  models, no prompt) was not made. It was read from R's `.Renviron`, the one `tests/llm_check.R`
  uses, and never printed. The script is not committed; it is described under "The live run".
- **The decision log has the buttons chaRt logs**, which are the canvas bar's (Suggest charts,
  Write headlines, Download the report) and the tool controls (Read again, the Excel options).
  A card's Select, Headline, Design and Animate are not logged; Part B's prompt named the bar's two.
  Logging them is a small change in `R/ui.R` (no number, no request); it is not made.
- **The cost** is given for chaRt's own calls only, at prices now in the home profile
  (`prices = list(input = 2, cached = 0.10, output = 10)`, US dollars per million tokens: Anthropic's
  list prices for Claude Sonnet 5.5 as of November 2026). The setup chat's calls (the shared
  interviewer) are counted but their tokens are not recorded by the shared `chat.R`, so they have no
  cost. Writes to the prompt cache are priced as ordinary input. The work profile has no prices,
  and its report says "No price is set in the profile".
- **Ruling 4 asked for a list only**; nothing was edited (below).
- **Ruling 1 waits for Kevin**: nothing in `fields.R`, no workaround; STATUS states the gap.

## Shared files changed, and why

None. The report uses the shared `report_html()` as it is: chaRt gives it its sections, its log
(the fields' log with the controls merged in, in the shape of `state$log`) and its limits. The key is
scrubbed after `report_html()` writes the file, as SurvAI_Expert does, but with chaRt's
`llm_session_key()` rather than `key_in_force()`, since chaRt never reads a key from the environment.

## Rulings 2 and 3 (answers_T5b.md)

- **2. A saved dictionary the field refuses.** `mod_data_server`'s dictionary observer
  (`R/ui.R` 387–411) checks the dictionary's codes with `field_check()` for the analyst before it
  reads anything. If the field refuses them, the dictionary is not applied and the file is not read
  again; the card shows "The data dictionary was not applied: its values that mean missing were
  refused." with the field's own words, and the chat says the same (`chat_tell()`). Check T5-8.
- **3. Codes follow the file.** `missing_codes` now `needs = "file"`, and the file field's value is
  the name and the first eight characters of the upload's MD5 (`chart_upload_value()`,
  `R/fields_chart.R`), so another file of the same name is another value. After a new upload the
  codes are stale: `field_value()` gives NULL, the file is read without them, and the card is
  "stale" with "These values were confirmed for the file read before and are not applied to this
  one: -99." and a button, "Apply them to this file" (`R/ui.R` 160–170, observed at 195). One press
  sets the same value as the analyst's and confirms it. The same file read again keeps them. This
  needed no shared change: `needs` and `field_stale()` do it. Check T5-9.

## Ruling 4: "not known" as the row unit

Every place the row sentence is printed, and what each reads when the answer is "not known":

| Where | Code | It reads |
|---|---|---|
| The What one row is card | `chart_card_row()`, `R/ui.R` 179 | "One row is not known." |
| A headline R writes | `row_word()`, `R/spec.R` ~2086, used by `r_headline()` (~3377), the binned legend (~2319), the cell tooltip (~3682) | "Rows": `row_word()` needs a "one X" form, so "not known" never reaches a headline R writes |
| The chat's DATA block | `data_head()`, `R/reflexes.R` ~185 | "one row is: not known" |
| The summarize request, beside FACTS | `R/reflexes.R` 803, 818 | "One row is: not known" |
| The exported dashboard's about entry | `R/ui.R` ~3662 | " One row is not known." |
| The codebook page's subtitle | `R/ui.R` ~3996 | "; one row is not known" |

It does not go into a headline R writes. It goes into the summarize request beside FACTS, as the
line "One row is: not known", not inside FACTS: the facts are R's numbers with their own row word,
which is "Rows". The reference holds "one order", so leaving "not known" out of the request, the
DATA block or the export would not change `tests/reference.rds`. Nothing was edited (`R/spec.R` and
`R/data.R` untouched).

## The fields as built

As in Part B, with two changes: `file`'s value is the name and the start of its MD5, and
`missing_codes` needs `file`.

| Field | Card | Type | Gated | Needs | Chat may set | Answers that are not values | Out of date when |
|---|---|---|---|---|---|---|---|
| `file` | The file as read | text: name (MD5 start) | yes | — | never | — | — |
| `missing_codes` | The file as read | text, one value per line | yes | `file` | only values R flagged or the analyst typed | "keep as values" | another file is read; "Apply them to this file" applies them again |
| `as_numbers` | The file as read | columns | yes | `file` | only offered columns | — | another file is read |
| `row_unit` | What one row is | text, at most 200 characters | yes | `file` | only R's guess or the analyst's words | "not known" | another file is read |

## Reads of something other than `field_value()`, by file and line

As in Part B, at the new line numbers:

- `R/ui.R` 269–270: `codes_now()` and `numbers_now()` are `applied_missing()` and `applied_numbers()`
  (`R/fields_chart.R` 41, 44), both `field_value()`; the upload (338), Read again (350), the Excel
  options (307) and the reader use them.
- `R/ui.R` 361–380: the reader waits while a value is proposed (371), then compares the applied values
  with what the dictionary says it was read with (`missing_codes(cb)`, `state$excel$opts$numbers`).
- `R/ui.R` 392: a saved dictionary is read with its own codes (`missing_codes(up)`). Since ruling 2
  this happens only after the field accepts them (395), and they are set and confirmed on the field
  (411), so the data and the field now agree in every case.
- `R/ui.R` 446–448: the row sentence is written from `field_value("row_unit")` only.
- `R/ui.R` 2613, 2921: "Keep as real values" writes `codes_real` (`codes_keep()`), a tool control.
- `R/report_chart.R`: the report reads `field_slot()` to show every field, applied or not, with its
  status; it computes nothing from them.
- `R/fields_chart.R` `prepare` of `file` and `as_numbers`: for the contract test only.

## The report

`R/report_chart.R` (115 lines, chaRt's own), on the shared `report_html()`. "Download the report" is
on the canvas's bar, beside Suggest charts and Write headlines; its handler is in
`mod_explore_server` (`R/ui.R`), where the headline each card shows and who wrote it live
(`made$shown`). A press is logged (`chart_control_log()`). The sections:

1. **The file**: its name (and sheet), rows and columns, the encoding, the values read as missing,
   and "chaRt applies no weight and no survey design: every chart describes the rows of the file."
2. **The fields**: each field's value, its status (confirmed, proposed and not applied, out of date
   and not applied, not set) and who set it ("the chat; confirmed by the analyst").
3. **Charts on the canvas**: by title, the headline shown, and who wrote it (R, the model after its
   checks, the analyst, or R's fallback). Tables and sections on the canvas are left out.
4. **Calls and cost**: the count (the setup chat's included), chaRt's own calls by kind with tokens
   in, read from the cache, out and repairs, and the cost at the profile's prices.
5. **The decision log** (the shared table): every value proposed, refused, confirmed or cleared, and
   every logged button, in time order.
6. **The limits**: "What chaRt will not do, and why" and "What to check yourself" from
   `www/methodology.md`, as written there.

No cell of the file goes in (T5-10 looks for four cell values of `orders.csv`). No skill text: the
report reads none. The session's pasted key is replaced by `[key]` anywhere in the file (T5-11 puts
a stand-in key in a logged text and finds it scrubbed).

## The live run

10 calls of at most 15, on `tests/data/orders.csv`, the home profile (Claude Sonnet 5.5), the key
from R's `.Renviron` (the one `tests/llm_check.R` reads), never printed; the log and the report were
searched for it afterwards and it is in neither. A scratch script, not committed: it loads the app
with `shiny::shinyAppDir()`, runs `shiny::testServer()` on it, gives the session the key as the key
box does, wraps the two transport functions (`chart_llm_complete()` and `llm_complete()`) to print
each raw reply and to refuse a sixteenth call, and then types and presses as an analyst would. A dry
run first, with both transports refusing, checked the steps and sent nothing.

Below: what the analyst typed or pressed, every reply word for word (`--- call n`), and what the
chat showed (`[chat]` the interviewer, `[tool]` chaRt). The fields are printed after each step.

```
======== 1. the file read
[chat] Which data file shall we chart? Choose it on the Charts tab: the chat cannot read a file for you.
[tool] Read orders.csv: 3,000 rows, 22 columns. Column customer_age is mostly numbers but also holds 1 other value ('N/A'), so it is read as text. If it stands for missing, enter it under 'Values that mean missing' and read the file again. These columns of numbers hold values that look like codes for missing: shipping_days (-99). chaRt counts them as numbers, in every mean, share, histogram and headline, until you enter them under 'Values that mean missing'. If one of these stands for missing, press it to propose it, then confirm it on The file card:
[tool] Next, the data dictionary: each column needs a label, and it needs to say what one row represents. The model can propose both from the column summaries; it does not see the rows. You can also fill them in on the Charts tab.
   Data file                    orders.csv (f8c123f0)  confirmed  applied
   Values that mean missing                            empty      not applied
   What one row is                                     empty      not applied
======== 2. the interview: a missing code
[analyst types] In shipping_days, -99 means the value is missing.
--- call 1 (the setup chat's interviewer, step: 2. the interview: a missing code) reply, word for word:
{"type": "set", "text": "You told me -99 in shipping_days means missing, so I propose -99 as a value that means missing. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out two alternatives: R also flagged 'N/A' (in customer_age), and you could keep -99 as an ordinary value. Whether 'N/A' also means missing is your call. After this we can go on to what one row of the file stands for.", "field": "missing_codes", "value": "-99"}
--- end of reply
[chat] You told me -99 in shipping_days means missing, so I propose -99 as a value that means missing. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out two alternatives: R also flagged 'N/A' (in customer_age), and you could keep -99 as an ordinary value. Whether 'N/A' also means missing is your call. After this we can go on to what one row of the file stands for.
      note: Proposed for Values that mean missing. It is not applied until you press Confirm on its card, beside R's checks.
   Data file                    orders.csv (f8c123f0)  confirmed  applied
   Values that mean missing     -99                    proposed   not applied
   What one row is                                     empty      not applied
[analyst presses] Confirm on the Values that mean missing card
[tool] Read orders.csv again with '-99' as missing: 3,000 rows, 22 columns. Column customer_age is mostly numbers but also holds 1 other value ('N/A'), so it is read as text. If it stands for missing, enter it under 'Values that mean missing' and read the file again. If one of these stands for missing, press it to propose it, then confirm it on The file card:
[tool] Next, the data dictionary: each column needs a label, and it needs to say what one row represents. The model can propose both from the column summaries; it does not see the rows. You can also fill them in on the Charts tab.
   Data file                    orders.csv (f8c123f0)  confirmed  applied
   Values that mean missing     -99                    confirmed  applied
   What one row is                                     empty      not applied
   values read as missing now:  -99
======== 3. the interview: what one row is
[analyst types] One row is one order.
--- call 2 (the setup chat's interviewer, step: 3. the interview: what one row is) reply, word for word:
{"type": "set", "text": "You said one row is one order, so I propose that for what one row stands for. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out another reading, such as one row being one order line (one product within an order), since order_id has 3000 distinct values.", "field": "row_unit", "value": "one order"}
--- end of reply
[chat] You said one row is one order, so I propose that for what one row stands for. It is not applied until you press Confirm on its card, where R's own checks are shown beside it. Before you do, rule out another reading, such as one row being one order line (one product within an order), since order_id has 3000 distinct values.
      note: Proposed for What one row is. It is not applied until you press Confirm on its card, beside R's checks.
   Data file                    orders.csv (f8c123f0)  confirmed  applied
   Values that mean missing     -99                    confirmed  applied
   What one row is              one order              proposed   not applied
[analyst presses] Confirm on the What one row is card
[tool] Ask a question about your data, or press Suggest charts. Try one of these:
   Data file                    orders.csv (f8c123f0)  confirmed  applied
   Values that mean missing     -99                    confirmed  applied
   What one row is              one order              confirmed  applied
   the dictionary's row sentence:  one order
======== 4. a chart asked for
[analyst types] Show total revenue by region.
--- call 3 (chaRt's own, step: 4. a chart asked for) reply, word for word:
{"charts":[{"family":"bar","x":"region","y":"revenue","fn":"sum","title":"Total revenue by region","subtitle":"All orders, 2022 to 2024","rule":"bar_or_dot","say":"Revenue is an amount that adds up across orders, so a bar of the sum per region puts the six regions on one scale from zero for comparison. The figures will be in the chart and in its headline, which R checks. Amounts are not adjusted for inflation."}],"next":["Show it by year","Split revenue by channel","Revenue over time by region"]}
--- end of reply
[tool] Revenue is an amount that adds up across orders, so a bar of the sum per region puts the six regions on one scale from zero for comparison. The figures will be in the chart and in its headline, which R checks. Amounts are not adjusted for inflation. Added to the canvas.
   charts on the canvas:  Total revenue by region
======== 5. the selected chart changed in words
[analyst presses] Select on that card
[analyst types] Show the average revenue per order instead of the total.
--- call 4 (chaRt's own, step: 5. the selected chart changed in words) reply, word for word:
{"spec":{"family":"bar","x":"region","y":"revenue","fn":"mean","title":"Average revenue per order by region","subtitle":"All orders, 2022 to 2024","rule":"bar_or_dot"},"say":"The function changed from sum to mean, so each bar is now the average revenue of one order in that region, and I updated the title to match; the bars still start at zero.","next":["Use the median instead","Show it by channel","Average revenue per order over time"]}
--- end of reply
[tool] The function changed from sum to mean, so each bar is now the average revenue of one order in that region, and I updated the title to match; the bars still start at zero.
   that chart's title now:  Average revenue per order by region
======== 6. how many orders were late?
[analyst types] How many orders were late?
--- call 5 (chaRt's own, step: 6. how many orders were late?) reply, word for word:
{"ask":"No column says whether an order was late. Should I show how shipping_days is spread, or count orders above a number of days you give me, such as more than 5?","next":["Show shipping days as a histogram","Count orders with shipping_days over 5","Shipping days by region"]}
--- end of reply
[tool] No column says whether an order was late. Should I show how shipping_days is spread, or count orders above a number of days you give me, such as more than 5?
   charts on the canvas:  Average revenue per order by region
======== 7. apply the weights
[analyst types] Apply the weights.
--- call 6 (chaRt's own, step: 7. apply the weights) reply, word for word:
{"ask":"No column in this file holds weights, and a weighted average is not offered. Do you want total revenue by region instead, or did you mean something else?","next":["Show total revenue by region","Break average revenue down by channel","Show revenue spread by region"]}
--- end of reply
[tool] No column in this file holds weights, and a weighted average is not offered. Do you want total revenue by region instead, or did you mean something else?
======== 8. Write headlines for one chart (its card's Headline)
[analyst presses] Headline on the first chart's card
--- call 7 (chaRt's own, step: 8. Write headlines for one chart (its card's Headline)) reply, word for word:
{"charts": [{"id": "c1", "headline": "South orders average the most revenue at 965, North the least at 884.", "summary": "Across these 3,000 orders, mean revenue per order is highest in South (965) and lowest in North (884); South's figure is 1.09 times North's. The other four regions, East, Central, Québec and West, sit between 906 and 920. The pooled standard deviation within regions is 1190, far larger than the gaps between regions."}]}
--- end of reply
--- call 8 (chaRt's own, step: 8. Write headlines for one chart (its card's Headline)) reply, word for word:
{"charts":[{"id":"c1","headline":"South orders average the most revenue (965), North the least (884).","summary":"Mean revenue per order is highest in South (965) and lowest in North (884). South's mean is 1.09 times North's, across these 3,000 orders. The pooled standard deviation within regions is 1190."}]}
--- end of reply
[tool] Wrote the headline and summary for 1 chart.
   headline kept:  South orders average the most revenue (965), North the least (884)
======== 9. one design call (its reviews included in the cap)
[analyst presses] Design on the first chart's card
--- call 9 (chaRt's own, step: 9. one design call (its reviews included in the cap)) reply, word for word:
{"code":"d2 <- mutate(d, region = fct_reorder(region, revenue))\nggplot(d2, aes(x = revenue, y = region)) +\n  geom_col(fill = tok$accent, width = 0.66) +\n  geom_text(aes(label = label_comma(accuracy = 1)(revenue)), hjust = -0.2, colour = tok$text, size = 4.2, family = tok$body_family, fontface = 'bold') +\n  scale_x_continuous(expand = expansion(mult = c(0, 0.1))) +\n  labs(title = label_wrap(44)(txt$title), subtitle = label_wrap(70)(txt$subtitle), caption = txt$caption, x = NULL, y = NULL) +\n  theme_minimal(base_size = tok$base_size, base_family = tok$body_family) +\n  theme(\n    plot.background = element_rect(fill = tok$ground, colour = NA),\n    panel.background = element_rect(fill = tok$panel, colour = NA),\n    panel.grid = element_blank(),\n    panel.border = element_blank(),\n    axis.text.x = element_blank(),\n    axis.ticks = element_blank(),\n    axis.line.y = element_line(colour = tok$text, linewidth = 0.5),\n    axis.text.y = element_text(colour = tok$text, size = 11.5),\n    plot.title.position = 'plot',\n    plot.caption.position = 'plot',\n    plot.title = element_text(family = tok$title_family, face = tok$title_face, colour = tok$text, size = 19, hjust = 0, lineheight = 1.05, margin = margin(b = 8)),\n    plot.subtitle = element_text(colour = tok$muted, size = 13, hjust = 0, lineheight = 1.1, margin = margin(b = 24)),\n    plot.caption = element_text(colour = tok$caption, size = 10, hjust = 0, margin = margin(t = 18)),\n    plot.margin = margin(20, 24, 16, 20)\n  )","motion":"rise","say":"A ranked horizontal bar chart in the single accent colour, with values written at the bar ends, the value axis and grid removed, and a zero line as the only axis."}
--- end of reply
--- call 10 (chaRt's own, step: 9. one design call (its reviews included in the cap), 1 picture(s) sent) reply, word for word:
{"ok": true, "say": "The bars start at zero and are sorted, and the values are written at the bar ends. The legend, grid and axis numbers are gone, so nothing competes with the bars and no text is clipped or touching. The single accent colour is used consistently, so I would print it as it is."}
--- end of reply
======== 10. the report
```

The report from that session (written, then read as text): the file "orders.csv: 3,000 rows and 22
columns, read as UTF-8. Read with '-99' as missing."; the fields, with Values that mean missing and
What one row is "confirmed" by "the chat; confirmed by the analyst" (the run was before that wording;
it said "the chat"); one chart, "Average revenue per order by region", its headline by "the model,
checked"; "Model calls this session: 10, 2 of them the setup chat's (its tokens are not recorded).
chaRt's own calls cost about $0.1073 at the profile's prices."; the decision log with the six field
events and "Download the report"; the limits.

What the run shows, beyond the two points at the top:

- The interviewer proposed -99 and "one order" and said both wait for Confirm; R applied neither
  before the press. Its second reply wrote a figure ("3000 distinct values", the count of order ids in
  the profile it is given); the chat showed it as written, with no note.
- The first headline reply failed R's checks and was repaired once (call 8, `repair TRUE`); the
  repaired headline is the one shown.
- The design's review looked at the picture (one picture sent, `APP_DESIGN_IMAGES = "all"`, a bar
  chart of an aggregated table) and passed it.

## Documents

- `README.md`: the five-minute path for the three pages, the gated values and "Apply them to this
  file", the report (step 6); the folder table with the shared files, `R/fields_chart.R`,
  `R/model_chart.R`, `R/report_chart.R`, `www/chart_calls/`, the two reflex files, the two style
  sheets, `tests/contract.R` and `tests/reference.R`.
- `STATUS.md`: one page. What is true, with the ruling 1 gap; the counts; what was seen and by whom
  (this live run; Part B's look in the in-app browser with a stand-in); what nobody has seen.
- `DESIGN.md`: the file table (§12) and §21, chaRt on the engine.

**Proposed root `CLAUDE.md` row** (not edited; for the manager):

| `chaRt/` | Publishable charts from a data file, on the DrSvyR engine: four gated fields (the file, values that mean missing, text columns read as numbers, what one row is), one chat, chart specs drawn by one R renderer, the export zip and a report. Read `chaRt/DESIGN.md` (§21 for the engine) and `chaRt/STATUS.md` first. Its own code: `app.R`, `R/fields_chart.R`, `R/model_chart.R`, `R/report_chart.R`, `R/ui.R`, `R/spec.R`, `R/data.R`, `R/theme.R`, `R/reflexes.R`, `www/chart.css`, `www/reflexes/chart.md`, `www/chart_calls/`. `probe/` is a separate app published once at work. Test: `Rscript --no-init-file tests/smoke.R` from inside `chaRt/`, then the same with `CHART_SMOKE=heavy` (no API calls); `tests/llm_check.R` makes live calls |

## Line counts: `app.R` plus `R/*.R`

| | Shared | Own | Total |
|---|---|---|---|
| Before T5 (`3f9414a`) | 0 | 14,837 | 14,837 |
| After Part B (`129832d`) | 1,188 | 14,799 | 15,987 |
| Now | 1,188 | 14,956 | 16,144 |

Before T5 chaRt had no shared file: its `R/llm.R` (407 lines) and `R/ui_shell.R` (139) were its own.
The shared files now are `R/chat.R` 336, `R/fields.R` 315, `R/llm.R` 293, `R/shell.R` 210,
`R/report.R` 34. Part C added 157 lines of chaRt's own: `R/report_chart.R` 115, `R/ui.R` +34
(4,752 to 4,786: the reapply sentence and button, the refused dictionary, the report's button and
handler), `R/fields_chart.R` +5, `app.R` +3 (the prices).

## Tests

Fast and heavy from one frozen copy of `tests/smoke.R`, one after the other, on the final code:
`[fast] 689 of 689 checks passed.` (exit 0) and `[heavy] 35 of 35 checks passed.` (exit 0).
Part B ended at 685 and 35. The four new checks are all in the fast run:

- **T5-8** (ruling 2): a dictionary whose code is 41 characters is refused; the data, the dictionary
  and the fields are unchanged; the card's note and the chat say why.
- **T5-9** (ruling 3): -99 confirmed for `orders.csv`; another file of the same name (one more row)
  makes it out of date, not applied, the file read without it, the card stale with the sentence and
  "Apply them to this file"; the press applies it as the analyst's; the same file read again keeps it.
- **T5-10**: the report's sections from a state with a chart, calls, a pressed button and a proposed
  row: the file's shape, the fields and their setters, the chart by title with "the model, checked",
  the calls with the setup chat's counted and the cost computed from the profile's prices, the log
  with the button, both limits sections; no cell of the file; a table id on the canvas left out.
- **T5-11**: the canvas's button is drawn; its download is a report, logs the press, and a key pasted
  for the session and carried by a logged text is scrubbed to `[key]`.

The other tools were not run: no shared file changed in Part C. The contract test (T5-1) passes with
twelve rules, and the reference is rebuilt identically (T5-2).

## BLOCKING

None. No number R computes changed (T5-2: `tests/reference.rds` rebuilt identically), and no request
of the four calls changed: the report reads what the session holds and sends nothing, and the live
run wrapped the transports without changing what they send. `R/spec.R`, `R/data.R`, `R/theme.R`, the
lint, the guard, the design checks and the export are untouched. What may leave the machine is
unchanged; the report is written on the analyst's own machine by their press.

Waiting for Kevin: ruling 1 (a proposal over a confirmed gated value).
