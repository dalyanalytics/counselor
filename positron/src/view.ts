// Renders the dashboard as HTML. Pure functions with no editor dependency.
// Everything that came from R, the session log or a file path is escaped.

export interface SessionRow {
  timestamp?: string | null;
  project?: string | null;
  approved?: boolean | null;
  status?: string | null;
  files_changed?: number | null;
  turns?: number | null;
  cost_usd?: number | null;
  concerns?: number | null;
}

export interface LastSession {
  timestamp?: string | null;
  project?: string | null;
  approved?: boolean | null;
  status?: string | null;
  files_reviewed?: unknown;
  concerns?: unknown;
  turns?: number | null;
  cost?: { cost_usd?: number | null } | null;
  transcript?: unknown;
}

export interface StatusData {
  error?: string;
  version?: string;
  tts?: string;
  keys?: Record<string, boolean | null>;
  git?: boolean;
  hook?: { installed?: boolean; counselor?: boolean; executable?: boolean } | null;
  sessions?: SessionRow[];
  totals?: { count?: number; approved?: number; cost_usd?: number };
  last?: LastSession | null;
}

export type DashboardState =
  | { kind: "no-positron" }
  | { kind: "no-session" }
  | { kind: "busy" }
  | { kind: "not-installed" }
  | { kind: "outdated"; version: string; required: string }
  | { kind: "error"; message: string }
  | { kind: "ready"; data: StatusData; project: string | undefined };

/** Commands the dashboard's buttons may run. Anything else is ignored. */
export const DASHBOARD_COMMANDS = [
  "counselor.reviewStaged",
  "counselor.reviewStagedTyped",
  "counselor.startSession",
  "counselor.testVoice",
  "counselor.installHook",
  "counselor.setup",
  "counselor.installPackage",
  "counselor.refresh",
] as const;

export function escapeHtml(value: unknown): string {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function button(command: (typeof DASHBOARD_COMMANDS)[number], label: string, primary = false): string {
  const cls = primary ? "primary" : "secondary";
  return `<button class="${cls}" data-command="${command}">${escapeHtml(label)}</button>`;
}

function strings(value: unknown): string[] {
  if (Array.isArray(value)) {
    return value.filter((v): v is string => typeof v === "string");
  }
  return typeof value === "string" ? [value] : [];
}

const STATUS_LABELS: Record<string, string> = {
  approved: "Approved",
  rejected: "Rejected",
  exited: "Ended without a decision",
  no_response: "No response",
  max_turns: "Turn limit reached",
  no_changes: "Nothing staged",
};

export function statusLabel(status: string | null | undefined, approved?: boolean | null): string {
  if (status && STATUS_LABELS[status]) {
    return STATUS_LABELS[status];
  }
  if (status) {
    return status;
  }
  // Logs written by counselor 0.1.0 have no status.
  return approved === true ? "Approved" : approved === false ? "Not approved" : "Unknown";
}

function statusClass(status: string | null | undefined, approved?: boolean | null): string {
  if (status === "approved" || (!status && approved === true)) {
    return "ok";
  }
  return status === "rejected" ? "bad" : "neutral";
}

export function formatCost(cost: number | null | undefined): string {
  if (typeof cost !== "number" || !Number.isFinite(cost)) {
    return "n/a";
  }
  return cost > 0 && cost < 0.01 ? "<$0.01" : `$${cost.toFixed(2)}`;
}

/** Log timestamps look like 2026-12-03T09:41:07-0500; show date and time. */
export function formatTimestamp(timestamp: string | null | undefined): string {
  const match = /^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2})/.exec(timestamp ?? "");
  return match ? `${match[1]} ${match[2]}` : (timestamp ?? "");
}

function chip(ok: boolean | "warn", text: string): string {
  const cls = ok === true ? "ok" : ok === "warn" ? "warn" : "bad";
  return `<span class="chip ${cls}">${escapeHtml(text)}</span>`;
}

function renderChips(data: StatusData): string {
  const chips: string[] = [chip(true, `counselor ${data.version ?? ""}`)];
  const keys = data.keys ?? {};
  const needed = ["anthropic", "deepgram", ...(data.tts === "deepgram" ? [] : ["cartesia"])];
  const missing = needed.filter((k) => keys[k] !== true);
  chips.push(
    missing.length === 0
      ? chip(true, "API keys set")
      : chip(false, `Missing key: ${missing.join(", ")}`),
  );
  if (data.git === false) {
    chips.push(chip("warn", "Not a git repository"));
  } else if (data.hook?.counselor) {
    chips.push(chip(true, "Git hook installed"));
  } else if (data.hook?.installed) {
    chips.push(chip("warn", "Another pre-commit hook is present"));
  } else {
    chips.push(chip("warn", "Git hook not installed"));
  }
  return `<div class="chips">${chips.join("")}</div>`;
}

