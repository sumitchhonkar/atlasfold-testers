# Running the iOS testers on your own Mac

The template's iOS jobs were written for GitHub's throwaway `macos-15` VMs. Here they run on a
self-hosted runner instead (`runs-on: [self-hosted, macOS, ARM64]`), and the workflow was trimmed so a run
never changes the Mac itself.

## What a run no longer does

- No `sudo` anywhere on the iOS path.
- No `/etc/hosts` edits, no `pfctl` rules, no DNS cache flush (those are system-wide and were never undone).
- No `xcode-select` switch: the Xcode the runner user has selected is used.
- No `brew`, `pip` or `npm -g` installs: the tools are checked and the run stops with a clear message if one is missing.

## One-time setup on the Mac (by hand)

```bash
brew install cameroncooke/axe/axe
npm install -g @anthropic-ai/claude-code
python3 -m pip install --user pillow
xcodebuild -version        # Xcode and an iOS Simulator runtime must be installed
```

The runner service starts with a minimal PATH. Put `/opt/homebrew/bin` and the npm global bin folder in the
runner's `.env` file (in the runner folder) as `PATH=...`, or the "Tools present" step will not find them.

## Use a dedicated macOS user

Run the runner as its own macOS user, not your daily account. The agent step reads text the app wrote, and the
Simulator step sets a Simulator preference (`defaults write com.apple.iphonesimulator`). A separate user keeps
both away from your files, keys and Simulator settings. Do not give that user `sudo`.

## Analytics

The runner does not block hosts, so the test build must not carry analytics keys. For Atlasfold that means no
`EXPO_PUBLIC_POSTHOG_KEY`, no `EXPO_PUBLIC_SENTRY_DSN` and no `EXPO_PUBLIC_BACKEND=real` in the build: a build made
from the checkout alone uses the in-memory fake backend and sends nothing. Leave `block_hosts` empty.
`scripts/ios/run_agent.sh` stops the run when any host in `block_hosts` is reachable.

## Never use this runner on a public repo

Anyone who can open a pull request on a public repo could run code on your Mac. Keep the testers repo private.
