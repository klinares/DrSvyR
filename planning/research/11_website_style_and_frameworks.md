# 11. Website style and error frameworks (klinares.github.io)

Source: D:\repos\klinares.github.io (read-only). Tags: [F path:line] = read from file; [INF] = my inference.
Paths below are relative to that repo unless stated. No key, token, .env or .Renviron file was opened.

## 0. Site anatomy

- Quarto website, `page-layout: custom`, no TOC, no search, single dark theme [F _quarto.yml:1-33].
- Rendered pages: index.qmd (hero + projects), methods.qmd (error-framework atlas), coursework.qmd, 404.qmd [F _quarto.yml:7-11]. Course reference HTML files are copied as-is.
- Theme files: assets/theme.scss (shared CSS, 119 lines), assets/head.html, assets/nav.html, assets/scripts.html (footer), assets/site.js (31 lines), assets/film.js (hero canvas, 315 lines), assets/methods.js (atlas, 678 lines), assets/favicon.svg.
- Each page puts its own page-specific `<style>` inside a raw ```{=html} block, in the .qmd.
- Plain HTML/CSS/JS with no frameworks. The homepage and atlas use hand-written template-literal HTML [F assets/methods.js:343-480]. Quarto's Bootstrap sits underneath but is mostly overridden.

## 1. Visual design system

### 1.1 Fonts
- One family everywhere: **Inter**, weights 400/500/600/700, loaded by Google Fonts `@import` in assets/theme.scss:3.
- Stack: `"Inter",system-ui,-apple-system,"Segoe UI",sans-serif` [F theme.scss:27]. Bootstrap sass vars are set to the same stack, including `$font-family-monospace` [F theme.scss:10-12].
- Body is 16px/1.65 [F theme.scss:32]. `$font-size-root:16px`, `$line-height-base:1.65`, `$headings-font-weight:600` [F theme.scss:13-15].
- Heading rule is "all headings 18px, name 30px/58px, no italics": h2/h3 18px, weight 600, line-height 1.35 [F theme.scss:35]. The h1 in `.page-head` is 30px, weight 650, line-height 1.2 [F theme.scss:52]. The hero name is `clamp(40px,5.2vw,58px)`, weight 700, line-height 1.08, letter-spacing -0.025em, `white-space:nowrap` [F index.qmd:33]. The degree suffix is 0.55em, weight 500 [F index.qmd:34].
- Headings use `letter-spacing:-0.01em` [F theme.scss:104]. Atlas headings use -0.02em.
- Italics are forbidden globally: `*, *::before, *::after { font-style:normal !important; }` [F theme.scss:33].
- Eyebrow/label style: 14px, weight 600, letter-spacing .04em, accent colour [F theme.scss:51]. Small caps-style labels are 12-13px, uppercase, letter-spacing .07-.08em [F index.qmd:92,94].
- Mono: index.qmd declares `--mono:"JetBrains Mono",ui-monospace,Consolas,monospace` [F index.qmd:16], but JetBrains Mono is not loaded on the site, so it falls back to ui-monospace/Consolas. theme.scss sets `--mono` to Inter [F theme.scss:28]. So on the methods page, "mono" labels render in Inter [INF, not verified in browser]. The chat app does load JetBrains Mono for code [F chat/app.R:66].
- Chat app (Shiny): `bs_theme(version=5, base_font=font_google("Inter"), code_font=font_google("JetBrains Mono"))` [F chat/app.R:65-66].
- Greek/maths glyphs and symbols (η, §, Σ) are rendered inline in Inter.

### 1.2 Colour tokens (the site is dark-only)
`:root` in assets/theme.scss:20-29, repeated in index.qmd:9-17:

| Variable | Value | Use |
|---|---|---|
| `--bg` | #1a2130 | page background ("dark slate, not black", index.qmd:8) |
| `--bg-2` | #202939 | alternate band background (`.band.alt`) |
| `--surface` | #252f41 | cards, panels, chat panel |
| `--surface-2` | #2d384c | raised/inner surface, chips, back of flip card, logo tile |
| `--line` | rgba(255,255,255,.09) | hairline borders |
| `--line-2` | rgba(255,255,255,.17) | stronger borders, ghost buttons |
| `--text` | #eef1f6 | primary text |
| `--text-2` | #bcc4d3 | body/secondary text |
| `--muted` | #8b95a8 | captions, tertiary |
| `--accent` | #f08a62 | coral/orange: links, eyebrow, active nav underline, hover, "Measurement" colour |
| `--accent-2` | #8f9bff | periwinkle: "Representation" colour, third timeline dot |
| `--accent-3` | #4fd1c5 | teal: kind labels, course codes, "thread" emphasis |
| `--grad` | linear-gradient(100deg,#f08a62 0%,#e7799a 55%,#a3acf5 100%) | coral to pink to lavender: timeline line, progress segments, Ask-me avatar and FAB |
| `--nav-bg` | rgba(26,33,48,.82) | translucent sticky nav (with `backdrop-filter:blur(10px)`) |

Other literals:
- `<meta name="theme-color" content="#1a2130">` [F head.html:2]. `document.documentElement.dataset.theme="dark"` is forced [F head.html:1].
- Bootstrap vars: `$body-bg #1a2130`, `$body-color #eef1f6`, `$link-color/$primary #f08a62` [F theme.scss:6-9].
- Ask-me card gradient fill: `linear-gradient(100deg,#4a3a44,#3b3550 60%,#333d5c)` with a `--grad` border via the padding-box/border-box trick [F index.qmd:153].
- Estimation colour (atlas only): #c08ae6 (purple), soft rgba(192,138,230,.13), deep #dab8f2 [F methods.qmd:~19-21]. The same lines define:
  - `--rep:#8f9bff; --rep-soft:rgba(143,155,255,.13); --rep-deep:#b7beff`
  - `--meas:#f08a62; --meas-soft:rgba(240,138,98,.13); --meas-deep:#f6ad8f`
  - `--on-arm:#0b0e15` is the text colour on a selected solid pill.
