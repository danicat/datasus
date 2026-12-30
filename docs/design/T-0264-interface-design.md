# Design Proposal: Modern R Interface for Brazilian Public Health Data (T-0264)

**Status:** Proposed (awaiting approval from Daniela)  
**Target distribution:** GitHub and r-universe (`danicat.r-universe.dev`)  
**Scope:** Ground-up redesign covering SIM (mortality), SIH (hospital admissions), SINASC (live births), CNES (health facilities), and SIA (outpatient care), built on `read.dbc (>= 1.2.0)` and ready for the planned Google Cloud Storage mirror (HEA-0002).

---

## 1. Verdict and Decisions Needed

**Recommendation:** Rebuild the package from scratch under a collision-free package name (`susdata`, proposed), using a zero-setup, tidyverse-friendly `snake_case` API with English-first defaults, declarative per-system schemas, an XDG-compliant local cache, and a pluggable backend that runs on DATASUS FTP today and switches to the HEA-0002 Google Cloud Storage mirror with zero breaking changes.

Approve or adjust these five design decisions before implementation starts:

| # | Decision | Recommendation | Alternative |
| :--- | :--- | :--- | :--- |
| 1 | **Package name** | Rename R package to `susdata` (or `brsus`) to avoid colliding with CRAN's `datasus` | Keep `datasus` and require explicit r-universe `repos` ordering |
| 2 | **API verbs** | English domain wrappers (`sus_mortality()`, `sus_births()`, `sus_hospitalizations()`, `sus_facilities()`, `sus_outpatient()`) backed by a unified `sus_load()` | Acronym wrappers (`sim_load()`, `sih_load()`) or `sus_load()` only |
| 3 | **Default language** | `lang = "en"` (clean English `snake_case` column names) with `lang = "pt"` preserving original DATASUS names; `label = FALSE` by default | `lang = "pt"` by default to match Ministry of Health manuals |
| 4 | **Data source & cache** | Pluggable `gcs` + `ftp` backends (`source = "auto"`), persistent cache in `tools::R_user_dir()` | FTP-only with user-managed working directory |
| 5 | **License** | Harmonize on `GPL-3` (matching `DESCRIPTION` and `LICENSE`) or switch to `MIT` | Keep current mixed headers (`R/datasus.R` says AGPL-3; others say GPL-3) |

---

## 2. Why Redesign Now

The existing `datasus` 0.1 codebase (2016) cannot cleanly support five health systems or international researchers:

- **Global mutable state:** `datasus.init()` writes `datasus.env <<- new.env()` into the global environment and requires an upfront call before any function works.
- **Broken and deprecated patterns:** `territory.load()` calls `require(dplyr)` and the deprecated `tbl_df()`. `sim.load()` uses `rbind()` directly, which fails when DATASUS adds or reorders columns across years, and silently drops unmapped columns.
- **Incomplete coverage:** Only SIM is implemented; `cnes.lt()` is an empty stub; SIH, SINASC, and SIA do not exist.
- **FTP fragility:** Plain `download.file()` against `ftp://ftp.datasus.gov.br` has no retries, no atomic writes, and routinely times out from outside Brazil.
- **CRAN name collision:** A separate package named `datasus` (maintained by Renato Prado Siqueira) is already published on CRAN.

### Positioning in the R Ecosystem

International researchers face a gap between existing Brazilian R packages:

| Package | Distribution | Primary Focus | Gap for International Researchers |
| :--- | :--- | :--- | :--- |
| **`datasus` (CRAN)** | CRAN | TabNet / OpenDataSUS web scraping | Collides with our repo name; Portuguese-oriented |
| **`microdatasus`** | CRAN / GitHub | Raw `.dbc` download + Portuguese labelling | Portuguese column names and labels; FTP-bound; large monolithic `process_*()` functions |
| **`healthbR`** | CRAN | Broad wrapper across DATASUS, IBGE, and surveys | General-purpose Brazilian focus; not built around English-first codebooks or HEA-0002 GCS mirror |
| **This redesign (`susdata`)** | GitHub + r-universe | Core 5 SUS microdata systems on hardened `read.dbc` | **Fills the gap:** English-first tidyverse API, searchable bilingual codebooks, resilient caching, and GCS mirror support for fast global downloads |

---

## 3. Package Name and CRAN Collision Strategy

CRAN already hosts `datasus`. Shipping a different package named `datasus` on GitHub and r-universe creates four concrete hazards:

