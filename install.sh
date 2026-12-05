#!/bin/bash
# Installer for GitHub Interactive Wallpaper (Omarchy & Hyprland + Quickshell)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="$HOME/.local/share/github-wallpaper"
CONFIG_DIR="$HOME/.config/github-wallpaper"
SYSTEMD_DIR="$HOME/.config/systemd/user"
HYPR_DIR="$HOME/.config/hypr"
BACKUP_ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/github-wallpaper-backups"
BACKUP_DIR=""

REPLACE_EXISTING=0
RESTORE_DIR=""
PRESERVED_COUNT=0
BACKUP_COUNT=0

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --replace, --force, -f   Back up and replace existing differing files
  --restore <backup-dir>   Restore files from a previous backup directory
  -h, --help               Show this help message

By default, existing files that differ from this repository are preserved
without modification. Pass --replace to back them up first and install the
repository versions.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --replace|--force|-f)
      REPLACE_EXISTING=1
      shift
      ;;
    --restore)
      if [[ $# -lt 2 || -z ${2:-} ]]; then
        echo "Error: --restore requires a backup directory path." >&2
        exit 1
      fi
      RESTORE_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

ensure_owned_dir() {
  local dir="$1"
  if [[ -L "$dir" ]]; then
    echo "Error: Refusing to use symlinked directory: $dir" >&2
    exit 1
  fi
  if [[ -e "$dir" ]]; then
    if [[ ! -d "$dir" || ! -O "$dir" ]]; then
      echo "Error: Directory not owned by $(id -un): $dir" >&2
      exit 1
    fi
  else
    mkdir -p "$dir"
  fi
}

init_backup_dir() {
  if [[ -n "$BACKUP_DIR" ]]; then
    return
  fi
  ensure_owned_dir "$BACKUP_ROOT"
  chmod 700 "$BACKUP_ROOT"
  BACKUP_DIR="$BACKUP_ROOT/$(date '+%Y%m%d-%H%M%S')"
  local suffix=1
  while [[ -e "$BACKUP_DIR" ]]; do
    BACKUP_DIR="$BACKUP_ROOT/$(date '+%Y%m%d-%H%M%S')-$suffix"
    suffix=$((suffix + 1))
  done
  install -d -m 700 "$BACKUP_DIR"
  : > "$BACKUP_DIR/manifest.tsv"
  cat > "$BACKUP_DIR/restore.sh" <<'EOF'
#!/bin/bash
set -euo pipefail
BACKUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash -s -- "$BACKUP_DIR" <<'RESTORE_EOF'
BACKUP_DIR="$1"
while IFS=$'\t' read -r rel_path orig_path mode; do
  [[ -z "$rel_path" ]] && continue
  src="$BACKUP_DIR/files/$rel_path"
  if [[ ! -f "$src" ]]; then
    echo "Warning: Missing backup file $src" >&2
    continue
  fi
  if [[ -L "$orig_path" ]]; then
    echo "Error: Refusing to overwrite symlink: $orig_path" >&2
    exit 1
  fi
  if [[ -e "$orig_path" && ! -O "$orig_path" ]]; then
    echo "Error: Destination not owned by $(id -un): $orig_path" >&2
    exit 1
  fi
  mkdir -p "$(dirname "$orig_path")"
  install -m "$mode" "$src" "$orig_path"
  echo "Restored $orig_path"
done < "$BACKUP_DIR/manifest.tsv"
RESTORE_EOF
EOF
  chmod 700 "$BACKUP_DIR/restore.sh"
}

backup_file() {
  local dst="$1"
  init_backup_dir
  local rel_path
  if [[ "$dst" == "$HOME/"* ]]; then
    rel_path="home/${dst#"$HOME/"}"
  else
    rel_path="abs/${dst#/}"
  fi
  local backup_dst="$BACKUP_DIR/files/$rel_path"
  mkdir -p "$(dirname "$backup_dst")"
  local mode
  mode="$(stat -c '%a' "$dst")"
  cp -p "$dst" "$backup_dst"
  printf '%s\t%s\t%s\n' "$rel_path" "$dst" "$mode" >> "$BACKUP_DIR/manifest.tsv"
  BACKUP_COUNT=$((BACKUP_COUNT + 1))
  echo "    Backed up $dst -> $backup_dst"
}

restore_backup() {
  local dir="$1"
  if [[ -L "$dir" || ! -d "$dir" || ! -O "$dir" ]]; then
    echo "Error: Unsafe or missing backup directory: $dir" >&2
    exit 1
  fi
  if [[ ! -f "$dir/manifest.tsv" ]]; then
    echo "Error: Backup manifest not found in $dir" >&2
    exit 1
  fi
  echo "==> Restoring backup from $dir..."
  while IFS=$'\t' read -r rel_path orig_path mode; do
    [[ -z "$rel_path" ]] && continue
    local src="$dir/files/$rel_path"
    if [[ ! -f "$src" || -L "$src" ]]; then
      echo "Warning: Skipping invalid backup entry $src" >&2
      continue
    fi
    if [[ -L "$orig_path" ]]; then
      echo "Error: Refusing to overwrite symlink: $orig_path" >&2
      exit 1
    fi
    if [[ -e "$orig_path" && ! -O "$orig_path" ]]; then
      echo "Error: Destination not owned by $(id -un): $orig_path" >&2
      exit 1
    fi
    ensure_owned_dir "$(dirname "$orig_path")"
    install -m "$mode" "$src" "$orig_path"
    echo "    Restored $orig_path"
  done < "$dir/manifest.tsv"
  echo "Restore complete!"
}

if [[ -n "$RESTORE_DIR" ]]; then
  restore_backup "$RESTORE_DIR"
  exit 0
fi

install_file() {
  local src="$1"
  local dst="$2"
  local mode="${3:-644}"
  local dst_dir
  dst_dir="$(dirname "$dst")"

  ensure_owned_dir "$dst_dir"

  if [[ -L "$dst" ]]; then
    echo "Error: Refusing to overwrite symlink: $dst" >&2
    exit 1
  fi

  if [[ -e "$dst" ]]; then
    if [[ ! -f "$dst" || ! -O "$dst" ]]; then
      echo "Error: Existing target is not a regular file owned by $(id -un): $dst" >&2
      exit 1
    fi
    if cmp -s "$src" "$dst"; then
      chmod "$mode" "$dst"
      return 0
    fi
    if (( REPLACE_EXISTING == 0 )); then
      echo "    Preserving existing $dst (pass --replace to back up and replace)"
      PRESERVED_COUNT=$((PRESERVED_COUNT + 1))
      return 0
    fi
    backup_file "$dst"
  fi

  install -m "$mode" "$src" "$dst"
}

install_tree() {
  local src_root="$1"
  local dst_root="$2"
  ensure_owned_dir "$dst_root"
  while IFS= read -r -d '' src_file; do
    local rel="${src_file#"$src_root/"}"
    local mode="644"
    if [[ -x "$src_file" ]]; then
      mode="755"
    fi
    install_file "$src_file" "$dst_root/$rel" "$mode"
  done < <(find "$src_root" -type f -print0 | sort -z)
}

echo "==> Checking required dependencies..."
missing=()
for cmd in python3 quickshell hyprctl; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    missing+=("$cmd")
  fi
done
if ! command -v rsvg-convert >/dev/null 2>&1 && ! command -v magick >/dev/null 2>&1; then
  missing+=("rsvg-convert or magick (librsvg / imagemagick)")
fi

if (( ${#missing[@]} > 0 )); then
  echo "Missing dependencies: ${missing[*]}"
  echo "Please install them first (see README.md)."
  exit 1
fi

echo "==> Installing files to $INSTALL_DIR..."
ensure_owned_dir "$INSTALL_DIR"
ensure_owned_dir "$INSTALL_DIR/widget"
ensure_owned_dir "$INSTALL_DIR/cache"
ensure_owned_dir "$INSTALL_DIR/output"
install_file "$REPO_DIR/github_wallpaper.py" "$INSTALL_DIR/github_wallpaper.py" 755
install_file "$REPO_DIR/run.sh" "$INSTALL_DIR/run.sh" 755
install_file "$REPO_DIR/theme-active.sh" "$INSTALL_DIR/theme-active.sh" 755
install_file "$REPO_DIR/widget/shell.qml" "$INSTALL_DIR/widget/shell.qml" 644
install_file "$REPO_DIR/widget/WidgetContent.qml" "$INSTALL_DIR/widget/WidgetContent.qml" 644
install_file "$REPO_DIR/widget/start.sh" "$INSTALL_DIR/widget/start.sh" 755

echo "==> Setting up configuration in $CONFIG_DIR..."
ensure_owned_dir "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"
if [[ ! -e "$CONFIG_DIR/.env" ]]; then
  install_file "$REPO_DIR/config/env.example" "$CONFIG_DIR/.env" 600
  echo "    Created $CONFIG_DIR/.env (edit it with your GitHub username and token!)"
else
  echo "    Keeping existing $CONFIG_DIR/.env"
fi

if [[ ! -e "$CONFIG_DIR/widget.json" ]]; then
  install_file "$REPO_DIR/config/widget.json.example" "$CONFIG_DIR/widget.json" 644
else
  echo "    Keeping existing $CONFIG_DIR/widget.json"
fi

echo "==> Installing systemd user services..."
ensure_owned_dir "$SYSTEMD_DIR"
install_file "$REPO_DIR/systemd/github-wallpaper.service" "$SYSTEMD_DIR/github-wallpaper.service" 644
install_file "$REPO_DIR/systemd/github-wallpaper.timer" "$SYSTEMD_DIR/github-wallpaper.timer" 644
install_file "$REPO_DIR/systemd/github-wallpaper-widget.service" "$SYSTEMD_DIR/github-wallpaper-widget.service" 644
systemctl --user daemon-reload
systemctl --user enable --now github-wallpaper.timer

if command -v omarchy >/dev/null 2>&1; then
  echo "==> Omarchy detected: installing Github Green theme, theme-set hook and shell plugin..."
  OMARCHY_THEMES_DIR="$HOME/.config/omarchy/themes"
  OMARCHY_HOOKS_DIR="$HOME/.config/omarchy/hooks/theme-set.d"
  OMARCHY_PLUGIN_DIR="$HOME/.config/omarchy/plugins/ezer.github-wallpaper"

  ensure_owned_dir "$OMARCHY_THEMES_DIR/github-green/backgrounds"
  install_tree "$REPO_DIR/themes/github-green" "$OMARCHY_THEMES_DIR/github-green"

  ensure_owned_dir "$OMARCHY_HOOKS_DIR"
  install_file "$REPO_DIR/omarchy-hook/github-wallpaper" "$OMARCHY_HOOKS_DIR/github-wallpaper" 755

  # The calendar is drawn inside the running Omarchy shell by this plugin,
  # instead of a second Quickshell process.
  ensure_owned_dir "$OMARCHY_PLUGIN_DIR/i18n"
  install_file "$REPO_DIR/omarchy-plugin/manifest.json" "$OMARCHY_PLUGIN_DIR/manifest.json" 644
  install_file "$REPO_DIR/omarchy-plugin/Service.qml" "$OMARCHY_PLUGIN_DIR/Service.qml" 644
  install_file "$REPO_DIR/omarchy-plugin/Wallpaper.qml" "$OMARCHY_PLUGIN_DIR/Wallpaper.qml" 644
  for lang_file in "$REPO_DIR/omarchy-plugin/i18n/"*.json; do
    install_file "$lang_file" "$OMARCHY_PLUGIN_DIR/i18n/$(basename "$lang_file")" 644
  done

  omarchy plugin enable ezer.github-wallpaper >/dev/null 2>&1 || true

  # Retire the standalone layer; the plugin replaces it.
  systemctl --user disable --now github-wallpaper-widget.service 2>/dev/null || true

  ensure_owned_dir "$HYPR_DIR"
  install_file "$REPO_DIR/config/hypr/github-wallpaper.lua" "$HYPR_DIR/github-wallpaper.lua" 644
  echo "    Ensure ~/.config/hypr/hyprland.lua loads github-wallpaper.lua if not already configured."
else
  echo "==> Non-Omarchy Hyprland detected: installing Hyprland layer rules..."
  systemctl --user enable github-wallpaper-widget.service
  ensure_owned_dir "$HYPR_DIR"
  install_file "$REPO_DIR/config/hypr/github-wallpaper.conf" "$HYPR_DIR/github-wallpaper.conf" 644
  echo "    Add 'source = ~/.config/hypr/github-wallpaper.conf' to ~/.config/hypr/hyprland.conf"
fi

echo ""
if (( BACKUP_COUNT > 0 )); then
  echo "Backup created ($BACKUP_COUNT file(s)): $BACKUP_DIR"
  echo "To restore: $0 --restore \"$BACKUP_DIR\""
  echo "         or $BACKUP_DIR/restore.sh"
  echo ""
fi
if (( PRESERVED_COUNT > 0 )); then
  echo "Note: $PRESERVED_COUNT existing differing file(s) were preserved."
  echo "      Re-run with --replace to back them up and install the repository versions."
  echo ""
fi

echo "Installation complete!"
echo "Next steps:"
echo "  1. Edit $CONFIG_DIR/.env with your GitHub username and token."
echo "  2. Run: $INSTALL_DIR/run.sh"
if command -v omarchy >/dev/null 2>&1; then
  echo "  3. Apply the theme: omarchy theme set \"Github Green\""
  echo "     The ezer.github-wallpaper plugin draws the calendar inside the Omarchy shell."
else
  echo "  3. Start the widget: systemctl --user start github-wallpaper-widget.service"
fi
