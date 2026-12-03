// Loads the built bundle with stand-ins for the editor and for Positron, and
// drives the commands the way the command palette and the panel would.
import assert from "node:assert/strict";
import * as fs from "node:fs";
import { createRequire } from "node:module";
import * as path from "node:path";
import { beforeEach, test } from "node:test";

const require = createRequire(import.meta.url);
const Module = require("node:module");
const root = path.resolve(import.meta.dirname, "..");
const manifest = JSON.parse(fs.readFileSync(path.join(root, "package.json"), "utf8"));

interface Execution {
  code: string;
  mode: string;
  focus: boolean;
  sessionId: string | undefined;
}

const world = {
  handlers: new Map<string, (...args: unknown[]) => unknown>(),
  executed: [] as string[],
  provider: undefined as { resolveWebviewView(view: unknown): void } | undefined,
  messages: [] as string[],
  answers: [] as (string | undefined)[],
  executions: [] as Execution[],
  version: "0.2.0",
  state: "idle",
  hold: undefined as Promise<void> | undefined,
};

function answer(text: string): Promise<string | undefined> {
  world.messages.push(text);
  return Promise.resolve(world.answers.shift());
}

const vscode = {
  commands: {
    registerCommand(id: string, handler: (...args: unknown[]) => unknown) {
      world.handlers.set(id, handler);
      return { dispose() {} };
    },
    async executeCommand(id: string) {
      world.executed.push(id);
      return world.handlers.get(id)?.();
    },
  },
  window: {
    activeTextEditor: undefined,
    registerWebviewViewProvider(_id: string, provider: { resolveWebviewView(view: unknown): void }) {
      world.provider = provider;
      return { dispose() {} };
    },
    showInformationMessage: (text: string) => answer(text),
    showWarningMessage: (text: string) => answer(text),
    showErrorMessage: (text: string) => answer(text),
    showWorkspaceFolderPick: async () => undefined,
  },
  workspace: {
    workspaceFolders: [{ uri: { fsPath: "/work/demo project" } }],
    getWorkspaceFolder: () => undefined,
    getConfiguration: () => ({ get: (_key: string, fallback: unknown) => fallback }),
  },
};

const session = {
  metadata: { sessionId: "r-1", sessionMode: "console" },
  runtimeMetadata: { languageId: "r" },
  getRuntimeState: () => world.state,
};

const positron = {
  LanguageRuntimeSessionMode: { Console: "console" },
  RuntimeState: { Idle: "idle", Ready: "ready", Busy: "busy" },
  RuntimeCodeExecutionMode: { Interactive: "interactive", Silent: "silent" },
  runtime: {
    getForegroundSession: async () => session,
    getActiveSessions: async () => [session],
    async executeCode(
      _language: string,
      code: string,
      focus: boolean,
      _allowIncomplete: boolean,
      mode: string,
      _errorBehavior: unknown,
      _observer: unknown,
      sessionId: string | undefined,
    ) {
      world.executions.push({ code, mode, focus, sessionId });
      if (mode === "silent") {
        // Play the part of R: write what the code would have written.
        const file = JSON.parse(/"[^"\n]*\.json"/.exec(code)![0]) as string;
        const isProbe = !code.includes("write_json");
        const status = { version: world.version, tts: "deepgram", keys: { anthropic: true, deepgram: true, all_configured: true }, git: true, hook: { installed: true, counselor: true }, sessions: [], totals: { count: 0 }, last: null };
        fs.writeFileSync(file, isProbe ? world.version : JSON.stringify(status));
      } else if (world.hold) {
        await world.hold;
      }
      return {};
    },
  },
};

// The bundle requires "vscode"; the Positron API arrives through a global.
const load = Module._load;
Module._load = function (request: string, ...rest: unknown[]) {
  return request === "vscode" ? vscode : load.call(this, request, ...rest);
};
(globalThis as Record<string, unknown>).acquirePositronApi = () => positron;
const extension = require(path.join(root, "dist", "extension.js"));
extension.activate({ subscriptions: [] });

const run = (id: string) => world.handlers.get(id)!();
const visible = () => world.executions.filter((e) => e.mode === "interactive");

