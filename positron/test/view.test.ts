import assert from "node:assert/strict";
import { test } from "node:test";
import { DASHBOARD_COMMANDS, escapeHtml, formatCost, formatTimestamp, renderBody, renderPage, statusLabel } from "../src/view.ts";
import type { StatusData } from "../src/view.ts";

const data: StatusData = {
  version: "0.2.0",
  tts: "cartesia",
  keys: { anthropic: true, deepgram: true, cartesia: false, all_configured: false },
  git: true,
  hook: { installed: false, counselor: false, executable: false },
  sessions: [
    { timestamp: "2026-12-03T09:41:07-0500", project: "demo", approved: false, status: "exited", files_changed: 2, turns: 4, cost_usd: 0.004, concerns: 1 },
  ],
  totals: { count: 1, approved: 0, cost_usd: 0.004 },
  last: {
    timestamp: "2026-12-03T09:41:07-0500",
    project: "demo",
    approved: false,
    status: "exited",
    files_reviewed: ["R/a.R", "R/b.R"],
    concerns: ["Uses eval()"],
    cost: { cost_usd: 0.004 },
    transcript: [
      { role: "assistant", content: "I see <script>alert(1)</script> in a.R" },
      { role: "user", content: "goodbye" },
    ],
  },
};

test("escapeHtml", () => {
  assert.equal(escapeHtml(`<a href="x">&'</a>`), "&lt;a href=&quot;x&quot;&gt;&amp;&#39;&lt;/a&gt;");
  assert.equal(escapeHtml(null), "");
});

test("formatting helpers", () => {
  assert.equal(formatCost(0.004), "<$0.01");
  assert.equal(formatCost(1.256), "$1.26");
  assert.equal(formatCost(0), "$0.00");
  assert.equal(formatCost(null), "n/a");
  assert.equal(formatTimestamp("2026-12-03T09:41:07-0500"), "2026-12-03 09:41");
  assert.equal(statusLabel("exited"), "Ended without a decision");
  assert.equal(statusLabel(null, true), "Approved");
});

test("ready state shows status, actions and the last review", () => {
  const html = renderBody({ kind: "ready", data, project: "/work/demo" });
  assert.match(html, /Missing key: cartesia/);
  assert.match(html, /Git hook not installed/);
  assert.match(html, /data-command="counselor\.installHook"/);
  assert.match(html, /data-command="counselor\.setup"/);
  assert.match(html, /Ended without a decision/);
  assert.match(html, /Uses eval\(\)/);
  assert.match(html, /2 files/);
});

test("content from the session log is escaped", () => {
  const html = renderBody({ kind: "ready", data, project: '/work/<img src=x onerror="1">' });
  assert.ok(!html.includes("<script>alert(1)</script>"));
  assert.ok(html.includes("&lt;script&gt;alert(1)&lt;/script&gt;"));
  assert.ok(!html.includes("<img"));
});

test("deepgram text-to-speech does not need a Cartesia key", () => {
  const html = renderBody({ kind: "ready", data: { ...data, tts: "deepgram" }, project: undefined });
  assert.match(html, /API keys set/);
});

test("every button runs an allowed command", () => {
  const states = [
    { kind: "no-session" },
    { kind: "busy" },
    { kind: "not-installed" },
    { kind: "outdated", version: "0.1.0", required: "0.2.0" },
    { kind: "error", message: "boom" },
    { kind: "ready", data, project: undefined },
  ] as const;
  for (const state of states) {
    for (const match of renderBody(state).matchAll(/data-command="([^"]+)"/g)) {
      assert.ok((DASHBOARD_COMMANDS as readonly string[]).includes(match[1]), match[1]);
    }
  }
});

test("the page allows only nonce'd script and style", () => {
  const page = renderPage({ kind: "busy" }, "abc123");
  assert.match(page, /default-src 'none'; style-src 'nonce-abc123'; script-src 'nonce-abc123';/);
  assert.equal([...page.matchAll(/<script/g)].length, 1);
});
