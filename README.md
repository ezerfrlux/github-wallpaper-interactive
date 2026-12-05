![preview.png](/preview.png)
# GitHub Interactive Wallpaper

An interactive GitHub contribution calendar for **Omarchy** and any **Linux + Hyprland + Quickshell** desktop.

A clean dark backdrop with a subtle green glow sits behind the contribution calendar. The calendar itself is rendered by a focus-less layer above the wallpaper and below all normal windows: on **Omarchy 4.5+** it is an Omarchy shell plugin (`ezer.github-wallpaper`) running inside the long-lived `omarchy-shell` process; on other Quickshell desktops it uses the standalone widget. Hovering any day cell displays a tooltip with the exact commit/contribution count and date.

Data refreshes automatically at login and every 30 minutes via a `systemd` user timer (and from the Omarchy plugin while it is active)—without restarting the layer or flickering the screen.

![GitHub Interactive Wallpaper with the contributions calendar, repository cards and hover-ready grid](assets/screenshot.png)

---

## Features

- **Interactive hover tooltips:** Displays the exact contribution count and date for each of the last 365 days.
- **Zero-flicker updates:** The Python fetcher writes `~/.cache/github-wallpaper/contributions.json` atomically; Quickshell watches and reloads the JSON live.
- **Non-intrusive Wayland layer:** Lives in `WlrLayer.Bottom` with `WlrKeyboardFocus.None` and a pointer input `Region` mask restricted strictly to the grid rectangle—everywhere else on the desktop behaves as if the widget is not there.
- **No third-party Python dependencies:** Uses only Python's standard library + `rsvg-convert` (or `magick`) to render the backdrop PNG.
- **Offline resilience:** Caches the last successful GitHub GraphQL response and keeps the current wallpaper/widget intact if GitHub is unreachable.
- **Includes `Github Green` Omarchy theme:** Optional custom Omarchy theme (`themes/github-green/`) with matching `#39d353` accents, plus a `theme-set` hook so the calendar only shows while `Github Green` is active.
- **Omarchy shell plugin:** On Omarchy 4.5+ the interactive layer is a `service` plugin (`omarchy-plugin/`) inside `omarchy-shell`, so no second Quickshell process is needed; the plugin code hot-reloads with the shell.
- **Legacy `--static` mode:** Can also bake the entire calendar into a single static PNG wallpaper if preferred.

---

## Supported Linux Systems

This project works on **any Linux distribution** running **Wayland + Hyprland + Quickshell**, including:

| Distribution / Environment | Support Level | Wallpaper Backend |
|---|---|---|
| **Omarchy** (Arch-based) | First-class (with `Github Green` theme & hook) | `omarchy theme bg set` |
| **Arch Linux / CachyOS / EndeavourOS** | Full support | `swww`, `hyprpaper`, or `swaybg` |
| **Fedora** (Hyprland spin / COPR) | Full support | `swww`, `hyprpaper`, or `swaybg` |
| **NixOS** | Full support | `swww`, `hyprpaper`, or `swaybg` |
| **Ubuntu / Debian** (with Hyprland + Quickshell) | Full support | `swww`, `hyprpaper`, or `swaybg` |

> **Note:** X11, GNOME, KDE Plasma, and Sway (without Hyprland) are **not** supported because the widget relies on `hyprctl monitors -j`, Hyprland layer rules, and Quickshell's `WlrLayershell` (`Wayland`).

---

## Prerequisites

Install the required packages for your distribution before running the installer:

- **Core:** `python3`, `quickshell`, `hyprland` (`hyprctl`), `flock` (`util-linux`), `systemd`
- **SVG Renderer (pick one):** `librsvg` (`rsvg-convert`) **or** `imagemagick` (`magick`)
- **Fonts (recommended):** `JetBrainsMono Nerd Font` (`JetBrainsMono NF`) and `Noto Sans`
- **Wallpaper daemon (non-Omarchy only, pick one):** `swww`, `hyprpaper`, or `swaybg`

