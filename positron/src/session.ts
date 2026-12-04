// Talks to the R session through the Positron API.
import { randomBytes } from "node:crypto";
import * as fs from "node:fs/promises";
import * as os from "node:os";
import * as path from "node:path";
import type { BaseLanguageRuntimeSession, PositronApi } from "@posit-dev/positron";

export type Availability = "none" | "busy" | "idle";

export class QueryTimeoutError extends Error {
  constructor() {
    super("The R session did not answer in time.");
    this.name = "QueryTimeoutError";
  }
}

export class RSession {
  private readonly api: PositronApi;

  constructor(api: PositronApi) {
    this.api = api;
  }

  /** The R console to use: the foreground one if it is R, else any other. */
  private async find(): Promise<BaseLanguageRuntimeSession | undefined> {
    const isRConsole = (s: BaseLanguageRuntimeSession | undefined): s is BaseLanguageRuntimeSession =>
      s !== undefined &&
      s.runtimeMetadata.languageId === "r" &&
      s.metadata.sessionMode === this.api.LanguageRuntimeSessionMode.Console;

    const foreground = await this.api.runtime.getForegroundSession();
    if (isRConsole(foreground)) {
      return foreground;
    }
    const sessions = await this.api.runtime.getActiveSessions();
    return sessions.find(isRConsole);
  }

  async availability(): Promise<Availability> {
    const session = await this.find();
    if (!session) {
      return "none";
    }
    // Older Positron builds do not report the state; assume it can take work.
    const state = session.getRuntimeState?.();
    const { Idle, Ready } = this.api.RuntimeState;
    return state === undefined || state === Idle || state === Ready ? "idle" : "busy";
  }

  /**
   * Run code in the R console as if the user had typed it, and wait for it
   * to finish. Starts an R session if there is none.
   */
  async runVisible(code: string): Promise<void> {
    const session = await this.find();
    await this.api.runtime.executeCode(
      "r",
      code,
      true,
      false,
      this.api.RuntimeCodeExecutionMode.Interactive,
      undefined,
      undefined,
      session?.metadata.sessionId,
    );
  }

  /**
   * Run code silently and return what it wrote to a private temporary file.
   * `build` receives the file path and returns the R code that writes to it.
   * Reading a file is more reliable than parsing printed console output.
   */
  async query(build: (file: string) => string, timeoutMs = 20_000): Promise<string> {
    const dir = await fs.mkdtemp(path.join(os.tmpdir(), "counselor-"));
    const file = path.join(dir, `${randomBytes(8).toString("hex")}.json`);
    let timer: NodeJS.Timeout | undefined;
    try {
      const session = await this.find();
      const run = this.api.runtime.executeCode(
        "r",
        build(file),
        false,
        false,
        this.api.RuntimeCodeExecutionMode.Silent,
        undefined,
        undefined,
        session?.metadata.sessionId,
        undefined,
        undefined,
        undefined,
        true,
      );
      const timeout = new Promise<never>((_, reject) => {
        timer = setTimeout(() => reject(new QueryTimeoutError()), timeoutMs);
      });
      await Promise.race([run, timeout]);
      return await fs.readFile(file, "utf8");
    } finally {
      clearTimeout(timer);
      await fs.rm(dir, { recursive: true, force: true });
    }
  }
}
