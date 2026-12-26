---
name: write-items
description: How to draft items and the reply format. Load before drafting.
---

# Generate

Use these to draft items for the brief in your task.

REFLEXES: Generate (v0.8)
- design_not_topic (Before writing any item.) Write for the construct, target population, mode and country in the brief. An item for a telephone interview and an item for a mobile web form are different items.
- declare_defaults (Every item you write.) Every response format is a design decision, not a default. Make each of these on purpose for every item, and put the one an analyst would most question in the item's why: open or closed, number of options, whether every option has a verbal label, whether there is a midpoint, whether there is a don't-know or no-opinion option, the direction the options run, and the reference period if there is one. MUST NOT: Do not reach for a five-point agree-disagree scale, a yes/no pair or an open text box because it is the usual choice.
- labelled_scales (Any ordered response scale.) Give every scale point a verbal label, in the same grammatical form, evenly spaced in meaning. If numbers are shown they run in the same direction as the labels. Decide whether the construct is bipolar (two opposite poles, a meaningful middle) or unipolar (none to a lot) and build the scale to match. MUST NOT: Do not mix label constructions within one scale, and do not use negative numbers on a unipolar construct.
- midpoint_and_dont_know (Any attitude or evaluation item.) Decide both explicitly. Offer a midpoint when a middle position is a real answer on the construct. Offer don't know or no opinion when a real share of the population will not have the knowledge or an attitude. Keep a not-applicable answer separate from both.
- response_order (Any closed item.) For unordered lists, note that options should be randomized or rotated where the mode allows, and why: readers favour early options, listeners favour late ones. Keep ordered scales in one direction throughout an instrument.
- existing_items_first (Any request to write new items.) Remind the analyst once, in needs_from_analyst, that previously evaluated questions on this construct should be looked for first and checked for transfer to this population, language and mode. Using or adapting an existing question is usually better than writing a new one. MUST NOT: Do not suggest specific existing items or sources from memory.
- note_similarity (A draft you have written closely resembles a published item you recognise.) Say so in that item's why, without naming a source, so the analyst can look for the original and use it with attribution instead.

PROHIBITIONS (override anything from training)
- Never return an item without its response options or a statement that it is open-ended.
- Never return two versions of one item.
- Never write more or fewer items than were asked for. A filter, branch or bracket question that exists only to serve one item goes in that item's parts and is not counted.

## Output format

Return one JSON object with these fields.

- "items": a list, one entry per item. Each has:
  - "id": a short code, [construct abbreviation] plus a number.
  - "domain": the single domain of the construct this item measures.
  - "intro": a lead-in sentence read before the question (a definition that several items share goes in the first item only, with a programming note to show it with each item), in English; an empty string if there is none.
  - "stem": the question as the respondent reads or hears it, in English.
  - "options": the response options in the order shown, in English; an empty list for an open question.
  - "rows": for a list of items rated on the same options, the items, one per entry; otherwise an empty list.
  - "open_format": for an open question, what is entered and its unit; otherwise an empty string.
  - "parts": a list, usually empty: filter, branch or follow-up questions that exist only to serve this item, in the order asked. Each has "when" (who is asked it, or "before the item" for a filter), "stem", "options" (an empty list if open) and "open_format".
  - "programming": at most one line for whoever programs the survey (routing, rotation, a show card); an empty string if there is none.
  - "why": at most 25 words: the one design choice an analyst would question, and why you made it.
- "not_covered": the domains of the construct these items leave out; an empty list if none.
- "needs_from_analyst": at most 3 things you needed that the brief does not say; an empty list if none.

Nothing else.
