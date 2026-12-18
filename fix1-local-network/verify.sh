#!/usr/bin/env bash
# Verify Fix 1: embedded Info.plist, bound signature, and LAN reachability
# from inside tmux. Usage: verify.sh <host> [port]   (or set LAN_HOST)
set -u
HOST="${1:-${LAN_HOST:?usage: verify.sh <host> [port]   (or set LAN_HOST)}}"; PORT="${2:-22}"
TMUX_BIN="$(command -v tmux)"; fail=0

echo "== binary: $TMUX_BIN ($(tmux -V))"
if otool -l "$TMUX_BIN" | grep -q __info_plist; then
  echo "PASS: __info_plist section present"
else
  echo "FAIL: no __info_plist section"; fail=1
fi
sig="$(codesign -dvvv "$TMUX_BIN" 2>&1)"
echo "$sig" | grep -q 'Info.plist entries=' \
  && echo "PASS: $(echo "$sig" | grep 'Info.plist entries=')" \
  || { echo "FAIL: Info.plist not bound to signature"; fail=1; }
codesign --verify "$TMUX_BIN" 2>/dev/null && echo "PASS: signature valid" \
  || { echo "FAIL: signature invalid"; fail=1; }

echo "== control: Apple-signed /usr/bin/nc to $HOST:$PORT"
/usr/bin/nc -G 3 -z "$HOST" "$PORT" && echo "PASS: host reachable (nc)" \
  || { echo "FAIL: $HOST:$PORT unreachable even for nc; host offline?"; fail=1; }

echo "== test: python3 socket from INSIDE tmux"
LOG="$(mktemp)"
tmux new-session -d -s verify-$$ "python3 -c \"import socket;socket.create_connection(('$HOST',$PORT),5);print('OK')\" > $LOG 2>&1"
sleep 8
if grep -q '^OK$' "$LOG" 2>/dev/null; then
  echo "PASS: connected to $HOST:$PORT from inside tmux"
else
  echo "FAIL inside tmux:"; cat "$LOG"; fail=1
fi
tmux kill-session -t verify-$$ 2>/dev/null; rm -f "$LOG"
[[ $fail -eq 0 ]] && echo "== ALL PASS" || echo "== FAILURES PRESENT"
exit $fail
