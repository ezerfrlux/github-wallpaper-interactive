#!/bin/bash
# Start the interactive Quickshell layer for the GitHub wallpaper.
set -euo pipefail

PROJECT_DIR="$HOME/.local/share/github-wallpaper"
if [[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR && -O $XDG_RUNTIME_DIR && ! -L $XDG_RUNTIME_DIR ]]; then
  LOCK_DIR="$XDG_RUNTIME_DIR/github-wallpaper"
else
  LOCK_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/github-wallpaper"
fi
LOCK_FILE="$LOCK_DIR/github-wallpaper-widget.lock"

install -d -m 700 "$LOCK_DIR"
if [[ -L $LOCK_DIR || ! -d $LOCK_DIR || ! -O $LOCK_DIR ]]; then
  echo "Unsafe lock directory: $LOCK_DIR" >&2
  exit 1
fi
chmod 700 "$LOCK_DIR"

exec python3 -c '
import fcntl, os, sys
lock_file, busy_msg, *cmd = sys.argv[1:]
fd = os.open(lock_file, os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
try:
    fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    print(busy_msg)
    sys.exit(0)
os.set_inheritable(fd, True)
os.execvp(cmd[0], cmd)
' "$LOCK_FILE" "[$(date '+%Y-%m-%d %H:%M:%S')] GitHub wallpaper widget already running" \
  quickshell -n -p "$PROJECT_DIR/widget"
