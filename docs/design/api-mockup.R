# API Mockup for Proposed Redesigned Package (T-0264)
#
# Placeholder package name: `brazilhealth` with `bh_*()` prefix
# (subject to Daniela's naming and prefix decision).
# This file is a non-functional interface mockup for design review. It is
# syntax-checked with `parse()` and ignored by R CMD build via `.Rbuildignore`.

# =============================================================================
# 0. Internal Configuration Helpers (Offline Precedence & Source Normalization)
# =============================================================================

# Resolves effective cache mode with strict offline precedence:
# When options(brazilhealth.offline = TRUE):
#   - "use"     -> downgraded to "local" (fail fast if not cached / in local source)
#   - "local"   -> stays "local"
#   - "refresh" -> errors immediately (explicit network refresh conflicts with offline)
#   - "none"    -> errors immediately (explicit network fetch conflicts with offline)
bh_resolve_cache_mode <- function(cache = c("use", "refresh", "local", "none")) {
  cache <- match.arg(cache)
  if (isTRUE(getOption("brazilhealth.offline", FALSE))) {
    if (cache %in% c("refresh", "none")) {
      stop(
        sprintf(
          "cache = '%s' requires network access, but options(brazilhealth.offline = TRUE) is set. Disable offline mode or use cache = 'local'.",
          cache
        ),
        call. = FALSE
      )
    }
    return("local")
  }
  cache
}

# Normalizes a single source entry:
#   - "mirror" / "ftp" -> lowercased keyword
#   - http(s)://...    -> trailing slashes stripped (never passed to path.expand())
#   - local/NFS path   -> expanded via path.expand()
bh_normalize_source <- function(x) {
  if (!is.character(x) || length(x) != 1L || is.na(x)) {
    stop("Source entries must be non-empty strings.", call. = FALSE)
  }
  x <- trimws(x)
  if (!nzchar(x)) {
    stop("Source entries must be non-empty strings.", call. = FALSE)
  }
  lower <- tolower(x)
  if (lower %in% c("mirror", "ftp")) {
    return(lower)
  }
  if (grepl("^https?://", x, ignore.case = TRUE)) {
    return(sub("/+$", "", x))
  }
  path.expand(x)
}

bh_normalize_sources <- function(sources) {
  if (!is.character(sources) || length(sources) == 0L) {
    stop("sources must be a non-empty character vector.", call. = FALSE)
  }
  vapply(sources, bh_normalize_source, character(1), USE.NAMES = FALSE)
}

bh_validate_cache_dir <- function(path, label = "path") {
  if (!is.character(path) || length(path) != 1L || is.na(path)) {
    stop(sprintf("%s must be a single non-empty string.", label), call. = FALSE)
  }
  path <- trimws(path)
  if (!nzchar(path)) {
    stop(sprintf("%s must be a single non-empty string.", label), call. = FALSE)
  }
  path.expand(path)
}

# =============================================================================
# 1. Layer 1: Distribution and Raw Access (Tier 1 Raw .dbc Only)
# =============================================================================

# Binary-safe downloader and cache wrapper over bh_cache_dir() and ordered
# bh_sources(). Always fetches Tier 1 immutable raw .dbc files and returns a
# provenance tibble (system, dataset, year, month, state, path, source,
# source_url, sha256, fetched_at) with one row per resolved file, bypassing
# read.dbc. Callers can pass files$path directly to read.dbc::read.dbc(), and
# Layer 2 consumes this provenance tibble per row so partition `state` and
# filenames are preserved.
# Remote downloads write a <file>.dbc.meta.json sidecar in bh_cache_dir() so
# warm cache hits preserve source_url and fetched_at; cold cache hits without
# a sidecar and read-only local/NFS hits return typed NA for source_url and
# fetched_at while computing sha256 from disk.
#
# For national SIM sub-datasets ("fetal", "infant", "maternal", "external"),
# DATASUS publishes national files rather than per-state files: bh_fetch()
# returns the national file (state = "BR") and warns if a subset of states
# was explicitly requested.
bh_fetch <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  system <- match.arg(system)
  cache <- bh_resolve_cache_mode(cache)
  sources <- bh_normalize_sources(sources)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 2. Layer 2: Harmonized Domain Loaders