function renderActions(data: StatusData): string {
  const keys = data.keys ?? {};
  const actions = [
    button("counselor.reviewStaged", "Review staged changes", true),
    button("counselor.reviewStagedTyped", "Review by typing"),
    button("counselor.startSession", "Voice session"),
    button("counselor.testVoice", "Test voice"),
  ];
  if (data.git !== false && !data.hook?.counselor) {
    actions.push(button("counselor.installHook", "Install git hook"));
  }
  if (keys.all_configured !== true) {
    actions.push(button("counselor.setup", "Set up API keys"));
  }
  return `<div class="actions">${actions.join("")}</div>`;
}

function renderLast(last: LastSession | null | undefined): string {
  if (!last) {
    return `<section><h2>Last review</h2><p class="muted">No reviews logged yet.</p></section>`;
  }
  const files = strings(last.files_reviewed);
  const concerns = strings(last.concerns);
  const turns = Array.isArray(last.transcript) ? last.transcript : [];
  const transcript = turns
    .map((turn) => {
      const t = (turn ?? {}) as { role?: unknown; content?: unknown };
      const who = t.role === "user" ? "You" : "Counselor";
      const cls = t.role === "user" ? "user" : "assistant";
      return `<div class="turn ${cls}"><span class="who">${who}</span><span class="said">${escapeHtml(t.content)}</span></div>`;
    })
    .join("");
  const facts = [
    escapeHtml(formatTimestamp(last.timestamp)),
    escapeHtml(last.project),
    `${files.length} file${files.length === 1 ? "" : "s"}`,
    `cost ${formatCost(last.cost?.cost_usd)}`,
  ].filter((f) => f !== "");
  return [
    "<section>",
    "<h2>Last review</h2>",
    `<p><span class="chip ${statusClass(last.status, last.approved)}">${escapeHtml(statusLabel(last.status, last.approved))}</span> <span class="muted">${facts.join(" &middot; ")}</span></p>`,
    files.length > 0
      ? `<details><summary>Files reviewed</summary><ul>${files.map((f) => `<li><code>${escapeHtml(f)}</code></li>`).join("")}</ul></details>`
      : "",
    concerns.length > 0
      ? `<details open><summary>Concerns flagged (${concerns.length})</summary><ul>${concerns.map((c) => `<li>${escapeHtml(c)}</li>`).join("")}</ul></details>`
      : "",
    transcript !== ""
      ? `<details><summary>Transcript (${turns.length} turns, secrets masked)</summary><div class="transcript">${transcript}</div></details>`
      : "",
    "</section>",
  ].join("");
}

function renderSessions(data: StatusData): string {
  const rows = data.sessions ?? [];
  if (rows.length === 0) {
    return "";
  }
  const totals = data.totals ?? {};
  const body = rows
    .map(
      (row) =>
        "<tr>" +
        `<td>${escapeHtml(formatTimestamp(row.timestamp))}</td>` +
        `<td>${escapeHtml(row.project)}</td>` +
        `<td><span class="chip ${statusClass(row.status, row.approved)}">${escapeHtml(statusLabel(row.status, row.approved))}</span></td>` +
        `<td class="num">${escapeHtml(row.files_changed ?? 0)}</td>` +
        `<td class="num">${escapeHtml(row.concerns ?? 0)}</td>` +
        `<td class="num">${escapeHtml(row.turns ?? 0)}</td>` +
        `<td class="num">${formatCost(row.cost_usd)}</td>` +
        "</tr>",
    )
    .join("");
  return [
    "<section>",
    "<h2>Recent sessions</h2>",
    `<p class="muted">Last 3 months: ${escapeHtml(totals.count ?? 0)} sessions, ${escapeHtml(totals.approved ?? 0)} approved, ${formatCost(totals.cost_usd)} of Claude usage.</p>`,
    "<table><thead><tr><th>When</th><th>Project</th><th>Outcome</th><th class=\"num\">Files</th><th class=\"num\">Concerns</th><th class=\"num\">Turns</th><th class=\"num\">Cost</th></tr></thead>",
    `<tbody>${body}</tbody></table>`,
    "</section>",
  ].join("");
}

function message(title: string, text: string, actions: string[] = []): string {
  return `<section class="message"><h2>${escapeHtml(title)}</h2><p>${escapeHtml(text)}</p><div class="actions">${actions.join("")}</div></section>`;
}

