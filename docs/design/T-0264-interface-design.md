# Design Proposal: Modern R Interface for Brazilian Public Health Data (T-0264)

**Status:** Revised proposal (addressing follow-up questions on FTP access, Layer 2 fetch behavior, GCS mirror design and cost, legal implications, researcher trust, and personal mirrors)  
**Target distribution:** GitHub and r-universe (`danicat.r-universe.dev`)  
**Scope:** Ground-up redesign covering SIM (mortality), SIH (hospital admissions), SINASC (live births), CNES (health facilities), and SIA (outpatient care), built on `read.dbc (>= 1.2.0)` and ready for the planned Google Cloud Storage mirror (HEA-0002).

---

## 1. Verdict and Decisions Needed

**Recommendation:** Rebuild the package under an internationally recognizable, CRAN-safe name (`brazilhealth`, proposed) using an explicit **two-layer architecture**:

- **Layer 1 (Distribution):** A thin, binary-safe downloader and local cache (`bh_fetch()`) that eliminates FTP and Windows corruption bugs, checks an optional **personal mirror** (`bh_mirror()`) before hitting the network, and returns raw `.dbc` files or untouched tibbles.
- **Layer 2 (Harmonization):** English-first, tidyverse-friendly loaders (`bh_mortality()`, `bh_births()`, `bh_hospitalizations()`, `bh_facilities()`, `bh_outpatient()`) that auto-fetch via Layer 1 by default (with an explicit fail-fast `cache = "local"` mode) and harmonize columns using declarative, era-aware schema tables.
- **Public Mirror (HEA-0002):** Publish an immutable raw `.dbc` archive with SHA-256 manifests alongside optional, versioned harmonized Parquet views, using an egress-safe hosting setup so maintainer costs stay predictable.

Approve or adjust these decisions before implementation starts:

| # | Decision | Recommendation | Alternatives |
| :--- | :--- | :--- | :--- |
| 1 | **Package name** | `brazilhealth` (all lowercase, recognizable worldwide, free on CRAN) | `pubhealthbr`, `epidemiobr`, or `susdata` |
| 2 | **Function prefix** | Short prefix `bh_*()` for collision-free tab-completion across all functions | Verb-first loaders (`fetch_dbc()`, `read_mortality()`) or `sus_*()` |
| 3 | **Layer 2 fetch behavior** | Auto-fetch via Layer 1 by default (`cache = "use"`), with fail-fast `cache = "local"` | Always fail fast unless `bh_fetch()` was called first |
| 4 | **Public mirror egress** | Apply for Google Cloud Public Datasets Program, or front GCS with Cloudflare R2/CDN ($0 egress) | Direct public GCS with strict budget caps, or Requester Pays |
| 5 | **Default language** | `lang = "en"` with `lang = "pt"` preserving original DATASUS names; `label = FALSE` by default | `lang = "pt"` by default |
| 6 | **License** | Harmonize all files on `GPL-3` (matching `DESCRIPTION` and `LICENSE`) or switch to `MIT` | Keep current mixed headers (`R/datasus.R` says AGPL-3; others say GPL-3) |

---

## 2. Why Redesign Now

The existing `datasus` 0.1 codebase (2016) cannot cleanly support five health systems or international researchers:

- **Global mutable state:** `datasus.init()` writes `datasus.env <<- new.env()` into the global environment and requires an upfront call before any function works.
- **Broken and deprecated patterns:** `territory.load()` calls `require(dplyr)` and the deprecated `tbl_df()`. `sim.load()` uses `rbind()`, which fails when DATASUS adds or reorders columns across years, and drops unmapped columns via a hardcoded `setdiff()` workaround.
- **Incomplete coverage:** Only SIM is implemented; `cnes.lt()` is an empty stub; SIH, SINASC, and SIA do not exist.
- **FTP fragility:** Plain `download.file()` against `ftp://ftp.datasus.gov.br` has no retries, no atomic writes, and routinely times out from outside Brazil.
- **CRAN name collision:** A separate package named `datasus` (maintained by Renato Prado Siqueira) is already published on CRAN.

### Positioning in the R Ecosystem

| Package | Distribution | Primary Focus | Gap for International Researchers |
| :--- | :--- | :--- | :--- |
| **`datasus` (CRAN)** | CRAN | TabNet / OpenDataSUS web scraping | Collides with our repo name; Portuguese-oriented |
| **`microdatasus`** | CRAN / GitHub | Raw `.dbc` download and Portuguese labelling | Portuguese column names and labels; FTP-bound; monolithic `process_*()` functions |
| **`healthbR`** | CRAN | Broad wrapper across DATASUS, IBGE, and surveys | General Brazilian focus; not built around English-first codebooks or the HEA-0002 GCS mirror |
| **This redesign (`brazilhealth`)** | GitHub + r-universe | Core 5 SUS microdata systems on hardened `read.dbc` | **Fills the gap:** reliable binary distribution (Layer 1), English-first tidyverse loaders with searchable bilingual codebooks (Layer 2), and GCS mirror support |

