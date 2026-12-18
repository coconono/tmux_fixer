# Spec Sheet: tmux_fixer dev space and fixes

Source prompt: `<repo>/prompts/00-initial.prompt.md`
Source readme: `<repo>/readme.md`

## 1. Goal

Build a dev space that fixes two macOS tmux annoyances. Keep documentation of the tools used and step-by-step instructions for both fixes.

## 2. Environment (observed)

| Item | Value |
|---|---|
| OS | macOS (Darwin), Apple Silicon (`/opt/homebrew`) |
| tmux | 3.8a at `/opt/homebrew/bin/tmux` (Homebrew) |
| Shell | `/bin/zsh`, oh-my-zsh (`plugins=(git tmux)`) |
| Terminal | kitty (`TERM=xterm-kitty`) |
| tmux config | `~/.tmux.conf` (exists, must not be clobbered) |
| Autostart | `~/.zshrc` lines 86-95 `exec`s tmux for any interactive shell, unless `TERM_PROGRAM=vscode` or already inside tmux |

## 3. Issue 1: macOS Local Network Privacy blocks tmux children

### Symptom
Programs run inside tmux (go, node and similar) cannot reach LAN addresses such as 192.168.x.x. They fail with "no route to host" or `ECONNREFUSED`. `/usr/bin/curl` still works.

### Root cause (per https://colosieve.com/posts/fixing-tmux-local-network-privacy-macos/)
The Homebrew tmux binary carries no `Info.plist`, so macOS cannot identify it as an app. It also cannot show or remember a Local Network permission prompt for it. The article reports that the problem appears when an unsigned parent is in the process chain. The article says its exact logic is uncertain.

### Fix (from the article)
1. Create `Info.plist` containing `NSLocalNetworkUsageDescription` and bundle identifier keys. The article's result is `Identifier=com.github.tmux` and `Info.plist entries=4`.
2. Rebuild tmux from source with the linker flag `-Wl,-sectcreate,__TEXT,__info_plist,Info.plist`.
3. Ad-hoc codesign the binary. This is needed on Apple Silicon, and `codesign -dvvv` should then show `Info.plist entries`.
4. Run `tmux kill-server` and start a new session. Detaching is not enough.
5. Approve the Local Network prompt, or enable it in System Settings > Privacy & Security > Local Network.

### Deliverables
- `<repo>/fix1-local-network/Info.plist`
- `<repo>/fix1-local-network/build-tmux-with-plist.sh`
  - Idempotent and safe to re-run.
  - Gets the source with `brew` (`brew install --build-from-source`, or a source tarball matching `tmux -V`).
  - Backs up the existing binary before replacing it.
  - Accepts `--dry-run`.
- `<repo>/fix1-local-network/verify.sh`
  - Runs `otool -l` and checks for `__info_plist`.
  - Runs `codesign -dvvv` and checks for the `Info.plist` entries.
  - Runs a connectivity test against a user-supplied `HOST:PORT`, using `nc` or a Python or Go test.
- Documented caveat: `brew upgrade tmux` overwrites the fix. The doc must say to re-run the script after each upgrade. Optionally provide a custom tap or formula, or a post-upgrade reminder.

### Acceptance criteria
- `otool -l $(which tmux) | grep __info_plist` prints a match.
- `codesign -dvvv` reports an `Info.plist` entry.
- After `tmux kill-server` and a new session, a non-system tool (for example `python3 -c "socket.create_connection((HOST,PORT),5)"`) reaches a LAN host.
- `~/.tmux.conf` is untouched.

## 4. Issue 2: VS Code "Unable to resolve your shell environment"

### Symptom
`Unable to resolve your shell environment: Unexpected exit code from spawned shell (code 1, signal null)`

### Likely root cause (hypothesis, to confirm in Phase 1)
VS Code resolves the environment by spawning the login shell `zsh -i -l -c 'command'`. Several things in `~/.zshrc` get in the way:
- The autostart block (lines 88-94) runs `exec tmux new-session -A -s main`. The guard only skips it when `TERM_PROGRAM=vscode`. During environment resolution, `TERM_PROGRAM` is usually not set to `vscode` (VS Code sets it later, for the integrated terminal). So the shell is replaced by tmux. tmux then fails or exits non-zero when there is no TTY, and VS Code reports exit code 1.
- The oh-my-zsh `tmux` plugin is also loaded. It is set to `ZSH_TMUX_AUTOSTART=false`, so it is lower risk.

