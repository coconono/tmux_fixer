# Fix 1: macOS Local Network privacy blocks programs inside tmux

Source: <https://colosieve.com/posts/fixing-tmux-local-network-privacy-macos/>

## Symptom

Inside tmux, unsigned tools (go, node, python) cannot reach LAN hosts:
`no route to host` / `ECONNREFUSED`. Apple-signed tools (`/usr/bin/curl`,
`/usr/bin/nc`, `/usr/bin/ssh`) work fine, which makes the failure look like
a network problem.

## Root cause

Homebrew's tmux binary has no embedded `Info.plist`, so macOS cannot identify
it as an application or grant it Local Network permission. Children of tmux
inherit the block. Fix: embed an `Info.plist` (with
`NSLocalNetworkUsageDescription`) into the binary's `__TEXT,__info_plist`
section and ad-hoc sign it with a stable identifier (`com.github.tmux`).

## Fix applied (primary route): local tap + patched formula

- Tap: `<user>/tmux-fixer` (local, at `$(brew --repository)/Library/Taps/<user>/homebrew-tmux-fixer`)
- Formula: `tmux-localnet` (source of truth: `tap/Formula/tmux-localnet.rb`),
  a copy of homebrew-core's tmux.rb that:
  1. writes `Info.plist` into the build dir,
  2. adds `-Wl,-sectcreate,__TEXT,__info_plist,...` to LDFLAGS,
  3. after `make install`, runs `codesign --force -s - --identifier com.github.tmux`
     (needed: Homebrew's own ad-hoc re-sign left `Info.plist=not bound`),
  4. drops the bottle block so it always builds from source.
- Stock `tmux` was uninstalled; `tmux-localnet` provides the `tmux` binary.

Because Homebrew itself performs the build and signing, the fix survives
`brew upgrade`, `brew reinstall`, and `brew cleanup`. It does NOT
auto-follow new upstream tmux releases; see "Staying current" below.

## Manual steps (what install-tap.sh does)

```sh
brew tap-new <user>/tmux-fixer          # once
cp tap/Formula/tmux-localnet.rb \
   $(brew --repository)/Library/Taps/<user>/homebrew-tmux-fixer/Formula/
brew trust <user>/tmux-fixer
brew uses --installed tmux        # must print nothing (no dependents)
tmux kill-server                  # DROPS ALL SESSIONS
brew uninstall tmux
brew install --build-from-source <user>/tmux-fixer/tmux-localnet
fix1-local-network/verify.sh <lan-host> 22
```

Then start tmux from a real terminal and approve the macOS Local Network
prompt for tmux (or enable it in System Settings > Privacy & Security >
Local Network).

## Automated steps

```sh
cd <repo>
make fix1                                # runs tap/install-tap.sh (asks before dropping sessions)
make verify LAN_HOST=<lan-host>          # verify.sh + fix2 repro
```

## Verify (expected output)

```sh
fix1-local-network/verify.sh <lan-host> 22    # or: LAN_HOST=<lan-host> fix1-local-network/verify.sh
# PASS: __info_plist section present
# PASS: Info.plist entries=4
# PASS: signature valid
# PASS: host reachable (nc)                       <- control, Apple-signed
# PASS: connected to <lan-host>:22 from inside tmux   <- the real test
```

Manual checks:

```sh
otool -l $(which tmux) | grep __info_plist
codesign -dvvv $(which tmux) 2>&1 | grep -E 'Identifier|Info.plist'
# Identifier=com.github.tmux / Info.plist entries=4
```

## Staying current

The tap pins a version+sha256, so a new upstream tmux is not picked up
automatically:

```sh
make check   # warns if homebrew-core has a newer tmux (needs LAN_HOST for the verify part)
make bump    # rewrites url/sha256 in the tap formula and reinstalls
```

## Rollback

```sh
make rollback-fix1     # = brew uninstall tmux-localnet && brew install tmux
# optionally: brew untap <user>/tmux-fixer
```

Stock tmux installs from a bottle (no compiler needed), so rollback is fast.

## Fallback route (no tap)

`fix1-local-network/build-tmux-with-plist.sh [--dry-run]` rebuilds tmux from
the release tarball with the same LDFLAGS and overwrites the installed keg
binary (backup saved next to it as `tmux.bak.<timestamp>`). Use only if the
tap route is unavailable: it does NOT survive `brew upgrade tmux`.

## Caveats

- Requires Xcode Command Line Tools new enough for the running macOS
  (an outdated CLT blocked builds on macOS 27; current CLT works).
- `brew audit`/`brew cat` flip developer mode on; scripts run
  `brew developer off` afterwards.
- The local tap is not synced; run `tap/install-tap.sh` on other machines.
- The article's evidence is anecdotal (tmux 3.5a / macOS 26.0.1); verified
  working here on tmux 3.8a / macOS 27.