---

## 3. Package Name, R Conventions, and CRAN Collision Strategy

CRAN already hosts `datasus`. Shipping a different package named `datasus` on GitHub and r-universe creates four hazards: `install.packages("datasus")` installs the wrong package without custom `repos` ordering, lockfile tools (`renv`, `pak`) can overwrite it from CRAN, users cannot install both packages side by side, and CRAN submission is permanently blocked.

### R Package Naming Rules

- **Hard R rule** (*Writing R Extensions*): Package names may contain only ASCII letters, digits, and dots (`.`), must have at least two characters, start with a letter, and not end in a dot. **Underscores (`_`) and hyphens (`-`) are illegal** in R package names, so `snake_case` and `kebab-case` cannot be used.
- **Modern R convention:** All lowercase letters with no separators (`brazilhealth`, `pubhealthbr`). Dots are legal (as in `read.dbc`) but discouraged for new packages because they resemble S3 methods. CRAN also enforces case-insensitive uniqueness, so `healthbr` collides with CRAN's `healthbR`.

### Is "SUS" Recognizable Outside Brazil?

No. Outside Brazil and Latin American health-policy specialists, "SUS" is unfamiliar and does not match what international researchers search for ("Brazil health data R", "Brazilian mortality data R"). As a standalone package name, `sus` also collides with English internet slang ("sus" = suspicious) and is difficult to search.

### Candidate Name Evaluation

All candidates below were checked against both active CRAN packages and the CRAN Archive (none have collisions except `healthbr`, which collides case-insensitively with `healthbR`):

| Candidate | CRAN Status | Strengths | Tradeoffs |
| :--- | :--- | :--- | :--- |
| **`brazilhealth` (Recommended)** | Free | Immediately clear worldwide; natural search terms; all lowercase; clean pronunciation | 12 characters; distinct from CRAN's `healthbR` |
| **`pubhealthbr`** | Free | Short (11 chars); explicitly signals public health + Brazil | Abbreviated; trailing `br` is less obvious than `brazil` to non-programmers |
| **`epidemiobr`** | Free | Concise (10 chars); resonates with epidemiologists | Narrower than actual scope (CNES facilities and SIA billing/production go beyond epidemiology) |
| **`pubhealth`** | Free | Short and readable | Drops the Brazil signal; reads like a generic public-health utility |
| **`publichealthbr`** | Free | Unambiguous | Long to type (14 chars) |
| **`susdata` / `brsus`** | Free | Familiar to Brazilian health researchers | Relies on knowing the "SUS" acronym |
| **`phsus` / `sus`** | Free | Very short | Cryptic outside Brazil; `sus` clashes with English slang and search results |

**Recommendation:** Adopt **`brazilhealth`** (with `pubhealthbr` as runner-up). The GitHub repository can stay `danicat/datasus` with `Package: brazilhealth` in `DESCRIPTION`, or be renamed to `danicat/brazilhealth` using GitHub's automatic redirect.

```r
install.packages("brazilhealth", repos = c(
  "https://danicat.r-universe.dev",
  "https://cloud.r-project.org"
))
```

---

## 4. Target Datasets and Phased Scope

The package covers the five core SUS microdata systems plus IBGE geographic reference tables:

| System | Domain | Granularity | Primary Sub-datasets | Key Quirks to Handle |
| :--- | :--- | :--- | :--- | :--- |
| **SIM** | Mortality | Annual, by state (`DO`) or national (`DOFET`, `DOINF`, `DOMAT`, `DOEXT`) | `general` (`DO`), `fetal` (`DOFET`), `infant` (`DOINF`), `maternal` (`DOMAT`), `external` (`DOEXT`) | ICD-9 (`DOR*`, pre-1996) vs. ICD-10 (`DO*`, 1996+); `DOEXT`/`DOINF`/`DOMAT` live under `DOFET/` on FTP; encoded 3-digit `IDADE` field |
| **SINASC** | Live births | Annual, by state | `births` (`DN`) | Schema expansion in 2006 and 2011; `DNR*` naming before 1996 |
| **SIH** | Hospital admissions | Monthly, by state | `admissions` (`RD`), `services` (`SP`), `rejected` (`ER`) | High file volume (27 states x 12 months = 324 files/year); ICD-10 primary/secondary diagnosis codes |
| **CNES** | Health facilities | Monthly, by state | `establishments` (`ST`), `beds` (`LT`), `equipment` (`EQ`), `practitioners` (`PF`), `services` (`SR`) | 13 sub-tables under `200508_/Dados/`; monthly snapshots from Aug 2005 onward |
| **SIA** | Outpatient care | Monthly, by state | `production` (`PA`), `individual` (`BI`), `chemotherapy` (`AQ`), `radiotherapy` (`AR`), `medications` (`AM`) | Largest files in DATASUS (SP/MG `PA` files can exceed hundreds of MB uncompressed); benefits most from `cols` filtering and GCS mirror downloads |

