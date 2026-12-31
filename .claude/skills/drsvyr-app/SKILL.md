---
name: drsvyr-app
description: Build or change a DrSvyR Shiny tool (svysegment, svymeasurement, QuestionR, Surv_ExpeRt in tools/SurvAI/, or a new one). Use before editing any tool's app.R, R/, www/ or tests/.
---

# Building a DrSvyR tool

The contract every tool meets is `template/manager/DESIGN.md`, sections 4 to 6. Read it
first; this skill does not repeat it.

1. **A new tool starts as a copy of `template/`.** Follow "Making a new tool" in
   `template/README.md`: rename the own files to `<tool>`, set `APP_TOOL`, delete `manager/`.
2. **Never edit a shared file inside a tool.** The shared files are listed in
   `template/README.md`. Change one in `template/` first, run the template's smoke test, then
   copy it into every tool. The contract test fails on any copy that differs.
3. **Fields.** Declare each in `APP_FIELDS` in `R/fields_<tool>.R`, with `ask`, `check` and
   `gated`. A check returns `character(0)` or the problems in words. Gate a field when its
   value changes estimates (a weight, a design). Read values with `field_value()`, write them
   with `field_set()`; never touch `state$fields`.
4. **R computes every number.** Give the chat what it may say through `tool_facts()`; the
   chat's numbers are checked against it.
5. **Reflexes.** The interviewer's manner is `www/reflexes/interviewer.md` (shared). The
   tool's own subject goes in `www/reflexes/<tool>.md`, in the same format, with no digits.
6. **Styles** go only in `www/<tool>.css`, every selector under `.app-tool-<tool>`.
7. **Finish with the tool's smoke test passing**, which runs the contract test:
   `Rscript --no-init-file tests/smoke.R` from inside the tool's folder.

The contract test cannot prove that a tool's computing code uses only applied values (a tool
could keep its own copy of an input). At every conversion the manager reads the tool's
computing code for this.

The repository's rules in the root `CLAUDE.md` still hold (no loops, `R/` holds only
definitions, no new parallelism, do not change estimates unasked).
