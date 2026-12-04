# Counselor for Positron

Voice-powered code review for agentic development, without leaving Positron.

This extension puts the [counselor](https://github.com/dalyanalytics/counselor) R package in the command palette and adds a Counselor panel that shows how your reviews went. The R package stays the engine: it runs the voice conversation, decides whether a commit was approved, masks secrets, and keeps the logs. The extension asks your R session to run it and shows you the results.

## What you get

Open the command palette (`Cmd/Ctrl+Shift+P`) and type "Counselor":

| Command | What it does |
|---|---|
| Counselor: Review Staged Changes by Voice | Starts a voice review of what you have staged in the open project |
| Counselor: Review Staged Changes by Typing | The same review, typed in the R console (no microphone needed) |
| Counselor: Start a Voice Session | An open voice conversation with no git context |
| Counselor: Test Microphone and Speakers | Says a line, then listens and repeats what it heard |
| Counselor: Set Up API Keys | Runs the package's setup wizard |
| Counselor: Install Git Hook in This Project | Makes every `git commit` in the project start a review |
| Counselor: Remove Git Hook from This Project | Takes the hook out again |
| Counselor: Install or Update the R Package | Installs the counselor R package with pak |
| Counselor: Show Dashboard | Opens the Counselor panel |
| Counselor: Refresh Dashboard | Re-reads the status from R |

The **Counselor panel** sits in the bottom panel next to the Console and shows:

- **Status**: the package version, whether your API keys are set, and whether the git hook is installed in the open project
- **Last review**: the outcome, the files reviewed, the concerns flagged, the cost, and the transcript (with secrets masked by the package)
- **Recent sessions**: the last three months of reviews with their outcomes and Claude cost

## Requirements

- [Positron](https://positron.posit.co/) 2025.06 or later. The extension does nothing in VS Code, because it needs Positron's R sessions.
- The counselor R package, version 0.2.0 or later. If it is missing, the extension offers to install it.
- Everything the package needs: API keys, a microphone and speakers, and PortAudio. See the [package README](https://github.com/dalyanalytics/counselor#readme).

## Good to know

- **The console is busy during a review.** A review is a conversation in your R console, so the console is occupied until you approve, reject or say goodbye. That is by design: you wouldn't want your counselor multitasking on you either. The panel says "R is busy" in the meantime and updates when the conversation ends.
- **A review from the palette does not commit.** It tells you the outcome and leaves your changes staged. Only the git hook gates real commits.
- **Reviews run in R.** If a Python console is in front, the extension uses your R console, starting one if needed.
- **Nothing leaves your machine through the extension.** It makes no network requests. What the R package sends to Anthropic, Deepgram and Cartesia is described in the package's [privacy notes](https://github.com/dalyanalytics/counselor#-privacy--security).

## Settings

| Setting | Default | Purpose |
|---|---|---|
| `counselor.packageSource` | `dalyanalytics/counselor` | Where the R package is installed from, as a pak package reference. Use `counselor` once the package is on CRAN. Can only be set in user settings, not by a workspace. |
| `counselor.showDashboardAfterReview` | `true` | Show the Counselor panel when a review started from the palette finishes |

## Development

```bash
cd positron
npm install
npm run build        # bundle to dist/extension.js
npm run watch        # rebuild on change
npm run check-types  # TypeScript, no output
npm test             # unit tests; some run generated code in R if Rscript is available
```

To try it, open the `positron/` folder in Positron and press `F5` ("Run Extension"). A second Positron window opens with the extension loaded.

How it is put together:

- [`src/extension.ts`](src/extension.ts): registers the commands
- [`src/session.ts`](src/session.ts): the only file that talks to the Positron API (`positron.runtime.executeCode`)
- [`src/rcode.ts`](src/rcode.ts): builds the R code that gets run; paths and settings are always quoted as R strings
- [`src/dashboard.ts`](src/dashboard.ts) and [`src/view.ts`](src/view.ts): the panel

## Publishing to Open VSX

Positron installs extensions from [Open VSX](https://open-vsx.org/), not the Visual Studio Marketplace.

The first version has to be published by hand with an access token. After that, GitHub can publish with no stored token at all.

One-time setup:

1. Create an account at [open-vsx.org](https://open-vsx.org/) by signing in with GitHub, then sign the Eclipse publisher agreement from your profile page.
2. Create an access token under **Settings > Access Tokens**. Treat it like a password.
3. Claim the namespace that matches `publisher` in `package.json` (the case has to match exactly):
   ```bash
   npx ovsx create-namespace dalyanalytics -p <token>
   ```

The first release, by hand:

1. Check and package:
   ```bash
   npm ci
   npm run check-types && npm test
   npm run package          # writes counselor-<version>.vsix
   ```
2. Try the package in Positron before it goes out: **Extensions > ... > Install from VSIX**.
3. Publish that exact file:
   ```bash
   npx ovsx publish counselor-<version>.vsix -p <token>
   ```

Then switch to [trusted publishing](https://github.com/eclipse-openvsx/openvsx/wiki/Trusted-Publishing), which only works once the extension exists on Open VSX:

1. On Open VSX, go to **Settings > Trusted Publishers**, pick the `dalyanalytics` namespace and choose GitHub Actions.
2. Fill in:
   - Organization or user name: `dalyanalytics`
   - Repository name: `counselor`
   - Workflow filename: `positron-extension.yaml`
   - Environment name: `open-vsx`
3. On GitHub, create an environment named `open-vsx` under **Settings > Environments**. Add yourself as a required reviewer if you want to approve each publish.
4. Delete the access token from step 2 above. Do not add an `OVSX_PAT` secret: a token always wins over trusted publishing.

Every release after that:

1. Bump `version` in `package.json` and add an entry to `CHANGELOG.md`.
2. Merge, then push a tag named `positron-v<version>`:
   ```bash
   git tag positron-v0.1.1 && git push origin positron-v0.1.1
   ```

The [`positron-extension` workflow](../.github/workflows/positron-extension.yaml) builds, tests, packages and publishes that version, signing in to Open VSX with a short-lived token that GitHub issues for that one run.

A published version cannot be replaced, only followed by a higher one.

## License

MIT