### Phased Delivery

- **Phase 1 (Layer 1 + Annual Systems):** Pluggable backend (`ftp` + `gcs` interface), XDG cache, `bh_fetch()`, declarative schema engine, `bh_mortality()` (SIM), `bh_births()` (SINASC), `bh_dictionary()`, `bh_states()`, `bh_municipalities()`.
- **Phase 2 (Monthly Hospital & Facility Systems):** `bh_hospitalizations()` (SIH), `bh_facilities()` (CNES), multi-month download progress with `cli`.
- **Phase 3 (Outpatient & GCS Mirror Wiring):** `bh_outpatient()` (SIA) and wiring the `gcs` backend to the HEA-0002 mirror once its bucket layout and file format are finalized.

---

## 5. Proposed Two-Layer R Interface and Prefixing Convention

A syntax-checked mockup of all signatures and example workflows is included in [api-mockup.R](api-mockup.R).

### Why the Two-Layer Design Still Makes Sense

Separating **distribution (Layer 1)** from **harmonization (Layer 2)** remains the right architecture:

1. **Layer 1 solves the #1 real-world failure mode:** The most common `read.dbc` bug report is "corrupted file" from Windows users downloading `.dbc` files in text mode instead of binary mode, or hitting FTP timeouts. Exposing Layer 1 directly (`bh_fetch()`) gives Brazilian researchers, auditors, and TabNet replication workflows a rock-solid binary downloader and cache that returns untouched raw files without forcing any schema opinions.
2. **Layer 2 serves international researchers cleanly:** Built strictly on top of Layer 1, the domain loaders translate Portuguese field names, decode composite codes, align schemas across years, and return tidy tibbles with zero global state.
3. **Clear scientific boundary:** Anyone who questions a Layer 2 transformation can drop to Layer 1 with one call and inspect the exact upstream Ministry of Health file.

### Function Prefixes in R ("Stuttering" vs. Flat Namespace)

In Go, Python, or Rust, callers qualify names (`pkg.Mortality()`), so repeating the package name (`pkg.PkgMortality()`) is stuttering. R works differently: users run `library(brazilhealth)` and call functions **unqualified** in a single flat namespace.

Because of that flat namespace, R packages routinely use a short prefix (such as `str_*` in `stringr`, `fct_*` in `forcats`, `st_*` in `sf`, or `read_*` in `readr`) to prevent collisions with base R (`load()`, `states()`) and to make the API discoverable via tab-completion.

Two clean options avoid stuttering the full package name `brazilhealth`:

| Prefix Style | Layer 1 Example | Layer 2 Example | Helper Example | Tradeoff |
| :--- | :--- | :--- | :--- | :--- |
| **Short package prefix `bh_*()` (Recommended)** | `bh_fetch()` | `bh_mortality()` | `bh_dictionary()`, `bh_states()`, `bh_cache_dir()` | One consistent prefix across every exported function; zero namespace collisions; effortless tab-completion |
| **Verb-first (`fetch_*` / `read_*`)** | `fetch_dbc()` | `read_mortality()` | `health_dictionary()`, `br_states()`, `bh_cache_dir()` | Reads like plain English for loaders, but non-loader helpers still need a prefix to avoid collisions |

`api-mockup.R` uses `bh_*()` as a consistent placeholder; switching to verb-first loaders (`fetch_dbc()` + `read_mortality()`) is a mechanical rename if Daniela prefers that feel.

### Function Surface

#### Layer 1: Distribution and Raw Access

```r
bh_fetch(system = c("sim", "sinasc", "sih", "cnes", "sia"),
         years, months = NULL, states = "all", dataset = NULL,
         source = bh_source(), cache = c("use", "refresh", "local", "none"),
         read = FALSE)
```

- Always downloads in binary mode via `curl` with retries, `.dbc`/`.DBC` case fallback, and atomic `.tmp` rename.
- Returns a tibble of local cached file paths and provenance metadata (`system`, `dataset`, `year`, `month`, `state`, `path`, `source`, `source_url`, `sha256`, `fetched_at`) when `read = FALSE` (default), or the raw, untouched tibble from `read.dbc::read.dbc()` when `read = TRUE`.

#### Layer 2: Harmonized Domain Loaders

All loaders use English `type` names mapped to the underlying DATASUS file prefixes in `bh_systems()`.

**Should Layer 2 fail fast or auto-fetch?** Auto-fetch via Layer 1 by default (`cache = "use"`), and support explicit fail-fast via `cache = "local"` (or `options(brazilhealth.offline = TRUE)`).

