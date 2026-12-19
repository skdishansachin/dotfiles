#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"

mkdir -p "$CONFIG_DIR"

ln -sf "$REPO_ROOT/alacritty"   "$CONFIG_DIR/alacritty"
ln -sf "$REPO_ROOT/fontconfig"  "$CONFIG_DIR/fontconfig"
ln -sf "$REPO_ROOT/git"         "$CONFIG_DIR/git"
ln -sf "$REPO_ROOT/niri"        "$CONFIG_DIR/niri"
ln -sf "$REPO_ROOT/nvim"        "$CONFIG_DIR/nvim"
ln -sf "$REPO_ROOT/quickshell"  "$CONFIG_DIR/quickshell"
