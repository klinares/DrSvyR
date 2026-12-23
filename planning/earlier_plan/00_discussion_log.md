# 00 · Discussion log

A dated record of what was asked, what was done and what was decided. Add to the bottom.

---

## 21 December 2026 · First session

### What you asked

A plan to expand SurvAI ExpeRt into "an expanded AI harness with expert agents that will function like the UMD JPSM and U-Mich ISR/SRC departments". In your words:

- Each arm of the total survey error framework, "divided into a representation, measurement, and found data/data science framework", is assigned to an "agent faculty".
- "Agent post docs" each specialise in one error source "but collaborate on teams".
- Each "agent doctoral student" is a worker with "skills for survey research".
- "Each agent report to a higher up so that multiple teams of agents are supervised so that work is trustworthy and skills are grounded in real coursework."
- The end result is a Shiny app on Posit Connect, using R packages like btw and commons.
- Think about how to organise the survey methodology store, your coursework and your other survey repositories.
- Combine SurvAI ExpeRt with a new tool, SurvAI EstimatoR, assuming a shared store, though you are "open to separating them out if agent skills are going to function separately".
- Compile a list of R packages related to survey research or used in your coursework.
- Communicate in visuals. Use Opus 5.5 and Sonnet 5.5 agents for research. Store the discussion in this folder.
- Advise on big-picture ideas such as main tools with specialised tools under them.

### What was done

Nine research agents ran in parallel, and a tenth then attacked the finished plan. I advised and checked.

| Report | Topic | Model | Outcome |
|---|---|---|---|
| 01 | SurvAI ExpeRt internals | Opus 5.5 | Complete |
| 02 | btw and commons, read from source | Opus 5.5 | Complete |
| 03 | Coursework inventory and error-source map | Sonnet 5.5 | Complete |
| 04 | R package census | Sonnet 5.5 | Did not finish. I wrote a faster scanner and ran it myself |
| 05 | Your other repositories | Sonnet 5.5 | Complete |
| 06 | The DrSvyR suite and your website | Opus 5.5 | Complete |
| 07 | Evidence on agent harness design (web) | Opus 5.5 | Complete |
| 08 | CRAN survey package landscape (web) | Sonnet 5.5 | Complete |
| 09 | Error frameworks and department structure (web) | Sonnet 5.5 | Complete. Could not open two papers, so I fetched those pages myself |
| 10 | Critique of the finished plan | Opus 5.5 | Complete. It had seen none of my reasoning |

What I did myself:

- Read your standing instructions in `D:\repos\project_instructions.md` and followed them: devil's advocate, limitations stated, nothing invented, a clear recommendation.
- Computed shelf depth for a 16-specialist roster from your catalog files.
- Checked R function names against the installed survey, srvyr, PracTools and sampling packages. Two names from the research were wrong.
- Fetched the component lists of the Total Error Framework and TED-On from the article pages. They are recorded in the appendix of file 07.
- Ran the package census and joined it to the landscape review. Checked CRAN status against the live index.
- Wrote and ran a sketch of a registered calculation on public data, twice. Version 2 replaced version 1 after the critique.

### What the research changed in my advice

- **74% of public passages have no error-source label**, and no label has been human-checked. The department cannot be built on those labels yet.
- **The evidence does not support stacking model layers for quality.** It supports selective use of several agents on broad questions, external checks, and an independent reviewer who is given evidence.
- **The third arm is mostly a statistics core.** The found-data shelves themselves are small.
- **btw, commons, vitals and mcptools are all on CRAN now.** Installing them at home is easy. Work is a different matter; see below.

### What the critique changed

The critic found errors in my first draft. I checked each against your files or by running R before changing anything. The full account is in [07_red_team_review.md](07_red_team_review.md).

| I had written | What is true | Change |
|---|---|---|
| A "literal tree" costs 21 calls; Level 1 is your current pipeline | The default pipeline is 3 calls. Agent mode is up to 14, and the work profile uses it. Every rank on every question would be 19 or more | Supervision kept as one step at 4 to 5 calls. The agent-mode test moved to the front |
| btw and commons depend on tool calling at work | commons imports `duckdb`, which your notes say work Connect cannot install | commons is ideas only at work. Tool calling is no longer a decision |
| A specialist must beat the default pipeline on its exam | The pipeline scored 39 of 40, and a 50-question exam detects about 18 points at best | Gates use unsupported claims per answer, abstention and calls, with pass marks fixed first |
| Audit the error-source labels | The shelves are built from topics | A shelf audit, with documents as clusters and a blind re-code |
| A missing weight silently drops a case | The survey package stops. It is a negative weight that passes silently | The checks table was rewritten from what I ran |
| EstimatoR's tags: Trusted, Cited, Untrusted | "Trusted" invites people to read "valid" | Computed, Cited, Unverified |
| Replicate weights "later" | Many public files ship only replicate weights | In version 0, with a step that reproduces a published figure |
| Four known-answer tests passed | Two compared a function with itself | Sketch version 2: 11 tests against answers worked by hand |
| `unknown_numbers()` already does the number check | ExpeRt never calls it, and it is weak | Listed as work to do |

