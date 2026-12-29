# Step 4: what the adjudication means for the full run

Written 2026-12-28 by Claude Code (Fable 5.2). Numbers are from `adjudication_step2_4.md` and `store/verify/adjudication_fable.csv`. No paid call was made today.

## What was found

1. The existing reading has a substantive error on 1 of 113 pages: one capital letter in an ID string inside code. Weighted to the library, 2% of pages, interval 0 to 10%. With 10,390 pages that is about 200 pages, and anywhere from none to 1,000.
2. Haiku 5.5 as second reader has a substantive error on 7 of 113 pages (6%, 2 to 15). Sonnet 5.6 on 1 of 113 (1%, 0 to 8). Sonnet 5.5 on 5. The open models on 17, 18 and 47.
3. The scorer does not find the wrong pages. Against the existing reading:

| second reader | pages the scorer flags | of these with a real error | pages with a real error | of these the scorer flags |
|---|---|---|---|---|
| Haiku 5.5 | 21 | 2 | 8 | 2 |
| Sonnet 5.6 | 17 | 1 | 2 | 1 |

It misses errors in words, in code and by omission, because it compares formulas, numbers and table cells only.

4. Adding a plain comparison of words (case kept, furniture and image links taken out) catches every one of these pages, 8 of 8 and 2 of 2, but flags far more: 59 of 113 pages for Haiku, 41 of 113 for Sonnet 5.6. Tested on the cached readings only, with a scratch script; not yet part of the scorer.
5. Settling a flagged place against the page image works: this is what the cross-check did on 41 items, and it found 11 errors the first judges had passed.
6. The page renderer leaves out letters of a font the PDF does not embed. 43 of the 305 PDFs have such a font; about 7 use Symbol or ZapfDingbats, which are the ones that go missing (`store/verify/fonts_not_embedded.csv`).

## What I advise

- Second reader: Sonnet 5.6 in batch, not Haiku 5.5. A second reader that errs three to six times as often as the reading it checks adds work: every one of its errors is a difference to settle. Cost as logged by the test: Sonnet 5.6 $1.18 for 120 pages, so about $100 for 10,390 pages at the full price and about half in batch if the batch discount applies. Haiku logged $0.06 for 120 pages; that looks too low and I have not checked either figure against the price list.
- Differences are found by the scorer plus the word comparison, and each differing place is settled against the page image by a model, not by rule. About a third of the pages (some 3,500) would go to settling. How that step runs, and what it costs, is not tested at scale.
- The text-layer rule of Step 6 stays, for words and numbers of prose only, and covers the pages with a font that is not embedded.

## Against doing it at all

The expected gain is small: about 200 pages with one wrong character or word each, at the price of a paid run and of settling 3,500 pages, a step that can itself put errors in. A cheaper course: leave the text as it is, write the measured error rate into the store's header, and judge a further 300 pages of the existing reading alone to bring the upper limit down from 10% to about 4%. That costs no API money and changes no file. It does not meet the goal as the brief states it, every page checked against its original.

## Limits of this evidence

- The judges are Claude (Fable 5.2). They were blind to the reader, not independent of the maker of Haiku and Sonnet, and perhaps of the existing reading. Where a reader of another maker differed in a formula, number or table cell, that place was looked at again; prose words were not cross-checked that way.
- 113 pages. Every interval is wide.
- Strict standard: a reading that silently mends a slip on the page counts as wrong. Two of Haiku's seven errors are of that kind.
- Kevin's spot-check of 20 verdicts (`store/verify/spotcheck_fable.html`) is the only outside check and has not been done.

## Lines proposed for DECISIONS.md, not yet added

- 2026-12-28. The scorer drops page furniture found from the PDF's text layer, treats typed dots and `\ldots` as the same, and compares tables by place only when they have the same shape (`store/build/verify_rules2.R`).
- 2026-12-28. The 113 items were adjudicated blind by Claude Code sub-agents, two judges and a third, then cross-checked against the scorer. Verdicts in `store/verify/adjudication_fable.csv`. This replaces "scored against Kevin's adjudication".
- 2026-12-28. Existing reading: substantive error on 1 of 113 pages. The scorer alone is not used to decide which pages are wrong.