export function renderBody(state: DashboardState): string {
  switch (state.kind) {
    case "no-positron":
      return message("Positron required", "Counselor runs its reviews in a Positron R session, so this extension only works in Positron.");
    case "no-session":
      return message("No R session", "Start an R console to see your review status here. Running any Counselor command will also start one.", [
        button("counselor.refresh", "Refresh"),
      ]);
    case "busy":
      return message("R is busy", "The R session is in the middle of something, most likely a review. This panel updates when it finishes.", [
        button("counselor.refresh", "Refresh"),
      ]);
    case "not-installed":
      return message("The counselor R package is not installed", "The extension drives the counselor R package, which does the reviewing. Install it into the current R session's library to get started.", [
        button("counselor.installPackage", "Install the R package", true),
        button("counselor.refresh", "Refresh"),
      ]);
    case "outdated":
      return message(
        "The counselor R package needs an update",
        `Version ${state.version} is installed and this extension needs ${state.required} or later.`,
        [button("counselor.installPackage", "Update the R package", true), button("counselor.refresh", "Refresh")],
      );
    case "error":
      return message("Could not read the review status", state.message, [button("counselor.refresh", "Refresh")]);
    case "ready": {
      if (state.data.error) {
        return message("Could not read the review status", state.data.error, [button("counselor.refresh", "Refresh")]);
      }
      const project = state.project
        ? `<p class="muted project">Project: <code>${escapeHtml(state.project)}</code></p>`
        : `<p class="muted project">Open a folder to review its staged changes.</p>`;
      return [project, renderChips(state.data), renderActions(state.data), renderLast(state.data.last), renderSessions(state.data)].join("");
    }
  }
}

const STYLE = `
  body { font-family: var(--vscode-font-family); font-size: var(--vscode-font-size); color: var(--vscode-foreground); padding: 8px 14px 20px; line-height: 1.45; }
  h2 { font-size: 1.05em; margin: 18px 0 6px; }
  p { margin: 6px 0; }
  code { font-family: var(--vscode-editor-font-family); font-size: 0.95em; }
  .muted { color: var(--vscode-descriptionForeground); }
  .chips, .actions { display: flex; flex-wrap: wrap; gap: 6px; margin: 8px 0; }
  .chip { display: inline-block; padding: 1px 8px; border-radius: 10px; border: 1px solid var(--vscode-widget-border, var(--vscode-foreground)); font-size: 0.92em; white-space: nowrap; }
  .chip.ok { border-color: var(--vscode-testing-iconPassed); color: var(--vscode-testing-iconPassed); }
  .chip.bad { border-color: var(--vscode-testing-iconFailed); color: var(--vscode-testing-iconFailed); }
  .chip.warn { border-color: var(--vscode-editorWarning-foreground); color: var(--vscode-editorWarning-foreground); }
  button { font: inherit; border: 1px solid transparent; border-radius: 2px; padding: 4px 11px; cursor: pointer; }
  button.primary { background: var(--vscode-button-background); color: var(--vscode-button-foreground); }
  button.primary:hover { background: var(--vscode-button-hoverBackground); }
  button.secondary { background: var(--vscode-button-secondaryBackground); color: var(--vscode-button-secondaryForeground); }
  button.secondary:hover { background: var(--vscode-button-secondaryHoverBackground); }
  button:focus-visible { outline: 1px solid var(--vscode-focusBorder); outline-offset: 2px; }
  details { margin: 6px 0; }
  summary { cursor: pointer; }
  ul { margin: 4px 0; padding-left: 20px; }
  table { border-collapse: collapse; width: 100%; max-width: 900px; }
  th, td { text-align: left; padding: 3px 12px 3px 0; border-bottom: 1px solid var(--vscode-widget-border, transparent); }
  th { font-weight: 600; }
  .num { text-align: right; font-variant-numeric: tabular-nums; }
  .transcript { max-width: 760px; margin-top: 6px; }
  .turn { display: grid; grid-template-columns: 84px 1fr; gap: 8px; padding: 4px 0; }
  .turn .who { color: var(--vscode-descriptionForeground); }
  .turn.user .said { font-weight: 600; }
  .said { white-space: pre-wrap; overflow-wrap: anywhere; }
`;

/**
 * The full webview document. Scripts and styles are allowed only with the
 * nonce, and the page loads nothing from the network.
 */
export function renderPage(state: DashboardState, nonce: string): string {
  const csp = `default-src 'none'; style-src 'nonce-${nonce}'; script-src 'nonce-${nonce}';`;
  return `<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta http-equiv="Content-Security-Policy" content="${csp}">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Counselor</title>
<style nonce="${nonce}">${STYLE}</style>
</head>
<body>
${renderBody(state)}
<script nonce="${nonce}">
  const vscode = acquireVsCodeApi();
  document.addEventListener("click", (event) => {
    const target = event.target instanceof Element ? event.target.closest("button[data-command]") : null;
    if (target) {
      vscode.postMessage({ command: target.getAttribute("data-command") });
    }
  });
</script>
</body>
</html>`;
}