- Light variant for the atlas exists but is unreachable because the page is forced dark [F methods.qmd html[data-theme=light] block]: rep #4f5bd5, meas #d9542b, inf #7b3fa8, `--on-arm #fff`.
- SVG illustration literals in index.qmd:200-300: dots #5d6779; strata tints rgba(143,155,255,.08), rgba(79,209,197,.07), rgba(240,138,98,.07); strokes #bcc4d3/#8b95a8; fills #2d384c; text #4fd1c5.
- Favicon: navy #0f1f38 square, #a8c4d8 grid at .18 opacity, cream #f5f0e8 bell-curve stroke, rust #c94f2a dot [F assets/favicon.svg:2-5]. This is a different palette from the page. Note the file embeds a large C2PA metadata block; do not copy it.
- Chat app palette is a slightly deeper dark [F chat/www/style.css:2-9]:
  - Background: `--bs-body-bg #07090f`.
  - Text: body text #e9edf4, secondary #b4bccb, tertiary #7d8799.
  - Surfaces: secondary-bg #10151f, tertiary-bg #0d121b.
  - Accents: primary #f08a62, link hover #f6ad8f.
  - User bubble: rgba(240,138,98,.14).
  - A light theme is defined (bg #fbfaf8, text #12161f, primary #d9542b, hover #a63d1c, bubble rgba(217,84,43,.09)). It is selected with `?theme=light|dark` via chat/www/theme.js:1-6.

### 1.3 Spacing, radius, shadow, borders
- Container `.wrap { max-width:1120px; margin:0 auto; padding:0 2rem; }` [F theme.scss:38].
- Section bands: `.band { padding:3.25rem 0 }` on the home page [F index.qmd:65] and 6rem in theme.scss:56. `.band.alt` has `--bg-2` with 1px `--line` top and bottom [F theme.scss:57].
- Inner page header: padding 5rem 0 3rem [F theme.scss:50].
- Radii:
  - Cards/panels 16px (flip cards, steps, atlas panels).
  - Large cards/outer frames 18-20px (Ask-me block 18px, chat panel 20px).
  - Course cards 14px.
  - Small pills/atlas nodes 8px.
  - Buttons/chips 999px (full pill).
  - Logo tile 9px.
- Borders are always 1px `--line`, escalating to `--line-2` on hover. Hover on course cards swaps to the accent colour with `translateY(-3px)` [F coursework.qmd:12-14].
- Shadows are rare: only on floating elements.
  - Chat panel: `0 40px 90px -30px rgba(0,0,0,.75)` [F theme.scss:81].
  - FAB: `0 10px 28px -14px rgba(0,0,0,.7)`.
  - Ask-me card: `0 22px 50px -30px #e7799a`, growing on hover [F index.qmd:154].
  - Cards otherwise rely on border plus surface tone, not shadow.
- Gaps are 1rem in grids and 2.25rem between major columns. Section header (`.head`) is flex with baseline alignment, the title on the left and a muted 15px descriptor pushed right (`margin-left:auto`) [F theme.scss:58-59].
- Buttons: `.btn` is a pill, solid `--text` fill with `--bg` text, weight 600, hover `translateY(-2px)`; `.btn.ghost` is transparent with a `--line-2` border, accent on hover [F theme.scss:61-65]. Secondary pill buttons are transparent with a `--line-2` border [F index.qmd:101,108].
- Chips: pill, 13px, `--surface-2` background [F index.qmd:79]. Tags: 12px pill, transparent with a 1px line [F index.qmd:107].

### 1.4 Layout
- **Nav** (assets/nav.html + theme.scss:41-47): sticky, 58px tall, translucent blurred `--nav-bg`, 1px bottom line. Left is a 34x34 rounded "KL" monogram tile (`--surface-2`, radius 9px). Text links (Work, Methods, Coursework, "Ask me", GitHub) are 15px, `--text-2`. The active page has a 2px accent underline, set by site.js:4-5 from `data-page`.
- Below 700px the GitHub link hides and the gap shrinks [F theme.scss:105-112].
- **Hero** (index.qmd:29-63,163-184): full-height section `min-height:min(calc(100vh - 58px),720px)`. A `<canvas>` fills the section as the background; copy sits left at max-width 34rem with the name, two intro paragraphs and a 3-step vertical "path" timeline (gradient line that draws itself, three coloured dots). A bottom HUD holds a caption plus 4 progress segments plus a play/pause button.
- **Approach band** ("flow", index.qmd:72-81,196-): 4-column grid of "step" cards (Design / Measure / Model / Deliver), each with a 96px illustration box containing an inline SVG, an h3, a muted one-line question, and chips. A faint gradient line runs behind the cards (`.flow::before`, hidden at <=980px).
- **Ask-me block**: one wide gradient-bordered button card (avatar circle, title and sentence, "Start a conversation" gradient pill). Described in the source as "the one gradient block on the page, so it stands out" [F index.qmd:150].
- **Projects**: 3-column grid of **flip cards** (front: kind label in teal uppercase, h3, "The gap" label, one sentence, tags, "See the impact" button; back: "Impact" and "How" labels, link). A "Show 7 more projects" toggle reveals a second grid.
- Publications: a 2-column list (5.5rem year column and text) with top-border rows. Education: a 3-column grid.
- Footer: 14px muted, 1px top border, two items split left/right [F assets/scripts.html, theme.scss:67-68].
- Breakpoints: 980px (4 and 3 columns become 2, flow line hidden, canvas opacity .25), 620px (single column), 900px (atlas grid collapses), 700/420px (nav) [F index.qmd:133-135].
- Coursework page: 3-column `a.course` cards (14px radius), grouped by "group" blocks with top borders [F coursework.qmd:8-22].

### 1.5 Animation and interaction
- Scroll reveal `.fade`: opacity 0 and translateY(18px) becoming visible over .9s with `cubic-bezier(.2,.8,.2,1)`, triggered by an IntersectionObserver (threshold .08) [F theme.scss:70-71, site.js:7-8]. The main easing curve throughout is `cubic-bezier(.2,.8,.2,1)`.
- The timeline `.path` draws its line with `scaleY` 0 to 1 over 1.6s, with staggered list item transitions (.4s/.9s/1.4s delays) [F index.qmd:137-148].
- Flip cards: CSS 3D `rotateY(180deg)`, perspective 1400px, .7s. The hidden face is made `inert`; the whole card is clickable [F index.qmd:83-90, 270-280 script block].
- Hero "film": a dependency-free canvas particle animation that loops four statistics scenes (3D latent classes, regression with CI band, Bayesian prior-to-posterior, sampling distribution). It runs at 55% speed, pauses off-screen and in hidden tabs, and freezes under `prefers-reduced-motion` [F assets/film.js:1-30].
- Step SVGs use native SMIL `<animate>` (dur 4s, indefinite) [F index.qmd:200-300]. They are hidden when reduced motion is requested [F index.qmd:136].
- "Ask me" chat widget: a floating gradient pill button (bottom-right) opens a 440x660 panel that slides up (`translateY(24px) scale(.94)` to none, .45s) and lazy-loads an iframe of the hosted Shiny chat on first open. Escape closes it. While waiting it shows a pulsing gradient orb (`@keyframes orb`) [F theme.scss:73-95, site.js:10-30].
- Hover micro-interactions: `translateY(-1px/-2px/-3px)` plus border/colour change; focus-visible outlines are 2px accent.
- Reduced-motion media queries are present [F theme.scss:97, index.qmd:136].

### 1.6 Icons
- No icon library. Glyphs are plain characters or inline SVG: "→" arrows, "×" close, "§", Greek letters, a hand-drawn SVG for the hero film controls. Avatars are initials ("KL") on a gradient circle [F nav.html:2, theme.scss:85].

### 1.7 How diagrams are drawn
- The four "Approach" illustrations: hand-written inline SVG with SMIL animation [F index.qmd:199-300].
- Hero: raw Canvas 2D [F assets/film.js].
- Methods atlas: no SVG, D3 or mermaid. Frameworks are **HTML/CSS flowcharts** built from template strings in JS: `stage()` boxes, `edge()` rails (a 1.5px vertical border-left line) carrying clickable `pill()` buttons for each error [F assets/methods.js:331-340]. The BDTE "matrix" is a real HTML `<table>` with highlighted row, column and cell classes [F methods.js:382-403 plus init CSS]. The TED-On diagram is a 3-column CSS grid spine (`.srow{grid-template-columns:1fr 188px 1fr}`) [F methods.js init CSS].
- A framework section is a "stage head" (h2 plus citation chip), a description paragraph, the diagram, and a footnote. Clicking any `[data-node]` fills a sticky right-hand "field notes" panel (Definition, In practice, Worked example, References) [F methods.js:560-585, 597+].
- Colour coding by arm: periwinkle = Representation (code R1.. / T1..), coral = Measurement, purple = Estimation/Analytic, grey = foundation. A three-colour legend is shown in the page header [F methods.qmd:~11-14].

## 2. The error frameworks as presented

Methods page: index of tabs [F methods.qmd tab list]: TSE ("Surveys"), Total Error Framework ("Found data"), Big Data Total Error ("Any dataset"), TED-On ("Social platforms"), Metered/TEM ("Web tracking"), Total Twitter Error ("Twitter"), Silicon Samples ("AI / LLMs"), Crosswalk ("Compare"). Page title text: "Every data source fails in its own way. This is the map I work from." [F methods.qmd:~8].

Content dictionary `C` is in assets/methods.js:12-327; diagrams at :341-480; headings/descriptions/footnotes at :530-557.

### 2.1 Total Survey Error (Groves et al. 2004, 2011) [F methods.js:14-90; diagram 343-357]
Diagram: two arms converging to "Survey Statistic: the published estimate".
- **Representation, "the who"**: stages Target Population, then Sampling Frame, then Sample, then Respondents, then Post-survey Adjustments. Errors sit on the transitions:
  - R1 Coverage Error (target to frame): gap between target and frame population, comprising undercoverage, overcoverage and duplication; essentially nonobservable [F :15-18].
  - R2 Sampling Error (frame to sample): the one routinely quantified, a variance phenomenon [F :23-26].
  - R3 Nonresponse Error (sample to respondents): unit vs item; partly observable [F :29-32].
  - R4 Adjustment Error (respondents to adjusted): errors from weighting/calibration/raking meant to repair coverage and nonresponse [F :37-40].
- **Measurement, "the what"**: stages Construct, then Measurement, then Response, then Edited Response.
  - M1 Validity (Construct Error): gap between construct and measure; "a perfectly reliable question can still measure the wrong thing" [F :43-47].
  - M2 Measurement Error: deviation of reported from true value, bias or variance, with `yᵢ = μᵢ + εᵢ` [F :50-54].
  - M3 Processing Error: entry, editing, coding and disclosure limitation [F :57-60].
- **Foundations chips** [F :65-91]: Σ Mean Squared Error (MSE = Bias² + Variance); B Bias (systematic, non-compensating); V Variance (random, compensating); Q Data Quality Beyond Accuracy (relevance, timeliness, coherence, accessibility, interpretability); P The Population Cascade (Inferential, then Target, then Frame, then Survey population).
- Strengths/weaknesses footnote at [F :549].

### 2.2 Total Error Framework (TEF; Amaya, Biemer & Kinyon 2020, JSSAM) [F methods.js:93-142; diagram 359-380; desc :541]
Site description: adapts TSE to found/Big Data "by cutting the S"; keeps TSE vocabulary but is organised into **eight components** over a deliberately non-linear process (ETL loop is iterative) [F :541].

Process ribbon (chronological, shared steps marked): Define Population / Construct Frame, Identify Sources / Draw Sample / Design Questionnaire / Conduct Survey / ETL (Extract, Transform, Load) / Process Data / Model / Create Estimates / Draw Inference [F :359-363].

Eight components (code, arm, title, card hint text exactly as coded [F :369-376]; arms from `C`):

| Code | Arm | Title | Short hint on the card |
|---|---|---|---|
| T1 | Representation | Coverage / Domain Error | "Undercoverage, overcoverage, duplication — even without a frame." |
| T2 | Representation | Sampling Error | "Census often possible; huge N makes trivial gaps 'significant.'" |
| T3 | Measurement | Specification Error | "Predefined variables may not match your construct." |
| T4 | Representation | Nonresponse / Missing Data Error | "Unit & item missingness from many hidden causes." |
| T5 | Measurement | Measurement / Content Error | "'Content error': bad readings, transcription, stale values." |
| T6 | Measurement | Processing Error | "ETL transforms + record-linkage errors." |
| T7 | Estimation/Analytic | Modeling / Estimation Error | "Unknown missingness; thin records limit imputation." |
| T8 | Estimation/Analytic | Analytic Error | "Granular but often univariate; biases ignored." |

Grouping on the site: Representation = T1, T2, T4; Measurement = T3, T5, T6; Estimation/Analytic = T7, T8 [F arms in `C` :93-142]. Definition lines (each is longer in the file, paraphrased here):
- T1: frame errors at unit and within-unit level; for Big Data the represented population can still be distorted; "domain" subsetting can itself cause coverage error [F :94-96].
- T2: variance from drawing a sample, plus inadequate sub-domain sizes; Big Data census makes sampling error possibly N/A but large N gives significant-but-trivial differences [F :101-103].
- T3: the concept needed does not align with the concept implied by the available data item [F :107-109].
- T4: unit and item nonresponse; Big Data parallel is unit and item missingness; formula (missing rate) x (complete vs missing difference) [F :113-118].
- T5: deviation of recorded from true value; "content error" for Big Data (false readings, outdated information) [F :121-123].
- T6: entry, coding, editing, disclosure limitation, conversion, plus ETL and record-linkage error [F :128-129].
- T7: weighting and imputation deficiencies; the missing-data mechanism for Big Data is unknown [F :133-135].
- T8: errors by data users in analysing and interpreting; granularity strength, univariate weakness [F :139-141].
- Footnote: in the original RECS case study six of eight were assessed; modeling and analytic were set aside [F :550].

### 2.3 Big Data Total Error / row-column-cell (BDTE; Biemer & Amaya 2020; AAPOR 2015) [F methods.js:144-161; diagram 382-403]
Banner: "Total error = Row error + Column error + Cell error" over a real HTML table (Rec # by V1..Vk) with a highlighted row, column and cell and a key: a **row** is a unit, a **column** is a characteristic, a **cell** is one value [F :383-402].
- D1 Row Error (Representation): which units appear; omission, duplication, erroneous inclusion [F :145-149].
- D2 Column Error (Measurement): which characteristics; misspecified or outdated variables; "the rectangular-data analogue of specification error" [F :151-155].
- D3 Cell Error (Measurement): the intersection; content error (measurement, linking, processing) plus missing data [F :157-160].
- Footnote: simple and general but not directly applicable to unstructured data [F :551].

### 2.4 TED-On (Sen et al. 2021, POQ; digital traces on online platforms) [F methods.js:163-226; diagram 405-428]
Layout is a spine with Measurement/traces on the left and Representation/users on the right, converging on "Estimate". Process spine rows: Construct Definition, Platform Selection, Data Collection, Data Preprocessing, Data Analysis.
- Measurement (traces): O1 Validity (at Construct Definition), O2 Platform Affordances Error (Platform Selection), O3 Trace Selection Error (Data Collection), O4 Trace Augmentation Error and O5 Trace Reduction Error (Preprocessing), O6 Trace Measurement Error (Analysis).
- Representation (users): O7 Platform Coverage Error, O8 User Selection Error, O9 User Augmentation Error, O10 User Reduction Error, O11 Adjustment Error.
- "Why TED-On renames everything": traces and users instead of responses and respondents [F :222-226].
- Hint: platform affordances error has no survey analogue [F :541 description of tedon].

### 2.5 Other tabs
- TEM, Metered/web-tracking (Bosch & Revilla 2022): seven components E1 Specification, E2 Coverage, E3 Sampling, E4 Measurement, E5 Processing, E6 Missing Data, E7 Adjustment [F :229-263, diagram 430-451].
- Total Twitter Error (Hsieh & Murphy 2017): W1 Coverage, W2 Query, W3 Interpretation [F :266-282, diagram 453-462]. Critiqued as conflating sources [F :555].
- AI/"silicon samples" (not a published framework): A1 Validity/Specification, A2 Measurement/Content, A3 Coverage/Representation, A4 Modeling/Estimation, A5 Processing, A6 Analytic, plus an intro card; ends with a "constructive side" note [F :284-327, diagram 464-479].
- Crosswalk table: rows = error concepts, columns = "Survey data (TSE)", "Found data (TEF, BDTE, TED-On, TEM)", "AI silicon samples" [F :489-]. Example rows are "Construct & validity" and "Coverage".

### 2.6 Course reference documents (headings only)
- courses/total_survey_error_SURV720/SURV720_reference.html (title "SURVMETH 720 — Reference Summary"):
  - Key concept headings: Total Survey Error (TSE) Framework; The Population Cascade; Mean Squared Error and the Bias–Variance Split; Data Quality Dimensions ("Fitness for Use"); Cost–Error Tradeoffs; Coverage Error; Nonresponse Error; Weighting and Calibration; Measurement Error: True Scores and Effects; Construct Validity and Reliability; Methods to Study Measurement Error; Interviewer Effects; Respondent Factors and Satisficing; Questionnaire Design Effects; Processing Error; Coding Open Responses and AI/NLP; Disclosure Avoidance and Synthetic Data; Analytic Error; Multiple Sources of Survey Error; TSE and Found/Big Data.
  - Core Equations: MSE, Coverage Bias, Nonresponse Bias, AAPOR RR1-RR4, Classical True Score Model, Measurement/Method-Effect Model, Interviewer Variance and ICC, Design Effect (Interviewers and Coders), Effective Sample Size, Reliability, Validity–Reliability Relationship, Attenuation in Regression, Satisficing, Propensity-Score Nonresponse Weight.
  - R packages listed: tidyverse, dplyr, tidyr, ggplot2, scales, knitr.
  - The "TSE and Found/Big Data" section defines designed vs found data ("custommade" vs "readymade"), lists found-data traits (volume, velocity, nonreactivity, low cost vs nonrepresentativeness, algorithmic confounding, volatility, incompleteness) and names BDTE (row/column/cell), TED-On, non-probability panels, Google Flu Trends, Total Twitter Error and LLM synthetic respondents.
- courses/total_survey_error_II_SURV721/SURV721_reference.html ("SURV 721 / SURVMETH 721 — Reference Summary"): TSE; systematic error vs random error; scientific reasoning cycle; research question and article structure; unit vs item nonresponse; nonresponse bias (deterministic and stochastic); MCAR/MAR/MNAR; MICE; psychometric measurement models (IRT, CFA, LCA); the Latent-to-Language (L2L) framework; prompt tiers and anchor-and-adjust; silicon sampling; evaluation (train/test, cross-validation); design-based inference; accuracy vs distributional fidelity; LLM-specific error (world-knowledge bias, DIF cues). Core equations: deterministic and stochastic nonresponse bias, MNAR mechanism, MSE decomposition. Packages: mice, miceRanger, mixgb, xgboost, brms (cmdstanr), survey.
- **Attribution discrepancy to resolve before citing** [INF from comparing two files]: the methods page attributes **TEF** to Amaya, Biemer & Kinyon 2020 and **BDTE** to Biemer & Amaya 2020 [F methods.js:530-533 HEAD]. The SURV720 reference attributes BDTE (row/column/cell) to "Amaya, Biemer & Kinyon 2020" [F SURV720_reference.html "TSE and Found/Big Data" section]. Verify against the papers before the landing page names an author for either.

## 3. The site's chat feature

- What it is: "Ask Kevin", a separate Shiny app in chat/ (app.R, github.R, build_corpus.R, build_knowledge.R, persona.md, knowledge.md, corpus.rds, manifest.json, www/style.css, www/theme.js). It is an AI version of the owner that answers about his projects in the first person [F chat/app.R:1-6, persona.md:1-37].
- Stack: shiny, bslib, **shinychat** (`chat_ui`), **ellmer** (`chat_openai_compatible`) [F chat/app.R:14-17,57-60,68].
- Provider and model: **OpenRouter**, `base_url "https://openrouter.ai/api/v1"`, model **`google/gemma-4-31b-it`** (comment names `google/gemma-4-26b-a4b-it` as the cheaper alternative), `max_tokens 700`, `temperature 0.4` [F app.R:20-21,57-60].
- Tools: three tools in github.R let the model search a prebuilt corpus (corpus.rds of repo READMEs/docs) and list/read repo files live, capped at 6 lookups/question [F app.R:1-6,25,80]. System prompt = persona.md plus knowledge.md [F app.R:34-38].
- Key handling:
  - The key is the server environment variable `OPENROUTER_API_KEY`. It is set as a content Variable on Posit Connect Cloud; locally it comes from chat/.Renviron, git-ignored and never uploaded. It is "read on the server only and never sent to the browser" [F app.R:8-12; .gitignore:9-13 lists chat/.Renviron, .Renviron, chat/rsconnect/].
  - The key is read via `credentials = function() Sys.getenv("OPENROUTER_API_KEY")` [F app.R:59]. If it is missing, the app posts "The chat isn't configured yet" and stops [F app.R:73-76].
  - File presence only: chat/.Renviron EXISTS on disk (not opened). chat/rsconnect/{connect.posit.cloud,shinyapps.io} deploy records exist.
  - **There is no user-supplied-key flow.** The site owner's server holds one key for all visitors. Abuse limits instead: 1200-char input, 20 questions per visit, 400 per day across all visitors [F app.R:21-24,82-91].
- Embedding: site.js builds a floating button and panel and lazy-loads an iframe of the hosted app at `https://01a28f92-b023-584a-c721-a5bf4b7b0320.share.connect.posit.cloud/?theme=dark` [F assets/site.js:11,23]. Hosted on Posit Connect Cloud (older copy on shinyapps.io per README:64).
- Chat theming: bslib `bs_theme(version=5, bg "#07090f", fg "#e9edf4", primary "#f08a62")` plus chat/www/style.css overrides for shinychat web components (`shiny-chat-container`, `shiny-user-message` with 16px/4px asymmetric bubble radius, `shiny-chat-input textarea` with 14px radius and accent focus border, dashed-underline `.suggestion` chips, a `.chat-note` footer) [F www/style.css:19-44, app.R:62-70]. Greeting uses `<span class="suggestion">` for click-to-ask chips [F app.R:46-50].

## 4. How the site describes the owner's tools

The .qmd pages do not name SurvAI, QuestionR or DrSvyR. The only mention is "Shiny tools" in a Deliver chip [F index.qmd:262]. The tools are described in chat/knowledge.md (the chat's knowledge base, built from the site's own files by chat/build_knowledge.R):
- **DrSvyR** is the umbrella repo `github.com/klinares/DrSvyR`. "One of the four DrSvyR tools, which share one engine: a chat interviews the analyst and fills the fields, R checks every value and computes every number, and nothing that can change a result applies until the analyst presses Confirm" [F chat/knowledge.md:50].
- **svysegment** (`DrSvyR/svysegment`, knowledge.md:45-51): Shiny tool finding respondent types with a weighted latent class model and design-based intervals. "200 starts per candidate K · analyst confirms every decision · SPSS / Stata in, report + data out". The single-PSU-stratum halt and the analyst picks K. Tested on a public LAPOP survey.
- **QuestionR** (`DrSvyR/QuestionR`, knowledge.md:53-59): "puts a language model in the role of an expert reviewer and item writer", aimed at measurement error from wording, response options and order. Brief (research question, population, country, mode) is confirmed before Run. Review gives a bottom line and one row per question (Fix, Consider, None found); written items show what the editor changed; steered by text files grounded in survey methodology; labelled "expert-review appraisal or a first draft. It is not a pretest." Key numbers: "evaluate or write · 1 to 10 items per run · every prompt steered by written rules".
- **SurvAI Expert** (`DrSvyR/SurvAI_Expert`, knowledge.md:109-115): retrieval-augmented Shiny assistant over JPSM coursework and two open textbooks, with an audit line flagging unsupported formulas and citations. Key numbers: "108-question check · right source file in top 5: 88% · right course in top 5: 93%". Uses vector and keyword search in DuckDB with rank fusion; the weakest spot is R-code questions.
- **chaRt** (`DrSvyR/chaRt`, knowledge.md:117-123): charts from one data file; confirm missing-value codes and unit of analysis first; R computes data behind every chart and refuses headlines whose numbers it cannot find; "No row of the file is sent to the model as text"; exports a dashboard page, codebook and R code.
- Design principles shared across these descriptions [INF, synthesised from knowledge.md:50,53,119-123]: LLM drafts, R computes, analyst confirms, and outputs are labelled by what they are (appraisal, draft, description).
- Related portfolio language: "Shiny tools" under Deliver; the "Approach: reducing error at each stage" band maps Design / Measure / Model / Deliver [F index.qmd:188-262]. "SurvAI" as a product name appears only as "SurvAI Expert" here, not as a suite.

## 5. Transfer to a Shiny app (bslib + CSS)

Likely to transfer cleanly [INF]:
- Colour tokens and Inter font. `bs_theme(version=5, bg="#1a2130", fg="#eef1f6", primary="#f08a62", base_font=font_google("Inter"))` (the chat app already does this with `#07090f`), plus CSS variables from theme.scss:20-29 pasted in a `tags$style`/www css file. The gradient `--grad` works as-is on buttons, progress bars and text-clips.
- Card/panel styling (surface, 1px line, 14-16px radius), pill buttons and chips, tags, eyebrow/label typography, sticky blurred nav (`position:sticky; backdrop-filter`), `.wrap` container, banded sections.
- Fade-on-scroll `.fade` plus IntersectionObserver (needs a small JS include; Shiny re-renders can reset classes, so apply only to static landing sections).
- Hover lift transitions, focus-visible rings, reduced-motion CSS, flip cards (pure CSS + ~15 lines JS), the self-drawing timeline, gradient-border "Ask me" card, SMIL SVG illustrations (inline SVG works in `HTML()`/`tags$svg`).
- The atlas pattern (HTML/CSS flowchart, with clickable pills filling a side panel). It can be a static HTML/JS block in the landing page (the methods.js `C` dictionary is a ready data source) or use `shiny::actionButton`/`Shiny.setInputValue` for each node, with the side panel as `uiOutput`.
- The shinychat styling from chat/www/style.css:19-44 is already Shiny-native and transfers directly to a "shiny chat" interview. It includes the `?theme=` toggle and the suggestion chips pattern.
- Floating "Ask" FAB + slide-up panel could host the interviewer chat, using bslib `offcanvas` or plain CSS; the iframe-lazy-load pattern is optional if the chat lives in the same app.

Likely to need adaptation or not to transfer:
- The hero canvas film (film.js, 315 lines of custom canvas): lives outside Shiny's reactive model. It can be included as a static asset, but it is heavy for a Shiny page and tied to `.film` DOM ids. Treat it as optional or a much lighter replacement.
- Quarto-specific CSS hacks (`#quarto-content`, `main.content`, `.band` zeroing) are irrelevant; bslib `page_*()` layouts and Bootstrap 5 classes will clash with raw `.wrap/.band/.btn/.tabs/.cards/.chips` class names, because the site's `.btn`, `.tabs`, `.cards`, `.open`, `.flow` collide with Bootstrap names. Prefix them (for example `sv-`) before porting [INF].
- Global `*{box-sizing}` and `h2,h3{font-size:18px}` resets will override Shiny widget typography; scope them.
- Dark-only: the site forces `data-theme=dark` and has no real light theme (only the chat app and an unreachable atlas variant). bslib needs `bs_theme(bootswatch/dark)`/`data-bs-theme="dark"` handling for `selectInput`, `DT`, `plotly`, `ggplot` and datepicker widgets, which the static site never needed. Plots would need matching dark themes (`thematic` or explicit ggplot theme).
- Heavy scroll-driven JS and `position:sticky` interactions are fine on a landing page but are fragile inside `navbarPage`/`page_sidebar` layouts that own scrolling.
- Mono typography is effectively Inter, so there is no code/tabular style to port; add JetBrains Mono for codebook/R-code displays (the chat app already does).
- Favicon carries a large C2PA metadata blob and a different palette (navy/rust); redraw rather than copy.
- API key collection is not in the site at all (server-held key only), so the key-entry form and its security design are new work, not a port.

## 6. Quick pointers (files a designer should open first)
- assets/theme.scss (tokens, nav, buttons, ask panel)
- index.qmd lines 7-162 (page CSS), 163-184 (hero), 186-300 (approach flow with SVG), 300-420 (flip cards)
- methods.qmd (atlas CSS) and assets/methods.js:329-480 (diagram builders), :530-557 (headings), :560-600 (render and panel)
- chat/app.R and chat/www/style.css (the Shiny-native version of this look)
