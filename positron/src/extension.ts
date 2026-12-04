// Counselor for Positron: command palette entries and a dashboard for the
// counselor R package. The package does the reviewing; this extension only
// asks the R session to run it and shows what it logged.
import * as vscode from "vscode";
import { tryAcquirePositronApi } from "@posit-dev/positron";
import { DashboardProvider, VIEW_ID } from "./dashboard.ts";
import {
  compareVersions,
  installHookCode,
  installPackageCode,
  MIN_PACKAGE_VERSION,
  probeCode,
  removeHookCode,
  reviewCode,
  setupCode,
  startSessionCode,
  testVoiceCode,
} from "./rcode.ts";
import { RSession } from "./session.ts";

const NEEDS_POSITRON = "Counselor needs Positron: it runs its reviews in a Positron R session.";

/** The folder a dashboard refresh describes: no prompts. */
function currentProject(): string | undefined {
  const folders = vscode.workspace.workspaceFolders ?? [];
  const active = vscode.window.activeTextEditor?.document.uri;
  const fromEditor = active ? vscode.workspace.getWorkspaceFolder(active) : undefined;
  return (fromEditor ?? folders[0])?.uri.fsPath;
}

/** The folder a command acts on: asks when a multi-root workspace is ambiguous. */
async function chooseProject(): Promise<string | undefined> {
  const folders = vscode.workspace.workspaceFolders ?? [];
  if (folders.length === 0) {
    void vscode.window.showWarningMessage("Open the folder of the git repository you want to review first.");
    return undefined;
  }
  if (folders.length === 1) {
    return folders[0].uri.fsPath;
  }
  const active = vscode.window.activeTextEditor?.document.uri;
  const fromEditor = active ? vscode.workspace.getWorkspaceFolder(active) : undefined;
  const picked = fromEditor ?? (await vscode.window.showWorkspaceFolderPick({ placeHolder: "Which project?" }));
  return picked?.uri.fsPath;
}

export function activate(context: vscode.ExtensionContext): void {
  const api = tryAcquirePositronApi();
  const session = api ? new RSession(api) : undefined;
  const dashboard = new DashboardProvider(session, currentProject);
  // Only one conversation at a time: the R console can hold only one.
  let running = false;

  context.subscriptions.push(
    vscode.window.registerWebviewViewProvider(VIEW_ID, dashboard, {
      webviewOptions: { retainContextWhenHidden: false },
    }),
  );

  /** Check the R package is installed and recent enough, offering to fix it. */
  async function packageReady(r: RSession): Promise<"ready" | "install" | "stop"> {
    if ((await r.availability()) === "busy") {
      void vscode.window.showWarningMessage("The R session is busy. Try again when it has finished.");
      return "stop";
    }
    const version = (await r.query(probeCode, 60_000)).trim();
    const outdated = version !== "" && compareVersions(version, MIN_PACKAGE_VERSION) < 0;
    if (version !== "" && !outdated) {
      return "ready";
    }
    const action = outdated ? "Update" : "Install";
    const text = outdated
      ? `Counselor needs version ${MIN_PACKAGE_VERSION} or later of the counselor R package (${version} is installed).`
      : "The counselor R package is not installed in this R session's library.";
    return (await vscode.window.showWarningMessage(text, action)) === action ? "install" : "stop";
  }

  interface RunOptions {
    /** Skip the package check, for the command that installs the package. */
    skipPackageCheck?: boolean;
    /** Show the dashboard when the command finishes. */
    reveal?: boolean;
  }

  /** Run a command in the R console and refresh the dashboard afterwards. */
  async function runInConsole(code: () => Promise<string | undefined>, options: RunOptions = {}): Promise<void> {
    if (!session) {
      void vscode.window.showErrorMessage(NEEDS_POSITRON);
      return;
    }
    if (running) {
      void vscode.window.showInformationMessage(
        "Counselor is already running in the R console. Finish that conversation first.",
      );
      return;
    }
    running = true;
    let ran = false;
    let install = false;
    try {
      if (!options.skipPackageCheck) {
        const ready = await packageReady(session);
        install = ready === "install";
        if (ready !== "ready") {
          return;
        }
      }
      const text = await code();
      if (text === undefined) {
        return;
      }
      dashboard.show({ kind: "busy" });
      ran = true;
      await session.runVisible(text);
    } catch (error) {
      // R has already printed its own error in the console.
      const detail = error instanceof Error && error.message ? `: ${error.message}` : ".";
      void vscode.window.showWarningMessage(`Counselor did not finish${detail} See the R console for details.`);
    } finally {
      running = false;
      const reveal =
        ran && options.reveal && vscode.workspace.getConfiguration("counselor").get("showDashboardAfterReview", true);
      if (reveal) {
        await vscode.commands.executeCommand(`${VIEW_ID}.focus`);
      }
      await dashboard.refresh();
      if (install) {
        void vscode.commands.executeCommand("counselor.installPackage");
      }
    }
  }

  async function review(voice: boolean): Promise<void> {
    await runInConsole(
      async () => {
        const project = await chooseProject();
        return project === undefined ? undefined : reviewCode(project, voice);
      },
      { reveal: true },
    );
  }

  const commands: Record<string, () => Promise<void>> = {
    "counselor.reviewStaged": () => review(true),
    "counselor.reviewStagedTyped": () => review(false),
    "counselor.startSession": () => runInConsole(async () => startSessionCode()),
    "counselor.testVoice": () => runInConsole(async () => testVoiceCode()),
    "counselor.setup": () => runInConsole(async () => setupCode()),
    "counselor.installHook": () =>
      runInConsole(async () => {
        const project = await chooseProject();
        return project === undefined ? undefined : installHookCode(project, false);
      }),
    "counselor.removeHook": () =>
      runInConsole(async () => {
        const project = await chooseProject();
        if (project === undefined) {
          return undefined;
        }
        const answer = await vscode.window.showWarningMessage(
          "Remove the counselor git hook from this project? Commits here will no longer be reviewed.",
          { modal: true },
          "Remove Hook",
        );
        return answer === "Remove Hook" ? removeHookCode(project) : undefined;
      }),
    "counselor.installPackage": () =>
      runInConsole(
        async () => {
          const source = vscode.workspace
            .getConfiguration("counselor")
            .get("packageSource", "dalyanalytics/counselor")
            .trim();
          if (source === "") {
            void vscode.window.showWarningMessage("The counselor.packageSource setting is empty.");
            return undefined;
          }
          const answer = await vscode.window.showInformationMessage(
            `Install the counselor R package from "${source}"?`,
            { modal: true, detail: "This runs pak::pak() in the R console, installing pak first if it is missing." },
            "Install",
          );
          return answer === "Install" ? installPackageCode(source) : undefined;
        },
        { skipPackageCheck: true },
      ),
    "counselor.showDashboard": async () => {
      await vscode.commands.executeCommand(`${VIEW_ID}.focus`);
    },
    "counselor.refresh": () => dashboard.refresh(),
  };

  for (const [id, handler] of Object.entries(commands)) {
    context.subscriptions.push(vscode.commands.registerCommand(id, handler));
  }
}

export function deactivate(): void {}