### Fix design
Make the autostart block run only in a real, interactive terminal:
- `[[ -t 0 && -t 1 ]]` (stdin and stdout are TTYs).
- `[[ -z "$VSCODE_RESOLVING_ENVIRONMENT" ]]`. VS Code sets this variable during environment resolution. Verify this against the installed VS Code version.
- Keep the existing guards: not already in tmux, `TERM_PROGRAM != vscode`, tmux installed.
- Use `[[ -o interactive ]]`, which is more reliable than `-n "$PS1"`.
- Optionally also skip when `$VSCODE_INJECTION` or `$TERM_PROGRAM` is vscode.

### Deliverables
- `<repo>/fix2-vscode-shell/zshrc-tmux-block.zsh`: the replacement block.
- `<repo>/fix2-vscode-shell/apply.sh`
  - Backs up `~/.zshrc` with a timestamp.
  - Replaces only the region between the `# ---additional tmux config---` and `# ---end add tmux config---` markers.
  - Supports `--dry-run` and `--revert`.
- `<repo>/fix2-vscode-shell/repro.sh`: reproduces VS Code's resolution with `env -i HOME=$HOME zsh -i -l -c 'echo ok'` and reports the exit code. It also checks that a real terminal still auto-starts tmux.

### Acceptance criteria
- `zsh -i -l -c true < /dev/null` exits 0 and does not launch tmux.
- Opening VS Code shows no shell environment error. Check the "Shell Environment Resolution" output or the Developer log.
- Opening kitty or Terminal.app still attaches to or creates the `main` tmux session.
- Reloading VS Code (Developer: Reload Window) clears the error.

## 5. Dev space layout

```
tmux_fixer/
├── readme.md                       existing problem statement
├── prompts/
│   ├── 00-initial.prompt.md
│   └── specsheets/01-tmux-fixer.spec.md   this file
├── docs/
│   ├── TOOLS.md                    tools used, versions, why
│   ├── FIX1-local-network.md       how-to, troubleshooting, rollback
│   └── FIX2-vscode-shell.md        how-to, troubleshooting, rollback
├── fix1-local-network/             Info.plist, build and verify scripts
├── fix2-vscode-shell/              zshrc block, apply, repro
├── backups/                        timestamped backups (gitignored)
└── Makefile                        make fix1 | fix2 | verify | revert
```

## 6. Tools to document in `docs/TOOLS.md`

`tmux`, `brew`, `clang` or Xcode Command Line Tools (`xcode-select --install`), `ld` (`-sectcreate`), `otool`, `segedit`, `codesign`, `plutil` (lint the plist), `zsh`, `nc` or `python3` (connectivity test), `make`, VS Code (shell environment resolution log). Record the version of each tool (`--version`) and the purpose it serves.

## 7. Documentation requirements

Each fix doc contains:
1. Symptom and root cause.
2. Prerequisites.
3. Manual steps, with copy-paste commands.
4. Automated steps, using the script or `make` target.
5. Verification, with expected output.
6. Rollback.
7. Known caveats (brew upgrades, macOS updates, SIP).

Both docs link to the source article. `docs/TOOLS.md` has to stay in sync whenever a tool is added.

## 8. Phases

1. Diagnose: reproduce both issues and capture baseline output in `docs/`.
2. Build the dev space skeleton: directories, Makefile, `.gitignore`, docs stubs.
3. Implement Fix 2 first. It is low risk and quick to verify.
4. Implement Fix 1, starting with `--dry-run`.
5. Verify both fixes against the acceptance criteria and finish the docs.

## 9. Constraints and risks

- Back up `~/.zshrc` and the tmux binary before any change. Every script must support `--dry-run` and rollback.
- Do not modify `~/.tmux.conf`.
- Fix 1 replaces a Homebrew-managed binary. The change is lost on upgrade, and Homebrew may complain about a modified keg.
- The article's evidence is anecdotal, written against tmux 3.5a and macOS Tahoe 26.0.1. Results on tmux 3.8a need verification.
- Fix 1 needs the Xcode Command Line Tools.
- Scripts must not use `sudo` unless unavoidable. Document it if they do.

## 10. Decisions (resolved)