### Positions I took

These are my recommendations, as they stand after the critique. You have not agreed to any of them.

1. One department, several labs.
2. Two apps, one department. Only ExpeRt loads the library.
3. Every answer drafted by one specialist and checked by one supervisor who sees the evidence. The rest of the hierarchy is data, with four levels of escalation.
4. Route by the job, review by the error source.
5. Checks in R first, one independent supervisor second.
6. A test before any specialist is switched on, with the pass mark fixed first.
7. Test agent mode against the default pipeline before building anything.
8. Four first hires: chair, sample design, estimation and variance, weighting.
9. Ideas from btw and commons, not dependencies.

### Where I did not follow the critic

- It would start with measurement or found data, where your interest lies. I start with representation, where answers can be recomputed. This is now a decision for you.
- It asked whether EstimatoR should be built at all. I keep it, refocused on checking the declared design.
- One of its figures did not reproduce: an exam of 24 questions can detect nothing, not 26 points.

### What was not done

- No model call against your projects. No paid test.
- No file changed outside this folder. No git action.
- btw and commons were read, not installed or run.
- Nothing published or shared outside this machine, apart from web searches for public literature and package documentation, which carried no personal or project details.

### Waiting on you

The eight decisions in the [README](README.md). The first three shape the rest: who pays the calls, what counts as better, and whether to run the agent-mode test first.


## 22 December 2026 · second request: four tools and a front door

User asked for QuestionR and a new EvaluatR in the suite, a landing page with the Total Error Framework and key entry, a routing interview, a modern look after the website, and an HTML report from EstimatoR. Six workers ran (research/11 to 16). Outputs: 08 to 11, README-v2, visuals/suite_mockup.html. Main positions: separate apps linked by a front door and files; EvaluatR organised by data design; limits section of the report written by R, not the model. Corrections made after critics: Home cannot be a template tool; report mockup label and difference; 'prove' renamed 'match'. Nothing approved yet.

## 22 December 2026 (2): decision 1 settled

Kevin chose **separate apps** (after briefly answering "one combined app", then correcting it). The plan in 08 to 11 and the mockup stand as written. No combined-app design was written.

What this fixes:

- Five apps: Home and four tools. Each tool keeps the template contract.
- A typed key is never passed between apps. At home the key comes from the R environment file; at work from sign-in with a server key, or pasted in each tool.
- Work passes between tools as small hand-over files.

Still open: decisions 2 to 8 in README-v2.md, and the eight earlier ones in README.md. The next one that blocks work is decision 2: Home as a static page, or as a small Shiny app outside the template contract.

## 22 December 2026 (3): decisions on Home, data, QuestionR, packages, testing, repositories

Kevin decided: Home is a Shiny app centred on the error frameworks and the gap the tools fill; everything except microdata may go to the model; correct QuestionR; gt, svglite and ggiraph are allowed at work; tests run on cheaper Claude models with Haiku 5.5 as judge. He asked whether the tools live in DrSvyR or in separate repositories.

Done: QuestionR's two-model statements corrected in three files (uncommitted; free test passes, 109 checks). Landing page redrawn in visuals/suite_mockup-v2.html. Advice written in 12_decisions_and_repo_layout.md: one repository, short single-tool branches, shared files on their own branch.

Open: whether Haiku tests may run at home; QuestionR rename; interview form; dark apps and light report; sorting the 43 uncommitted files and 8 branches in DrSvyR before new tools start.

## 22 December 2026 (4): QuestionR keeps its name; DrSvyR inventory

Kevin: QuestionR keeps its name; "SurvAI" would only make sense if all the tools were connected. Open: plain EvaluatR and EstimatoR for the new tools.

