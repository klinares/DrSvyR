# write_fixtures.R: the fixed replies of the Write questions tests, and what the reference holds for
# a form. Sourced by smoke.R, test_write.R and make_reference.R. Definitions only.

draft_reply <- function(n) list(
  items = purrr::map(seq_len(n), function(i)
    list(id = paste0("TR", i), domain = paste("domain", i), intro = "", stem = paste0("How much do you trust [council] on ", i, "?"),
         options = list("A great deal", "Somewhat", "Not at all"), open_format = "", parts = list(), programming = "",
         why = paste("Why", i))),
  not_covered = list("trust in officers"), needs_from_analyst = list("The council's name"))

# The edited set: the same items with the second one repaired, a part on the first, and its changes.
refine_reply <- function(n = 3L) {
  d = draft_reply(n)
  d$items = purrr::imap(d$items, function(it, i) {
    it$why = NULL
    it$changes = if (i == 2L) "Named both sides of trust." else ""
    if (i == 2L) { it$stem = "How much do you trust or distrust [council] on 2?"; it$options = list("Trust a lot", "Neither", "Distrust a lot") }
    if (i == 3L) { it$rows = list("The mayor", "The councillors"); it$programming = "ROTATE ROWS" }
    if (i == 1L) it$parts = list(list(when = "if a great deal", stem = "Why do you trust it?", options = list(), open_format = "a few words"),
                                 list(when = "Before the item", stem = "Have you heard of [council]?", options = list("Yes", "No"), open_format = ""))
    it
  })
  d$needs_from_analyst = list("The council's name")
  d
}

approve_reply <- function(n = 3L) list(decision = "approve", issues = list(), edited = refine_reply(n))
revise_reply <- function(item = 2L, problem = "It measures satisfaction, not trust.")
  list(decision = "revise", issues = list(list(item = item, problem = problem)), edited = NULL)

# A team that drafts and approves.
write_answer <- function(role, text) if (role == "postdoc") draft_reply(3) else approve_reply(3)

# What a form of Write questions sends: each role's system prompt and messages (with fixed replies
#   in them) and the skills each job loads.
ref_write <- function(fm) {
  f = clean_form(fm)
  roles = purrr::set_names(QR_ROLES)
  skills = purrr::map(roles, function(role) skills_for(f, role))
  draft = draft_reply(f$n_items)
  issues = revise_reply(1L)$issues
  list(systems = purrr::map(roles, function(role) role_system(role, unlist(skills[[role]], use.names = FALSE))),
       tasks = list(draft = build_role_task(f, "draft"), edit = build_role_task(f, "edit", draft = draft),
                    revise = build_role_task(f, "revise", issues = issues),
                    recheck = build_role_task(f, "recheck", draft = draft)),
       skills = skills)
}

# The sha256 of each skill file, line endings aside.
skill_shas <- function()
  purrr::map_chr(purrr::set_names(names(SKILLS)), function(n) {
    bytes = readBin(skill_path(n), "raw", file.size(skill_path(n)))
    digest::digest(bytes[bytes != as.raw(13)], algo = "sha256", serialize = FALSE)
  })
