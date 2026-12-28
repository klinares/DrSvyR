# report_bundle.R: the delivered report. One self-contained HTML file: no server and
#   nothing loaded from elsewhere, so it opens from a disk and survives being emailed.
#   Function definitions and constants only.

# Each section takes the cards' own bodies (R/ui_workspace.R) and the tables of R/model.R
#   and R/results.R, so the report and the page cannot disagree. Nothing is computed here.
#   A number with an interval is printed from its shown text, which says "not determined"
#   where the data do not settle it.

# What is NOT in this file, deliberately: any respondent record, and any one respondent's
#   position on a factor. This is the document that gets forwarded. The settings file's
#   path on the server is left out too; the settings themselves are in a table.

#   1. The tables, as files
#   2. Pieces
#   3. The sections
#   4. The document


# ---- 1. the tables, as files ---------------------------------------------------

# Every table the report can hand back as CSV, by name: what its button says.
REPORT_TABLES <- c(
  factors = "Factors and their names", loadings = "Loadings", factor_links = "Correlations between factors",
  general_loadings = "Loadings on the general factor", loading_split = "Loadings split in two",
  reliability = "Reliability", fit = "Fit", left_over = "Left over between items", items = "Items in order",
  other_structures = "The same factors as other structures", structures_fitted = "Structures fitted",
  eigenvalues = "Eigenvalues", exploratory_solutions = "Exploratory solutions",
  exploratory_loadings = "Exploratory loadings", group_means = "Group means", group_pairs = "Pairs of groups",
  strongest_items = "Strongest items by group", population_shares = "Population shares", recodes = "Recodes",
  questions = "Questions and answers", answers_merged = "Answers counted together",
  respondents = "Who is in the analysis", design_checks = "Design checks", settings = "Settings",
  what_was_checked = "What was checked")

# A number the data do not determine is blank in a file as it is on the page: shown says why.
blank_undetermined <- function(d) mutate(d, across(any_of(c("estimate", "loading", "est", "lo", "hi")), function(x)
  if_else(undetermined, NA_real_, x)))

report_tables <- function(state) {
  m = state$model; ms = state$measure; ck = state$model_check; s = state$search
  dict = state$analysis$dictionary
  labs = factor_labels(state)
  fl = function(x) factor_label(x, labs)
  doms = state$domains %||% list()
  each = function(f) if (length(doms)) list_rbind(compact(unname(map(doms, f))))
  variable_of = function(e) e$dom$variable[1]
  out = list(
    factors = transmute(state$labels, factor, name = Label, description = Description, high_means = High_end),
    loadings = loading_rows(m, ms, dict) |> blank_undetermined() |>
      transmute(factor, name = fl(factor), item, question, role, loading, lo, hi, shown),
    factor_links = correlation_rows(ms) |> blank_undetermined() |>
      transmute(kind, a = fl(a), b = fl(b), estimate, lo, hi, shown),
    general_loadings = second_order_rows(ms) |> blank_undetermined() |>
      transmute(general = fl(general), factor = fl(factor), estimate, lo, hi, shown),
    loading_split = if (!is.null(sl <- schmid_leiman_rows(ms, m$spec))) mutate(sl, factor = fl(factor)),
    reliability = reliability_rows(ms) |> blank_undetermined() |>
      transmute(measure = unname(MEASURE_NAMES[measure]), what, score = if_else(score == "total", "all items", fl(score)),
                estimate, lo, hi, shown),
    fit = fit_rows(ck),
    left_over = residual_rows(ms),
    items = item_rows(m, ms, dict) |> transmute(rank, item, question, explained = explained_shown, factor = fl(factor),
                                                loading = loading_shown, pairs_left_over),
    other_structures = sibling_rows(ck),
    structures_fitted = select(state$specs_tried, -any_of("key")),
    eigenvalues = select(s$eigen, any_of(c("factor", "eigenvalue", "lo", "hi", "random_95", "above", "clear"))),
    exploratory_solutions = solution_rows(s), exploratory_loadings = s$loadings,
    group_means = each(function(e) blank_undetermined(e$dom) |>
      transmute(variable, group = level, interviews = n, factor = fl(factor), estimator, estimate = est, lo, hi, shown)),
    group_pairs = each(function(e) mutate(pair_table(e, labs), Variable = variable_of(e), .before = 1)),
    strongest_items = each(function(e) mutate(anchor_rows(e, labs, dict), Variable = variable_of(e), .before = 1)),
    population_shares = each(function(e) transmute(e$marg, variable, group = level, share = weighted, interviews = n,
                                                   in_the_analysis = n_scored)),
    recodes = each(function(e) e$audit),
    questions = dictionary_table(state), answers_merged = state$analysis$merged,
    respondents = state$coverage, design_checks = state$design_checks,
    settings = config_summary(state, state$cfg), what_was_checked = status_table(state))
  keep(out, function(d) NROW(d) > 0)
}

