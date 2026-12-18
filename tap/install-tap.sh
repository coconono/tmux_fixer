#!/usr/bin/env bash
# Primary Fix 1 installer: set up the local tap and migrate from stock tmux.
# Usage: install-tap.sh [--dry-run | --rollback]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
TAP="${TAP_OWNER:-$(id -un)}/tmux-fixer"
TAPDIR="$(brew --repository)/Library/Taps/${TAP_OWNER:-$(id -un)}/homebrew-tmux-fixer"
mode="${1:-install}"

if [[ "$mode" == "--rollback" ]]; then
  tmux kill-server 2>/dev/null || true
  brew uninstall tmux-localnet 2>/dev/null || true
  brew install tmux
  echo "rolled back to stock tmux (tap kept; remove with: brew untap $TAP)"
  exit 0
fi

steps(){
  echo "1. brew tap-new $TAP (if missing)"
  echo "2. copy $HERE/Formula/tmux-localnet.rb into tap"
  echo "3. brew trust $TAP"
  echo "4. tmux kill-server  (DROPS ALL SESSIONS)"
  echo "5. brew uninstall tmux"
  echo "6. brew install --build-from-source $TAP/tmux-localnet"
  echo "7. fix1-local-network/verify.sh"
}
if [[ "$mode" == "--dry-run" ]]; then steps; exit 0; fi
steps; read -r -p "proceed? [y/N] " a; [[ "$a" == y* ]] || exit 1
[[ -d "$TAPDIR" ]] || brew tap-new "$TAP"
mkdir -p "$TAPDIR/Formula"; cp "$HERE/Formula/tmux-localnet.rb" "$TAPDIR/Formula/"
brew trust "$TAP" || true
[[ -n "$(brew uses --installed tmux 2>/dev/null)" ]] && { echo "error: tmux has dependents; aborting"; exit 1; }
tmux kill-server 2>/dev/null || true
brew uninstall tmux
brew install --build-from-source "$TAP/tmux-localnet"
brew developer off >/dev/null 2>&1 || true
"$HERE/../fix1-local-network/verify.sh"