1. `install.packages("datasus")` silently installs the wrong package unless the user passes a custom `repos` vector with `danicat.r-universe.dev` ahead of CRAN.
2. Lockfile managers (`renv`, `pak`) can overwrite or misresolve the package during updates when CRAN is in the repository list.
3. Users cannot install both packages in the same R library.
4. The package can never be submitted to CRAN without a rename.

### Options

- **Option A (Recommended): Rename the R package to `susdata` (or `brsus` / `brazilsus`).**  
  None of `susdata`, `brsus`, `brazilsus`, or `susbr` exist on CRAN (note: `datasusr` *is* taken on CRAN and should be avoided). The GitHub repository can stay `danicat/datasus` with `Package: susdata` in `DESCRIPTION` (or be renamed to `danicat/susdata` with GitHub's automatic redirect). r-universe builds and serves it cleanly at `https://danicat.r-universe.dev` with zero ambiguity:
  ```r
  install.packages("susdata", repos = c(
    "https://danicat.r-universe.dev",
    "https://cloud.r-project.org"
  ))
  ```
- **Option B: Keep the package name `datasus`.**  
  Preserves continuity with the 2016 README, but forces every user, tutorial, and CI workflow to guard against CRAN shadowing forever.

**Recommendation:** Adopt **Option A (`susdata`)**. It is short, self-explanatory to international researchers (SUS = Brazil's Unified Health System), matches the `sus_*()` function prefix, and avoids permanent tooling friction.

---

## 4. Target Datasets and Phased Scope

The package covers the five core SUS microdata systems plus IBGE geographic reference tables:

| System | Domain | Granularity | Primary Sub-datasets | Key Quirks to Handle |
| :--- | :--- | :--- | :--- | :--- |
| **SIM** | Mortality | Annual, by state (`DO`) or national (`DOFET`, `DOINF`, `DOMAT`, `DOEXT`) | `general` (`DO`), `fetal` (`DOFET`), `infant` (`DOINF`), `maternal` (`DOMAT`), `external` (`DOEXT`) | ICD-9 (`DOR*`, pre-1996) vs. ICD-10 (`DO*`, 1996+); `DOEXT`/`DOINF`/`DOMAT` live under `DOFET/` on FTP; encoded 3-digit `IDADE` field |
| **SINASC** | Live births | Annual, by state | `births` (`DN`) | Schema expansion in 2006 and 2011; `DNR*` naming before 1996 |
| **SIH** | Hospital admissions | Monthly, by state | `admissions` (`RD`), `services` (`SP`), `rejected` (`ER`) | High file volume (27 states × 12 months = 324 files/year); ICD-10 primary/secondary diagnosis codes |
| **CNES** | Health facilities | Monthly, by state | `establishments` (`ST`), `beds` (`LT`), `equipment` (`EQ`), `practitioners` (`PF`), `services` (`SR`) | 13 sub-tables under `200508_/Dados/`; monthly snapshots from Aug 2005 onward |
| **SIA** | Outpatient care | Monthly, by state | `production` (`PA`), `individual` (`BI`), `chemotherapy` (`AQ`), `radiotherapy` (`AR`), `medications` (`AM`) | Largest files in DATASUS (SP/MG `PA` files can exceed hundreds of MB uncompressed); benefits most from `cols` filtering and GCS mirror downloads |

### Phased Delivery

- **Phase 1 (Core + Annual Systems):** Pluggable backend (`ftp` + `gcs` interface), XDG cache, schema engine, `sus_mortality()` (SIM), `sus_births()` (SINASC), `sus_dictionary()`, `sus_states()`, `sus_municipalities()`.
- **Phase 2 (Monthly Hospital & Facility Systems):** `sus_hospitalizations()` (SIH), `sus_facilities()` (CNES), resilient multi-month downloads with `cli` progress bars.
- **Phase 3 (Outpatient & GCS Mirror Wiring):** `sus_outpatient()` (SIA) and wiring the `gcs` backend to the HEA-0002 mirror once its bucket layout and file format are finalized.

---

## 5. Proposed R Interface

A runnable syntax-checked mockup of all signatures and example workflows is included in [api-mockup.R](api-mockup.R).

### Core Design Principles

1. **Zero mandatory initialization:** Functions work immediately after `library(susdata)` with no `init()` call and no global environment mutation.
2. **Tidyverse-native outputs:** Every data function returns a `tibble` (`tbl_df`) with consistent `snake_case` names, proper R types (`Date`, `integer`, `double`, `character`), and a `source_file` provenance column identifying the originating file.
3. **Predictable `sus_*()` prefix:** Easy tab-completion in RStudio/Positron and zero masking of base or tidyverse functions.
4. **Explicit, consistent arguments:** Every loader shares the same parameter order and semantics: time period (`years`, `months`), geography (`states`), English sub-dataset name (`type`), column/language control (`lang`, `label`, `cols`), and transport (`source`, `cache`).

### Function Surface

#### Domain Loaders (Primary User Interface)

All loaders use English `type` names mapped to the underlying DATASUS file prefixes in `sus_systems()`.

```r
sus_mortality(years, states = "all",
              type = c("general", "fetal", "infant", "maternal", "external"),
              lang = c("en", "pt"), label = FALSE, cols = NULL,
              source = sus_source(), cache = c("use", "refresh", "none"))

sus_births(years, states = "all",
           lang = c("en", "pt"), label = FALSE, cols = NULL,
           source = sus_source(), cache = c("use", "refresh", "none"))

sus_hospitalizations(years, months = 1:12, states = "all",
                     type = c("admissions", "services", "rejected"),
                     lang = c("en", "pt"), label = FALSE, cols = NULL,
                     source = sus_source(), cache = c("use", "refresh", "none"))

sus_facilities(years, months = 1:12, states = "all",
               type = c("establishments", "beds", "equipment", "practitioners", "services"),
               lang = c("en", "pt"), label = FALSE, cols = NULL,
               source = sus_source(), cache = c("use", "refresh", "none"))

sus_outpatient(years, months = 1:12, states = "all",
               type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
               lang = c("en", "pt"), label = FALSE, cols = NULL,
               source = sus_source(), cache = c("use", "refresh", "none"))
```

#### Unified Programmatic Loader

```r
sus_load(system = c("sim", "sinasc", "sih", "cnes", "sia"),
         years, months = NULL, states = "all", dataset = NULL,
         lang = c("en", "pt"), label = FALSE, cols = NULL,
         source = sus_source(), cache = c("use", "refresh", "none"))
```

#### Discovery, Codebooks, and Reference Tables

`sus_states()` and `sus_municipalities()` return bundled static IBGE reference tables shipped inside the package. They work offline with zero network calls and are updated on package releases when IBGE revises municipality codes.

```r
sus_systems()                                   # Tibble of systems, English types, DATASUS prefixes, year ranges
sus_dictionary(system = c("sim", "sinasc", "sih", "cnes", "sia"),
               dataset = NULL, lang = c("en", "pt"))  # Searchable variable & value codebook
sus_states(lang = c("en", "pt"))                # Bundled static table: 27 Brazilian states (UF code, abbr, name, region)
sus_municipalities(lang = c("en", "pt"))        # Bundled static table: IBGE 6- and 7-digit municipality lookup
```

#### Cache and Source Configuration

```r
sus_cache_dir(path = NULL)                      # Get/set persistent cache directory
sus_cache_clear(system = NULL)                  # Delete cached files (all or for one system)
sus_source(source = NULL)                       # Get/set default backend: "auto", "gcs", or "ftp"
```

The `cache` argument on loaders accepts three explicit modes: `"use"` (default: read from cache if present, else download and save), `"refresh"` (re-download and overwrite any cached file), or `"none"` (download to a temporary file without caching).

### API Style Tradeoffs

| Style | Pros | Cons |
| :--- | :--- | :--- |
| **English domain wrappers + `sus_load()` (Recommended)** | Immediately readable to non-Portuguese researchers; clean per-system signatures (annual systems do not expose an unused `months` argument); `sus_load()` still supports programmatic loops | Slightly larger exported surface (6 loader functions instead of 1) |
| **Acronym wrappers (`sim_load()`, `sih_load()`)** | Familiar to Brazilian SUS veterans | Cryptic to international researchers; inconsistent prefixes break tab-completion |
| **Single `sus_load()` only** | Smallest API surface | Forces awkward `months = NULL` defaults and system-specific `dataset` validation errors |

---

## 6. Language, Schema Normalization, and Value Labelling

International public-health researchers struggle most with three barriers in DATASUS microdata: Portuguese variable abbreviations, opaque numeric codes, and silent schema changes across years.

### Bilingual Columns and Optional Labels

- **`lang = "en"` (default):** Maps documented columns to consistent English `snake_case` names (e.g., `DTOBITO` -> `death_date`, `CAUSABAS` -> `cause_of_death`, `CODMUNRES` -> `municipality_residence_id`).
- **`lang = "pt"`:** Keeps original uppercase DATASUS column names for users reproducing Brazilian Ministry of Health scripts or papers.
- **`label = FALSE` (default) vs. `label = TRUE`:** Raw numeric/ICD codes stay compact and join-friendly by default. Setting `label = TRUE` converts coded categorical variables (sex, race/color, death place, marital status, education, childbirth type) into readable English or Portuguese values based on `lang`.
- **Standalone codebook:** `sus_dictionary("sim")` returns the exact mapping table (`col_en`, `col_pt`, `type`, `description_en`, `description_pt`, `values`) used internally, so documentation and code never drift apart.

### Handling Schema Drift Across Years

1. **Declarative schema tables:** Each system ships an internal schema definition mapping raw column names, target English names, parsers, and value tables.
2. **Safe row binding:** Replace `rbind()` with `vctrs::vec_rbind()` so multi-year queries (e.g., `years = 2010:2023`) automatically align columns and fill missing historical fields with typed `NA`.
3. **No silent data loss:** `cols = NULL` (default) loads every column from the `.dbc` file, translating documented columns when `lang = "en"` and preserving unmapped columns under their original names. Passing a character vector (e.g., `cols = c("death_date", "cause_of_death", "state")`) subsets early after reading to reduce memory use on large tables.
4. **Encoding and domain-specific parsing:**
   - Normalize CP1252 / Latin-1 strings from `read.dbc::read.dbc()` to UTF-8.
   - Parse `ddmmyyyy` and `yyyymmdd` date fields into `Date` (preserving unparseable values as `NA` with a count in a `cli` warning).
   - Decode composite fields cleanly—for example, SIM's 3-digit `IDADE` (`445` = 45 years, `306` = 6 months, `502` = 102 years) into numeric `age_years` alongside the raw `age_code`.

---

## 7. Backend, Caching, and GCS Mirror Readiness (HEA-0002)

DATASUS FTP (`ftp://ftp.datasus.gov.br`) is unreliable for researchers outside Brazil. Designing the transport layer as a pluggable backend lets the package work on FTP immediately and adopt the HEA-0002 Google Cloud Storage mirror without changing any user code.

### Architecture

```mermaid
flowchart LR
    U["User call<br/>sus_mortality(2022, 'PR')"] --> P["Planner<br/>Resolve (system, dataset, year, month, state)"]
    P --> C{"Local cache hit?<br/>R_user_dir()"}
    C -- Yes --> R["Reader<br/>read.dbc (.dbc) or arrow (.parquet)"]
    C -- No --> B{"Backend<br/>source = 'auto'"}
    B -- "1. Primary (when available)" --> GCS["GCS Mirror (HEA-0002)<br/>HTTPS public bucket"]
    B -- "2. Fallback / Default today" --> FTP["DATASUS FTP<br/>curl + .dbc/.DBC retry"]
    GCS --> A["Atomic write to cache<br/>(.tmp -> rename)"]
    FTP --> A
    A --> R
    R --> N["Schema normalizer<br/>UTF-8, types, lang, labels"]
    N --> T["Tibble output"]
```

### Pluggable Backend Contract

Each backend implements two internal S3 methods:

1. `backend_resolve(backend, spec)` — builds the remote URL or object path for a single `(system, dataset, year, month, state)` unit.
2. `backend_fetch(backend, remote, dest)` — downloads via `curl` to `paste0(dest, ".tmp")` with timeout and exponential backoff, verifies non-zero size, and atomically renames to `dest`. Failed downloads never leave corrupt files in the cache.

Remote discovery and listing details for the GCS backend are intentionally deferred until HEA-0002's bucket layout is finalized.

### HEA-0002 GCS Mirror Integration

- **Zero-auth public HTTPS:** Reads directly from `https://storage.googleapis.com/<bucket>/<prefix>/...` via `curl`—no Google Cloud SDK or credentials required for public research buckets.
- **Configurable endpoint:** Controlled via `options(susdata.gcs_url = ...)` or environment variable `SUSDATA_GCS_URL`, so private/institutional mirrors work out of the box too.
- **Format flexibility:** Reads `.dbc` files via hardened `read.dbc (>= 1.2.0)` by default. If HEA-0002 also publishes pre-converted `.parquet` files, the reader can optionally use `arrow::read_parquet()` when `arrow` is installed (kept in `Suggests`, never a hard dependency).
- **Transparent fallback:** Under `source = "auto"`, the package queries the GCS mirror first once configured, falls back to DATASUS FTP if a file is not yet mirrored, and prints a single concise `cli` status line noting the source used.

### Local Cache Policy

- **Location:** Resolves in order: `options(susdata.cache_dir)` (set by `sus_cache_dir()`), `SUSDATA_CACHE_DIR` environment variable, then `tools::R_user_dir("susdata", "cache")` (XDG on Linux, `~/Library/Caches` on macOS, `%LOCALAPPDATA%` on Windows).
- **Layout:** `<cache>/<system>/<dataset>/<year>/<file>.dbc` so users can inspect or share cached directories cleanly.
- **Provisional-year staleness:** DATASUS publishes recent years as provisional files and replaces them in place when final data are consolidated (typically 12–18 months later). Because the cache does not auto-expire files, users re-fetching recent provisional years should pass `cache = "refresh"` or run `sus_cache_clear()` to pick up updated records.
- **Safety:** Never writes to the user's working directory or home directory unless explicitly configured, satisfying both r-universe and CRAN hygiene standards.

---

## 8. Dependencies, Testing, and Package Hygiene

### Dependency Footprint

Keep `Imports` lean and proven so binary builds on r-universe stay fast across Linux, macOS, and Windows:

- **`Imports`:** `read.dbc (>= 1.2.0)`, `tibble`, `curl`, `cli`, `rlang`, `vctrs`, `tools`, `utils`
- **`Suggests`:** `dplyr`, `arrow`, `testthat (>= 3.0.0)`, `withr`, `knitr`, `rmarkdown`
- **Minimum R version:** `R (>= 4.1.0)` (matches current `DESCRIPTION` and enables native pipe `|>`).

### Testing Strategy

- **100% offline unit test suite:** Bundle small synthetic `.dbc` fixtures (created via `read.dbc` or minimal anonymized test records) and mock backend responses. `R CMD check` never touches the live DATASUS FTP server.
- **Contract tests for edge cases:**
  - `.dbc` vs. `.DBC` uppercase fallback on FTP
  - Atomic cache cleanup on interrupted/HTTP-error downloads
  - Multi-year schema drift binding (e.g., SIM pre-1996 + post-1996)
  - CP1252 to UTF-8 conversion and `IDADE` decoding
  - `source = "auto"` fallback from GCS to FTP
- **Opt-in live smoke tests:** Gated behind `SUSDATA_LIVE_TESTS=true` in a scheduled GitHub Actions workflow to detect upstream DATASUS FTP layout changes early.

### License Cleanup

The current repository has a license mismatch: `DESCRIPTION` and `LICENSE` declare `GPL-3`, while `R/datasus.R` carries an `AGPL-3` header. The rewrite should standardize all files on a single license (`GPL-3` or `MIT`, per Daniela's preference).

---

## 9. Implementation Roadmap

1. **Milestone 1 — Core Engine & SIM (v0.2.0):** Package rename (if approved), `sus_backend` (`ftp` + `gcs` skeleton), XDG cache, schema normalizer, `sus_mortality()`, `sus_dictionary()`, `sus_states()`, `sus_municipalities()`, offline test suite, and r-universe publication.
2. **Milestone 2 — SINASC & SIH (v0.3.0):** Add `sus_births()` and `sus_hospitalizations()` with multi-month download progress and memory-safe column selection.
3. **Milestone 3 — CNES & SIA (v0.4.0):** Add `sus_facilities()` and `sus_outpatient()`, including large-file handling guidance for SIA.
4. **Milestone 4 — HEA-0002 GCS Mirror & Vignettes (v1.0.0):** Enable `gcs` backend against the live HEA-0002 bucket (and optional `arrow` Parquet reader if Parquet files are published), and publish English-first researcher vignettes (epidemiological mortality rates, hospital admissions by ICD-10 chapter, mapping with IBGE codes).

---

## 10. Open Questions for Daniela

1. **Package name:** Do you prefer `susdata`, `brsus`, `brazilsus`, or another name—and should the GitHub repo stay `danicat/datasus` or be renamed to match?
2. **Default language:** Confirm `lang = "en"` as the default (with `lang = "pt"` one argument away).
3. **License:** Keep `GPL-3` consistently across all files, or relicense the ground-up rewrite under `MIT`?
4. **HEA-0002 bucket contract:** Will the planned GCS mirror preserve DATASUS's raw `.dbc` directory structure, publish converted `.parquet` files, or both?