### Arch Linux / Omarchy

```bash
sudo pacman -S python librsvg util-linux ttf-jetbrains-mono-nerd noto-fonts
# Quickshell is pre-installed on Omarchy; on plain Arch, install quickshell from AUR/extra
# Non-Omarchy users also need a wallpaper daemon such as swww or hyprpaper:
sudo pacman -S swww
```

### Fedora

```bash
sudo dnf install python3 librsvg2-tools util-linux google-noto-sans-fonts
# Install hyprland, quickshell, and swww/hyprpaper via COPR (e.g. solopasha/hyprland)
```

---

## Step-by-Step Installation

### Option A: Quick Install (`install.sh`)

1. Clone the repository:
   ```bash
   git clone https://github.com/YOUR_USERNAME/github-wallpaper-interactive.git
   cd github-wallpaper-interactive
   ```
2. Run the installer:
   ```bash
   ./install.sh
   ```
3. Configure your GitHub credentials (see [Configure GitHub](#configure-github) below).
4. Run the initial fetch and apply the backdrop:
   ```bash
   ~/.local/share/github-wallpaper/run.sh
   ```
5. Enable the theme / start the layer:
   - **On Omarchy 4.5+:** the installer copies and enables `ezer.github-wallpaper` in `~/.config/omarchy/plugins/`. Apply the theme:
     ```bash
     omarchy theme set "Github Green"
     ```
     The calendar is drawn by the Omarchy shell plugin; no second Quickshell process or widget service is started. Also make sure `~/.config/hypr/hyprland.lua` loads `~/.config/hypr/github-wallpaper.lua`.
   - **On other Hyprland distros:**
     Add `source = ~/.config/hypr/github-wallpaper.conf` to `~/.config/hypr/hyprland.conf`, reload Hyprland, and start the widget:
     ```bash
     systemctl --user start github-wallpaper-widget.service
     ```

---

### Option B: Manual Step-by-Step Installation

1. **Copy application files:**
   ```bash
   mkdir -p ~/.local/share/github-wallpaper/widget ~/.local/share/github-wallpaper/{cache,output}
   cp github_wallpaper.py run.sh theme-active.sh ~/.local/share/github-wallpaper/
   cp widget/{shell.qml,WidgetContent.qml,start.sh} ~/.local/share/github-wallpaper/widget/
   chmod +x ~/.local/share/github-wallpaper/{github_wallpaper.py,run.sh,theme-active.sh} \
            ~/.local/share/github-wallpaper/widget/start.sh
   ```

2. **Create configuration files:**
   ```bash
   mkdir -p ~/.config/github-wallpaper
   chmod 700 ~/.config/github-wallpaper
   cp config/env.example ~/.config/github-wallpaper/.env
   chmod 600 ~/.config/github-wallpaper/.env
   cp config/widget.json.example ~/.config/github-wallpaper/widget.json
   ```

3. **Install Hyprland layer rules:**
   - **Omarchy (`hyprlua`):**
     ```bash
     cp config/hypr/github-wallpaper.lua ~/.config/hypr/github-wallpaper.lua
     ```
     Load it in `~/.config/hypr/hyprland.lua`.
   - **Standard Hyprland (`hyprlang`):**
     ```bash
     cp config/hypr/github-wallpaper.conf ~/.config/hypr/github-wallpaper.conf
     echo "source = ~/.config/hypr/github-wallpaper.conf" >> ~/.config/hypr/hyprland.conf
     ```

4. **Install `systemd` user units:**
   ```bash
   mkdir -p ~/.config/systemd/user
   cp systemd/*.service systemd/*.timer ~/.config/systemd/user/
   systemctl --user daemon-reload
   systemctl --user enable --now github-wallpaper.timer
   # Only needed on non-Omarchy systems; Omarchy uses the shell plugin:
   systemctl --user enable github-wallpaper-widget.service
   ```

5. **(Omarchy only) Install the `Github Green` theme, hook and shell plugin:**
   ```bash
   mkdir -p ~/.config/omarchy/themes/github-green ~/.config/omarchy/hooks/theme-set.d
   cp -r themes/github-green/* ~/.config/omarchy/themes/github-green/
   cp omarchy-hook/github-wallpaper ~/.config/omarchy/hooks/theme-set.d/github-wallpaper
   chmod +x ~/.config/omarchy/hooks/theme-set.d/github-wallpaper

   mkdir -p ~/.config/omarchy/plugins/ezer.github-wallpaper/i18n
   cp omarchy-plugin/{manifest.json,Service.qml,Wallpaper.qml} \
      ~/.config/omarchy/plugins/ezer.github-wallpaper/
   cp omarchy-plugin/i18n/*.json ~/.config/omarchy/plugins/ezer.github-wallpaper/i18n/
   omarchy plugin enable ezer.github-wallpaper
   ```

---

## Configure GitHub

1. Edit `~/.config/github-wallpaper/.env`:
   ```bash
   GH_USERNAME="octocat"
   GH_TOKEN="ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"
   ```
2. Create a Personal Access Token at <https://github.com/settings/tokens>:
   - **Classic token:** `read:user` scope is sufficient.
   - **Fine-grained token:** No extra scopes required for public contribution data.
3. Ensure permissions stay private:
   ```bash
   chmod 600 ~/.config/github-wallpaper/.env
   ```
4. Test it:
   ```bash
   ~/.local/share/github-wallpaper/run.sh
   ```

---

## Commands & Modes

```bash
# Normal update: fetch GitHub data, refresh widget JSON, and update backdrop if needed
~/.local/share/github-wallpaper/run.sh

# Render deterministic demo data (no GitHub token required)
~/.local/share/github-wallpaper/run.sh --demo --no-apply

# Force re-render and re-apply backdrop even if unchanged
~/.local/share/github-wallpaper/run.sh --force

# Re-apply the last rendered backdrop without calling the GitHub API
~/.local/share/github-wallpaper/run.sh --apply-only

# Legacy static mode: bake the calendar directly into a PNG wallpaper
# (stop github-wallpaper-widget.service first so the grid is not drawn twice)
~/.local/share/github-wallpaper/run.sh --static

# Generate a static preview PNG without modifying your active wallpaper or widget
~/.local/share/github-wallpaper/run.sh --preview ~/Pictures/gh-preview.png
```

### Optional: Instant refresh after `git push`

Add this wrapper to your `~/.bashrc` (or `~/.zshrc`) to automatically refresh the calendar 5 seconds after a successful `git push`:

```bash
git() {
  command git "$@"
  local status=$?
  if [[ $status -eq 0 && ${1:-} == "push" && " $* " != *" --dry-run "* && " $* " != *" --help "* ]]; then
    if [[ -x "$HOME/.local/share/github-wallpaper/run.sh" ]]; then
      (
        sleep 5
        "$HOME/.local/share/github-wallpaper/run.sh" >/dev/null 2>&1
      ) &
      disown 2>/dev/null || true
    fi
  fi
  return $status
}
```

---

## Customizing the Grid

Edit `~/.config/github-wallpaper/widget.json`:

```json
{
  "grid_width_factor": 0.80,
  "offset_x": 0,
  "offset_y": 0,
  "gap": 6
}
```

- `grid_width_factor`: Grid width as a fraction of screen width (`0.30`–`0.95`).
- `gap`: Spacing between cells in logical pixels (relative to the `1920x1200` design canvas).
- `offset_x`, `offset_y`: Shift the grid horizontally/vertically in logical pixels (negative moves left/up).
- `active_theme` (Omarchy plugin only): Theme slug required to show the layer; defaults to `github-green`. Set it to `""` to show the calendar on every theme.

Quickshell polls and watches `widget.json`, so changes appear within 5 seconds without restarting anything.

---

## How It Works

1. **`github_wallpaper.py`** queries GitHub's GraphQL `contributionsCollection` API, caches the raw response in `~/.local/share/github-wallpaper/cache/contributions.json`, and atomically writes `~/.cache/github-wallpaper/contributions.json` for the calendar layer.
2. **Backdrop rendering:** Detects monitor resolution via `hyprctl monitors -j`, renders a dark gradient + subtle green glow SVG, converts it to `backdrop_<WxH>.png`, and applies it via `omarchy theme bg set` (or `swww` / `hyprpaper` / `swaybg` on non-Omarchy setups). The Omarchy plugin also paints its backdrop in QML, so it does not depend on a PNG being applied.
3. **Interactive layer:** On Omarchy, `omarchy-plugin/Service.qml` is a `service` plugin that opens a `PanelWindow` per screen on `WlrLayer.Bottom`, with `WlrKeyboardFocus.None` and a `Region` input mask limited to the grid and repository cards. On other Quickshell desktops, `widget/shell.qml` + `widget/WidgetContent.qml` provide the same layer in a separate process.
4. **Automation:** `github-wallpaper.timer` refreshes data every 30 minutes; the Omarchy plugin refreshes it while visible and hides outside `github-green`. The `theme-set` hook retires the old standalone service and reapplies the backdrop when needed.

---

## Service Management & Troubleshooting

```bash
# Check timer and data refresh logs
systemctl --user status github-wallpaper.timer
journalctl --user -u github-wallpaper.service -n 50 --no-pager

# Check the Omarchy plugin and shell logs
omarchy plugin list --json | jq '.[] | select(.id == "ezer.github-wallpaper")'
qs log -p "$OMARCHY_PATH/shell" --tail 100

# Validate the plugin after editing it
omarchy plugin validate ~/.config/omarchy/plugins/ezer.github-wallpaper
qmllint -I "$OMARCHY_PATH/shell" \
  ~/.config/omarchy/plugins/ezer.github-wallpaper/Service.qml \
  ~/.config/omarchy/plugins/ezer.github-wallpaper/Wallpaper.qml

# On non-Omarchy systems only: check/restart the standalone widget
systemctl --user status github-wallpaper-widget.service
journalctl --user -u github-wallpaper-widget.service -n 50 --no-pager
systemctl --user restart github-wallpaper-widget.service
```

---

## Repository Structure

```text
github-wallpaper-interactive/
├── github_wallpaper.py           # GitHub GraphQL fetcher + backdrop renderer
├── run.sh                        # Serialized wrapper script
├── theme-active.sh               # Omarchy theme gate (exits 0 on non-Omarchy)
├── install.sh                    # Automated installer
├── widget/
│   ├── shell.qml                 # Quickshell WlrLayer.Bottom surface + file watchers
│   ├── WidgetContent.qml         # Calendar grid, labels, legend, hover tooltips
│   └── start.sh                  # flock-guarded Quickshell launcher
├── config/
│   ├── env.example               # Fake .env template
│   ├── widget.json.example       # Default grid layout config
│   └── hypr/
│       ├── github-wallpaper.conf # Hyprland rules (standard hyprlang)
│       └── github-wallpaper.lua  # Hyprland rules (Omarchy hyprlua)
├── systemd/
│   ├── github-wallpaper.service
│   ├── github-wallpaper.timer
│   └── github-wallpaper-widget.service
├── omarchy-hook/
│   └── github-wallpaper          # Omarchy theme-set hook
├── omarchy-plugin/               # Omarchy 4.5+ service plugin (no second Quickshell)
│   ├── manifest.json
│   ├── Service.qml               # File watchers, refresh, theme gate and layer windows
│   ├── Wallpaper.qml             # Backdrop, calendar, cards, legend and tooltip
│   └── i18n/                     # Plugin strings (en, es)
├── themes/
│   └── github-green/             # Standalone Github Green Omarchy theme
├── LICENSE
└── README.md
```
