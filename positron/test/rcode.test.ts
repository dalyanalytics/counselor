import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { test } from "node:test";
import {
  compareVersions,
  installHookCode,
  installPackageCode,
  MIN_PACKAGE_VERSION,
  probeCode,
  reviewCode,
  rString,
  statusCode,
} from "../src/rcode.ts";

test("rString quotes and escapes", () => {
  assert.equal(rString("plain"), '"plain"');
  assert.equal(rString('a "quoted" path'), '"a \\"quoted\\" path"');
  assert.equal(rString("C:\\Users\\me"), '"C:\\\\Users\\\\me"');
  assert.equal(rString("line\nbreak"), '"line\\nbreak"');
});

test("a hostile path stays inside the string literal", () => {
  const code = reviewCode('x"); system("echo pwned"); ("', true);
  assert.equal(code, 'invisible(counselor::review_commit(path = "x\\"); system(\\"echo pwned\\"); (\\""))');
});

test("command builders", () => {
  assert.equal(reviewCode("/p", true), 'invisible(counselor::review_commit(path = "/p"))');
  assert.equal(reviewCode("/p", false), 'invisible(counselor::review_commit(path = "/p", voice = FALSE))');
  assert.equal(installHookCode("/p", false), 'counselor::install_hooks("/p")');
  assert.equal(installHookCode("/p", true), 'counselor::install_hooks("/p", force = TRUE)');
  assert.match(installPackageCode("dalyanalytics/counselor"), /pak::pak\("dalyanalytics\/counselor"\)$/);
});

test("compareVersions", () => {
  assert.ok(compareVersions("0.1.0", "0.2.0") < 0);
  assert.ok(compareVersions("0.10.0", "0.2.0") > 0);
  assert.equal(compareVersions("0.2.0", "0.2.0"), 0);
  assert.ok(compareVersions("0.2.0.9000", "0.2.0") > 0);
  assert.ok(compareVersions("1.0", "0.2.0") > 0);
});

// The remaining tests run the generated code in a real R, when there is one.
const hasR = spawnSync("Rscript", ["--version"]).status === 0;
const rVersion = (): string =>
  execFileSync("Rscript", ["-e", 'cat(if (requireNamespace("counselor", quietly = TRUE)) as.character(packageVersion("counselor")) else "")'], {
    encoding: "utf8",
  }).trim();
const installed = hasR ? rVersion() : "";
const usable = installed !== "" && compareVersions(installed, MIN_PACKAGE_VERSION) >= 0;

function runR(code: string, env: NodeJS.ProcessEnv = {}): void {
  execFileSync("Rscript", ["--vanilla", "-e", code], { env: { ...process.env, ...env }, stdio: "pipe" });
}

test("probeCode writes the installed version", { skip: !hasR }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "counselor test's "));
  const file = path.join(dir, "probe.json");
  runR(probeCode(file));
  assert.equal(fs.readFileSync(file, "utf8").trim(), installed);
  fs.rmSync(dir, { recursive: true });
});

test("statusCode writes JSON the dashboard can read", { skip: !usable }, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "counselor-test-"));
  const data = path.join(dir, "data");
  fs.mkdirSync(path.join(data, "logs"), { recursive: true });
  const month = new Date().toISOString().slice(0, 7);
  const entry = {
    timestamp: `${month}-01T10:00:00+0000`,
    project: "demo",
    approved: true,
    status: "approved",
    files_reviewed: ["R/a.R"],
    stats: { lines_added: 3, lines_removed: 1 },
    concerns: [],
    turns: 2,
    cost: { input_tokens: 10, output_tokens: 5, cost_usd: 0.012 },
    transcript: [{ role: "assistant", content: "<b>hello</b>" }],
  };
  fs.writeFileSync(path.join(data, "logs", `${month}.jsonl`), `${JSON.stringify(entry)}\n`);

  // Not a git repository: hook status must degrade, not fail.
  const file = path.join(dir, "status.json");
  runR(statusCode(file, dir), { COUNSELOR_DATA_DIR: data, ANTHROPIC_API_KEY: "", COUNSELOR_TTS: "deepgram" });
  const status = JSON.parse(fs.readFileSync(file, "utf8"));
  assert.equal(status.error, undefined);
  assert.equal(status.version, installed);
  assert.equal(status.tts, "deepgram");
  assert.equal(status.git, false);
  assert.equal(status.keys.anthropic, false);
  assert.equal(status.sessions.length, 1);
  assert.equal(status.sessions[0].status, "approved");
  assert.equal(status.totals.count, 1);
  assert.equal(status.last.transcript[0].content, "<b>hello</b>");

  // No project and no logs.
  const empty = path.join(dir, "empty");
  fs.mkdirSync(empty);
  runR(statusCode(file, undefined), { COUNSELOR_DATA_DIR: empty });
  const bare = JSON.parse(fs.readFileSync(file, "utf8"));
  assert.equal(bare.error, undefined);
  assert.deepEqual(bare.sessions, []);
  assert.equal(bare.last, null);
  fs.rmSync(dir, { recursive: true });
});
