#!/bin/bash
# Exit 0 on non-Omarchy systems, or on Omarchy when Github Green is active.
# Used as ExecCondition for github-wallpaper-widget.service so the layer is
# not started on top of another Omarchy theme after a reboot or login.
set -u

theme_file="$HOME/.local/state/omarchy/current/theme.name"
if [[ ! -e $theme_file ]]; then
  exit 0
fi
[[ -r $theme_file && $(<"$theme_file") == "github-green" ]]