# =============================================================================

# Layer 2 loaders auto-fetch via Layer 1 by default (cache = "use"), honor
# options(brazilhealth.offline = TRUE), and inject a normalized 2-letter
# `state` column alongside raw 6-digit IBGE municipality codes. For national
# SIM types ("fetal", "infant", "maternal", "external"), `state` is derived
# from the 2-digit IBGE UF prefix of CODMUNRES and filtered when states != "all".
bh_mortality <- function(
  years,
  states = "all",
  type = c("general", "fetal", "infant", "maternal", "external"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sim",
    years = years,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    sources = sources,
    cache = cache
  )
}

bh_births <- function(
  years,
  states = "all",
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  bh_load(
    system = "sinasc",
    years = years,
    states = states,
    dataset = "births",
    lang = lang,
    label = label,
    cols = cols,
    sources = sources,
    cache = cache
  )
}

bh_hospitalizations <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("admissions", "services", "rejected"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sih",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    sources = sources,
    cache = cache
  )
}

bh_facilities <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("establishments", "beds", "equipment", "practitioners", "services"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "cnes",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    sources = sources,
    cache = cache
  )
}

bh_outpatient <- function(
  years,
  months = 1:12,
  states = "all",
  type = c("production", "individual", "chemotherapy", "radiotherapy", "medications"),
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  type <- match.arg(type)
  bh_load(
    system = "sia",
    years = years,
    months = months,
    states = states,
    dataset = type,
    lang = lang,
    label = label,
    cols = cols,
    sources = sources,
    cache = cache
  )
}

bh_load <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  years,
  months = NULL,
  states = "all",
  dataset = NULL,
  lang = c("en", "pt"),
  label = FALSE,
  cols = NULL,
  sources = bh_sources(),
  cache = c("use", "refresh", "local", "none")
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  cache <- bh_resolve_cache_mode(cache)
  sources <- bh_normalize_sources(sources)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# =============================================================================
# 3. Discovery, Codebooks, Reference Tables, and Cache/Source Configuration
# =============================================================================

