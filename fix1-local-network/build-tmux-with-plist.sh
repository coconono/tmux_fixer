#!/usr/bin/env bash
# FALLBACK for Fix 1 when the tap route is unavailable: patch the installed
# Homebrew tmux keg binary in place by rebuilding tmux from source with the
# Info.plist linker section. Does NOT survive `brew upgrade`/`brew reinstall`.
# Usage: build-tmux-with-plist.sh [--dry-run]
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DRY="${1:-}"
VER="$(tmux -V | awk '{print $2}')"
KEG_BIN="$(readlink -f "$(command -v tmux)")"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "version: $VER   target: $KEG_BIN"
run(){ echo "+ $*"; [[ "$DRY" == "--dry-run" ]] || "$@"; }

run curl -fsSL "https://github.com/tmux/tmux/releases/download/$VER/tmux-$VER.tar.gz" -o "$WORK/tmux.tar.gz"
[[ "$DRY" == "--dry-run" ]] && { echo "dry-run: would build and replace $KEG_BIN"; exit 0; }

tar -xzf "$WORK/tmux.tar.gz" -C "$WORK"
cd "$WORK/tmux-$VER"
export PKG_CONFIG_PATH="$(brew --prefix)/lib/pkgconfig:$(brew --prefix)/opt/ncurses/lib/pkgconfig:$(brew --prefix)/opt/libevent/lib/pkgconfig:$(brew --prefix)/opt/utf8proc/lib/pkgconfig:$(brew --prefix)/opt/jemalloc/lib/pkgconfig"
export LDFLAGS="-Wl,-sectcreate,__TEXT,__info_plist,$HERE/Info.plist"
./configure --enable-sixel --enable-utf8proc --disable-dependency-tracking >/dev/null
make -j"$(sysctl -n hw.ncpu)" >/dev/null
cp "$KEG_BIN" "$KEG_BIN.bak.$(date +%Y%m%dT%H%M%S)"
cp tmux "$KEG_BIN"
codesign --force -s - --identifier com.github.tmux "$KEG_BIN"
echo "done. Run: tmux kill-server   (then verify with fix1-local-network/verify.sh)"
