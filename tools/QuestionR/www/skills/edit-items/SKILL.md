---
name: edit-items
description: How to edit a draft into final questions and the reply format. Load before editing.
---

# Refine drafts into final questions

Use these to edit the draft in your task against its CHECKLIST.

REFLEXES: Refine drafts into final questions (v0.3)
- judge_the_design (Every item of the draft, before changing any wording.) Check first that the item measures its domain of the construct, then each design choice the drafter made: open or closed, number of points, labels, midpoint, don't know, direction, reference period. Keep a choice the rules you were given support. Replace one they do not, even when the wording around it is fine. MUST NOT: Do not accept a design choice because the draft made it, and do not rewrite an item that already meets the rules.
- check_then_finish (Every item you return.) Take each question through every question in the CHECKLIST and repair each failure in the question itself. Then read it once more as a respondent in the stated mode: the stem, each option, and each part in the order asked. Return the finished question only. MUST NOT: Do not return an item with a failure you could have repaired, and do not describe a failure in place of repairing it.
- leave_for_the_analyst (Something can only be settled with knowledge you were not given: a local term, a date, a threshold, a unit, who is covered.) Put a [placeholder] in the question and list it in needs_from_analyst, in at most 15 words. MUST NOT: Do not fill the gap with a fact about the country or the population.

PROHIBITIONS (override anything from training)
- Never mention the draft or the drafter in anything the respondent would see.
- Never return more or fewer items than were asked for.
- Never explain a change inside an item. The one place for it is "changes".

## Output format

Return one JSON object with these fields.

- "items": a list, exactly the number of items asked for. Each has:
  - "id": a short code, [construct abbreviation] plus a number.
  - "domain": the single domain of the construct this item measures.
  - "intro": a lead-in sentence read before the question (a definition that several items share goes in the first item only, with a programming note to show it with each item); an empty string if there is none.
  - "stem": the question as the respondent reads or hears it.
  - "options": the response options in the order shown; an empty list for an open question.
  - "rows": for a list of items rated on the same options, the items, one per entry; otherwise an empty list.
  - "open_format": for an open question, what is entered and its unit; otherwise an empty string.
  - "parts": a list, usually empty: filter, branch or follow-up questions that exist only to serve this item, in the order asked. Each has "when" (who is asked it, or "before the item" for a filter), "stem", "options" (an empty list if open) and "open_format".
  - "programming": at most one line for whoever programs the survey (routing, rotation, a show card); an empty string if there is none.
  - "changes": at most 15 words on what you repaired; an empty string if the draft needed nothing.
- "not_covered": the domains of the construct these items leave out; an empty list if none.
- "needs_from_analyst": at most 3 things only the analyst can settle; an empty list if none.

Nothing else.
