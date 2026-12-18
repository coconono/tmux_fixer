# ---additional tmux config---
# Auto-start tmux ONLY in a real interactive terminal. Skipped when:
#  - stdin/stdout are not TTYs (e.g. VS Code resolving the shell environment
#    runs `zsh -i -l -c ...` without a TTY; exec'ing tmux there exits 1)
#  - VS Code is resolving its environment or running its terminal
#  - already inside tmux/screen
if [[ -o interactive ]] && [[ -t 0 ]] && [[ -t 1 ]] \
  && [[ -z "$VSCODE_RESOLVING_ENVIRONMENT" ]] \
  && [[ "$TERM_PROGRAM" != "vscode" ]] \
  && [[ ! "$TERM" =~ (screen|tmux) ]] && [[ -z "$TMUX" ]] \
  && command -v tmux &> /dev/null; then
  if tmux has-session -t main 2>/dev/null && [[ "$PWD" != "$HOME" ]]; then
    exec tmux attach-session -t main \; new-window -c "$PWD"
  else
    exec tmux new-session -A -s main -c "$PWD"
  fi
fi
# ---end add tmux config---
