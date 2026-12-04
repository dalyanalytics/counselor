// The Counselor view in the bottom panel.
import { randomBytes } from "node:crypto";
import * as vscode from "vscode";
import { compareVersions, MIN_PACKAGE_VERSION, probeCode, statusCode } from "./rcode.ts";
import { QueryTimeoutError, type RSession } from "./session.ts";
import { DASHBOARD_COMMANDS, renderPage, type DashboardState, type StatusData } from "./view.ts";

export const VIEW_ID = "counselor.dashboard";

export class DashboardProvider implements vscode.WebviewViewProvider {
  private view: vscode.WebviewView | undefined;
  private generation = 0;
  private readonly session: RSession | undefined;
  private readonly projectPath: () => string | undefined;

  constructor(session: RSession | undefined, projectPath: () => string | undefined) {
    this.session = session;
    this.projectPath = projectPath;
  }

  resolveWebviewView(view: vscode.WebviewView): void {
    this.view = view;
    view.webview.options = { enableScripts: true, localResourceRoots: [] };
    view.webview.onDidReceiveMessage((message: { command?: unknown }) => {
      const command = message?.command;
      if (typeof command === "string" && (DASHBOARD_COMMANDS as readonly string[]).includes(command)) {
        void vscode.commands.executeCommand(command);
      }
    });
    view.onDidChangeVisibility(() => {
      if (view.visible) {
        void this.refresh();
      }
    });
    view.onDidDispose(() => {
      this.view = undefined;
    });
    void this.refresh();
  }

  /** Show a state without asking R, for example while a review is running. */
  show(state: DashboardState): void {
    this.generation++;
    this.render(state);
  }

  async refresh(): Promise<void> {
    if (!this.view?.visible) {
      return;
    }
    // If a newer refresh starts while this one waits on R, drop this result.
    const generation = ++this.generation;
    const state = await this.read();
    if (generation === this.generation) {
      this.render(state);
    }
  }

  private render(state: DashboardState): void {
    if (this.view) {
      this.view.webview.html = renderPage(state, randomBytes(16).toString("base64"));
    }
  }

  private async read(): Promise<DashboardState> {
    const session = this.session;
    if (!session) {
      return { kind: "no-positron" };
    }
    try {
      const availability = await session.availability();
      if (availability === "none") {
        return { kind: "no-session" };
      }
      if (availability === "busy") {
        return { kind: "busy" };
      }
      const version = (await session.query(probeCode)).trim();
      if (version === "") {
        return { kind: "not-installed" };
      }
      if (compareVersions(version, MIN_PACKAGE_VERSION) < 0) {
        return { kind: "outdated", version, required: MIN_PACKAGE_VERSION };
      }
      const project = this.projectPath();
      const data = JSON.parse(await session.query((file) => statusCode(file, project))) as StatusData;
      return { kind: "ready", data, project };
    } catch (error) {
      if (error instanceof QueryTimeoutError) {
        return { kind: "busy" };
      }
      return { kind: "error", message: error instanceof Error ? error.message : String(error) };
    }
  }
}