- **Why auto-fetch by default:** Standard R data packages (`tidycensus`, `eurostat`, `geobr`, `healthbR`) fetch on first call and reuse the local cache afterward. Requiring a mandatory two-step `bh_fetch()` + `bh_mortality()` dance adds friction to exploratory analysis and tutorials.
- **Why support fail-fast:** Reproducible scripts on air-gapped clusters, CI pipelines, and metered networks need a guarantee that no hidden download will fire. Under `cache = "local"`, missing files raise an actionable error printing the exact `bh_fetch()` call needed to populate the cache.
- **Large-batch guard:** When a Layer 2 call resolves to a large number of uncached monthly files (such as multi-year SIH or SIA across all 27 states), emit a clear `cli` progress notice (and optional interactive confirmation) before downloading.

```r
bh_mortality(years, states = "all",
             type = c("general", "fetal", "infant", "maternal", "external"),
             lang = c("en", "pt"), label = FALSE, cols = NULL,
             source = bh_source(), cache = c("use", "refresh", "local", "none"))

bh_births(years, states = "all",
          lang = c("en", "pt"), label = FALSE, cols = NULL,
          source = bh_source(), cache = c("use", "refresh", "local", "none"))

bh_hospitalizations(years, months = 1:12, states = "all",
                    type = c("admissions", "services", "rejected"),
                    lang = c("en", "pt"), label = FALSE, cols = NULL,
                    source = bh_source(), cache = c("use", "refresh", "local", "none"))

bh_facilities(years, months = 1:12, states = "all",
              type = c("establishments", "beds", "equipment", "practitioners", "services"),
              lang = c("en", "pt"), label = FALSE, cols = NULL,
              source = bh_source(), cache = c("use", "refresh", "local", "none"))

bh_outpatient(years, months = 1:12, states = "all",
              type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
              lang = c("en", "pt"), label = FALSE, cols = NULL,
              source = bh_source(), cache = c("use", "refresh", "local", "none"))

bh_load(system = c("sim", "sinasc", "sih", "cnes", "sia"),
        years, months = NULL, states = "all", dataset = NULL,
        lang = c("en", "pt"), label = FALSE, cols = NULL,
        source = bh_source(), cache = c("use", "refresh", "local", "none"))
```

#### Discovery, Codebooks, and Reference Tables

`bh_states()` and `bh_municipalities()` return bundled static IBGE reference tables shipped inside the package. They work offline with zero network calls and are updated on package releases when IBGE revises municipality codes.

```r
bh_systems()                                   # Tibble of systems, English types, DATASUS prefixes, year ranges
bh_dictionary(system = c("sim", "sinasc", "sih", "cnes", "sia"),
              dataset = NULL, lang = c("en", "pt"))  # Searchable variable, alias, era, and value codebook
bh_states(lang = c("en", "pt"))                # Bundled static table: 27 Brazilian states (UF code, abbr, name, region)
bh_municipalities(lang = c("en", "pt"))        # Bundled static table: IBGE 6- and 7-digit municipality lookup
bh_provenance(df)                              # Inspect source files, SHA-256 hashes, and schema version attached to a tibble
```

#### Cache, Personal Mirror, and Source Configuration

```r
bh_cache_dir(path = NULL)                      # Get/set disposable local cache directory
bh_cache_clear(system = NULL)                  # Delete cached files (all or for one system)
bh_mirror(path = NULL, write_through = FALSE)  # Get/set optional personal/lab mirror (local/synced folder or HTTPS URL)
bh_source(source = NULL)                       # Get/set default remote backend: "auto", "gcs", or "ftp"
```

The `cache` argument accepts four explicit modes: `"use"` (default: read from local cache or personal mirror if present, else download and save), `"local"` (fail fast if not already available locally or in the personal mirror), `"refresh"` (re-download from upstream and overwrite cached copies), or `"none"` (download to a temporary file without caching).

---

## 6. Handling Data Quality and Schema Drift Without Magic

In the 2016 codebase, multi-year column drift forced ad-hoc `setdiff()` exclusions and fragile `rbind()` calls. The redesign replaces hidden magic with **declarative, inspectable, lossless rules**:

### 1. Era-Aware Declarative Schema Tables

Each system ships an internal schema table (also exposed directly via `bh_dictionary()`) with columns:

`col_en` | `col_pt` | `aliases` | `valid_from` | `valid_to` | `type` | `parser` | `description_en` | `description_pt`

- **Renamed columns across years:** Handled through explicit `aliases` (for example, an older pre-1996 column name mapped to the same canonical `col_en`), rather than hardcoded `if` branches. Because `bh_dictionary()` reads the exact same table, researchers can audit every alias mapping.
- **Columns that appear or disappear:** `vctrs::vec_rbind()` aligns columns across years automatically and fills absent years with typed `NA`. No column is ever silently dropped.
- **Columns that became empty over time:** Kept as typed `NA` with `valid_from`/`valid_to` metadata in `bh_dictionary()`, so researchers see immediately why a historical field is empty in newer files instead of wondering if the package broke.

