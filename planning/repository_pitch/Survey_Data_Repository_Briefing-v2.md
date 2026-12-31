# Survey data repository migration briefing

Dec 30, 2026 · Kevin

## Summary

We propose one governed repository for our survey data, questionnaires and technical files. It turns hundreds of studies held as raw files into a described collection that analysts, apps and approved AI tools can search and use. Access stays need to know.

- **It serves four goals.** Make data and materials accessible while safeguarding them, prepare the data for AI tools, enrich it with external non-survey data, and keep a log of projects linked to their code on GitHub.
- **The model is proven.** The structure follows the LAPOP data directory at Vanderbilt: a catalogue of studies, each with the same set of files.
- **The dictionary is the new piece.** It gives a reviewed record of every change and lets an AI tool read what a variable means before it answers.
- **It works across studies.** One search can find every leader favorability question in a region, however each study named it. Past questionnaires become an item bank for designing new surveys.
- **The first step is small.** After discovery, a few pilot studies go through the whole pipeline before anything else moves.

**Decision requested:** approve a discovery phase and a pilot, confirm our office as builder and maintainer, and name the security and IT contacts. Discovery then settles where the repository is housed.

## Why a repository

Today’s system stores files, not knowledge. It is a NoSQL database with Elasticsearch, where users upload and download raw SPSS and PDF files. It holds hundreds of studies and has no maintainer. The only alternative to a repository is to stay with it.

| Need | Stay with the current system | Build the repository |
| --- | --- | --- |
| Finding data and materials | Download raw files and open each one | Search studies, variables and documents |
| Safeguarding | As today | Need to know by role and cadre, enforced once |
| Comparing across studies | Matched by hand, file by file | One search by concept, leader and region |
| AI tools | Not possible without preparing each file by hand | Studies readable by approved models |
| External data | Joined by hand, project by project | Linked once through shared keys |
| Record of projects | No shared log | A registry linked to code on GitHub |
| Upkeep | No maintainer | Our office builds and maintains it |

Baseline figures, such as the number of users and the time it takes to find a file, are still to be added. Discovery supplies the inventory of studies and their formats.

## The proposed repository

