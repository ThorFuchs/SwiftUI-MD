# Self-hosted Mac Studio runner for the macOS qualification leg

Owner decision 2026-12-09: the macOS leg of `core.yml` (`core (xcode-27)`)
runs on the owner's Mac Studio as a self-hosted GitHub Actions runner instead
of a billed hosted macOS runner. The Ubuntu leg stays on GitHub-hosted
`ubuntu-24.04`, which is free for public repositories.

The repository is public. A self-hosted runner executes whatever code a
workflow run checks out, so the security model below is part of the change,
not an option.

## Security model

Layered, so that no single setting is the only barrier.

1. **Workflow guard (in the repository).** The job matrix is computed per
   event. A `pull_request` whose head repository is not
   `ThorFuchs/SwiftUI-MD` (a fork) gets the Ubuntu leg only; the macOS leg is
   never scheduled for it. Same-repository pull requests need write access to
   push a branch, `push` runs only on `main`, and `workflow_dispatch` needs
   write access. There is no `pull_request_target`, no `workflow_run` and no
   repository secret used by the workflow.
2. **Least privilege token.** `permissions: contents: read` at workflow level;
   checkout uses `persist-credentials: false`, so no token stays in the
   checked-out `.git/config`.
3. **Unique runner label.** The job requires
   `[self-hosted, macOS, ARM64, swiftuimd-xcode-27]`. Only a runner registered
   with the label `swiftuimd-xcode-27` matches; no other workflow or
   repository is meant to target it.
4. **Repository settings (owner, GitHub UI).** See the checklist below; they
   stop fork workflows from running at all without approval and keep the
   token read-only.
5. **Isolated macOS account.** The runner runs as a dedicated, non-admin
   macOS user that holds no personal data, keychain items, SSH keys, cloud
   logins or signing identities. A job can only reach what that account can.
6. **Clean workspace per job.** `actions/checkout` cleans the work tree
   (`git clean -ffdx`, `.build` included) and every step writes evidence,
   symbol graphs and derived data below `$RUNNER_TEMP`, which the runner
   empties for each job. Shared state is limited to SwiftPM and Xcode caches
   in the runner account's home.

## Repository settings checklist (owner)

Settings → Actions → General:

- [ ] Fork pull request workflows from outside collaborators:
      **Require approval for all external contributors**.
- [ ] Workflow permissions: **Read repository contents and packages
      permissions**; leave "Allow GitHub Actions to create and approve pull
      requests" **off**.
- [ ] Actions permissions: allow actions created by GitHub (the workflow uses
      only `actions/checkout` and `actions/upload-artifact`).

Settings → Actions → Runners:

- [ ] Exactly one self-hosted runner, labelled `swiftuimd-xcode-27`, status
      Idle/Active.

Settings → Branches (recommended once the leg is green): require the checks
`core (ubuntu-24.04)` and `core (xcode-27)` on `main`. The check names are
unchanged by this move.

## Mac Studio setup (owner, once)

1. **Dedicated user.** System Settings → Users & Groups → add a *Standard*
   user, e.g. `ghrunner`. Do not sign it into an Apple Account. Keep
   FileVault and the firewall on.
2. **Xcode 27.2** at exactly `/Applications/Xcode_27.2.app` (the workflow
   verifies `Xcode 27.2` there). As an admin, once:
   ```sh
   sudo xcodebuild -license accept
   sudo /Applications/Xcode_27.2.app/Contents/Developer/usr/bin/xcodebuild -runFirstLaunch
   xcodebuild -downloadPlatform iOS   # iOS Simulator SDK for the deployment-floor step
   ```
   `python3` comes with the Xcode command line tools; nothing else is needed.
3. **Register the runner** as `ghrunner` (log in to that account):
   GitHub → repository Settings → Actions → Runners → **New self-hosted
   runner** → macOS / ARM64. Run the shown download commands in
   `~/actions-runner`, then configure with the one-time token shown on that
   page (never commit or paste it elsewhere):
   ```sh
   ./config.sh --url https://github.com/ThorFuchs/SwiftUI-MD \
     --token <TOKEN-FROM-THE-PAGE> \
     --name mac-studio --labels swiftuimd-xcode-27 \
     --work _work --unattended
   ```
4. **Run as a service** for that user:
   ```sh
   ./svc.sh install && ./svc.sh start && ./svc.sh status
   ```
   The service is a LaunchAgent of `ghrunner`; the account must stay logged
   in (fast user switching is fine). Prevent sleep while plugged in, e.g.
   System Settings → Energy → "Prevent automatic sleeping".
5. **Verify.** The runner shows Idle in Settings → Actions → Runners. A push
   to the pull request branch then schedules `core (xcode-27)` on it.

## Operation

- **Updates.** The runner updates itself; Xcode updates are deliberate: the
  workflow pins `Xcode_27.2.app`, so a new Xcode is installed side by side and
  adopted by a reviewed workflow change.
- **Emergency stop.** `./svc.sh stop` (pauses the leg; jobs queue), or
  remove it completely with `./svc.sh uninstall && ./config.sh remove --token
  <REMOVAL-TOKEN>` and delete it in Settings → Actions → Runners.
- **Caches.** If a stale SwiftPM or Xcode cache is suspected, as `ghrunner`:
  `rm -rf ~/Library/Caches/org.swift.swiftpm ~/Library/Developer/Xcode/DerivedData`.

## Limitations

- The runner is one machine: macOS legs run one at a time and queue while the
  Mac Studio is asleep or offline.
- Fork pull requests get no macOS qualification in CI. A maintainer
  reproduces such a change on a same-repository branch before merge.
- This document records configuration, not acceptance: the first green
  `core (xcode-27)` run on the Mac Studio is the evidence that the leg works.
