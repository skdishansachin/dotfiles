#!/usr/bin/env bash
set -euo pipefail

if ! command -v xbps-install >/dev/null 2>&1; then
  echo "error: xbps-install not found. This script is for Void Linux only." >&2
  exit 1
fi

PACKAGES=(
  adwaita-fonts
  alacritty
  bash-completion
  git
  neovim
  noto-fonts-emoji
  niri
  pipewire
  pipewire-pulse
  playerctl
  qt6-qtdeclarative
  quickshell
  tree-sitter
  iosevka
  wireplumber
)

echo "Updating system..."
sudo xbps-install -Su

echo "Installing packages..."
sudo xbps-install -S "${PACKAGES[@]}"

echo "Installing Brave..."
sudo xbps-install -S base-devel git
tmpdir=$(mktemp -d)
git clone --depth 1 https://github.com/void-linux/void-packages "$tmpdir/void-packages"
(cd "$tmpdir/void-packages" && ./xbps-src binary-bootstrap)
git clone --depth 1 https://github.com/soanvig/brave-bin "$tmpdir/void-packages/srcpkgs/brave-bin"
(cd "$tmpdir/void-packages" && ./xbps-src pkg brave-bin)
sudo xbps-install --repository "$tmpdir/void-packages/hostdir/binpkgs" brave-bin
rm -rf "$tmpdir"

echo "Done."   
