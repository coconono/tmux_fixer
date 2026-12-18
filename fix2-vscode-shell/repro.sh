#!/usr/bin/env bash
# Simulate VS Code shell environment resolution (no TTY) and check exit code.
set -u
out="$(cd /tmp && env -i HOME="$HOME" PATH=/usr/bin:/bin:/opt/homebrew/bin VSCODE_RESOLVING_ENVIRONMENT=1 zsh -i -l -c 'echo resolved-ok' < /dev/null 2>&1)"; rc=$?
echo "with VSCODE_RESOLVING_ENVIRONMENT: exit=$rc output=$out"
out="$(cd /tmp && env -i HOME="$HOME" PATH=/usr/bin:/bin:/opt/homebrew/bin zsh -i -l -c 'echo resolved-ok' < /dev/null 2>&1)"; rc=$?
echo "no TTY, no vscode var:          exit=$rc output=$out"
[[ $rc -eq 0 ]] && echo PASS || { echo FAIL; exit 1; }