beforeEach(() => {
  world.executed = [];
  world.messages = [];
  world.answers = [];
  world.executions = [];
  world.version = "0.2.0";
  world.state = "idle";
  world.hold = undefined;
});

test("every command in the manifest is registered, and nothing else", () => {
  const declared = manifest.contributes.commands.map((c: { command: string }) => c.command).sort();
  assert.deepEqual([...world.handlers.keys()].sort(), declared);
});

test("a voice review checks the package, then runs in the R console", async () => {
  await run("counselor.reviewStaged");
  assert.equal(world.executions[0].mode, "silent");
  assert.equal(world.executions[0].focus, false);
  assert.deepEqual(visible(), [
    { code: 'invisible(counselor::review_commit(path = "/work/demo project"))', mode: "interactive", focus: true, sessionId: "r-1" },
  ]);
  assert.ok(world.executed.includes("counselor.dashboard.focus"));
});

test("a typed review passes voice = FALSE", async () => {
  await run("counselor.reviewStagedTyped");
  assert.equal(visible()[0].code, 'invisible(counselor::review_commit(path = "/work/demo project", voice = FALSE))');
});

test("a missing package offers to install it, and installs only after two confirmations", async () => {
  world.version = "";
  world.answers = ["Install", "Install"];
  await run("counselor.reviewStaged");
  await new Promise((resolve) => setTimeout(resolve, 20));
  assert.match(world.messages[0], /not installed/);
  assert.match(world.messages[1], /dalyanalytics\/counselor/);
  assert.equal(visible().length, 1);
  assert.match(visible()[0].code, /pak::pak\("dalyanalytics\/counselor"\)$/);
});

test("declining the install runs nothing in the console", async () => {
  world.version = "";
  await run("counselor.reviewStaged");
  await new Promise((resolve) => setTimeout(resolve, 20));
  assert.equal(visible().length, 0);
});

test("an old package is reported with both versions", async () => {
  world.version = "0.1.0";
  await run("counselor.startSession");
  assert.match(world.messages[0], /0\.2\.0 or later.*0\.1\.0 is installed/);
  assert.equal(visible().length, 0);
});

test("a busy R session is left alone", async () => {
  world.state = "busy";
  await run("counselor.reviewStaged");
  assert.equal(world.executions.length, 0);
  assert.match(world.messages[0], /busy/);
});

test("a second command is refused while one is running", async () => {
  let release = () => {};
  world.hold = new Promise<void>((resolve) => (release = resolve));
  const first = run("counselor.startSession");
  await new Promise((resolve) => setTimeout(resolve, 20));
  await run("counselor.testVoice");
  assert.match(world.messages[0], /already running/);
  release();
  await first;
  assert.equal(visible().length, 1);
});

test("removing the hook needs confirmation", async () => {
  await run("counselor.removeHook");
  assert.equal(visible().length, 0);
  world.answers = ["Remove Hook"];
  await run("counselor.removeHook");
  assert.equal(visible()[0].code, 'counselor::remove_hooks("/work/demo project")');
});

test("the panel renders the status and only runs allowed commands", async () => {
  let onMessage: (message: unknown) => void = () => {};
  const view = {
    visible: true,
    webview: {
      options: {},
      html: "",
      onDidReceiveMessage(listener: (message: unknown) => void) {
        onMessage = listener;
      },
    },
    onDidChangeVisibility() {},
    onDidDispose() {},
  };
  world.provider!.resolveWebviewView(view);
  await new Promise((resolve) => setTimeout(resolve, 50));
  assert.match(view.webview.html, /counselor 0\.2\.0/);
  assert.match(view.webview.html, /Git hook installed/);
  assert.match(view.webview.html, /\/work\/demo project/);

  onMessage({ command: "workbench.action.terminal.new" });
  onMessage({ command: "counselor.removeHook" });
  onMessage({ command: 42 });
  assert.deepEqual(world.executed, []);
  onMessage({ command: "counselor.refresh" });
  assert.deepEqual(world.executed, ["counselor.refresh"]);
});
