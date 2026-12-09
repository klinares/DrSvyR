# svysegment Phase 4 report: the report, Start here, hand-over

2026-12-09, Claude Code. No model calls. `R/engine.R` was not edited. Nothing has been pushed.
There were no answer files when Phase 4 started. `answers_phase3.md` arrived while it was under
way. Its two hand-over additions are in `HANDOVER.md`; its changes to DECISIONS are Phase 4b, as
it says.

## Commits (branch `phone-workspace`)

1. `svysegment phase 4: hypotheses, recodes, variables examined, battery changes and workload in the report`
   (`R/results.R`, `R/ui_workspace.R`, `R/ui_data.R`)
2. `svysegment phase 4: a shorter Start here; the tagline true for every design` (`R/ui_help.R`,
   `app.R`, `R/ai_reflexes.R`, `www/ai_reflexes.md`)
3. `svysegment phase 4: README screens, settings and the one download`
4. `svysegment phase 4: smoke tests for the report and Start here`
5. `svysegment phase 4: report and hand-over` (this file, `HANDOVER.md`, `QUEUE.md` as the
   manager left it, `phase4_prompt.md`)

## Lines per file (`app.R` and `R/*.R`)

| File | Phase 3 | Phase 4 |
|---|---:|---:|
| R/results.R | 1,296 | 1,343 |
| R/ui_help.R | 352 | 151 |
| R/ui_workspace.R | 1,165 | 1,166 |
| Every other file | 5,451 | 5,451 |
| **Total** | **8,264** | **8,111** |

153 lines below where Phase 3 ended.

## 1. The report

All of this is written by R from `state`; none of it is drafted by a model.

1. **The hypothesis.** Under each domain's heading: "Hypothesis, as the analyst stated it
   before the comparison was shown: …", in the analyst's words.
2. **"How the groups were compared"**, which appears once at least one variable has been
   examined:
   - "N variables examined (every one added, including any removed); M shown.";
   - the sentence on adjustment: within a variable, not across variables;
   - for each domain shown, a table of each new group with the values it took, the excluded
     values with their interview counts, and Not stated with its count;
   - a caption saying whether the map was written by the analyst or proposed by the model
     and approved by the analyst.
3. **"Changes to the battery"**, only when items were dropped: the items, the reason given,
   and the count in use before and after.
   - **Storage:** the drop is now stored as a small table in `state$item_drops` (items,
     reason, count before), written before card 1 is cleared so the count before survives.
   - **Its other use:** the chat's DECISIONS line is built from the same table.
   - **Reset:** a new file clears it, and the count of variables examined.
4. **Workload for the interviewer and groups kinds.** A table after the design statement:
   - the number of interviewers or random groups;
   - the fewest, median and most interviews in one;
   - the degrees of freedom the intervals use.

   It is computed from `state$design_dat` and `state$measure`, so it also covers the groups
   kind, whose checks do not list the fewest, median and most.
5. **Under a quota**, nothing changed: the toggle's label reads "Model-based", the key and the
   CSV values stay, and the note says so.
6. **Edge cases**, each built and read:
   - **No domains:** P2-6, and the battery section is absent.
   - **No key:** no drafted prose; this is every report the tests build without one.
   - **Every drafted paragraph unreviewed:** all six are marked (P4-2).
   - **Reading the new sections as text:** the recode tables list cut variables as
     "16-29: 16; 17; …; 29", long for ages but complete.

## 2. Start here and the header

- **Deleted:** `help_prompt_card()`, `help_reflexes_card()` and `help_example_prompt()`, and
  what only they used: `help_models()`, the flowchart (`help_flowchart()`, `help_step()`,
  `help_arrow()`) and its CSS (`help_css()`).
- **The flowchart's place** is taken by **"Who decides what"**, which states plainly:
  - the analyst decides everything;
  - R computes every number and decides which groups differ;
  - the chat explains and drafts and cannot press a button;
  - no respondent record or standard error reaches a model;
  - drafted paragraphs are marked until reviewed.

  It links `ai_reflexes.md`.