The repository is a catalogue of studies, each with the same set of described files, reached through one access layer. The model follows the [LAPOP data directory](https://www.vanderbilt.edu/center-for-global-democracy/data/directory/) at Vanderbilt, which organizes two decades of AmericasBarometer surveys this way.

**One described repository serves every analyst, app and AI tool**

```mermaid
flowchart TB
  subgraph S["Sources"]
    direction LR
    A["Raw SPSS data files"]
    B["PDF questionnaires and reports"]
    C["External non-survey data"]
  end
  S -->|"convert, describe, validate"| R
  subgraph R["Survey data repository: one folder per study"]
    direction LR
    R1["Catalogue<br/>Studies, files and variables"]
    R2["Data<br/>One version per release"]
    R3["Dictionary<br/>Meaning, codes and rules"]
    R4["Documents<br/>Reports as searchable text"]
    R5["Projects<br/>Who used what, with code links"]
  end
  R --> L["Access layer<br/>Need-to-know rules enforced once, for everyone"]
  L --> U1["Analysts<br/>Search, compare and download"]
  L --> U2["Apps and dashboards<br/>Browse and chart"]
  L --> U3["Approved AI tools<br/>Look up, cite and draft"]
  style R3 fill:#1C7C7D,color:#ffffff
```

Everything a study needs sits in one folder, and the dictionary (highlighted) is what makes it readable by software. Every analyst, app and AI tool enters through the same door.

LAPOP’s public directory shows the look we have in mind: one search panel, then one card per study with its tags and files. Ours would also search inside studies, down to the variable, and check access for every user.

![LAPOP data directory: a search panel with filters for publication year, country, project and study year, above two study cards with details, tags and download links](LAPOP_catalogue.png)

*Screenshot: LAPOP Lab data directory, Center for Global Democracy, Vanderbilt University.*

What we keep from LAPOP:

- **One record per study**, with a stable identifier used in links, citations and code.
- **A fixed set of files per study**: data, questionnaire, technical document, codebook and change log.
- **Merged files as studies of their own**, flagged as merged.
- **Search by a few plain fields**: title, year, program and notes.
- **Access terms and a citation format** stated once and attached to every study.

What we add, because LAPOP is built for people browsing a web page:

- **Need-to-know access** by role and cadre, enforced in one place.
- **Search at the level of the variable**, so a question can be found across studies without opening a PDF codebook.
- **Documents stored as text**, so people and AI tools can search questionnaires and technical reports.
- **A validated dictionary per study**, so what the documentation says and what the data holds cannot drift apart.
- **The sample design on record**, replicate weights included.
- **Predictable file locations**, so software can find a file from the catalogue without scraping a page.

## The data dictionary: one file that describes each study

Every study in the repository carries a `data-dict.yaml` file that states what the data contains, and a validator checks that the data matches it. The format is the [data-dict specification](https://github.com/tidyverse/data-dict) from the tidyverse team. It is plain text, built to be written and read by both people and AI agents, and works across R, Python and SQL.

| What we need to know about a study | Where the dictionary records it |
| --- | --- |
| Which tables exist and what each holds | `tables`, each with a label and description |
| What each variable means | `columns`: label, description, type, units |
| Response codes and their labels | `values`, for example `{1: Yes, 2: No}` |
| Plausible values | `range` and `examples` |
| How tables join | `relationships`, with the join and its cardinality |
| Shared terms | `glossary` |
| Standard estimates and filters | `definitions`: named expressions in SQL, R or Python |
| Which release of the data this is | `version`: a number, a date or a hash |
| Variables that must not be shown | `display: restricted` on the column |
| Where the data came from | `origin`: a link to the code that produced it |

**A record of what changed.** The dictionary is a text file kept in version control, so every change to a variable, label or code is a dated, attributed, reviewable difference. The specification itself records only the data version, not a history. The history comes from version control plus a short change log per study, as LAPOP publishes.

**A contract, not a description.** The validator runs three checks: the file follows the specification, the columns and types match the data, and the data obeys the stated rules. It also renders the dictionary as a self-contained website, which gives staff a browsable codebook at no extra cost.

**How an AI assistant uses it.** An assistant running on a staff member’s machine reads the dictionary first to learn what exists, then queries only the tables and columns it needs. The specification is written with this in mind: it asks for example values because they help a language model understand a column, and the `restricted` flag steers agents away from showing sensitive values. The tool also ships two ready-made agent skills, one for reading a dictionary and one for drafting it.

**Limits to plan around.** The specification is at version 0.1.0 and its authors expect breaking changes before 1.0. The validator checks Parquet files only; database tables and Posit Connect pins are planned but not available. The repository therefore stores data as Parquet.

## Sample design and replicate weights

Each study carries a design record beside its dictionary, so every estimate uses the design the study was built on. The dictionary format has no field for this, so the record sits in a companion file, `design.yaml`. It holds:

- the final analysis weight
- the strata and cluster variables
- the replicate weights and their method
- the sample counts
- published benchmark figures to check new estimates against

Replicate weights are central to our work. Any tool built on the repository must support them, and at least one pilot study will use them.

## Searching across studies: leader favorability

A user should be able to ask for all leader favorability in a region and get every matching question, however each study named it. Today the same idea can carry a different variable name, wording and scale in each study. The repository links each variable to a shared concept and records separately which leader it asks about.

|  | Study A | Study B | Study C |
| --- | --- | --- | --- |
| Variable name | `q12` | `fav_ldr3` | `v207` |
| Scale | 4-point | 4-point | 10-point |
| Shared concept | Leader favorability | Leader favorability | Leader favorability |

*Studies, names and scales shown are illustrative.*

Each result shows the study, date, exact wording and leader, and only for studies the user may see. Three rules keep it reliable:

- **Analysts stay in charge.** AI proposes each link, and a public opinion analyst approves it.
- **Comparisons are honest.** Each link is marked as the same, recodable or not comparable. Different scales are flagged, never mixed silently.
- **Each study is estimated first**, with its own weights and variance method. Results are compared or combined only after that.

## An item bank from past questionnaires

Hundreds of past questionnaires can give every new survey a head start. The item bank stores each question with its wording, scale, translations, history and performance.

1. Past questionnaires go in as searchable questions.
2. AI drafts new items and cites the past items it drew on.
3. Analysts review and pretest every draft before use.
4. Approved items and their results return to the bank.

Designers can reuse what works, and exact past wording is on hand so a trend is not broken by accident.

**Look up first, train later if needed.** The AI looks items up under the user’s own access. We recommend not training a model on restricted items, because it could repeat them to someone without need to know. Training on cleared, reusable items stays possible if lookup falls short.

## External data and a log of projects

**External data.** Shared keys for place and time let us read opinion data alongside the conditions around it. Examples are economic indicators, population statistics, geographic boundaries and event timelines. Each source enters with its own dictionary, and each join is saved so the enriched file can be rebuilt.

**Project log.** Each project records its owner, the studies and data versions it used, and a link to its code on GitHub. A published figure can be followed back to its source, and analysts can find earlier work on the same data.

## Impact

The repository changes daily work for everyone who touches the data, and the gain in each case is that the data and its meaning arrive together.

| Group | What changes | Benefit |
| --- | --- | --- |
| Analysts | Find a study, its questionnaire and its variables in one search | Less time locating files and decoding variables |
| Analysts | Load data with labels, codes and design already attached | Fewer design and coding errors in estimates |
| Analysts | Find the same question across studies, countries and years | Trends and regional comparisons without opening each file |
| Questionnaire designers | See how a question was asked before and how it performed | New surveys start from past wording, not a blank page |
| Shiny app developers | Read from the access layer, not from private copies | New apps start from the catalogue; no data handling per app |
| Data stewards | Change a study through a reviewed edit to its dictionary | A full history of what changed, when and by whom |
| Management | Access is granted by role and cadre, and logged in one place | A clear answer to who can see which study |
| The organization | Documentation is checked against the data on every release | Published figures can be traced to a data version |

## Opportunities for AI tools

The repository lets approved AI models look up a study, its design and its documents instead of guessing. Our prototype survey assistant is one example of what this enables, not a fixed workflow. It has two jobs:

- **Questions.** It answers survey methodology questions from a library of 473 documents and about 10,200 passages, with formulas and code.
- **Estimates.** It produces means and proportions with design-based margins of error. One AI role drafts the sample design, a second reviews it, the analyst approves it, and verified statistical code computes every number. The AI model never computes a figure.

**The agent looks things up in the repository and does not guess**

```mermaid
flowchart TB
  S1["Analyst asks<br/>Question or estimate"] --> S2["Agent looks it up<br/>From the repository"]
  S2 --> S3["Analyst approves<br/>The design, before use"] --> S4["Answer returned<br/>Computed, with sources"]
  S2 <-->|"reads only what it needs"| R
  subgraph R["Survey data repository"]
    direction LR
    R1["Catalogue<br/>Which study and release holds the answer"]
    R2["Dictionary and design<br/>Variables, codes, weights and sample design"]
    R3["Documents<br/>Question wording, fieldwork and methods"]
  end
```

The agent retrieves the study, its dictionary and its documents on request and reads only the parts the question needs. This is retrieval led by the agent, not a fixed search run before every answer.

**Why the repository matters most for estimates.** With the prototype, an analyst uploads a data file each session and the tool infers the weight, strata and cluster variables from it. When no technical report is supplied, the design is marked as assumed. In development tests with 21 deliberately wrong designs, the checks caught 19 when documented counts and published figures were supplied. When neither was available, 13 went undetected. A repository that records the design, the counts and the published figures for every study gives those checks what they need every time.

| Opportunity | What makes it possible |
| --- | --- |
| Estimates from a named study, with no upload | Catalogue and Parquet data |
| Sample design read from the record, not inferred | Design variables recorded per study |
| Answers that cite our own questionnaires and technical reports | Documents stored as text, by study |
| Finding a question across studies and years | Variables linked to shared concepts |
| Drafting new questions from past ones, with citations | The item bank |
| The same answer for every analyst | A data version on every study |
| Assistants on analysts’ own machines | A plain-text dictionary any assistant can read |
| Document search that runs in house | The embedding models we already have at work |

**Where the prototype stands.** It does not handle replicate weights yet. It has not run on Posit Connect or against our work AI service. The pilot is where these are tested.

## Access and governance

The data is sensitive, so access is limited to people with a need to know or in a particular cadre. The access layer applies that rule once, at the door, so no app or AI tool carries its own. This table is a proposed starting point; the security authorities set the real rules in discovery.

| Who | Catalogue | Documents | Respondent data | Sensitive variables | Add or change |
| --- | --- | --- | --- | --- | --- |
| Data stewards | Yes | Yes | Yes | By approval | Yes, reviewed |
| Analysts in a cadre | Yes | By cadre | By cadre | By approval | No |
| Apps and dashboards | Yes | By cadre | By cadre | No | No |
| AI tools | As their user | As their user | As their user | As their user | No |

Four rules apply to AI use:

- **An assistant never sees more than its user.** It reads through the user’s own account.
- **Sensitive variables are marked in the dictionary.** The `restricted` flag keeps them out of default displays. The specification’s authors state that this steers agents but cannot guarantee protection, so sensitive columns are also withheld at the access layer.
- **Only approved models are used.** Requests go only to AI models cleared for this data.
- **Every access is logged.** The record shows who opened which study, and when.

## Where it lives and who is involved

Choosing the home is the first decision of the discovery phase. The strengths and watch-outs below are a first view, to be confirmed with IT and the security authorities.

| Candidate home | Strength | Watch-out |
| --- | --- | --- |
| Extend the current NoSQL and Elasticsearch system | Users and search are already there | Built to hold files, not described data |
| A governed file store with a catalogue, run by our office | Simple, and ours to build and maintain | Access control and approval to arrange |
| An enterprise data platform run by IT | Security and operations already provided | Less control, and tied to IT priorities |

Five criteria decide between them:

1. It is approved for the sensitivity of the data.
2. It supports need-to-know and cadre access.
3. Approved AI models can reach it.
4. Our office can build and maintain it.
5. Search keeps working for today’s users.

Six groups shape success:

| Group | Role |
| --- | --- |
| Management sponsors | Approve scope and priority |
| Our office | Builds and maintains the platform |
| Public opinion analysts | Data stewards: own the dictionaries and approve changes |
| Security and access authorities | Set the need-to-know and cadre rules |
| IT and platform owners | Provide hosting, accounts and the AI model service |
| Analysts and developers | Use it, test the pilot and build on it |

## Migration roadmap

The migration runs in five phases, and each phase ends at a gate that must be met before the next begins.

**A small pilot proves the approach before the full migration**

```mermaid
flowchart TB
  P1["1 Discover<br/>List the studies, choose the home, set access rules"] -->|"Gate: home and pilots agreed"| P2["2 Pilot<br/>A few studies, one with replicate weights"]
  P2 -->|"Gate: validated, analysts can use it"| P3["3 Launch<br/>Catalogue, access layer and a first app"]
  P3 -->|"Gate: first cadre working from it"| P4["4 Migrate<br/>Other studies in batches, most used first"]
  P4 -->|"Gate: every study validated"| P5["5 Extend<br/>Item bank, AI tools, external data and project log; reviewed each cycle"]
```

The pilot is the proof point. A few studies, at least one with replicate weights, go through the whole pipeline. The test is whether an analyst can then find and compare leader favorability across them. Timeline and effort are set after discovery, when the number of studies and their condition are known.

What the work needs:

- **Our office as named owner**, with developer time for the pipeline, the access layer and the first app.
- **Public opinion analysts as data stewards**, with time to complete dictionaries and approve links between questions.
- **Security and IT contacts**, so access rules, accounts and hosting are settled early.

## Risks and open questions

The main risk is sensitive data reaching someone without a need to know, so access is decided at one door. Each of the other known risks also has a response built into the plan.

| Risk | Response |
| --- | --- |
| Sensitive data reaches someone without need to know | Access decided at one door by role and cadre. Sensitive variables withheld. Every access logged |
| The `restricted` flag steers AI tools but does not guarantee protection | Withhold sensitive columns at the access layer as well |
| The dictionary format is at version 0.1.0 and will change | Pin the version. Data stays in Parquet and the dictionary is plain text, so nothing is lost if the tool changes |
| Not every tool handles replicate weights | Record the design for every study, and make support for it a pilot requirement |
| Linking the same question across studies takes expert judgment | AI proposes, analysts approve, and each link states how comparable it is |
| Hundreds of studies is a large migration | A pilot proves the pipeline. The rest move in batches, most used first |
| Upkeep lapses again | Our office is the named owner, with public opinion analysts as data stewards |

Open questions for management:

- [ ] Which of the three candidate homes should discovery look at first?
- [ ] Who are the security and IT contacts?
- [ ] Which studies are the pilots, including one with replicate weights?
- [ ] Which cadres will use the repository, and who approves membership?
- [ ] Should a user be told when a search left out a study they may not see?

## For developers: back end

The back end is files in a fixed layout, a build pipeline that validates them, and one small package that every consumer calls. No new service is required to start.

**Layout.** One folder per study, named by its stable identifier.

```text
repository/
  catalogue/
    studies.parquet            one row per study
    files.parquet              one row per file
    variables.parquet          one row per variable per study
    projects.parquet           one row per project, with its GitHub link
    external_sources.parquet   one row per external source
  harmonization/               five linking tables, described below
  studies/
    <study_id>/
      data-dict.yaml           the dictionary
      design.yaml              weights, strata, clusters, replicate weights, counts, benchmarks
      data/                    Parquet files named in the dictionary
      documents/               questionnaire, technical report, codebook as markdown
      original/                SPSS and PDF files as received
      CHANGELOG.md
  external/
    <source_id>/               each source with its own dictionary
```

**Dictionary.** An illustrative study, following the [specification](https://github.com/tidyverse/data-dict). Paths are relative to the dictionary file.

```yaml
$version: 0.1.0
name: household_survey_2025
label: Household Survey 2025
version:
  number: 1.2.0
tables:
  - name: respondents
    description: One row per completed interview.
    source:
      parquet: data/respondents.parquet
    columns:
      - name: resp_id
        type: number(id)
        constraints: [primary_key]
      - name: q12
        label: Trust in local government
        description: "How much do you trust your local government?"
        type: enum
        values: {1: Not at all, 2: A little, 3: Somewhat, 4: A lot}
      - name: wt_final
        label: Final analysis weight
        type: number
        range: [0.21, 6.84]
      - name: birth_date
        type: date
        display: restricted
```

**Pipeline.** Each step is a script; steps 5 and 6 run on every change.

1. Read the source file with its labels and value labels.
2. Write Parquet.
3. Draft the dictionary with `data-dict draft`.
4. The steward completes labels, question wording, examples, concept links and restricted flags.
5. Run `data-dict validate-spec`, `validate-meta` and `validate-data`. A failure blocks the release.
6. Render the dictionary site with `data-dict render-spec`.
7. Convert documents to markdown, split into passages and embed them.
8. Rebuild the catalogue tables from the dictionaries.
9. Set the data version, add a change log entry and tag the release.

**Harmonization tables.** Five tables link every study variable to a shared concept, and the study data stays untouched. The target is separate from the concept, so a user can ask for one leader or for all leaders.

| Table | One row per | Key fields |
| --- | --- | --- |
| `concepts` | Idea measured | concept\_id, name, definition, topic |
| `items` | Exact wording and scale | item\_id, concept\_id, wording, response options, scale points, language |
| `targets` | Person, country or institution asked about | target\_id, name, type, country, start and end of office |
| `variable_map` | Variable in a study | study\_id, variable, concept\_id, item\_id, target\_id, recode rule, comparability, approved by |
| `geography` | Country in a region scheme | country code, region, scheme, scheme version |

**Cross-study queries.** Filter the map by concept, target, region and dates. Drop studies the user may not see. Check comparability, estimate within each study, then compare or combine.

| Comparability | Meaning | What the tool may do |
| --- | --- | --- |
| Same | Same wording and scale | Compare directly |
| Recodable | Differs, with an approved recode rule | Compare after the recode, and say so |
| Not comparable | Different question or scale | Show side by side, never pool |

**Item bank record.** The bank uses the same `items` table, so every question links to its real results.

| Group | Fields |
| --- | --- |
| Content | Wording, response options, translations, instructions, position in the questionnaire |
| Links | item\_id, concept, targets, and the study variables that used it |
| History | Studies, countries, dates and mode |
| Performance | Item nonresponse, response distribution, pretest and cognitive interview notes |
| Status | Draft, approved or retired, with reviewer and date |
| Rights | Origin of the item, permission to reuse, access level |

**Access layer.** One R package; a Python twin follows the same names if needed.

| Function | Returns |
| --- | --- |
| `search_studies(text, year, program)` | Matching rows of the studies table |
| `get_study(study_id)` | The study record, its files and citation |
| `search_variables(text, study_id)` | Variables whose label or wording matches |
| `get_dictionary(study_id)` | The parsed dictionary |
| `get_design(study_id)` | Weights, strata, clusters, replicate weights, counts, benchmarks |
| `search_documents(text, study_id)` | Passages with study, document and page |
| `load_data(study_id, columns)` | The requested columns, restricted ones withheld by role |
| `find_concept(concept, region)` | Matching variables across studies, with wording, target and comparability |
| `search_items(text, concept)` | Item bank questions, with history and performance |
| `list_projects(study_id)` | Projects that used the study, with their GitHub links |

The same functions are registered as tools for the agents, so an app and an agent get identical answers.

**Rules to hold to.**

- **The catalogue is generated, never edited.** The dictionaries are the source of truth.
- **Do not put estimates in the dictionary’s `definitions`.** A plain SQL mean ignores the sample design. The prototype assistant refuses dictionaries that define metrics for this reason. Estimates run through the design-aware code.
- **Record replicate weights in `design.yaml`.** Never stack them across studies, because their number and method differ. The prototype assistant supports linearization only, so this is a gap to close in the pilot.
- **One embedding model at build and at query time.** The prototype library uses `intfloat/e5-large-v2` (1,024 dimensions). A mismatch falls back to keyword search without an error, so the access layer checks the dimension on load.
- **Pin the specification version** in every dictionary and upgrade all studies together.
- **Keep concept links out of the dictionary.** The specification rejects unknown fields, so the map is its own table.

## For developers: front end

Front-end code never opens a data file; it calls the access layer and draws what comes back. That one rule keeps every app consistent and keeps access control out of app code.

**Screens to build once and reuse.** These follow the LAPOP directory, which users in our field already know.

| Screen | What it shows | Call |
| --- | --- | --- |
| Catalogue search | A text box plus filters for year and program, and a merged-only switch | `search_studies()` |
| Study card | Title, years, type, version, citation and a copyable link | `get_study()` |
| Study tabs | Dataset on one tab; questionnaire, technical report, codebook and change log on another | `get_study()` |
| Variable search | By concept, leader and region, with wording, response codes and comparability | `search_variables()` |
| Item bank | Past questions with history, performance and status | `search_items()` |
| Projects | Projects by study, each with its GitHub link | `list_projects()` |
| Codebook | The rendered dictionary site, embedded or linked | Static page from the build |
| Assistant | A chat panel whose answers cite the study, document and page | Agent tools over the same functions |

**Conventions.**

- **Use the stable study identifier in every link and bookmark**, so a link survives a new release.
- **Show the data version beside every figure and download.** A user must be able to say which release a number came from.
- **Take labels from the dictionary.** Never hard-code a variable label or response code in an app.
- **Never display a restricted column.** The access layer withholds it; the app must not offer it in a selector either.
- **Show the citation with every export**, in the format set for the study.
- **Say what the assistant read.** List the sources under each answer, and show the approved design before any estimate.
- **Handle a missing piece plainly.** If a study has no technical report or no design record, say so on the card.

**For Shiny specifically.** The catalogue tables are small enough to load at start-up; data columns are requested on demand through `load_data()`. Apps deployed to Posit Connect read with their own service account, so an app shows only the studies it is approved for.
