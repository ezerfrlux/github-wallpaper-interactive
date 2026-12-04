#!/bin/bash
# Start the interactive Quickshell layer for the GitHub wallpaper.
set -euo pipefail

PROJECT_DIR="$HOME/.local/share/github-wallpaper"
LOCK_DIR="${XDG_RUNTIME_DIR:-/tmp}"
LOCK_FILE="$LOCK_DIR/github-wallpaper-widget.lock"

mkdir -p "$LOCK_DIR"
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] GitHub wallpaper widget already running"
  exit 0
fi

exec quickshell -n -p "$PROJECT_DIR/widget"