# jsonlite writes a named vector as an object, so names are stripped from every column.
#   </ is escaped because a literal </script> in a string would end the script element.
report_payload <- function(tables) {
  plain = function(d) as.data.frame(lapply(as.data.frame(d), unname), stringsAsFactors = FALSE, optional = TRUE)
  long = list_rbind(imap(tables, function(d, nm)
    as_tibble(d) |> mutate(across(everything(), as.character)) |> mutate(table_name = nm, .before = 1)))
  gsub("</", "<\\/", jsonlite::toJSON(map(c(tables, list(`__long` = long)), plain), dataframe = "rows", na = "null",
                                      auto_unbox = TRUE, digits = 8), fixed = TRUE)
}

# The download buttons. Nothing here computes: it writes out the rows it was given. The
#   mark at the start of a file makes a spreadsheet read accented letters correctly.
REPORT_JS <- "
const DATA = JSON.parse(document.getElementById('svymeasurement-data').textContent);
function toCSV(rows){
  if(!rows || !rows.length) return '';
  const cols = Object.keys(rows[0]);
  const q = v => {
    if(v === null || v === undefined) return '';
    const s = String(v);
    return /[\",\\n]/.test(s) ? '\"' + s.replace(/\"/g,'\"\"') + '\"' : s;
  };
  return [cols.join(',')].concat(rows.map(r => cols.map(c => q(r[c])).join(','))).join('\\n');
}
document.querySelectorAll('[data-dl]').forEach(b => {
  b.onclick = () => {
    const key = b.dataset.dl;
    const text = '\\ufeff' + toCSV(key === 'all_tables' ? DATA.__long : DATA[key]);
    const a = document.createElement('a');
    a.href = URL.createObjectURL(new Blob([text], {type:'text/csv;charset=utf-8;'}));
    a.download = 'svymeasurement_' + key + '.csv';
    document.body.appendChild(a); a.click();
    document.body.removeChild(a); URL.revokeObjectURL(a.href);
  };
});
"

# The page's styles are not in the file, so the variables its pieces are styled with are here.
REPORT_CSS <- "
:root{--ink:#1a1a1a;--mute:#5c5c5c;--rule:#d8d8d8;--wash:#f4f5f6;
      --bs-secondary-bg:#f4f5f6;--bs-tertiary-bg:#f4f5f6;--bs-border-color:#d8d8d8;
      --bs-primary:#2b6a7c;--bs-body-color:#1a1a1a;}
body{font-size:15px;line-height:1.55;}
h1{font-size:26px;margin:0 0 6px;}
h2{font-size:20px;margin:2.2em 0 .5em;padding-bottom:5px;border-bottom:2px solid var(--ink);}
h3{font-size:17px;margin:1.7em 0 .4em;}
h4{font-size:14.5px;margin:1.3em 0 .3em;}
p{margin:.55em 0;}
ul{margin:.4em 0 .8em;padding-left:1.4em;}
img{max-width:100%;height:auto;margin:.6em 0;}
.meta,.text-muted{color:var(--mute);}
.meta,.small{font-size:13.5px;}
.table-responsive{overflow-x:auto;}
table.table{border-collapse:collapse;width:100%;font-size:13px;margin:.5em 0 1em;}
table.table th{text-align:left !important;border-bottom:1.5px solid var(--ink);padding:5px 8px;font-weight:600;vertical-align:bottom;}
table.table td{text-align:left !important;border-bottom:1px solid var(--rule);padding:4px 8px;vertical-align:top;}
.box{background:var(--wash);border-left:3px solid var(--bs-primary);padding:8px 13px;margin:1.1em 0;font-size:13.5px;}
.dl{font:inherit;font-size:13px;padding:5px 10px;margin:0 6px 8px 0;border-radius:4px;border:1px solid var(--rule);
    background:#fff;color:var(--ink);cursor:pointer;}
.dl:hover{border-color:var(--ink);}
pre{background:var(--wash);border:1px solid var(--rule);border-radius:4px;padding:12px;overflow:auto;font-size:12px;line-height:1.45;}
main{max-width:1000px !important;}
.tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:1.1em 0;}
@media (min-width:1000px){.tiles{grid-template-columns:repeat(6,1fr);}}
@media (max-width:520px){.tiles{grid-template-columns:repeat(2,1fr);}}
.tile{border:1px solid var(--rule);border-radius:6px;padding:10px 12px;background:#fff;}
.tile .k{font-size:12.5px;color:var(--mute);}
.tile .v{font-size:21px;font-weight:600;line-height:1.25;margin:3px 0;}
.tile .n{font-size:12.5px;color:var(--mute);}
.found{border-left:3px solid var(--bs-primary);background:var(--wash);padding:10px 14px;margin:1.1em 0;}
.found h3{margin-top:0;}
.briefs{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:10px;margin:1.1em 0;}
.brief{border:1px solid var(--rule);border-radius:6px;padding:10px 14px;}
.brief h4{margin:0 0 .3em;}
.brief p{font-size:13.5px;}
a.go{font-size:13px;color:var(--bs-primary);}
nav.tabs{position:sticky;top:0;z-index:5;background:#fff;border-bottom:2px solid var(--ink);padding-top:8px;margin-top:12px;
         display:flex;flex-wrap:wrap;gap:3px;}
nav.tabs button{font:inherit;font-size:13.5px;padding:6px 11px;border:1px solid var(--rule);border-bottom:0;
                border-radius:5px 5px 0 0;background:var(--wash);color:var(--ink);cursor:pointer;}
nav.tabs button.on{background:var(--ink);border-color:var(--ink);color:#fff;}
.tabbed .panel{display:none;}
.tabbed .panel.on{display:block;}
.tabbed .panel > section:first-child > h2{margin-top:1.1em;}
details.sub{border-bottom:1px solid var(--rule);}
details.sub > summary{font-size:16px;font-weight:600;padding:9px 0;cursor:pointer;}
details.sub[open] > summary{margin-bottom:.2em;}
.fold{text-align:right;margin:.4em 0 0;}
@media print{.dl,nav.tabs,.fold,a.go{display:none;} .tabbed .panel{display:block;} img,tr{break-inside:avoid;} pre{white-space:pre-wrap;}}
"

# The report as a dashboard: a tab for each part, the first being the summary. Each tab
#   holds the sections named, in the order the document has them; a section named nowhere
#   joins the last tab but one. The file is the whole document underneath: with no script,
#   and in print, every section is shown in order.
REPORT_TABS <- list(
  Summary = "Summary",
  `Survey and questions` = c("The survey and its design", "The questions analysed"),
  `How many factors` = "How many factors",
  Model = c("The factors", "The model"),
  Groups = "How groups compare",
  Limits = c("What not to overclaim", "Limits"),
  `Method and decisions` = c("How the numbers were made", "Decisions, with the evidence on screen", "Decision log"),
  Tables = "Tables to download")

# Nothing here computes. It moves each section under its tab, folds the sub-sections of
#   every tab but the summary, and opens everything again for print.
REPORT_NAV_JS <- "
document.addEventListener('DOMContentLoaded', function(){
  const main = document.querySelector('main');
  if(!main) return;
  const secs = {};
  Array.from(main.querySelectorAll(':scope > h2')).forEach(function(h){
    const s = document.createElement('section');
    main.insertBefore(s, h);
    let n = h;
    while(n && (n === h || !(n.nodeType === 1 && n.tagName === 'H2'))){ const nx = n.nextSibling; s.appendChild(n); n = nx; }
    secs[h.textContent.trim()] = s;
  });
  const nav = document.createElement('nav');
  nav.className = 'tabs';
  const first = main.querySelector(':scope > section');
  if(!first) return;
  main.insertBefore(nav, first);
  const names = Object.keys(TABS), panels = {}, placed = {};
  names.forEach(function(name){
    const got = [].concat(TABS[name]).filter(function(k){ return secs[k]; });
    if(!got.length) return;
    const p = document.createElement('div');
    p.className = 'panel';
    got.forEach(function(k){ p.appendChild(secs[k]); placed[k] = true; });
    main.appendChild(p);
    panels[name] = p;
    const b = document.createElement('button');
    b.type = 'button'; b.textContent = name; b.dataset.tab = name;
    b.onclick = function(){ show(name, true); };
    nav.appendChild(b);
  });
  const shown = Object.keys(panels);
  const rest = shown[Math.max(0, shown.length - 2)];
  Object.keys(secs).forEach(function(k){ if(!placed[k]) panels[rest].appendChild(secs[k]); });
  function show(name, move){
    if(!panels[name]) return;
    shown.forEach(function(k){ panels[k].classList.toggle('on', k === name); });
    Array.from(nav.children).forEach(function(b){ b.classList.toggle('on', b.dataset.tab === name); });
    if(move) window.scrollTo(0, Math.max(0, nav.offsetTop - 4));
  }
  shown.slice(1).forEach(function(name){
    const p = panels[name], made = [];
    Array.from(p.querySelectorAll(':scope > section > h3')).forEach(function(h){
      const d = document.createElement('details');
      d.className = 'sub';
      const s = document.createElement('summary');
      s.textContent = h.textContent;
      h.parentNode.insertBefore(d, h);
      let n = h.nextSibling;
      d.appendChild(s);
      while(n && !(n.nodeType === 1 && (n.tagName === 'H3' || n.tagName === 'H2'))){ const nx = n.nextSibling; d.appendChild(n); n = nx; }
      h.remove();
      made.push(d);
    });
    if(made.length > 1){
      const f = document.createElement('p');
      f.className = 'fold';
      const b = document.createElement('button');
      b.type = 'button'; b.className = 'dl'; b.textContent = 'Open every part';
      b.onclick = function(){
        const open = b.textContent === 'Open every part';
        made.forEach(function(d){ d.open = open; });
        b.textContent = open ? 'Close every part' : 'Open every part';
      };
      f.appendChild(b);
      p.insertBefore(f, p.firstChild);
    }
  });
  document.querySelectorAll('a[data-go]').forEach(function(a){
    a.onclick = function(e){ e.preventDefault(); show(a.dataset.go, true); };
  });
  let closed = [];
  window.addEventListener('beforeprint', function(){
    closed = Array.from(document.querySelectorAll('details:not([open])'));
    closed.forEach(function(d){ d.open = true; });
  });
  window.addEventListener('afterprint', function(){ closed.forEach(function(d){ d.open = false; }); });
  main.classList.add('tabbed');
  show(shown[0], false);
});
"


# ---- 2. pieces -------------------------------------------------------------------

# A card's body as a document: every disclosure is opened, its summary becoming a heading,
#   and the page's own guidance (help_box()) is left out.
report_open <- function(x) {
  if (inherits(x, "shiny.tag")) {
    if (identical(x$attribs$class, "help-box")) return(NULL)
    kids = x$children
    if (identical(x$name, "details"))
      return(tagList(tags$h3(kids[[1]]$children), map(kids[-1], report_open)))
    if (identical(x$name, "h6")) x$name = "h4"
    x$children = map(kids, report_open)
    return(x)
  }
  if (is.list(x)) tagList(map(unname(x), report_open)) else x
}

# A figure drawn on white: the report is paper.
report_figure <- function(g, height, alt) tags$img(alt = alt, src = plot_data_uri(g, FIG_WIDTH_IN, height))

# What was checked, what is a choice of this tool and what was not tested, for this run.
status_table <- function(state) {
  w = cfg_design_words(state)
  row = function(claim, status, basis) tibble(Claim = claim, Status = status, Basis = basis)
  bind_rows(
    row(w$claim, "Checked", w$basis),
    row("The model recovers loadings, correlations and group differences that are known", "Checked elsewhere",
        "On simulated surveys, for all four structures. Not run again for this analysis."),
    row("The intervals cover the true value as often as they say", "Checked elsewhere, for one structure",
        "Over repeated simulated samples, for two correlated factors."),
    row("Reliability is computed correctly", "Checked elsewhere", "The formulas, against an independent calculation of them on the same fitted models."),
    row("The model is fitted again on every replicate of the sample", "Our choice", paste(
      "Each refit starts from the main estimates and is turned to match them, so the intervals express sampling error",
      "around this solution, and not whether another solution would have been found.")),
    if (isTRUE(state$cfg$ordered)) row("Rare answers are counted with their neighbour", "Our choice", sprintf(paste(
      "An answer given in fewer than %d interviews, or in fewer than %d %ss, cannot be followed through the",
      "replicates."), CFA_MIN_CAT_N, CFA_MIN_CAT_PSU, w$unit)),
    row("A value is printed as not determined when its interval is very wide", "Our choice", sprintf(paste(
      "The line is an interval covering %.0f percent of the values the quantity can take, or a group mean's interval",
      "%.0f standard deviations wide."), 100 * MEAS_WIDE, MEAS_WIDE_GROUP)),
    if (w$strata) row("A stratum with one sampling unit stops the analysis", "Our choice",
      "Joining strata is a decision for a methodologist, not a default."),
    row("Items can be removed in one round only", "Our choice",
        "With no limit, the battery ends up chosen to fit rather than to measure."),
    if (length(state$domains)) row("Groups are tested on the means estimated inside the model", "Our choice", paste(
      "Averages of scores are pulled toward the population average and understate differences. The tests are adjusted for",
      "the pairs within a variable, not for the number of variables.")),
    row("Each question works the same way in every group", "Not tested",
        "A real difference and a difference in how a question is understood look the same in these tables."),
    row("The data settle the model: no other set of loadings fits as well",
        if (length(weak_words(state$model))) "Warning" else "Checked",
        if (length(weak_words(state$model))) paste(weak_words(state$model, with_help = FALSE), collapse = " ")
        else if (state$spec$type == "bifactor")
      "By how the model's correlations respond to each loading, and by fitting it from two other starting points."
      else "By how the model's correlations respond to each loading, near this solution. It was fitted from one starting point only."),
    row("The structure is the right one", "Not included in the intervals",
        "The intervals take the structure as given. They do not include the uncertainty of having chosen it."),
    row(design_misses(state$cfg$design_kind)$claim, "Known limit", paste0(design_misses(state$cfg$design_kind)$limit,
        " The leftover correlations are tested with ", design_misses(state$cfg$design_kind)$test, ".")))
}


# ---- 3. the sections -----------------------------------------------------------------

# The numbers a reader looks for first, each as the tool prints it elsewhere in the report.
#   No tile says good or poor: the fit indices have no line that holds for every design.
report_tiles <- function(state) {
  cov = state$coverage
  f = state$model_check$fit
  labs = factor_labels(state)
  num = function(x) if (is.finite(x %||% NA_real_)) sprintf("%.3f", x) else "not available"
  om = filter(reliability_rows(state$measure), measure == "omega", score == "total")
  tested = keep(state$domains %||% list(), function(e) isTRUE(e$latent$admissible))
  told = sum(map_int(tested, function(e) sum(pair_rows(e, labs)$Resolved)))
  pairs = sum(map_int(tested, function(e) NROW(e$pairs)))
  n_dom = length(state$domains)
  tile = function(k, v, n) tags$div(class = "tile", tags$div(class = "k", k), tags$div(class = "v", v), tags$div(class = "n", n))
  tags$div(class = "tiles",
    tile("Respondents in the analysis", meas_n(cov$n[2]),
         paste0("of ", meas_n(cov$n[1]), " in the file; ", cov$weighted_percent[2], "% of the population by weight")),
    tile("Structure", CFA_TYPES[[state$spec$type]],
         paste0(n_verb(length(labs), "factor", "factors"), ", ", n_verb(length(state$cfg$items), "question", "questions"))),
    if (isTRUE(f$df == 0)) tile("Fit", "No indices", "The model has as many unknowns as there are correlations.")
    else tile("Fit", paste("CFI", num(f$cfi)), paste0("RMSEA ", num(f$rmsea), "; SRMR ", num(f$srmr))),
    if (NROW(om)) tile("Reliability", om$shown[1], "Of a score summed over all the items, from 0 to 1."),
    tile("Groups", if (n_dom) n_verb(n_dom, "comparison", "comparisons") else "None compared",
         if (!n_dom) "A variable to compare by can still be added."
         else if (!pairs) "No pair of groups could be tested."
         else paste0("The data tell groups apart in ", told, " of ", n_verb(pairs, "pair", "pairs"), " tested.")),
    tile("Limits", length(report_caveats(state)), "Points to read before the results are used."))
}

# One line on each comparison: what the data settle.
group_lines <- function(state) {
  labs = factor_labels(state)
  unname(imap_chr(state$domains %||% list(), function(e, v) {
    n = sum(pair_rows(e, labs)$Resolved)
    paste0("By ", aux_label(state, v), ": ",
      if (!isTRUE(e$latent$admissible)) paste0("not tested, because ", groups_model_words(e), ".")
      else if (n == 0) "no two groups can be told apart."
      else paste0("the data tell groups apart in ", n, " of ", n_verb(nrow(e$pairs), "pair", "pairs"), " tested."))
  }))
}

# The brief on each part when the adviser has written none: the tool's own sentences.
report_briefs_default <- function(state) {
  dw = cfg_design_words(state)
  cov = state$coverage
  labs = factor_labels(state)
  warn = sum(state$design_checks$status == "warn", na.rm = TRUE)
  lim = report_caveats(state)
  list(
    design = paste0(dw$drawn, " ", meas_n(cov$n[2]), " of ", meas_n(cov$n[1]), " respondents are in the analysis. ",
                    if (warn > 0) paste0(n_verb(warn, "check on the design has", "checks on the design have"), " a warning to read.")
                    else "No check on the design raised a warning."),
    structure = paste(utils::head(search_sentences(state$search), 2), collapse = " "),
    model = paste(c(paste0(CFA_TYPES[[state$spec$type]], ": ", paste(labs, collapse = ", "), "."),
                    utils::head(fit_sentences(state$model, state$measure, state$model_check), 2)), collapse = " "),
    groups = if (length(state$domains)) paste(group_lines(state), collapse = " ") else "No groups were compared in this analysis.",
    limits = paste0(n_verb(length(lim), "point", "points"), " to keep in mind. The first: ", lim[1]))
}

# The first page: the numbers as tiles, what was found, a brief on each part with a way
#   into its detail, and the model as a diagram. briefs: those the adviser wrote, by part
#   (REPORT_BRIEFS); a part with none takes the tool's own sentences.
report_summary <- function(state, summary_text = NULL, not_answered = NULL, briefs = NULL) {
  own = report_briefs_default(state)
  brief = function(key, title, tab) {
    ai = briefs[[key]] %||% ""
    tags$div(class = "brief", tags$h4(title),
             tags$p(if (nzchar(ai)) prose(state, paste0("brief_", key), ai) else own[[key]]),
             tags$a(class = "go", href = "#", `data-go` = tab, paste0("Open: ", tab)))
  }
  tagList(
    tags$p(class = "meta", paste(fs::path_file(state$data_file), format(Sys.Date(), "%d %B %Y"),
      paste(meas_n(nrow(state$raw)), "respondents"), paste0("svymeasurement v", WISE_VERSION), sep = " \u00b7 ")),
    if (nzchar(state$context %||% "")) tags$p(style = "white-space:pre-line;", state$context),
    if (nzchar(state$question %||% "")) tags$p(tags$strong("The question this was asked to answer: "), state$question),
    report_tiles(state),
    tags$div(class = "found",
      if (nzchar(summary_text %||% "")) tagList(tags$h3("What was found"), tags$p(prose(state, "summary", summary_text)))
      else tagList(tags$h3("In short"), tags$ul(
        tags$li(spec_words(state$spec, factor_labels(state))),
        map(fit_sentences(state$model, state$measure, state$model_check), tags$li),
        map(group_lines(state), tags$li)))),
    tags$div(class = "briefs",
      brief("design", "The survey and its design", "Survey and questions"),
      brief("structure", "How many factors", "How many factors"),
      brief("model", "The model", "Model"),
      brief("groups", "How groups compare", "Groups"),
      brief("limits", "Limits", "Limits")),
    tags$h3("The model at a glance"),
    model_diagram(state, on_screen = FALSE, names = report_names(state)),
    if (nzchar(not_answered %||% "")) tagList(tags$h3("What this does not answer"),
                                              tags$p(prose(state, "not_answered", not_answered))))
}

# The design in words, what the intervals rest on, and what the design did to them.
report_design <- function(state) {
  dw = cfg_design_words(state)
  an = state$analysis
  load = psu_load(state$design_dat)
  ratio = design_width_ratio(domain_rows(state, "dom"))
  tagList(
    tags$p(dw$drawn),
    ws_table(tibble(Fact = c("How the sample was drawn", paste("Number of", dw$units), "Fewest interviews in one",
                             "Median interviews in one", "Most interviews in one", "Replicates of the sample",
                             "Degrees of freedom the intervals use"),
                    Value = as.character(c(DESIGN_KINDS[[state$cfg$design_kind]], length(load), min(load), stats::median(load),
                                           max(load), an$replicates, an$degf)))),
    if (is.finite(ratio)) tags$p(sprintf(paste(
      "Across the group means of the scores, accounting for the design changed the width of a typical interval by a factor",
      "of %.2f."), ratio), if (ratio >= 1.15) paste("Software that assumes independent answers would report margins narrower than",
                                                   "these, and could show a difference that does not hold up here.")
      else if (ratio <= 0.95) dw$narrower else "The design does little to these particular numbers.",
      "This compares the widths of intervals. It is not a design effect."),
    tags$h3("Who is in the analysis"),
    ws_table(transmute(state$coverage, Respondents = group, Interviews = meas_n(n), `%` = percent, `Weighted %` = weighted_percent)),
    tags$h3("Checks on the design"),
    ws_table(transmute(state$design_checks, Check = check, Value = value, Result = status, Note = note)))
}

report_battery <- function(state) {
  mw = merged_words(state$analysis$merged)
  nm = report_names(state)
  # The table that pairs each code with its name is the one place the codes stay as they are.
  tagList(
    tags$p(if (length(nm)) paste("Tables and figures refer to questions by the names the analyst gave them for this report.",
                                 "This is where to look one up, with its code in the survey file. The log at the end keeps the codes.")
           else "Tables and figures refer to questions by their code. This is where to look one up."),
    ws_table(dictionary_table(state)),
    rename_html(tagList(
      if (length(mw)) tagList(tags$h3("Answers counted together"), ws_list(mw)),
      if (NROW(state$item_drops)) tagList(tags$h3("Changes to the battery"),
        ws_table(transmute(state$item_drops, `Items removed` = items, `Reason given` = reason, `Structure at the time` = structure_before)))), nm))
}

report_structure <- function(state) {
  s = state$search
  tagList(
    tags$p("Before the structure was chosen, the answers were compared with random ones, and solutions in which every item may ",
           "load on every factor were fitted. These suggest a structure; they do not decide it."),
    ws_list(search_sentences(s)),
    report_figure(plot_scree(s), 3.6, "Eigenvalues with intervals, against random answers"),
    report_open(structure_solutions(state)),
    tags$h3("The exploratory solutions item by item"),
    report_open(structure_exploratory(state)))
}

report_model <- function(state) {
  labs = factor_labels(state)
  L = loading_rows(state$model, state$measure, state$analysis$dictionary)
  cau = model_cautions(state$model, state$measure, state$model_check, state$analysis$merged, labs)
  tagList(
    tags$p(tags$strong("The structure: "), spec_words(state$spec, labs)),
    tags$p(paste0(if (isTRUE(state$model_accepted)) "Chosen and accepted by the analyst." else "Chosen by the analyst.",
                  " Other structures the analyst fitted: ", max(0L, NROW(state$specs_tried) - 1L), ".")),
    ws_list(fit_sentences(state$model, state$measure, state$model_check)),
    if (length(cau)) warn_box(tags$strong("Read with care"), tags$ul(map(cau, tags$li))),
    report_figure(plot_loadings(rename_rows(L, report_names(state)), labs), plot_loadings_height(L), "Loadings with their intervals"),
    report_open(model_sections(state)))
}

report_factors <- function(state) {
  L = loading_rows(state$model, state$measure, state$analysis$dictionary)
  tagList(
    pmap(state$labels, function(factor, Label, Description, High_end, ...) tagList(
      tags$h3(Label),
      if (nzchar(Description)) tags$p(Description),
      if (nzchar(High_end)) tags$p(tags$strong("A high position means: "), High_end),
      name_loadings(L, factor))),
    tags$div(class = "box", if (identical(state$labels_source, "analyst")) "The analyst wrote the names."
      else paste0("The names were drafted by an AI assistant from the loadings and the wording of the questions, then ",
                  if (isTRUE(state$labels_edited)) "edited by the analyst." else "accepted by the analyst without editing."),
      " Nothing computed depends on them. The numbers are loadings, with 95 percent intervals."))
}

report_groups <- function(state) {
  doms = state$domains
  if (!length(doms)) return(tags$p("No groups were compared in this analysis."))
  dw = cfg_design_words(state)
  labs = factor_labels(state)
  dict = state$analysis$dictionary
  reading = function(v) {
    r = state$domain_reads[[v]]
    if (is.null(r)) return(NULL)
    tags$div(class = "box", tags$p(prose(state, paste0(v, "|finding"), r$finding)),
      if (nzchar(r$caution %||% "")) tags$p(tags$strong("What the design changed: "), prose(state, paste0(v, "|caution"), r$caution)),
      if (reading_outdated(state, v)) tags$p(tags$em(READING_OLD)))
  }
  n_ex = max(state$domains_examined %||% 0L, length(doms))
  tagList(
    tags$p("Each group's average position on each factor is given three ways. The latent mean is the one to read: it is estimated ",
           "inside the model, so it is not pulled toward the average, and its interval includes the uncertainty of the model. ",
           dw$estimator_label, " and Unweighted are averages of the respondents' scores, with and without the survey design. ",
           "They show what the design and the scoring do to the result. 0 is the population average and 1 is one standard ",
           "deviation in the population. Where some people are left out of a comparison, both are those of the people ",
           "compared, and the comparison says so."),
    tags$p(MEAS_NO_INVARIANCE),
    tags$p(paste0(n_verb(n_ex, "comparison was", "comparisons were"), " made, counting any removed, and ", length(doms),
                  if (length(doms) == 1) " is" else " are", " shown. The tests are adjusted for the pairs within a comparison, ",
                  "not for the number of comparisons made.")),
    unname(imap(doms, function(e, v) tagList(
      tags$h3(aux_heading(state, v)),
      reading(v),
      report_open(comparison_body(state, v, on_screen = FALSE)),
      report_open(comparison_tables(e, labs, dict, dw)),
      tags$p(class = "small text-muted", "The recode was ", if (identical(e$proposed_by, "analyst")) "written by the analyst."
             else "proposed by the AI assistant and approved by the analyst.")))))
}

# The one section that names methods and software.
report_method <- function(state) {
  dw = cfg_design_words(state)
  cfg = state$cfg
  tagList(
    tags$ul(
      tags$li("Confirmatory factor analysis with the survey weights, in the lavaan software. ", if (isTRUE(cfg$ordered))
        paste("The answers are treated as ordered categories: weighted least squares on polychoric correlations (WLSMV), on",
              "respondents who answered every item.")
        else paste("The answers are treated as continuous: maximum likelihood with robust corrections (MLR), on respondents who answered",
                   if (isTRUE(cfg$complete_cases)) "every item." else "at least one item.")),
      tags$li("Variance throughout is ", paste0(dw$technical, "."), " The model is fitted again on every replicate, from the main estimates and ",
              "turned to the same sign. Each factor's variance is fixed at one. Loadings and correlations have their intervals on ",
              "Fisher's scale, and reliabilities on the logit scale."),
      tags$li("The eigenvalues are read against parallel analysis with ", cfg$n_pa, " random data sets, each as large as the sample is ",
              "worth once its design is counted. The exploratory solutions are rotated (geomin)."),
      if (length(state$domains)) tags$li("Groups are compared by regressing the factors on the groups inside the model, on every replicate. ",
              "Pairs are tested with the covariance from the replicates and adjusted by Holm's method.")),
    tags$h3("What was checked, and what was not"),
    ws_table(status_table(state)),
    tags$h3("The settings of this analysis"),
    ws_table(config_summary(state, state$cfg)))
}

# The decision log is markdown written as decisions are made, shown as what it is.
report_decisions <- function() tagList(
  tags$p("Each choice, with the evidence that was on the screen when it was made. Factors go by the short names they had then."),
  unname(imap(WISE_LOGS, function(f, which) {
    txt = read_decisions(which)
    if (nzchar(txt)) tagList(tags$h3(tools::toTitleCase(which)), tags$pre(txt))
  })))

report_downloads <- function(state) {
  tables = report_tables(state)
  tables = list_assign(rename_tables(tables, report_names(state)), questions = tables$questions)
  button = function(key, label) tags$button(class = "dl", type = "button", `data-dl` = key, label)
  tagList(
    tags$p("Each button saves one table as a file a spreadsheet can open. A blank number is one the data do not determine."),
    tags$p(map(names(tables), function(k) button(k, REPORT_TABLES[[k]])), button("all_tables", "Every table in one file")),
    tags$script(type = "application/json", id = "svymeasurement-data", HTML(report_payload(tables))),
    tags$script(HTML(REPORT_JS)),
    tags$script(HTML(paste0("const TABS = ", jsonlite::toJSON(REPORT_TABS), ";", REPORT_NAV_JS))))
}


# ---- 4. the document -------------------------------------------------------------------

REPORT_TITLE <- "What the battery measures, and how groups compare"

# Writes the report and returns its path. The shared report_html() adds the log of every
#   value set and Methodology's limits. It opens as a dashboard: the summary first, and a
#   tab for each part (REPORT_TABS). classification is not printed as a banner; the
#   marking the analyst gave is in the log.
build_report_html <- function(state, summary_text = NULL, not_answered = NULL, classification = meas_classification(state)) {
  nm = report_names(state)
  sect = function(title, ...) list(title = title, body = rename_html(tagList(...), nm))
  as_is = function(title, ...) list(title = title, body = tagList(...))
  sections = list(
    sect("Summary", tags$style(HTML(REPORT_CSS)),
         report_summary(state, summary_text, not_answered, if (nzchar(summary_text %||% "")) current_prose(state, "report_briefs"))),
    sect("The survey and its design", report_design(state)),
    as_is("The questions analysed", report_battery(state)),
    sect("How many factors", report_structure(state)),
    sect("The factors", report_factors(state)),
    sect("The model", report_model(state)),
    sect("How groups compare", report_groups(state)),
    sect("What not to overclaim", ws_list(report_caveats(state))),
    sect("How the numbers were made", report_method(state)),
    sect("Decisions, with the evidence on screen", report_decisions()),
    as_is("Tables to download", report_downloads(state)))
  path = wise_path("output", "report.html")
  report_html(path, REPORT_TITLE, sections, state$log, tags$div(class = "limits", METHOD_LIMITS))
  path
}
