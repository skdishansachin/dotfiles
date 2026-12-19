#!/usr/bin/env bash
set -euo pipefail

# Fresh-machine setup: packages, paru, and Brave Origin.

if ! command -v pacman >/dev/null 2>&1; then
  echo "error: pacman not found. This script is for Arch Linux only." >&2
  exit 1
fi

PACKAGES=(
  adwaita-fonts
  alacritty
  bash-completion
  cmake
  git
  less
  neovim
  noto-fonts
  noto-fonts-emoji
  niri
  ninja
  pacman-contrib
  pipewire
  pipewire-pulse
  playerctl
  qt6-declarative
  quickshell
  ripgrep
  tree-sitter-cli
  ttf-iosevka-nerd
  wireplumber
)

echo "Updating system..."
sudo pacman -Syu

echo "Installing packages..."
sudo pacman -S --needed "${PACKAGES[@]}"

echo "Installing Browser..."
sudo pacman -S --needed base-devel

tmpdir=$(mktemp -d)
git clone https://aur.archlinux.org/brave-origin-bin.git "$tmpdir/brave-origin"
(cd "$tmpdir/brave-origin" && makepkg -si)
rm -rf "$tmpdir"

echo "Done."
