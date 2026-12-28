# report.R: the report, the one download. A shared file: the same bytes in
#   template/ and in every tool (tests/contract.R checks it).
#   One HTML file: what the tool computed in the order the tool declares, the decision log, and the limits
#   from the Methodology page. Drawn on white: a report is paper.
#   A tool may ask for the dashboard: its sections become tabs, the first a summary page of
#   tiles and briefs (dash_tiles(), dash_found(), dash_briefs()), and the sub-sections fold.
#   Function definitions and constants only.

# sections is a list of list(title, body), body any HTML (htmltools tags or a
#   string, which is escaped). log is state$log. limits is the Methodology
#   page's limits, as tags or text.
#   tabs, when given, makes the report a dashboard: a named list, tab = the titles of the
#   sections it holds (a title here or one of "Decision log" and "Limits"), the first tab
#   being the summary page. NULL writes the one long page.
report_html <- function(file, title, sections, log, limits, tabs = NULL) {
  lt = log_table(log)
  log_html = if (!nrow(lt)) tags$p("Nothing was set.") else
    tags$table(style = "border-collapse:collapse; font-size:13px; width:100%;",
               tags$thead(tags$tr(purrr::map(names(lt), function(h)
                 tags$th(style = "text-align:left; border-bottom:1px solid #999; padding:3px 6px;", h)))),
               tags$tbody(purrr::pmap(lt, function(...) tags$tr(purrr::map(list(...), function(v)
                 tags$td(style = "border-bottom:1px solid #ddd; padding:3px 6px;", v))))))
  htmltools::save_html(tags$html(
    tags$head(tags$meta(charset = "utf-8"), tags$title(title),
              if (!is.null(tabs)) tags$style(htmltools::HTML(DASH_CSS))),
    tags$body(style = "font-family: system-ui, 'Segoe UI', Arial, sans-serif; margin:0; color:#111; background:#fff;",
              tags$main(style = "max-width: 860px; margin: 2rem auto; padding: 0 1rem;",
                        tags$h1(title),
                        purrr::map(sections, function(s) tagList(tags$h2(s$title), s$body)),
                        tags$h2("Decision log"),
                        tags$p("Every value set: who proposed it, and whether and when the analyst confirmed it."),
                        log_html,
                        tags$h2("Limits"),
                        limits),
              if (!is.null(tabs)) tags$script(htmltools::HTML(paste0("const TABS = ", dash_json(tabs), ";", DASH_JS))))), file)
}

# ---- the dashboard ---------------------------------------------------------------
# The file is the whole document underneath: with no script, and in print, every section
#   is shown in order. A tool sets its own colour with --dash-accent.

DASH_CSS <- "
:root{--dash-ink:#1a1a1a;--dash-mute:#5c5c5c;--dash-rule:#d8d8d8;--dash-wash:#f4f5f6;--dash-accent:#2b6a7c;}
main{max-width:1000px !important;}
.tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:1.1em 0;}
@media (min-width:1000px){.tiles{grid-template-columns:repeat(var(--dash-n,3),1fr);}}
@media (max-width:520px){.tiles{grid-template-columns:repeat(2,1fr);}}
.tile{border:1px solid var(--dash-rule);border-radius:6px;padding:10px 12px;background:#fff;}
.tile .k{font-size:12.5px;color:var(--dash-mute);}
.tile .v{font-size:21px;font-weight:600;line-height:1.25;margin:3px 0;}
.tile .n{font-size:12.5px;color:var(--dash-mute);}
.found{border-left:3px solid var(--dash-accent);background:var(--dash-wash);padding:10px 14px;margin:1.1em 0;}
.found h3{margin-top:0;}
.briefs{display:grid;grid-template-columns:repeat(auto-fit,minmax(290px,1fr));gap:10px;margin:1.1em 0;}
.brief{border:1px solid var(--dash-rule);border-radius:6px;padding:10px 14px;}
.brief h4{margin:0 0 .3em;}
.brief p{font-size:13.5px;}
a.go{font-size:13px;color:var(--dash-accent);}
nav.tabs{position:sticky;top:0;z-index:5;background:#fff;border-bottom:2px solid var(--dash-ink);padding-top:8px;margin-top:12px;
         display:flex;flex-wrap:wrap;gap:3px;}
nav.tabs button{font:inherit;font-size:13.5px;padding:6px 11px;border:1px solid var(--dash-rule);border-bottom:0;
                border-radius:5px 5px 0 0;background:var(--dash-wash);color:var(--dash-ink);cursor:pointer;}
nav.tabs button.on{background:var(--dash-ink);border-color:var(--dash-ink);color:#fff;}
.tabbed .panel{display:none;}
.tabbed .panel.on{display:block;}
.tabbed .panel > section:first-child > h2{margin-top:1.1em;}
details.sub{border-bottom:1px solid var(--dash-rule);}
details.sub > summary{font-size:16px;font-weight:600;padding:9px 0;cursor:pointer;}
details.sub[open] > summary{margin-bottom:.2em;}
.fold{text-align:right;margin:.4em 0 0;}
.fold button{font:inherit;font-size:13px;padding:5px 10px;border-radius:4px;border:1px solid var(--dash-rule);
             background:#fff;color:var(--dash-ink);cursor:pointer;}
.fold button:hover{border-color:var(--dash-ink);}
@media print{nav.tabs,.fold,a.go{display:none;} .tabbed .panel{display:block;} img,tr{break-inside:avoid;} pre{white-space:pre-wrap;}}
"

# Nothing here computes. It moves each section under its tab (a section named in no tab
#   joins the last tab but one), folds the sub-sections of every tab but the first, and
#   opens everything again for print.
DASH_JS <- "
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
      b.type = 'button'; b.textContent = 'Open every part';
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

# The tabs as the script reads them. </ is escaped: inside a script it would end it.
dash_json <- function(tabs) {
  q = function(x) paste0("\"", gsub("</", "<\\/", gsub("([\"\\\\])", "\\\\\\1", x), fixed = TRUE), "\"")
  paste0("{", paste(purrr::imap_chr(tabs, function(v, k) paste0(q(k), ":[", paste(q(v), collapse = ","), "]")), collapse = ","), "}")
}

# The numbers a reader looks for first. tiles: a list of list(k, v, n), the label, the value
#   as the tool prints it elsewhere in the report, and a note; NULL entries are left out. A
#   tile reports; it does not say good or poor.
dash_tile <- function(k, v, n = NULL) list(k = k, v = v, n = n)

dash_tiles <- function(tiles) {
  tiles = purrr::compact(tiles)
  tags$div(class = "tiles", style = paste0("--dash-n:", length(tiles), ";"), purrr::map(tiles, function(t)
    tags$div(class = "tile", tags$div(class = "k", t$k), tags$div(class = "v", t$v), tags$div(class = "n", t$n))))
}

# What was found, under its heading: the adviser's paragraph, or the tool's own list.
dash_found <- function(heading, ...) tags$div(class = "found", tags$h3(heading), ...)

# A brief on each part, with a way into its detail. briefs: a list of list(title, text, tab),
#   tab being the name of the tab that holds the part.
dash_brief <- function(title, text, tab) list(title = title, text = text, tab = tab)

dash_briefs <- function(briefs)
  tags$div(class = "briefs", purrr::map(purrr::compact(briefs), function(b)
    tags$div(class = "brief", tags$h4(b$title), tags$p(b$text),
             tags$a(class = "go", href = "#", `data-go` = b$tab, paste0("Open: ", b$tab)))))
