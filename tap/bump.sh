#!/usr/bin/env bash
# Update the tap formula to the latest tmux release and reinstall.
# Usage: bump.sh [--dry-run]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
FORMULA="$HERE/Formula/tmux-localnet.rb"
TAP="${TAP_OWNER:-$(id -un)}/tmux-fixer"
CORE="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/homebrew-core/HEAD/Formula/t/tmux.rb)"
URL="$(echo "$CORE" | grep -m1 '^  url ' | sed 's/.*"\(.*\)"/\1/')"
SHA="$(echo "$CORE" | grep -m1 '^  sha256 ' | sed 's/.*"\(.*\)"/\1/')"
NEW="$(basename "$URL" .tar.gz | sed 's/tmux-//')"
CUR="$(grep -m1 '^  url ' "$FORMULA" | sed 's/.*tmux-\(.*\)\.tar\.gz.*/\1/')"
echo "tap: $CUR   upstream: $NEW"
[[ "$CUR" == "$NEW" ]] && { echo "already current"; exit 0; }
if [[ "${1:-}" == "--dry-run" ]]; then echo "dry-run: would bump to $NEW"; exit 0; fi
sed -i '' -e "s|^  url .*|  url \"$URL\"|" -e "s|^  sha256 .*|  sha256 \"$SHA\"|" "$FORMULA"
cp "$FORMULA" "$(brew --repository)/Library/Taps/${TAP_OWNER:-$(id -un)}/homebrew-tmux-fixer/Formula/"
brew reinstall --build-from-source "$TAP/tmux-localnet"
tmux kill-server 2>/dev/null || true
echo "bumped to $NEW; run fix1-local-network/verify.sh"
