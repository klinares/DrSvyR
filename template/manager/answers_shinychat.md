# The shared chat becomes shinychat

2026-12-10, from the manager, on Kevin's instruction (quoted in DESIGN section 12; read it).

Do this **inside Part B, before the live run**, so the run is made on the chat Kevin will use.
If Part B's code is already committed, do it as the next commit.

1. **In `template/` first.** `R/chat.R`: `mod_chat_ui()` draws `shinychat::chat_ui()`;
   the server appends each message whole with `shinychat::chat_append_message()`; the opening
   question, the no-key message, R's notes on a `set` and drafts all go the same way. Check
   the installed shinychat's help for every function and argument before using it, and report
   the installed version.
2. **Nothing about the reply logic changes:** `chat_reply()`, `chat_problems()`, the six
   types, `field_set()`, the verbatim check (it reads what the analyst typed: keep
   `state$chat_log` as the record, whatever draws it).
3. **One escaping function, shared.** Start from chaRt's `md_text()` in `chaRt/R/ui.R` and the
   cases its smoke test covers; do not edit chaRt. Exactly one append call in the shared file,
   and everything it sends has passed through the function.
4. **Contract test:** a new rule 9: the chat is `mod_chat_ui()` from the shared file, and no
   tool file calls a shinychat append or draws its own chat. Show it can fail. Template smoke
   test: checks that a reply holding HTML and markdown links from a label is shown as text.
5. **Packages:** add shinychat to the template's and svysegment's package lists (app.R,
   README), and to the skill's wording only if Kevin tells you to.
6. **Browser check** on the template and on svysegment: the opening question shows, a message
   sends, a proposal's note shows, no console errors.
7. Report it as a section of `phaseT2b_report.md`: version, functions used, lines before and
   after in `chat.R`, and anything shinychat cannot do that the old chat did.

Kevin confirms (2026-12-10) that shinychat is on the package mirror at his work. The version
there is not known; report the version installed here so he can compare.