bh_systems <- function() {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_dictionary <- function(
  system = c("sim", "sinasc", "sih", "cnes", "sia"),
  dataset = NULL,
  lang = c("en", "pt")
) {
  system <- match.arg(system)
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# Bundled static IBGE reference tables (work offline; updated on package release).
bh_states <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

bh_municipalities <- function(lang = c("en", "pt")) {
  lang <- match.arg(lang)
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# Get or set the writable cache directory. Point this at a synced folder
# (Dropbox, Google Drive, iCloud, external SSD) for a durable personal archive
# without duplicating files.
bh_cache_dir <- function(path = NULL) {
  if (is.null(path)) {
    opt <- getOption("brazilhealth.cache_dir")
    if (!is.null(opt)) {
      return(bh_validate_cache_dir(opt, "options(brazilhealth.cache_dir)"))
    }
    env <- Sys.getenv("BRAZILHEALTH_CACHE_DIR", unset = "")
    if (nzchar(env)) {
      return(bh_validate_cache_dir(env, "BRAZILHEALTH_CACHE_DIR"))
    }
    return(tools::R_user_dir("brazilhealth", "cache"))
  }
  expanded <- bh_validate_cache_dir(path, "path")
  options(brazilhealth.cache_dir = expanded)
  invisible(expanded)
}

bh_cache_clear <- function(system = NULL) {
  stop("Design mockup only; not implemented yet.", call. = FALSE)
}

# Get or set the ordered, vendor-neutral source lookup chain checked on cache
# miss. Default: c("mirror", "ftp"). Entries may be "mirror" (HEA-0002 public
# HTTPS mirror, whether hosted on GCS, Cloudflare R2, or a CDN), "ftp" (official
# DATASUS FTP), a read-only local/NFS directory path, or a custom static HTTPS
# base URL. Also configurable via comma-separated BRAZILHEALTH_SOURCES.
bh_sources <- function(sources = NULL) {
  if (is.null(sources)) {
    opt <- getOption("brazilhealth.sources")
    if (!is.null(opt)) {
      return(bh_normalize_sources(opt))
    }
    env <- Sys.getenv("BRAZILHEALTH_SOURCES", unset = "")
    if (nzchar(env)) {
      parts <- trimws(strsplit(env, ",", fixed = TRUE)[[1]])
      parts <- parts[nzchar(parts)]
      if (length(parts) == 0L) {
        stop(
          "BRAZILHEALTH_SOURCES is set but contains no valid source entries.",
          call. = FALSE
        )
      }
      return(bh_normalize_sources(parts))
    }
    return(c("mirror", "ftp"))
  }
  normalized <- bh_normalize_sources(sources)
  options(brazilhealth.sources = normalized)
  invisible(normalized)
}

# =============================================================================
# 4. Example Researcher Workflows (Illustrative, not executed)
# =============================================================================

if (FALSE) {
  library(brazilhealth)
  library(dplyr)

  # --- Workflow A: Layer 1 raw download & provenance record ---
  # Returns a provenance tibble (path, source, source_url, sha256, fetched_at)
  # that can be saved alongside analysis scripts for Methods sections.
  files <- bh_fetch("sim", years = 2022, states = "PR", dataset = "general")
  raw_df <- read.dbc::read.dbc(files$path[[1]])

  # --- Workflow B: Layer 2 international researcher quickstart ---
  # Download 2021-2022 mortality records for Parana and Santa Catarina
  # with English column names, readable labels, and injected 2-letter `state`.
  deaths <- bh_mortality(
    years = 2021:2022,
    states = c("PR", "SC"),
    label = TRUE
  )

  # Summarize top ICD-10 causes of death by state and sex
  deaths |>
    count(state, sex, cause_of_death, sort = TRUE) |>
    slice_head(n = 10, by = state)

  # National SIM sub-dataset: fetches national file and filters by CODMUNRES UF
  maternal_pr <- bh_mortality(
    years = 2022,
    states = "PR",
    type = "maternal"
  )

  # --- Workflow C: Inspect codebook (including aliases and valid years) ---
  bh_dictionary("sih") |>
    filter(grepl("diagnosis|cost|length", description_en, ignore.case = TRUE))

  hosp <- bh_hospitalizations(
    years = 2023,
    months = 1:3,
    states = "SP",
    cols = c("admission_date", "discharge_date", "primary_diagnosis", "total_cost_brl")
  )

  # --- Workflow D: Preserve original Portuguese column names ---
  # Loads all columns by default (cols = NULL).
  births_pt <- bh_births(
    years = 2022,
    states = "RJ",
    lang = "pt"
  )

  # --- Workflow E: Personal synced archive, read-only lab mirror, & offline ---
  # Point the writable cache at a synced folder (single copy, no dual writes)
  bh_cache_dir("~/Dropbox/brazilhealth-cache")

  # Prepend a read-only shared lab directory or private HTTPS mirror
  bh_sources(c("/mnt/lab/datasus", "https://data.mylab.edu/brazilhealth", "mirror", "ftp"))
  deaths_lab <- bh_mortality(years = 2022, states = "PR")

  # Enforce zero network access across a whole reproducible script
  options(brazilhealth.offline = TRUE)
  deaths_offline <- bh_mortality(years = 2022, states = "PR") # uses local cache only

  # --- Workflow F: Explicit public mirror (HEA-0002) and cache refresh ---
  options(brazilhealth.offline = FALSE)
  beds <- bh_facilities(
    years = 2024,
    months = 12,
    states = "all",
    type = "beds",
    sources = "mirror",
    cache = "refresh"
  )
}
