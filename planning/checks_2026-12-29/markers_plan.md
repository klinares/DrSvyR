# Plan for markers, hashes and short ids, before markdown_v2 is written

2026-12-29. Nothing in `store/markdown/`, `store/catalog/` or `store/export/` has been changed.
The plan was tried on the whole library by `store/build/library_store.R`, which writes to
`store/library/` only.

## The decision I need

Yes or no to the five rules below. With a yes, markdown_v2 is written this way; the catalog's
line numbers are then no longer what finds text.

## The rules

1. **A marker line before every passage**, in the same form as the page markers:
   `<!-- p D017.p0042 -->`. A passage runs to the next passage marker (or the end of the file).
   The catalog joins on the id in the marker. Lines can be added or removed anywhere without
   moving a passage.
2. **A hash of each passage's text in the catalog** (first 16 characters of SHA-256 of the text as
   the build cuts it). The build stops on a mismatch and names the passage. A formula or a code
   block is found inside its passage and carries its own hash; the build stops there too.
3. **Short ids.** Documents are numbered once, `D001` to `D473`, in a registry
   (`store/library/ids.csv`); a number is never reused and a new document takes the next one.
   Parts keep the numbers they have: `D017.p0042` (passage), `D017.s0004` (section),
   `D017.f003` (formula), `D017.c005` (code). The longest id has 10 characters; today's median
   is 59 and the longest 110. No folder, file or course name is in an id.
4. **The header keeps four fields**: `id`, `title`, `doc_type`, `checked` (how the document was
   checked). Course, course title, original file, checksum and converter move to
   `provenance.csv`, which only the Methodology tab reads. No table of the store has those columns.
5. **Page furniture is taken out of markdown_v2** (running headers, footers, page numbers: the
   6,594 lines the build already drops by line number). The furniture table stays as the record
   of what was removed.

## What I verified

| Check | Result |
|---|---|
| Passages whose text, read back by marker, equals the text cut by line number | 10,358 of 10,364 |
| The 6 that differ | each gained one or two lines that today belong to no passage (6 lines, 144 characters, in 5 documents) |
| Passages that overlap, or start inside a code fence | 0 |
| Formulas inside their passage's lines | 4,228 of 4,228 |
| Code blocks inside their passage's lines | 5,374 of 5,405; the other 31 name no passage and take the passage that holds them |
| Text outside every passage, furniture apart | the same 6 lines |
| Ids given twice | 0 |
| Document titles that name a course or a school | 54 of 473; the store carries a title without them |

The six orphan lines are listed by `store/library/all/marker_check.csv` (documents D015, D030,
D031, D044, D119). I would let them join the passage before them and record the six new hashes.

## What is judgement

- One marker per passage rather than an opening and a closing one. It is half the added lines
  and it is enough because passages cover the whole text. The cost: text typed between two
  passages later joins the earlier one, and only the hash says so.
- Numbered ids rather than random ones. They are easy to type back and show what is next to
  what. They also show how many documents there are, which I take to be harmless.
- Titles are cleaned by a pattern (course codes, school names). A pattern can miss a name it was
  not told about. The test checks the titles, values and cards of the slice, not all free text.
- Furniture out of the documents: it is the simplest way to stop depending on line numbers, but
  it means markdown_v2 is not a page-for-page copy of the PDF. The removed lines stay on record.

## Still open

- The figure descriptions to fence: 142 lines open with `Figure:`; the brief says 326. I need
  the rule you counted with before I fence anything.
- Which model made the November reading (for the `checked` field's wording).
