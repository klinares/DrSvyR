# A sample size and allocation planner: design for approval

Written 1 January 2027. Nothing is built. It is candidate 1 of `planning/TOOL_IDEAS.md`.

**Status: not to be built now.** Kevin's answer on 1 January 2027, when asked whether to start.
He added that applied sampling is handled elsewhere, so this tool is out of scope. Kept as a record only.

## What the analyst gets

A one-page plan to take to a budget or design meeting: how many completed interviews are needed
for a stated margin of error, how they are spread over strata, how many cases to release to the
field, and the margin of error each reporting group would get. Every number is computed by the
tool. The AI assistant interviews the analyst, proposes starting values with a reason, and
explains the result; it writes no number.

Working name: `svysample`, beside `svysegment` and `svymeasurement`. The name is yours to choose.

## What it asks

One stage, one Approve, as in the template.

| Field | Kind | Note |
|---|---|---|
| The estimate that matters most | a proportion or a mean | Sets which formula is used |
| Its expected value | number, or "Not known" | For a proportion, "Not known" means 50 percent, the safe case |
| Margin of error wanted, and confidence level | number; 90, 95 or 99 | Half-width, in percentage points for a proportion |
| Population size | number, or "Large" | Applies the finite population correction when given |
| Strata and their population counts | a small table the analyst pastes or uploads | Optional. Counts only; no respondent file is ever read |
| Spread within each stratum | number per stratum, or "Not known" | Needed only for Neyman allocation; "Not known" rules that option out |
| Smallest sample any stratum may get | number | A floor, so small strata can be reported |
| Design effect expected | number, or proposed | The assistant may propose one from a technical report the analyst supplies, quoting the page |
| Response rate and eligibility rate expected | two percentages | Turn completes into cases to release |
| Reporting groups and their share of the population | optional table | For the margin of error each group would get |

## What it computes

All with functions that are installed and whose arguments I checked (PracTools 1.7.5, by the
authors of the library's main text on this subject):

- Sample size for a margin of error: `nPropMoe()` for a proportion, `nContMoe()` for a mean.
- Allocation to strata: `strAlloc()` with proportional, Neyman, or cost-constrained allocation.
  The floor per stratum is applied by the tool and the rest re-allocated; that step is the tool's
  own code and needs its own tests.
- Inflation for the design effect, then for response and eligibility, to give cases to release.
- For each reporting group: the completes it would receive and the margin of error that gives.
- A sensitivity table: the same plan recomputed with the design effect, the response rate and
  the expected value each moved up and down. This is the part that stops false comfort.

## What it shows

1. The plan in one table: stratum, population, completes, cases to release, margin of error.
2. The sensitivity table.
3. A figure: margin of error against sample size, with the chosen point marked.
4. Plain sentences saying what the plan assumes and what would break it.
5. A report to download, with the decision log, as the other tools have.

## Skills it would load

Drafted from the library, one home per rule, as in QuestionR:

| Skill | Drawn from | Note |
|---|---|---|
| Choosing a margin of error and the estimate to design for | D441, D151 | |
| Design effects: where one comes from and how to borrow one | D441, D332 | |
| Allocation: proportional, Neyman, floors | D441, D332 | |
| Response and eligibility rates in planning | D441 | Thin; to be checked when drafted |

D441 is the purchased textbook and holds 247 of the passages on these topics; the next document
holds 30. The skills can be written from it, but the tool can show its reference only, never its
text. That is a real dependence on one source, and the Methodology page should say so.

## What it will not do

- No cluster or multi-stage design in the first version. The design effect stands in for it,
  entered as one number. `clusOpt2()` exists for a later version.
- No cost model beyond a cost per complete by stratum.
- It does not draw a sample, and it does not check that the population counts are right.
- Power for comparing two groups or two waves is left out at first (`nProp2sam()` exists).

## How it would be built and tested

- Copied from `template/`; the eight shared files untouched. Own files: the fields, the tool's
  computations, its page, its reflexes and skills.
- Tests with no model call: each computation against a worked example from the library, the floor
  and re-allocation against cases worked by hand, and the contract test.
- No paid call is needed to build it. One rehearsal on Haiku 5.5 at the end, with your yes.
- My estimate is two working sessions to a tool you can try, a third for the Methodology page,
  README and website. That is judgement, not a measurement.

## Decisions for you

1. Build it now, or after the four existing tools have been measured at work? The argument for
   waiting is in `TOOL_IDEAS.md`. The argument for now: it can be built and tested here without
   paid calls, which is not true of the measurements.
2. The name.
3. Whether the first version includes clusters. I recommend not.
4. Whether a proposed design effect may come from the library when the analyst has no technical
   report, or only from a document the analyst supplies. I recommend the second: a design effect
   borrowed from a different survey is the most common way these plans go wrong.