### 2. Lossless Parsing and Loud Diagnostics

- **No silent data loss:** `cols = NULL` (default) loads every column from the `.dbc` file, translating documented columns when `lang = "en"` and preserving unmapped columns under their original names. Passing a character vector subsets columns after reading to reduce memory use on large tables.
- **Preserve raw codes alongside decoded values:** Composite fields such as SIM's 3-digit `IDADE` (`445` = 45 years, `306` = 6 months, `502` = 102 years) produce a numeric `age_years` column *next to* the raw `age_code`, never overwriting the original value.
- **Visible parse warnings:** CP1252/Latin-1 strings are normalized to UTF-8 and `ddmmyyyy`/`yyyymmdd` dates are parsed to `Date`. Any unparseable values become `NA` with a concise `cli` warning reporting the exact row count and affected file.
- **Bilingual defaults:** `lang = "en"` maps documented columns to English `snake_case`; `lang = "pt"` keeps original DATASUS names; `label = FALSE` keeps compact codes by default while `label = TRUE` substitutes human-readable labels.

---

## 7. Backend, Personal Mirrors, and Public Mirror Architecture (HEA-0002)

### Is the DATASUS FTP Still Blocked Outside Brazil?

**Short answer: Not permanently hard-blocked today, but still unreliable from abroad.**

- **Verified live check:** Direct anonymous FTP listing (`ftp://ftp.datasus.gov.br/dissemin/publicos/SIM/CID10/DORES/`) and file header retrieval (`DOAC2022.dbc`, 330 KB) succeeded immediately without a VPN from a UK (`GB`) IP address.
- **Why a mirror is still essential:** International users and CI runners still face intermittent geo-throttling, plain FTP (port 21 / passive mode) blocks on university, corporate, and cloud firewalls, and server timeouts under load. That is why active tools in this ecosystem (`healthbR` on Cloudflare R2, `PySUS` S3/DuckLake, `Base dos Dados` on GCS/BigQuery) route around the FTP by default.
- **Implication for HEA-0002:** Run the scheduled FTP-to-cloud sync job from a Brazilian cloud region (`southamerica-east1` in São Paulo) so upstream sync never suffers from international throttling or cross-ocean latency.

### Lookup Chain and Personal Mirror Support

Model every fetch as an ordered lookup chain so users can plug in a durable **personal or lab mirror** without changing analysis code:

```mermaid
flowchart LR
    U["User call"] --> L1["Layer 1: bh_fetch()<br/>Lookup Chain"]
    L1 --> C{"1. Local cache?<br/>bh_cache_dir()"}
    C -- Yes --> R["Reader<br/>read.dbc (.dbc) or arrow (.parquet)"]
    C -- No --> PM{"2. Personal mirror?<br/>bh_mirror()"}
    PM -- Hit --> R
    PM -- Miss / Unset --> B{"3. Remote backend<br/>source = 'auto'"}
    B -- "Primary (when available)" --> GCS["Public Mirror (HEA-0002)<br/>Tier 1 Raw .dbc + Tier 2 Parquet"]
    B -- "Fallback / Default today" --> FTP["DATASUS FTP<br/>curl binary mode + .dbc/.DBC retry"]
    GCS --> A["Atomic write to local cache<br/>(+ optional write-through to personal mirror)"]
    FTP --> A
    A --> R
    R -- "Layer 1 (read = TRUE)" --> RAW["Raw tibble"]
    R -- "Layer 2 (bh_mortality, etc.)" --> N["Declarative schema normalizer<br/>UTF-8, types, aliases, lang, labels"]
    N --> T["Harmonized tibble"]
```

**How `bh_mirror()` works as a durable Level 1 cache:**

