f <- "visuals/suite_mockup-v4.html"
x <- readChar(f, file.size(f), useBytes = TRUE)
Encoding(x) <- "UTF-8"
sub1 <- function(x, old, new) {
  n <- lengths(regmatches(x, gregexpr(old, x, fixed = TRUE)))
  if (n != 1) stop("expected one match, got ", n, ": ", old)
  sub(old, new, x, fixed = TRUE)
}
pairs <- list(
  # 1 and 5: Match status
  c('Mean 662.29 and standard error 9.41, the same to two decimals as the survey package\'s own example for this design. That is package documentation, not a publication. A match checks the declaration; it does not prove the design is right',
    'Design declared, not matched: no published figure was found for this sample. As a side check, R gives the same mean and standard error as the survey package\'s own example.'),
  c('Match: matched ✓', 'Match: no published figure'),
  # 2
  c('No test results exist for these drawings.</p>',
    'No test results exist for these drawings. The first version is for public-use files only, until your agency\'s disclosure rules are installed.</p>'),
  # 3
  c('SurvAI default reporting rules, draft 1. No agency rule set was supplied</td></tr>',
    paste0('Default rules, not agency rules (draft 1)</td></tr>\n',
      '            <tr><th scope="row">Disclosure</th><td style="text-align:left">No disclosure threshold was set; public-use file, as declared by the analyst</td></tr>\n',
      '            <tr><th scope="row">Software</th><td style="text-align:left">R 4.6.1, survey 4.5. The full run record, which also goes in a separate file beside the report, is not drawn here</td></tr>')),
  # 4
  c('with its own standard error: 44.7 points, interval 6.4 to 82.9. Eligible schools scored higher; the interval, 6.4 to 82.9 points, excludes zero but leaves the size uncertain. Schools counted are the unweighted sample sizes.<span class="rtag">Computed</span></div>',
    'with its own standard error: 44.7 points.<span class="rtag">Computed</span> Eligible schools scored higher; the interval, 6.4 to 82.9 points, excludes zero but leaves the size uncertain.<span class="rtag">Computed</span> Schools counted are the unweighted sample sizes.</div>'),
  # 6
  c('<b style="color:#fbb315">Do not paste data here.</b> Up to 300',
    '<b style="color:#fbb315">Do not paste data here.</b> Your sentence is sent to the model. Up to 300'),
  # 7
  c('<a href="#" class="chip" style="margin-left:6px;white-space:normal">More on the methods page:',
    '<a href="#" class="chip drawlink" style="margin-left:6px;white-space:normal">More on the methods page (drawing only, the link goes nowhere):'),
  c('document.querySelectorAll(".sv-nav a, .side a"), function (a)',
    'document.querySelectorAll(".sv-nav a, .side a, a.drawlink"), function (a)'),
  # 8
  c('<b>Item missingness, response patterns <span class="tag">Ready</span></b><br>Can be computed from this file.</div></div>',
    paste0('<b>Item missingness <span class="tag">Ready</span></b><br>Can be computed from this file.</div></div>\n',
      '          <div class="check"><span style="color:#fbb315">▲</span><div><b>Response patterns <span class="tag">Not possible</span></b><br>The file has no set of questions answered by the same respondent.</div></div>')),
  # 9
  c('outline: 2px solid var(--meas); outline-offset: 2px; }\n@media (prefers-reduced-motion',
    'outline: 2px solid var(--meas); outline-offset: 2px; }\n.report .tw:focus-visible, .report summary:focus-visible, .report pre:focus-visible { outline: 2px solid #161a22; outline-offset: 2px; }\n@media (prefers-reduced-motion'),
  # history
  c('its rounding and one probability claim were corrected.</li>',
    paste0('its rounding and one probability claim were corrected.</li>\n',
      paste0('      <li><b>Version 4, after the check.</b> ', c(
        'The Match row now says "Design declared, not matched", and tab 3 says "Match: no published figure".',
        'The landing page now says the first version is for public-use files only.',
        'The report now prints that these are default rules, that no disclosure threshold was set, and the R and survey versions.',
        'In "How to read this", each of the two sentences with numbers has its own Computed tag, and the interval is stated once.',
        'The Match row no longer prints two decimals.',
        'The sentence box now says the sentence is sent to the model.',
        'The methods page link is marked as drawing only and no longer jumps to the top of the page.',
        'On tab 3, response patterns are now "Not possible" for this file, apart from item missingness.',
        'The focus ring on the report is now dark, so it shows on the light background.'), '</li>', collapse = "\n")))
)
crlf <- grepl("\r\n", x, fixed = TRUE)
if (crlf) x <- gsub("\r\n", "\n", x, fixed = TRUE)
x <- Reduce(function(acc, p) sub1(acc, p[1], p[2]), pairs, x)
if (crlf) x <- gsub("\n", "\r\n", x, fixed = TRUE)
writeChar(enc2utf8(x), f, eos = NULL, useBytes = TRUE)
# structure check
ids <- regmatches(x, gregexpr('\\bid="[^"]+"', x))[[1]]
ids <- gsub('^id="|"$', "", ids)
cat("duplicate ids:", ids[duplicated(ids)], "\n")
ref <- regmatches(x, gregexpr('getElementById\\("[^"]+"\\)', x))[[1]]
ref <- gsub('^getElementById\\("|"\\)$', "", ref)
cat("missing ids:", setdiff(c(ref, "pRep", "pMeas", "pEst"), ids), "\n")
aria <- regmatches(x, gregexpr('(aria-controls|aria-labelledby|aria-describedby|for|data-tab)="[^"]+"', x))[[1]]
aria <- gsub('^[a-z-]+="|"$', "", aria)
cat("missing aria targets:", setdiff(aria, ids), "\n")
html <- sub("(?s)<script>.*</script>", "", x, perl = TRUE)
tags <- c("div","span","p","a","b","section","table","tbody","tr","td","th","ul","li","ol","svg","g","text","button","h1","h2","h3","details","summary","pre","label","fieldset","style","em","thead")
open <- vapply(tags, function(t) lengths(regmatches(html, gregexpr(paste0("<", t, "(?=[\\s>])"), html, perl = TRUE))), 1L)
close <- vapply(tags, function(t) lengths(regmatches(html, gregexpr(paste0("</", t, ">"), html, fixed = TRUE))), 1L)
cat("unbalanced:", tags[open != close], "\n")
