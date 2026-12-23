source("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_load.R")
setwd("C:/Users/keval/AppData/Local/Temp/claude/s/907551032835/scratchpad/btw_proj")
cat("btw_user_dirs:", btw:::btw_user_dirs(), sep = "\n  ")
cat("\n== skill directories\n"); print(btw:::btw_skills_directories())
cat("\n== skill list\n"); s <- btw:::btw_skills_list(); print(names(s)); str(s[["variance-choice"]])
cat("\n== btw_skill_prompt\n"); cat(btw_skill_prompt("variance-choice"), "\n")
cat("\n== load skill via tool (what the model receives)\n"); r <- btw:::btw_tool_skill("variance-choice"); cat(r@value, "\n")
cat("\n== invalid skill\n"); print(tryCatch(btw:::btw_tool_skill("no-desc"), error = conditionMessage))
# client built from btw.md; dummy endpoint, no request is sent
Sys.setenv(OPENAI_API_KEY = "dummy")
ch <- tryCatch((function() btw_client())(), error = function(e) e)
if (inherits(ch, "error")) print(conditionMessage(ch)) else {
  sp <- ch$get_system_prompt()
  cat("\n== btw_client tools:", names(ch$get_tools()), "\n")
  for (m in c("MARKER-BTWMD", "MARKER-HIDDEN", "MARKER-AGENTSMD", "MARKER-CLAUDEMD", "variance-choice", "claude-dir-skill", "agents-dir-skill", "SKILL.md")) cat(m, grepl(m, sp, fixed = TRUE), "\n")
  cat("system prompt chars:", nchar(sp), "\n")
}
file.rename("btw.md", "btw.md.off"); cat("\nwithout btw.md:", btw:::read_btw_file()$btw_system_prompt, "\n")
file.rename("btw.md.off", "btw.md")

cat("\n== attached-package skills\n")
pk <- rownames(installed.packages())
has <- Filter(function(p) nzchar(system.file("skills", package = p)) && p != "btw", pk)
cat("installed packages bundling inst/skills:", paste(has, collapse = ", "), "\n")