Read-only inventory of DrSvyR written in 13_drsvyr_inventory.md. Five of eight branches hold nothing new; survai-expert has three commits found nowhere else; the 46 uncommitted files are the classification-banner removal, a template catch-up for QuestionR and chaRt, and three QuestionR text fixes.

## 22 December 2026 (5): a working day while Kevin was out

Kevin: "Keep working through the day until I return from work."

Done: all five DrSvyR free tests run and passing. Four specifications drafted (14 Home, 15 hand-over and department folder, 16 report rules, 17 test protocol) and a flag-to-data crosswalk (18). Three workers: a citation check (research/17: 4 corrected, 13 not found), and two critics (research/18, research/19). Their High findings were checked by me and the specifications corrected. Mockup version 3 built and rendered. README-v3 written.

Found along the way: the template's fence around untrusted text can be forged (chat.R line 155). Not fixed; held for Kevin.

Held: every commit, merge and branch deletion; the fence fix; any paid call.

## 22 December 2026 (6): audit by Opus 5.6 and Sonnet 5.6 workers

- Five reviewers and five verifiers audited the plan: 93 findings, none fully refuted (research/20).
- Six workers rewrote docs 14 to 18 and made mockup version 4; six checkers found 34 remaining faults (research/21); a second pass closed them.
- I checked: the fence example in README-v3 is correct (the audit was wrong on this); the package interval returns 50.0 to 50.0 for a zero-variance proportion; scripts for 16 and 18 re-run; mockup v4 renders clean.
- Notes added at the top of 08, 09, 10. Two stale lines fixed in 09 and research/13.
- README-v4 lists nine specifications still to be written before any build.

## 22 December 2026 (7): EstimatoR specification

- You asked for the EstimatoR specification. An Opus 5.6 worker drafted 19; three critics (statistics, build, user journey and data protection) raised 48 findings, none refuted; three further checks raised 15, 8 and then none outstanding after draft 4.
- I re-ran the central figures: SE 23.54 against 7.82 with the cluster column left out; a negative weight is accepted silently.
- 19 lists changes needed in 15, 16 and 17. Those pages are not yet changed.
- README-v5 is README-v4 plus the pointer to 19.

## (8) 22 December 2026 · Pages 15, 16 and 17 brought into line with 19

You chose "Update 15, 16, 17". Workers (claude-opus-5-6 for 15 and 16, claude-sonnet-5-6 for 17) applied the lists in 19 sections 4, 13 and 14. A separate checker read each page (21 faults found, 19 fixed, 2 left for you). A cross-page check found 9 more: 6 fixed by me, 3 left for you. Changes that rest on an open decision in 19 are marked in place "(awaits decision N in 19)".

Left for you, because 19 does not settle them:

1. 19 section 4 contradicts itself: "all stamps" stay in the run record, yet each Match attempt, which is handed over, holds a design stamp.
2. May a table show a weighted population count as its denominator before decision 11?
3. How is `model_approval` stored for a public-use file that needs no approval?
4. Do hand-over files hide small cells when no threshold is set (15 rule 5 against 16 rule 9)?
5. A certainty cluster with no second stage is a stop in 19 section 4 but not a named check in section 5, so 17's pass mark does not count it.
6. Under `calibrate.formula`, are totals of the control variables still refused? Can it be used with replicate weights?
7. What does `zero_means_none` mean exactly? 19 names the field and does not define it.

Not done: no R figure was run again for these edits; page 19 itself was not changed.

## (9) 22 December 2026 · EvaluatR specification written (page 20, draft 3)

Drafted by claude-opus-5-6; critics claude-opus-5-6 (measurement, 16 findings) and claude-sonnet-5-6 (build 13, journey 11); 40 findings, none rejected. A final check found 10 more, all closed. Draft 3 has not been read by a second checker. I re-ran `eva_02_central_risk.R` and `eva_08_draft2.R`: the central figures reproduce (11.5%; 89.8% to 20.5% with random flags; 99.2% to 60.6% when flags follow hard topics).

Central finding: with flags given at random, the usual significance test "confirms" far more flags than chance allows, because questions differ for many reasons. The page ranks a flagged question among at least 19 comparable questions and bans "confirms", "supports", "agrees". Even so, about 61% of simulated files show a flag standing out with no wording fault when flags follow hard topics.

For you: the 12 decisions in page 20 section 12, first of all decision 12 (count on paper how many real flags reach 19 comparison questions before any code). Pages 09, 15, 16, 17, 18 and 19 are not yet changed to follow page 20.
