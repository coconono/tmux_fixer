#!/usr/bin/env bash
# Replace the tmux autostart block in ~/.zshrc with the VS Code-safe version.
# Usage: apply.sh [--dry-run | --revert]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ZSHRC="$HOME/.zshrc"
BACKUPS="$HERE/../backups"
BLOCK="$HERE/zshrc-tmux-block.zsh"
START='^# ---additional tmux config---'
END='^# ---end add tmux config---'
mode="${1:-apply}"
mkdir -p "$BACKUPS"

if [[ "$mode" == "--revert" ]]; then
  latest="$(ls -1t "$BACKUPS"/zshrc.* 2>/dev/null | head -1 || true)"
  [[ -n "$latest" ]] || { echo "no backup found"; exit 1; }
  cp "$latest" "$ZSHRC"; echo "restored $latest"; exit 0
fi

grep -q "$START" "$ZSHRC" && grep -q "$END" "$ZSHRC" || { echo "markers not found in $ZSHRC"; exit 1; }
tmp="$(mktemp)"
awk -v s="$START" -v e="$END" -v blk="$BLOCK" '
  $0 ~ s && !done { while ((getline l < blk) > 0) print l; skip=1 }
  !skip { print }
  skip && $0 ~ e { skip=0; done=1 }
' "$ZSHRC" > "$tmp"
zsh -n "$tmp" || { echo "syntax check failed"; rm -f "$tmp"; exit 1; }

if [[ "$mode" == "--dry-run" ]]; then
  diff -u "$ZSHRC" "$tmp" || true; rm -f "$tmp"; exit 0
fi
cp "$ZSHRC" "$BACKUPS/zshrc.$(date +%Y%m%dT%H%M%S)"
cat "$tmp" > "$ZSHRC"; rm -f "$tmp"
echo "applied; backup in $BACKUPS"
