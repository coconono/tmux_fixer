# Tools used

| Tool | Version (reference machine) | Purpose |
|---|---|---|
| tmux | 3.8a | The thing being fixed |
| Homebrew | 7.0.21 (Apple Silicon prefix) | Installs tmux; hosts the local tap `<user>/tmux-fixer` |
| Xcode CLT / clang | clang 21.0.0 | Compiles tmux from source (an older clang 12 was the earlier blocker on macOS 27) |
| ld (via clang) | Xcode CLT | `-Wl,-sectcreate,__TEXT,__info_plist,Info.plist` embeds the plist |
| otool | Xcode CLT | Verifies the section: `otool -l $(which tmux) | grep __info_plist` |
| segedit | Xcode CLT | Extract the embedded plist: `segedit $(which tmux) -extract __TEXT __info_plist /tmp/p.plist` |
| codesign | macOS | Ad-hoc sign with `--identifier com.github.tmux` so `Info.plist entries=4` is bound |
| plutil | macOS | Lint the plist: `plutil -lint fix1-local-network/Info.plist` |
| zsh | system | Shell whose startup files caused Fix 2 |
| python3 | any unsigned build | Socket test to `<lan-host>:22` (system binaries are exempt, so they cannot prove the fix) |
| /usr/bin/nc | macOS | Control test: Apple-signed, always allowed to reach the LAN |
| curl | system | `bump.sh` and `make check` fetch upstream tmux.rb |
| make | system | Entry points: `make fix1 fix2 verify check bump` |
| VS Code | - | Target of Fix 2; check "Shell Environment Resolution" output after reload |

## Gotchas

- `brew cat` and `brew audit` flip on Homebrew developer mode. Run `brew developer off` afterwards.
- Local taps need `brew trust <user>/tmux-fixer` before formulae load.
