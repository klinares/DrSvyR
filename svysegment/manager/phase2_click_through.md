# Phase 2 click-through (demo survey)

1. **1. Project**: press *Use the demonstration survey*.
2. **2. Design**: keep "Strata and sampling units are in the file" with idnum, estratopri, upm
   and wt, and press *Check design*.
3. **3. Items**: choose pol1, anestg, soct2, idio2, sd2new2 and sd5new2, and confirm the battery.
4. **4. Review**: press *Approve*. You land on **5. Workspace**. The strip reads the file name,
   1,516 respondents, "stratified jackknife, 84 PSUs, design-based" and 0 model calls.
   *Download report* is grey.
5. Click the header of card 2. It closes again with "Card 2 opens once step 1 is decided".
   Cards 2–4 are titled "Waiting on step N".
6. **Card 1**: leave 2 to 10 (it says roughly 2 minutes) and press *Fit*. The sizes chart and the
   facts table appear. Open *Show the evidence* to see the BIC plot and the search table.
7. Type 3 and press *Use*. Card 2 opens, and card 1's title now reads "3 segments, from counts
   2 to 10".
8. **Card 2**: read the ranks ("ranks 1 of 6") and the residual pairs, and open the evidence. Press
   *Keep these items*. Card 3 opens.
9. **Card 3**: type a name for each segment (or press *Draft the names* if a key is set) and press
   *Accept the names*. Card 4 opens, and *Download report* turns green.
10. **Card 4**: choose estratosec, leave the hypothesis empty and press *Add*. It is refused. Write
    a hypothesis and press *Add* again. The variable's own distribution appears.
11. **A failed recode**: tick "The values are in order", type "Mixed" in the first and third boxes
    and "Middle" in the second, then press *Check the recode*. It shows "Rule 3: merges values
    that are not neighbours", and there is no *Apply*.
12. Put the three names back (each box its own value) and press *Check the recode*. The
    before-and-after table appears. Press *Apply*. A row "Municipality size (estratosec)" or
    "estratosec" appears on the left. Open it to see the dots, the pairs R found to differ, and
    the evidence.
13. Add q2 with a hypothesis, then enter cut points `-Inf, 29, 44, 59, Inf` and band names
    `16-29, 30-44, 45-59, 60+`. Press *Check the recode*, then *Apply*.
14. In the q2 row, press *Remove*. One row is left, and the card's evidence says "2 domain(s)
    examined".
15. Press *Download report* and open the file. The Domains tab and the narrative show
    estratosec only.
16. **Stale cards**: open card 1, type 4 and press *Use*. Cards 2–4 now read "... (cleared: the
    count changed on card 1)", card 4 shows the *Cleared* note, and *Download report* is grey
    again.
17. On card 2, untick sd5new2, type a reason and press *Refit*. Card 1 reopens with the search
    gone and a *Cleared* note ("the items changed on card 2"). *Fit* again to continue.
