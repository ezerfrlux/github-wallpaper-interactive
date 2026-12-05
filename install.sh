#!/bin/bash
# Installer for GitHub Interactive Wallpaper (Omarchy & Hyprland + Quickshell)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="$HOME/.local/share/github-wallpaper"
CONFIG_DIR="$HOME/.config/github-wallpaper"
SYSTEMD_DIR="$HOME/.config/systemd/user"
HYPR_DIR="$HOME/.config/hypr"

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
mkdir -p "$INSTALL_DIR/widget" "$INSTALL_DIR/cache" "$INSTALL_DIR/output"
cp "$REPO_DIR/github_wallpaper.py" "$INSTALL_DIR/"
cp "$REPO_DIR/run.sh" "$INSTALL_DIR/"
cp "$REPO_DIR/theme-active.sh" "$INSTALL_DIR/"
cp "$REPO_DIR/widget/shell.qml" "$INSTALL_DIR/widget/"
cp "$REPO_DIR/widget/WidgetContent.qml" "$INSTALL_DIR/widget/"
cp "$REPO_DIR/widget/start.sh" "$INSTALL_DIR/widget/"
chmod +x "$INSTALL_DIR/github_wallpaper.py" "$INSTALL_DIR/run.sh" "$INSTALL_DIR/theme-active.sh" "$INSTALL_DIR/widget/start.sh"

echo "==> Setting up configuration in $CONFIG_DIR..."
mkdir -p "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"
if [[ ! -f "$CONFIG_DIR/.env" ]]; then
  cp "$REPO_DIR/config/env.example" "$CONFIG_DIR/.env"
  chmod 600 "$CONFIG_DIR/.env"
  echo "    Created $CONFIG_DIR/.env (edit it with your GitHub username and token!)"
else
  echo "    Keeping existing $CONFIG_DIR/.env"
fi

if [[ ! -f "$CONFIG_DIR/widget.json" ]]; then
  cp "$REPO_DIR/config/widget.json.example" "$CONFIG_DIR/widget.json"
  chmod 644 "$CONFIG_DIR/widget.json"
fi

echo "==> Installing systemd user services..."
mkdir -p "$SYSTEMD_DIR"
cp "$REPO_DIR/systemd/github-wallpaper.service" "$SYSTEMD_DIR/"
cp "$REPO_DIR/systemd/github-wallpaper.timer" "$SYSTEMD_DIR/"
cp "$REPO_DIR/systemd/github-wallpaper-widget.service" "$SYSTEMD_DIR/"
systemctl --user daemon-reload
systemctl --user enable --now github-wallpaper.timer

if command -v omarchy >/dev/null 2>&1; then
  echo "==> Omarchy detected: installing Github Green theme, theme-set hook and shell plugin..."
  OMARCHY_THEMES_DIR="$HOME/.config/omarchy/themes"
  OMARCHY_HOOKS_DIR="$HOME/.config/omarchy/hooks/theme-set.d"
  OMARCHY_PLUGIN_DIR="$HOME/.config/omarchy/plugins/ezer.github-wallpaper"
  mkdir -p "$OMARCHY_THEMES_DIR/github-green/backgrounds" "$OMARCHY_HOOKS_DIR" "$OMARCHY_PLUGIN_DIR"
  cp -r "$REPO_DIR/themes/github-green/"* "$OMARCHY_THEMES_DIR/github-green/"
  cp "$REPO_DIR/omarchy-hook/github-wallpaper" "$OMARCHY_HOOKS_DIR/github-wallpaper"
  chmod +x "$OMARCHY_HOOKS_DIR/github-wallpaper"

  # The calendar is drawn inside the running Omarchy shell by this plugin,
  # instead of a second Quickshell process.
  cp "$REPO_DIR/omarchy-plugin/manifest.json" \
     "$REPO_DIR/omarchy-plugin/Service.qml" \
     "$REPO_DIR/omarchy-plugin/Wallpaper.qml" \
     "$OMARCHY_PLUGIN_DIR/"
  mkdir -p "$OMARCHY_PLUGIN_DIR/i18n"
  cp "$REPO_DIR/omarchy-plugin/i18n/"*.json "$OMARCHY_PLUGIN_DIR/i18n/"
  if command -v omarchy >/dev/null 2>&1; then
    omarchy plugin enable ezer.github-wallpaper >/dev/null 2>&1 || true
  fi

  # Retire the standalone layer; the plugin replaces it.
  systemctl --user disable --now github-wallpaper-widget.service 2>/dev/null || true

  mkdir -p "$HYPR_DIR"
  cp "$REPO_DIR/config/hypr/github-wallpaper.lua" "$HYPR_DIR/github-wallpaper.lua"
  echo "    Ensure ~/.config/hypr/hyprland.lua loads github-wallpaper.lua if not already configured."
else
  echo "==> Non-Omarchy Hyprland detected: installing Hyprland layer rules..."
  systemctl --user enable github-wallpaper-widget.service
  mkdir -p "$HYPR_DIR"
  cp "$REPO_DIR/config/hypr/github-wallpaper.conf" "$HYPR_DIR/github-wallpaper.conf"
  echo "    Add 'source = ~/.config/hypr/github-wallpaper.conf' to ~/.config/hypr/hyprland.conf"
fi

echo ""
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
