# Fix 2: VS Code "Unable to resolve your shell environment"

## Symptom

`Unable to resolve your shell environment: Unexpected exit code from spawned shell (code 1, signal null)`

## Root cause (confirmed)

The `~/.zshrc` autostart block ran `exec tmux new-session -A -s main` for any
interactive shell whose `TERM_PROGRAM` was not `vscode`. VS Code resolves the
environment by spawning `zsh -i -l -c ...` **without a TTY** and without
`TERM_PROGRAM=vscode` set yet, so tmux replaced the shell, failed with
`open terminal failed: not a terminal`, and exited 1.

Reproduced before the fix: `exit=1`, output `open terminal failed: not a terminal`.

## Fix applied

The block in `~/.zshrc` (between the `# ---additional tmux config---` markers)
was replaced with `fix2-vscode-shell/zshrc-tmux-block.zsh`. tmux now only
auto-starts when ALL of these hold:

- `[[ -o interactive ]]` and stdin AND stdout are TTYs (`-t 0`, `-t 1`)
- `$VSCODE_RESOLVING_ENVIRONMENT` is empty
- `TERM_PROGRAM != vscode`
- not already inside tmux/screen, and tmux is installed

## Manual steps

1. Backup: `cp ~/.zshrc ~/.zshrc.bak`
2. Replace the marker-delimited block with the contents of
   `fix2-vscode-shell/zshrc-tmux-block.zsh`.
3. `zsh -n ~/.zshrc` to syntax-check.

## Automated steps

```sh
cd <repo>
fix2-vscode-shell/apply.sh --dry-run   # show the diff
fix2-vscode-shell/apply.sh             # apply (backs up to backups/, gitignored)
make fix2                              # same thing
```

## Verify

```sh
fix2-vscode-shell/repro.sh
# expect: exit=0, output=resolved-ok, PASS (no tmux launched)
```

Then in VS Code: `Developer: Reload Window` and confirm the error is gone.
Opening a normal terminal should still attach to/create the `main` tmux session.

## Rollback

```sh
fix2-vscode-shell/apply.sh --revert    # restores newest backup in backups/
```

## Caveats

- The oh-my-zsh tmux plugin stays loaded but `ZSH_TMUX_AUTOSTART=false`, so it
  never fires; it was left as-is.
- Timestamped backups of `~/.zshrc` live in the gitignored `backups/` directory.