- **"Using the tool"** now has six steps: Project, Design (the three kinds and the quota box),
  Items, Review, the Workspace's four cards and the chat, and Download with the review.
- **"What this tool does"** speaks of intervals rather than "margins from the design", and
  says quota samples get model-based intervals. Its fourth paragraph moved into the new card.
- **"Best practices"** lost the stale "Model screen" reference and gained "Write the
  hypothesis before the comparison".
- **The tagline** now reads: "Respondent types in a survey battery, compared across groups,
  with intervals built from how the survey was collected." It is true for every kind and
  under a quota.
- **`KEY_INSTRUCTIONS`** is untouched.
- **`tests/llm_check.R`** used `help_example_prompt()`. It now builds the same two-question
  example itself.

## 3. Housekeeping

- **Unused definitions:** none found after the deletions, and no name is defined twice. All
  24 `help_box()` keys exist and are used.
- **`README.md`:**
  - the screens, with the design kinds, the quota box and the chat;
  - the settings: `WISE_LLM_WORK`, `format` and `SVYSEGMENT_LLM`;
  - the one download and its review step;
  - the Start here row of the file table;
  - the package list was already right.
- **`tests/`:** both reference files and their make scripts are kept.

## 4. Hand-over

`manager/HANDOVER.md` has the seven parts asked for, plus the manager's two additions from
`answers_phase3.md`:

- that the chat has never been run against a real model, and how to run `llm_check.R` first;
- that the number check cannot catch a true figure in a wrong sentence.

Each click-through has 20 steps (A, documented) and 12 (B, interviewer with the quota box). I
have not walked them in a browser: no browser has been run since Phase 3, and the chat steps
need a key.

## 5. Tests (`Rscript --no-init-file tests/smoke.R`, no model calls)

The full run passed (exit 0). The full search took 144 s: the machine is back to its Phase 2
speed, which confirms the Phase 3 finding that the slowdown was the machine.

- **P4-1.** Everything earlier passes, and both references are reproduced (P1 and P2-2).
- **P4-2.** A report with two domains, a third examined and removed, and one item dropped.
  The session is built from objects the smoke test already has, not driven through the
  module: estratosec has its last value excluded and an analyst-written map, and q2 has a
  map "proposed by the model, approved by the analyst". P3-5 already checks that a stubbed
  proposal reaches Apply with that label. The report contains:
  - both hypotheses;
  - "3 variables examined" and "2 shown";
  - the excluded value's count;
  - both kinds of map;
  - sd5new2 with its reason.

  A report without a drop has no battery section. With a summary, a what-it-does-not-answer
  paragraph and two domain readings, all unreviewed, all six paragraphs are marked.
- **P4-3.** The interviewer report with the quota box contains:
  - "Number of interviewers", "Fewest interviews in one", "Most interviews in one" and the
    degrees of freedom;
  - "model-based";
  - no "margin of error";
  - and the documented report has no workload table.
- **P4-4.** Start here builds, the deleted functions no longer exist, the removed cards'
  text is gone, and "Who decides what" is there.

## Where this prompt did not match the code

1. **Degrees of freedom: 81, not 83.** On the demo's interviewer design, `survey::degf()` of
   the replicate design gives 81 for 84 interviewers; the design check prints 83
   (interviewers minus one). The intervals use 81, so the report prints 81, labelled "the
   degrees of freedom the intervals use". Nothing statistical changed. The 2. Design screen
   still shows 83, so the two screens disagree.
2. **Workload for the groups kind.** The design checks hold the fewest, median and most
   interviews for the interviewer kind only, so the report computes all of them from the
   design frame for both kinds.
3. **"The count in use before and after".** The state did not keep the count at the time of
   a drop; `item_drops` now does.

## Questions (none BLOCKING)

1. **Should the 2. Design screen's "Degrees of freedom" row show the replicate design's
   figure (81 here)** rather than PSUs minus one (83), so the two screens agree? It is a
   display change; I have not made it.
2. **Long cut recodes.** The recode table lists every source value of a cut variable. Should
   cut variables print the cut points instead ("16-29: 16 to 29")?
