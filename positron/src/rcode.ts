// Builds the R code the extension sends to the session. Everything here is a
// pure function with no editor dependency, so it can be unit tested.

/** Oldest version of the counselor R package this extension works with. */
export const MIN_PACKAGE_VERSION = "0.2.0";

/**
 * Quote a value as an R string literal. Paths and settings are data, and
 * must never be pasted into code unquoted. JSON string syntax is a subset of
 * what R accepts in a double-quoted string.
 */
export function rString(value: string): string {
  return JSON.stringify(value);
}

export function reviewCode(path: string, voice: boolean): string {
  const args = [`path = ${rString(path)}`];
  if (!voice) {
    args.push("voice = FALSE");
  }
  return `invisible(counselor::review_commit(${args.join(", ")}))`;
}

export function startSessionCode(): string {
  return "invisible(counselor::start_session())";
}

export function testVoiceCode(): string {
  return "counselor::test_voice(test_listen = TRUE)";
}

export function setupCode(): string {
  return "counselor::counselor_setup()";
}

export function installHookCode(path: string, force: boolean): string {
  return `counselor::install_hooks(${rString(path)}${force ? ", force = TRUE" : ""})`;
}

export function removeHookCode(path: string): string {
  return `counselor::remove_hooks(${rString(path)})`;
}

export function installPackageCode(source: string): string {
  return [
    'if (!requireNamespace("pak", quietly = TRUE)) install.packages("pak")',
    `pak::pak(${rString(source)})`,
  ].join("\n");
}

/**
 * Writes the installed package version to `file`, or nothing if the package
 * is not installed. Base R only, so it works before counselor is installed.
 */
export function probeCode(file: string): string {
  return [
    "local({",
    '  v <- if (requireNamespace("counselor", quietly = TRUE)) {',
    '    as.character(utils::packageVersion("counselor"))',
    "  } else {",
    '    ""',
    "  }",
    `  cat(v, file = ${rString(file)})`,
    "})",
  ].join("\n");
}

/**
 * Writes the dashboard data to `file` as JSON: key status, hook status for
 * `path`, recent sessions, and the most recent session with its transcript.
 * Uses the package's exported functions; the session log location is the
 * documented one (see ?counselor_options).
 */
export function statusCode(file: string, path: string | undefined): string {
  const project = path === undefined ? "NULL" : rString(path);
  return [
    "local({",
    "  out <- tryCatch({",
    `    project <- ${project}`,
    "    keys <- counselor::api_key_status(verbose = FALSE)",
    "    hooks <- if (is.null(project)) NULL else tryCatch(",
    "      suppressMessages(counselor::hook_status(project)),",
    "      error = function(e) NULL",
    "    )",
    "    logs <- suppressMessages(counselor::read_logs(months = 3))",
    '    dir <- getOption("counselor.data_dir")',
    '    if (is.null(dir)) dir <- Sys.getenv("COUNSELOR_DATA_DIR", "")',
    '    if (!nzchar(dir)) dir <- tools::R_user_dir("counselor", "data")',
    '    files <- sort(list.files(file.path(dir, "logs"),',
    '      pattern = "^[0-9]{4}-[0-9]{2}[.]jsonl$", full.names = TRUE))',
    "    last <- NULL",
    "    if (length(files) > 0) {",
    "      lines <- readLines(files[length(files)], warn = FALSE)",
    "      lines <- lines[nzchar(trimws(lines))]",
    "      if (length(lines) > 0) {",
    "        last <- tryCatch(",
    "          jsonlite::fromJSON(lines[length(lines)], simplifyVector = FALSE),",
    "          error = function(e) NULL",
    "        )",
    "      }",
    "    }",
    "    list(",
    '      version = as.character(utils::packageVersion("counselor")),',
    '      tts = tolower(getOption("counselor.tts", Sys.getenv("COUNSELOR_TTS", "cartesia"))),',
    "      keys = keys,",
    "      git = !is.null(hooks),",
    '      hook = if (is.null(hooks)) NULL else as.list(hooks[hooks$hook == "pre-commit", ]),',
    "      sessions = utils::head(logs, 15),",
    "      totals = list(",
    "        count = nrow(logs),",
    "        approved = if (nrow(logs) > 0) sum(logs$approved, na.rm = TRUE) else 0,",
    "        cost_usd = if (nrow(logs) > 0) sum(logs$cost_usd, na.rm = TRUE) else 0",
    "      ),",
    "      last = last",
    "    )",
    "  }, error = function(e) list(error = conditionMessage(e)))",
    "  jsonlite::write_json(out,",
    `    ${rString(file)},`,
    '    auto_unbox = TRUE, null = "null", na = "null", dataframe = "rows")',
    "})",
  ].join("\n");
}

/** Compare dotted version strings: negative, zero or positive like a sort. */
export function compareVersions(a: string, b: string): number {
  const pa = a.split(/[.-]/).map((n) => Number.parseInt(n, 10) || 0);
  const pb = b.split(/[.-]/).map((n) => Number.parseInt(n, 10) || 0);
  for (let i = 0; i < Math.max(pa.length, pb.length); i++) {
    const diff = (pa[i] ?? 0) - (pb[i] ?? 0);
    if (diff !== 0) {
      return diff;
    }
  }
  return 0;
}
