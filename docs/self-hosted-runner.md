# iOS CI on Dan's MacBook (self-hosted runner)

The iOS build/test job (`ios.yml`) and the walkthrough video (`walkthrough.yml`) run on Dan's
MacBook Pro, registered with this repo as a self-hosted GitHub Actions runner. They ask for
`runs-on: [self-hosted, macOS, ARM64]`; the runner gets those three labels by itself.
The TestFlight upload (`testflight.yml`, main only) runs there too since PR 36; it writes the
App Store Connect key under `RUNNER_TEMP` and deletes it at the end.

The jobs assume only Xcode. `.github/actions/mac-tools` points `DEVELOPER_DIR` at
`/Applications/Xcode*.app` when `xcode-select` doesn't, downloads a pinned xcodegen (and, for
the walkthrough, ffmpeg from the `imageio-ffmpeg` wheel) into the runner's tool cache, and
`actions/setup-node` provides Node. `.github/scripts/ci-simulator.sh` uses its own simulator,
"CI iPhone" on the newest iOS runtime, so CI never restyles a simulator used by hand; the script
also records which iPhone model that is. `ios.yml` then takes the same screenshots on a closed
"CI iPhone Duo" and uploads them as the `screenshots-duo` artifact, not to `docs/screenshots`;
it skips that run when the Mac has no Duo simulator. Each
job starts its server on a free port, so it can't clash with anything else on the Mac.

## Public repo: who can run code on the MacBook

The repo is public, so anyone can fork it and open a pull request. A self-hosted runner must
never run that code.

- `ios.yml`, `walkthrough.yml` and `testflight.yml` run on `push` and `workflow_dispatch`
  only. Both triggers need write access to this repo. Never add `pull_request` or
  `pull_request_target` to a job that runs on the MacBook.
- A fork's pull request can still edit a workflow to target the MacBook, and GitHub runs the
  pull request's version of the file. The guard is the repo setting
  **Settings > Actions > General > Approval for running fork pull request workflows from
  contributors > Require approval for all external contributors**. With it, nothing from a
  fork runs until Dan approves it, so never approve a fork run that touches `.github/`.

## Install (on the MacBook, as dantran, no sudo)

1. Get a registration token (valid for one hour; don't paste it into chat). Either
   `gh api -X POST repos/dan2001tran/Ai-Macro-Tracker/actions/runners/registration-token --jq .token`
   with a `gh` signed in as an admin of the repo, or open the repo's
   **Settings > Actions > Runners > New self-hosted runner**, pick macOS and ARM64, and copy the
   value after `--token` in the Configure step.
2. Download and unpack the runner (the same page shows the current version and its SHA-256):

   ```sh
   mkdir -p ~/actions-runner && cd ~/actions-runner
   V=2.339.0
   curl -fsSLo runner.tar.gz "https://github.com/actions/runner/releases/download/v$V/actions-runner-osx-arm64-$V.tar.gz"
   shasum -a 256 runner.tar.gz   # compare with the page
   tar xzf runner.tar.gz && rm runner.tar.gz
   ```

3. Register it with this repo:

   ```sh
   ./config.sh --unattended --replace \
     --url https://github.com/dan2001tran/Ai-Macro-Tracker \
     --token "$TOKEN" --name dans-macbook-pro --work _work
   ```

4. Run it in the background as a launchd agent for dantran. It starts again at each login and
   needs the user logged in, which the simulators need anyway:

   ```sh
   ./svc.sh install
   ./svc.sh start
   ./svc.sh status
   ```

The runner shows as Idle under Settings > Actions > Runners. Logs are in
`~/Library/Logs/actions.runner.*`. Builds use `~/actions-runner/_work`.

## Remove or fall back

- Fall back to GitHub's Macs: set `runs-on: macos-latest` again in the three workflows. The
  `mac-tools` action works there too.
- Remove the runner: `./svc.sh stop && ./svc.sh uninstall`, then
  `./config.sh remove --token <removal token>` (Settings > Actions > Runners > the runner >
  Remove shows one).
