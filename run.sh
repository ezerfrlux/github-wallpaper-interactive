#!/bin/bash
# GitHub wallpaper updater wrapper: serializes runs and executes the renderer.
set -euo pipefail

PROJECT_DIR="${GITHUB_WALLPAPER_DIR:-$HOME/.local/share/github-wallpaper}"
LOCK_DIR="${XDG_RUNTIME_DIR:-/tmp}"
LOCK_FILE="$LOCK_DIR/github-wallpaper.lock"

mkdir -p "$LOCK_DIR"

# On Omarchy, the interactive layer belongs to the Github Green theme.
# On non-Omarchy Hyprland setups (where Omarchy's theme state file does not exist),
# automatic runs proceed normally. Explicit flags (--static, --preview, --demo)
# always run regardless of theme.
THEME_STATE="$HOME/.local/state/omarchy/current/theme.name"
if [[ -f $THEME_STATE ]] && [[ $# -eq 0 || ${1:-} == "--apply-only" ]]; then
  current_theme=$(cat "$THEME_STATE" 2>/dev/null || true)
  if [[ $current_theme != "github-green" ]]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] GitHub wallpaper idle (theme: ${current_theme:-unknown})"
    exit 0
  fi
fi

# Skip this tick instead of piling up runs if a previous update is still going.
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] Another update is running; skipping"
  exit 0
fi

# Ensure Hyprland/Wayland variables are present in systemd user sessions.
if [[ -z ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
  runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  if [[ -d $runtime_dir/hypr ]]; then
    sig=$(find "$runtime_dir/hypr" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | head -1 || true)
    [[ -n $sig ]] && export HYPRLAND_INSTANCE_SIGNATURE="$sig"
  fi
fi
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"

exec python3 "$PROJECT_DIR/github_wallpaper.py" "$@"
