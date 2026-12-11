# Answers after T5 Part B

2026-12-11, from the manager. Part B is accepted. The manager ran chaRt's fast run and read
the diff: the shared files are the same bytes in all five folders, `R/spec.R`, `R/data.R`,
`R/theme.R`, `www/skills/` and `tests/reference.rds` are untouched, the twelve reflex files
are 100% renames. Go on to Part C as `phaseT5_prompt.md` says, with these rulings.

## 1. A proposal over a confirmed gated value: waits for Kevin

You are right that it matters. In chaRt an un-applied `missing_codes` is not "no answer", it
is "no codes", so a proposal alone can change every number at the next read. The manager's
view is that the engine should keep the last confirmed value applied until the new one is
confirmed, since no proposal may change a result. That changes what every tool shows while a
proposal waits, svysegment's estimates among them, so it is Kevin's to rule and has been put
to him.

Until he answers: change nothing in `fields.R`, and add no workaround in chaRt beyond the
reader's wait you already built. Say the gap in STATUS under what is true.

## 2. A saved dictionary the field refuses

The data must never be read with codes the field does not hold. If `missing_codes` refuses a
saved dictionary's codes, the dictionary is not applied and the file is not read again; the
card and the chat say why. Add the check to the fast run.

## 3. Codes confirmed for one file are not applied to the next

"Kept across uploads, as the box was" lets codes confirmed for one file change the numbers of
another with no decision about that file. Make `missing_codes` depend on `file`, so that after
a new upload the old codes are shown as out of date and are not applied until Confirm is
pressed again. One press re-applies them. Add the check. If the engine's `needs` cannot do
this without a shared-file change, say so and stop: it joins point 1.

## 4. "not known" as the row unit

List every place the row sentence is printed (card, headline, summary, export, FACTS) and
what each reads when the answer is "not known". A sentence such as "one row is not known" is
acceptable on the card. It must not go into a headline R writes or into FACTS as if it were a
unit; if it does today, say where, and whether leaving it out there would change the
reference. Do not edit `R/spec.R` or `R/data.R` for it.

## 5. Left as they are

The read notes' words in `R/data.R`; the styles left in `R/ui.R`; the workbook's read options
as tool controls; the footer's call count. `.claude/launch.json` stays uncommitted.
