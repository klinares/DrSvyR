# svysegment Phase 4: the report, Start here, and hand-over

Read `manager/QUEUE.md` and any `answers_*.md` newer than your Phase 3 report. This phase adds
what the report still owes the reader, shortens Start here, and writes the notes Kevin needs to
deploy at work. No new kinds of model call.

**The total must end at or below where Phase 3 ended.**

## 1. The report

Everything below is written by R from `state` and the session log. None of it is drafted by a
model.

1. **Beside each domain's result:** the analyst's hypothesis for it, in their words, labelled as
   the hypothesis stated before the comparison was shown.
2. **A "How the groups were compared" section:**
   - how many variables were examined (every Add, including those removed), and how many are
     shown;
   - one sentence saying that tests are adjusted for the pairs within a variable and not for the
     number of variables examined;
   - for every domain shown, its recode: old values to new groups, values excluded with their
     interview counts, the Not stated count, and whether the map was written by the analyst or
     proposed by the model and approved.
3. **A "Changes to the battery" section,** only when items were dropped: each item, the reason
   the analyst gave, and the count in use before and after.
4. **The design statement** already comes from `design_words()`. Add, for the `interviewer` and
   `groups` kinds, the workload or group facts from the design checks (number of PSUs, fewest,
   median and most interviews, degrees of freedom).
5. **Under a quota:** the visible label of the estimator toggle already reads "model-based".
   Leave the internal key and the CSV values, and keep the note that says so.
6. Check the report builds, and reads sensibly, with no domains, with no key, and with every
   drafted paragraph unreviewed.

## 2. Start here and the header

- Remove the prompt card, the reflexes card and the example-prompt builder
  (`help_prompt_card()`, `help_reflexes_card()`, `help_example_prompt()` and whatever only they
  call).
- Rewrite the steps to match the app as it is: Project, Design (three kinds and the quota box),
  Items, Review, then the Workspace's four cards and the chat. Keep it short and for a lay
  reader. Update the flowchart or remove it if it no longer earns its lines.
- State plainly: the analyst makes every decision; the chat explains and drafts; no respondent
  record reaches a model; drafted paragraphs are marked until reviewed.
- The header tagline ("with margins from the survey's own design") must be true for all three
  kinds and under a quota. Reword it once, without a call to `design_words()`.
- Fill nothing in `KEY_INSTRUCTIONS`; that is Kevin's to write for his office.

## 3. Housekeeping

- Run the unused-definitions check again and delete what it finds. Every `help_box()` key must
  exist and be used.
- `README.md`: screens, settings (`SVYSEGMENT_LLM`, `WISE_LLM$format`), packages, the one
  download.
- `tests/`: keep both reference files and their make scripts.

## 4. Hand-over notes: `manager/HANDOVER.md`

For Kevin, plain and short:

1. What changed since the app he knew, in ten lines.
2. Packages the app needs now, and any removed.
3. Connect settings (connections per process, and anything else that matters).
4. What to set at work: the endpoint and model ids in `WISE_LLM`, the key source,
   `APP_CLASSIFICATION`, `KEY_INSTRUCTIONS`.
5. What was tested and how; what was **not** tested (the work endpoint, the work server, a real
   phone file, the review step with a strong model).
6. A click-through of under 25 steps on the demo that touches every card, the chat, a refused
   recode, an exclusion, the review step and the download, for each of: documented design, and
   interviewer design with the quota box ticked.
7. Known limits, including: intervals treat weighting adjustments as fixed; interviewer
   clustering is not sample clustering; tests are not adjusted across variables examined.

## 5. Tests

1. Everything earlier passes; both references are still reproduced.
2. The report for a session with two domains (one with an exclusion, one proposed by a stubbed
   model call), one removed domain and one dropped item contains: both hypotheses, "3 variables
   examined", the exclusion with its count, "proposed by the model", and the dropped item with
   its reason.
3. The report for the `interviewer` kind with the quota box contains the workload facts and
   "model-based", and does not contain "margin of error".
4. Start here builds with no reference to the removed cards.

## 6. Report: `manager/phase4_report.md`

Commits; lines per file and the total; what was deleted; each test; where this prompt did not
match the code; questions. Then stop.
