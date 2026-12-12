# Answers to phase T7

Kevin's ruling, 2026-12-12: "Yours, not R's facts." You were right to stop.

## The rule, in chaRt

A number in an interviewer reply passes only if it is one of:

1. a confirmed field value;
2. a value proposed and waiting for Confirm;
3. a number in something the analyst typed in the chat this session.

A figure that is only in FACTS, the system prompt or the tool's own data (counts,
distinct values, means, rows) fails. "order_id has 3000 distinct values" fails;
"I'll propose -99" after the analyst typed "-99 means missing" passes.

## How to build it

1. **Template first:** add one optional argument to `mod_chat_server()`, as you
   proposed (name it `evidence`, default NULL). NULL means the check is exactly what
   it is now. A function means `function(state)` returns the numbers a reply may
   use, and the check uses those in place of the prompt, FIELDS, FACTS and the
   messages. The retry and "No usable reply" stay as they are; no new path.
2. Add a contract rule or smoke check in the template: with `evidence` NULL, the
   check's inputs and results are unchanged (show it fails if the default is
   broken). Copy the shared files to all four tools, byte for byte.
3. **chaRt** passes an `evidence` function covering items 1 to 3 above. Read the
   analyst's words the way `analyst_words()` already does. Nothing else in chaRt
   changes; its own turn keeps its checks.

## What must not change

No estimate, no prompt, no request; every saved reference reproduces (svysegment's
two, QuestionR's prompts, SurvAI_Expert's requests on both profiles, chaRt's
`tests/reference.rds`). No new package or file outside `template/manager/`. No live
model call.

## Tests and report

Add to chaRt's smoke test: the two examples above, a reply naming a value waiting
for Confirm (passes), and a reply stating a FACTS-only count after the analyst
typed nothing numeric (fails, retried once, then "No usable reply"). Run all five
smoke tests, chaRt fast then heavy. Append to `phaseT7_report.md`, update
`chaRt/STATUS.md` and `DESIGN.md` §16 or a new §17. Commit on `template-engine`.
Do not push or merge. Then stop.