- **Verification host:** `<lan-host>` (local SSH host). It resolves to `<lan-host>.<local-domain>` at <lan-ip>, port 22. `verify.sh` defaults to `<lan-host>:22`. The test uses a non-system client (`python3 -c "import socket; socket.create_connection(('<lan-host>',22),5)"`). Run it both inside tmux and from a plain kitty tab as a control. System `/usr/bin/ssh <lan-host>` is not a valid test, because Apple-signed binaries are exempt.
- **Fix 1 method (revised):** a local Homebrew tap with a patched tmux formula (section 12). It replaces the existing Homebrew binary, and Homebrew itself builds the plist and signature in, so the fix is meant to survive upgrades. The in-place patch script from section 3 becomes a fallback only.
- **Git repo:** still undecided. Default is to run `git init` in Phase 2 unless told otherwise.

## 11. Persistence across upgrades

The embedded `Info.plist` and the ad-hoc signature do **not** survive Homebrew operations:

| Operation | Result |
|---|---|
| `brew upgrade tmux` | Installs a new keg (`Cellar/tmux/<new>`) and repoints the symlink. The fix is lost. The old patched keg stays until `brew cleanup`. |
| `brew reinstall tmux` | Replaces the patched binary with a stock bottle. The fix is lost. |
| `brew cleanup` | Deletes old kegs, including a patched one. |
| Editing the binary without re-signing | Invalidates the signature, so Apple Silicon kills it. Always re-run `codesign --force -s -`. |
| macOS minor update | The binary is not touched, but the Local Network permission may need re-approving. |

Baseline captured on this machine (tmux 3.8a): signature is `adhoc`, `Info.plist=not bound`, and `otool` finds no `__info_plist` section. The binary is unfixed.

Mitigations in scope:
1. `build-tmux-with-plist.sh` is idempotent. It skips if `__info_plist` is already present and the signature is valid.
2. `make check` runs `verify.sh` and exits non-zero if the fix is missing.
3. Docs tell the user to re-run `make fix1` after every `brew upgrade tmux`.
4. Optional: a shell function in `~/.zshrc` that wraps `brew upgrade` and re-applies the fix when tmux was upgraded.
5. Optional, stronger: a local tap with a patched formula, so Homebrew builds the plist in itself and the fix survives upgrades. Out of scope unless requested.

## 12. Fix 1 via local tap with patched formula

### Baseline facts (observed)
- Homebrew 7.0.21 at `/opt/homebrew`. Existing taps: `betterdiscord/tap`, `powershell/tap`.
- Upstream formula: `Homebrew/homebrew-core` `Formula/t/tmux.rb`, stable 3.8a, built with `configure` and `make install`, with no patches. Deps: libevent, ncurses, utf8proc, jemalloc (macOS), pkgconf (build).
- Note: `brew cat` turns on Homebrew developer mode as a side effect. This was turned off again with `brew developer off`. Scripts and docs must avoid `brew cat`, or must run `brew developer off` afterwards.

### Design
- Tap: `<user>/tmux-fixer`, created locally with `brew tap-new <user>/tmux-fixer`. The directory is `$(brew --repository)/Library/Taps/<user>/homebrew-tmux-fixer`. The dev space repo keeps the source of truth at `<repo>/tap/Formula/tmux-localnet.rb` and symlinks or copies it into the tap. No GitHub remote is required.
- Formula name: `tmux-localnet`. A same-named `tmux` formula in a tap would clash with core. A distinct name avoids the ambiguity, with `conflicts_with "tmux", because: "both install a tmux binary"`. The installed binary is still `tmux`.
- The formula copies upstream's `url`, `sha256`, `depends_on`, `args`, and `install` steps. It drops the `bottle` block, so it always builds from source.
- `install` additions:
  1. Write `Info.plist` into `buildpath` (heredoc). Keys: `CFBundleIdentifier=com.github.tmux`, `CFBundleName`, `CFBundleVersion` set to `version`, `NSLocalNetworkUsageDescription`.
  2. `ENV.append "LDFLAGS", "-Wl,-sectcreate,__TEXT,__info_plist,#{buildpath}/Info.plist"` before `configure`.
- `test do` block checks `otool -l` for `__info_plist`, and `codesign -dvvv` for `Info.plist entries`. It also keeps upstream's `tmux -V` check and drops the 10-second PTY server test.
- Homebrew ad-hoc signs Mach-O files on Apple Silicon after install and relocation. The Phase 5 check must confirm that the signature is valid with the plist bound, and add an explicit `system "codesign", "--force", "-s", "-", bin/"tmux"` step if it is not.