- **What it accepts:** Any local or cloud-synced directory path (Dropbox, Google Drive, iCloud, external SSD, or lab NFS share) or any static HTTPS base URL (a researcher's private GCS/R2 bucket or university server) using the same `<system>/<dataset>/<year>/<file>.dbc` layout as the local cache.
- **Read-through by default:** On a cache miss, `bh_fetch()` checks `bh_mirror()` before touching the public mirror or DATASUS FTP.
- **Optional write-through (`write_through = TRUE`):** When pointed at a writable directory (such as `~/Dropbox/brazilhealth-mirror`), any file downloaded from the public mirror or FTP is atomically copied into the personal mirror as well. Researchers keep their exact study files when switching machines and can share one archive across a lab without re-downloading.
- **Configuration:** Set per session with `bh_mirror("~/Dropbox/brazilhealth-mirror", write_through = TRUE)` or persistently via `BRAZILHEALTH_MIRROR` in `.Renviron`.

### Designing and Costing the Public Mirror on GCS (HEA-0002)

Across the five core systems, the full compressed `.dbc` archive is approximately **410 GiB** (SIM ~6.5 GiB, SINASC ~4 GiB, CNES ~55 GiB, SIH ~87 GiB, SIA ~256 GiB). Adding Tier 2 Parquet views roughly doubles total storage to **~800 GiB–1 TiB**.

#### Recommended GCS Bucket and Sync Setup

- **Bucket configuration:** Standard storage class in a US regional bucket (`us-central1` at `$0.020/GiB/mo`, cheaper than `southamerica-east1` at `$0.035/GiB/mo` and faster for North American/European researchers), Uniform Bucket-Level Access, public read (`allUsers` -> `Storage Object Viewer`), and **Object Versioning enabled** so silent upstream replacements by DATASUS never erase historical versions.
- **Sync worker:** A weekly **Cloud Run Job** in `southamerica-east1` (São Paulo) that lists the FTP, compares `Last-Modified` and `Content-Length` against `manifest.json`, downloads only new or modified `.dbc` files, validates each file with `read.dbc::read.dbc()`, computes its `SHA-256` hash, uploads to GCS, and atomically updates `manifest.json`. Incremental weekly compute stays under **$1–$2/month** (mostly within Cloud Run's free tier).

#### Monthly Cost Estimate and the Egress Trap

Storage is inexpensive; **public internet egress (`$0.08–$0.12/GiB` on GCS after the 100 GiB/month North America free tier) is the real cost risk**.

| Scenario | Storage / mo | Compute / mo | Egress / mo (1 TiB downloaded) | Risk Profile |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 1 only (SIM + SINASC, ~11 GiB) on GCS** | ~$0.22 | <$1 | ~$80–$120 if unguarded | Low storage, unbounded egress if popular |
| **All 5 systems Tier 1 (~410 GiB) on GCS** | ~$8.20 | ~$1–$2 | ~$80–$120 per TiB | Viral post or CI loop (10 TiB) = $800–$1,200 bill |
| **All 5 systems Tier 1 + Tier 2 (~1 TiB) on GCS** | ~$20.50 | ~$2–$5 | ~$80–$120 per TiB | Same egress exposure |
| **Google Cloud Public Datasets Program** | **$0** (if approved) | ~$1–$2 | **$0** (hosted by program) | Best long-term GCP option; requires program approval |
| **GCS sync + Cloudflare R2 public serving (~410 GiB)** | ~$6.15 (R2) | ~$1–$2 | **$0** (R2 has zero egress fees) | Best predictable indie-maintainer budget; same model used by `healthbR` |
| **GCS with Requester Pays (~410 GiB)** | ~$8.20 | ~$1–$2 | **$0** (paid by caller) | Zero bill shock, but breaks anonymous `curl` (every researcher needs a GCP billing project) |

**Recommendation for HEA-0002:**
1. **Apply to the Google Cloud Public Datasets Program** if keeping everything natively on GCP is a priority.
2. **Otherwise, serve public reads from Cloudflare R2 (`$0` egress, ~$6/mo for 410 GiB)** — or place a CDN/budget kill-switch in front of GCS — so an indie maintainer can never receive a surprise four-figure cloud bill. Avoid Requester Pays for the primary R package endpoint because requiring GCP billing credentials defeats frictionless access for international researchers.

### Publishing Harmonized Data Without Harming Scientific Research

Publishing pre-cleaned data on the HEA-0002 mirror solves multi-year schema headaches and dramatically speeds up large queries (especially SIA and SIH), **provided the mirror follows a strict two-tier model** (matching the Bronze/Silver pattern used by IPUMS and modern data lakehouses):

1. **Tier 1 — Immutable Raw Archive (Never Replaced):** Byte-for-byte copies of the official DATASUS `.dbc` files, recorded with SHA-256 checksums and fetch timestamps. This guarantees every study can audit or replicate official Ministry of Health / TabNet numbers against untouched source files.
2. **Tier 2 — Versioned Harmonized Views / Parquet:** Pre-built Parquet files (or SQL/DuckDB views defined over Parquet) generated by an **open-source, deterministic, versioned pipeline** (e.g., `v1`), applying *only* lossless structural harmonization. Researchers can cite the exact schema version in their Methods section, inspect the transformation rules in Git, or switch to Tier 1 raw files with one argument.

| Transformation | Safe in Harmonized Views? | Why |
| :--- | :--- | :--- |
| Binary decompression, CP1252 to UTF-8 | **Yes** | Purely technical; fixes encoding corruption without altering meaning |
| Column alias alignment across years (`vctrs::vec_rbind` semantics) | **Yes** | Lossless when documented in `bh_dictionary()` and versioned |
| Parsing dates and adding decoded columns (`age_years`) next to raw codes | **Yes** | Keeps original raw value intact for auditing |
| Adding provenance (`source_file`, `source_sha256`, `schema_version`) | **Yes** | Strengthens scientific reproducibility |
| Dropping rows (even apparent duplicates or malformed dates) | **No** | Analytical choice; alters denominators and official totals |
| Imputing missing values or recoding ICD-9 to ICD-10 | **No** | Methodological choice that varies by study design |
| Filtering provisional vs. consolidated records silently | **No** | Must be explicit so researchers know what period they analyzed |

**Bonus for large systems (SIA/SIH):** Reading Tier 2 Parquet over HTTPS with `arrow` (kept in `Suggests`, never a hard dependency) supports column projection, letting researchers pull 5 columns from a massive outpatient table without downloading or decompressing the full `.dbc` file.

### Pluggable Backend Contract

Each backend implements two internal S3 methods:

1. `backend_resolve(backend, spec)` builds the remote URL or object path for a single `(system, dataset, year, month, state)` unit.
2. `backend_fetch(backend, remote, dest)` downloads via `curl` in binary mode to `paste0(dest, ".tmp")` with timeout and exponential backoff, verifies non-zero size (and SHA-256 when a manifest is available), and atomically renames to `dest`. Failed downloads never leave corrupt files in the cache.

Remote discovery and listing details for the GCS backend are deferred until HEA-0002's bucket layout is finalized. The public mirror endpoint is configurable via `options(brazilhealth.gcs_url = ...)` or `BRAZILHEALTH_GCS_URL`, using zero-auth public HTTPS via `curl`.

### Local Cache Policy

- **Location:** Resolves in order: `options(brazilhealth.cache_dir)` (set by `bh_cache_dir()`), `BRAZILHEALTH_CACHE_DIR` environment variable, then `tools::R_user_dir("brazilhealth", "cache")`.
- **Layout:** `<cache>/<system>/<dataset>/<year>/<file>.dbc` (identical to the personal mirror layout so directories can be copied or shared directly).
- **Provisional-year staleness:** DATASUS publishes recent years as provisional files and replaces them in place when final data are consolidated (typically 12 to 18 months later). Because the cache does not auto-expire files, users re-fetching recent provisional years should pass `cache = "refresh"` or run `bh_cache_clear()`.
- **Safety:** Never writes to the user's working directory or home directory unless explicitly configured.

---

## 8. Legal Implications and Researcher Trust

### Legal Considerations for Mirroring Public DATASUS Data

*Note: This is a policy and technical summary of Brazilian open-data precedent, not formal legal counsel.*

**Why mirroring public DATASUS microdata is generally permitted:**

- **Access to Information Law (LAI — Law No. 12.527/2011):** Article 8 mandates proactive public release (*transparência ativa*) of collective-interest government data in open, machine-readable formats with automated access.
- **Federal Open Data Policy (Decree No. 8.777/2016):** Explicitly promotes free reuse, redistribution, and scientific research over federal open datasets.
- **Copyright Law (Law No. 9.610/1998, Art. 8, IV):** Official public acts and factual administrative compilations generally fall outside copyright protection.
- **Established precedent:** Major public mirrors operate openly in Brazil and abroad without legal challenge from the Ministry of Health, including **Base dos Dados** (GCS and BigQuery), **Fiocruz PCDaS**, **healthbR** (Cloudflare R2), and **PySUS** (S3/DuckLake).

**Four compliance guardrails the mirror must follow:**

1. **LGPD privacy boundary (Law No. 13.709/2018):** Health data is sensitive personal data (Art. 5, II). Public DATASUS microdata is pre-anonymized by the Ministry of Health, placing it outside LGPD (Art. 12) only while it remains anonymous. Mirror strictly the official public FTP releases (never restricted nominal data), state in the mirror's README/terms that re-identification attempts are prohibited, and maintain a fast takedown procedure in case the Ministry of Health retracts a file due to an accidental PII leak.
2. **Attribution and non-endorsement:** Prominently credit **DATASUS / Ministério da Saúde** as the authoritative data source and state clearly that the mirror is an independent community project not affiliated with or endorsed by the Brazilian government.
3. **Byte-for-byte integrity on Tier 1:** Never modify official `.dbc` files. Redistributing exact, checksummed copies avoids any claim of misrepresenting official statistics.
4. **Polite upstream sync:** Sync incrementally on a low-concurrency weekly schedule (checking `Last-Modified` and `Content-Length` before downloading) so the mirror reduces load on `ftp.datasus.gov.br` rather than straining it.

### Building Researcher Transparency and Trust

Peer-reviewed researchers will only cite a third-party mirror if they can **audit its provenance and verify its integrity**:

1. **Public cryptographic manifest (`manifest.json` + `SHA256SUMS`):** Every mirrored file records its original `ftp.datasus.gov.br` URL, upstream `Last-Modified` header, UTC fetch timestamp, byte size, and `SHA-256` hash. Any researcher can download one file from the official FTP and confirm bit-for-bit identity in seconds.
2. **Open-source sync and harmonization pipelines:** Host the FTP sync script and any Tier 2 Parquet build code in a public Git repository with visible CI/job logs so every transformation is auditable.
3. **Public changelog of silent upstream updates:** Because DATASUS overwrites provisional files in place when consolidating a year, diffing `manifest.json` on each weekly sync automatically publishes a dated changelog (old SHA-256 -> new SHA-256) while GCS Object Versioning retains the prior copy. This gives researchers *better* reproducibility than the official FTP itself.
4. **Citeable releases (Zenodo DOI):** Mint Zenodo DOIs for major package and schema releases so papers can cite an exact package version, schema version, and mirror snapshot date.
5. **Built-in package provenance:** Verify downloaded mirror files against `manifest.json` SHA-256 hashes automatically, attach provenance metadata (`source_url`, `sha256`, `fetched_at`, `schema_version`) to returned tibbles, and expose `bh_provenance(df)` for Methods sections.
6. **Governance document (`TRUST.md`):** Publish a concise one-page policy stating who maintains the mirror, what is never altered, how takedowns and upstream corrections are handled, and a live badge showing the last successful sync.

---

## 9. Dependencies, Testing, and Package Hygiene

### Dependency Footprint

Keep `Imports` lean so binary builds on r-universe stay fast across Linux, macOS, and Windows:

- **`Imports`:** `read.dbc (>= 1.2.0)`, `tibble`, `curl`, `cli`, `rlang`, `vctrs`, `tools`, `utils`
- **`Suggests`:** `dplyr`, `arrow`, `testthat (>= 3.0.0)`, `withr`, `knitr`, `rmarkdown`
- **Minimum R version:** `R (>= 4.1.0)` (matches current `DESCRIPTION` and enables native pipe `|>`).

### Testing Strategy

- **100% offline unit test suite:** Bundle small synthetic `.dbc` fixtures and mock backend responses. `R CMD check` never touches the live DATASUS FTP server.
- **Contract tests for edge cases:**
  - Binary-safe download and `.dbc` vs. `.DBC` uppercase fallback on FTP
  - Atomic cache cleanup on interrupted or failed downloads
  - Personal mirror read-through and write-through (`bh_mirror()`), plus fail-fast offline mode (`cache = "local"`)
  - SHA-256 manifest verification when fetching from the public mirror
  - Multi-year schema drift and column alias binding (e.g., SIM pre-1996 + post-1996)
  - CP1252 to UTF-8 conversion and lossless `IDADE` decoding
  - `source = "auto"` fallback from public mirror to FTP
- **Opt-in live smoke tests:** Gated behind `BRAZILHEALTH_LIVE_TESTS=true` in a scheduled GitHub Actions workflow to detect upstream DATASUS FTP layout changes early.

### License Cleanup

`DESCRIPTION` and `LICENSE` declare `GPL-3`, while `R/datasus.R` carries an `AGPL-3` header. The rewrite should standardize all files on a single license (`GPL-3` or `MIT`, per Daniela's preference).

---

## 10. Implementation Roadmap

1. **Milestone 1 — Layer 1 Engine, Personal Mirror & SIM (v0.2.0):** Package rename, pluggable `ftp` + `gcs` backend, XDG cache, `bh_mirror()`, `bh_fetch()`, `cache = "local"` fail-fast mode, declarative schema engine, `bh_mortality()`, `bh_dictionary()`, `bh_provenance()`, `bh_states()`, `bh_municipalities()`, offline test suite, and r-universe publication.
2. **Milestone 2 — SINASC & SIH (v0.3.0):** Add `bh_births()` and `bh_hospitalizations()` with multi-month download progress and memory-safe column selection.
3. **Milestone 3 — CNES & SIA (v0.4.0):** Add `bh_facilities()` and `bh_outpatient()`, including large-file handling guidance for SIA.
4. **Milestone 4 — HEA-0002 Public Mirror & Vignettes (v1.0.0):** Enable public mirror backend with SHA-256 manifest verification (Tier 1 raw `.dbc`, plus optional Tier 2 harmonized Parquet via `arrow`), publish `TRUST.md` and Zenodo DOI, and ship English-first researcher vignettes.

---

## 11. Open Questions for Daniela

1. **Package name:** Confirm `brazilhealth` (or pick `pubhealthbr` / `epidemiobr` / another name), and confirm whether the GitHub repo should stay `danicat/datasus` or be renamed to match.
2. **Function prefix:** Prefer the uniform `bh_*()` prefix across all functions, or verb-first loaders (`fetch_dbc()` + `read_mortality()`)?
3. **Public mirror hosting strategy (HEA-0002):** Pursue the Google Cloud Public Datasets Program, pair GCS sync with Cloudflare R2 (`$0` egress) for public reads, or run direct GCS with hard budget caps?
4. **HEA-0002 publication tiers:** Start with Tier 1 (immutable raw `.dbc` mirror + SHA-256 manifest) only, or also build Tier 2 (versioned harmonized Parquet views) in the same project?
5. **License:** Harmonize on `GPL-3` across all files, or relicense the ground-up rewrite under `MIT`?