### Surviving upgrades
| Operation | Result with tap formula |
|---|---|
| `brew upgrade` (no formula change) | Fix kept. The installed version equals the tap version. |
| `brew reinstall tmux-localnet` | Fix kept. It is rebuilt from the same formula. |
| `brew cleanup` | Fix kept. The current keg is not removed. |
| Upstream tmux releases 3.9 | **Not picked up automatically.** The tap pins `url` and `sha256`. Homebrew will not know about the new version until the tap formula is bumped. |
| macOS update | Binary untouched. The Local Network permission may need re-approving. |

Bumping is handled by `<repo>/tap/bump.sh`. It reads the latest stable version and sha256 from `homebrew-core`'s `tmux.rb` (or the GitHub releases API), rewrites `url` and `sha256` in the tap formula, and runs `brew reinstall --build-from-source tmux-localnet`. `make bump` and `make check` expose it. `make check` also warns if core's `tmux` version is newer than the tap's.

### Migration steps (Phase 4)
1. `brew tap-new <user>/tmux-fixer`, then install the formula into the tap directory.
2. Back up `~/.tmux.conf` and note the current keg: `brew list --versions tmux`.
3. `tmux kill-server`. This ends all running sessions, so warn the user first.
4. `brew uninstall tmux`. Check `brew uses --installed tmux` first, since uninstall is refused if another formula depends on it.
5. `brew install --build-from-source <user>/tmux-fixer/tmux-localnet`.
6. Run `verify.sh`, which checks the plist, signature, and `python3` socket test to `<lan-host>:22`.
7. Start tmux and approve the Local Network prompt. Check System Settings > Privacy & Security > Local Network.

### Rollback
`brew uninstall tmux-localnet && brew install tmux`, then optionally `brew untap <user>/tmux-fixer`. The Fix 1 doc must contain these exact commands.

### Additional deliverables
- `<repo>/tap/Formula/tmux-localnet.rb`
- `<repo>/tap/bump.sh`
- `<repo>/tap/install-tap.sh` (tap setup, migration, `--dry-run`, `--rollback`)
- `docs/FIX1-local-network.md` covers the tap flow as the primary path and the in-place patch as the fallback.

### Risks specific to the tap
- Building from source needs the Xcode Command Line Tools, and takes a minute or two.
- Other formulas that depend on `tmux` may refuse to install, because `tmux-localnet` provides the binary but not the `tmux` formula. Mitigation: `brew uses --installed tmux` before migrating. This is a risk to confirm, not a known problem.
- The formula has to be checked with `brew audit --strict --new <user>/tmux-fixer/tmux-localnet`. Style warnings are acceptable, but errors are not.
- Local taps are not synced. A second Mac would need to run `install-tap.sh` too.

## 13. Status (2026-12-16, final)

- **Fix 2: DONE.** Block replaced in `~/.zshrc`; `repro.sh` passes (exit 0, no tmux). Backup: `backups/zshrc.<timestamp>`. User to confirm in VS Code after a window reload.
- **Fix 1: DONE.** `tmux-localnet 3.8a` installed from local tap `<user>/tmux-fixer`; stock tmux uninstalled. `verify.sh` all PASS: `__info_plist` present, `Info.plist entries=4` bound, signature valid, python3 connects to <lan-host>:22 from inside tmux.
- Key implementation finding: Homebrew's own ad-hoc re-sign after `make install` left `Info.plist=not bound`. The formula runs an explicit `codesign --force -s - --identifier com.github.tmux` after install.
- Deliverables: `docs/{TOOLS,FIX1-local-network,FIX2-vscode-shell}.md`, `fix1-local-network/{Info.plist,verify.sh,build-tmux-with-plist.sh}` (last is fallback), `fix2-vscode-shell/{zshrc-tmux-block.zsh,apply.sh,repro.sh}`, `tap/{Formula/tmux-localnet.rb,bump.sh,install-tap.sh}`, `Makefile`.
- Brew gotchas recorded in docs/TOOLS.md: audit/cat enable developer mode (run `brew developer off`); local taps need `brew trust`.
- CLT blocker resolved: user updated to clang 21.0.0 / macOS 27 SDKs.
