# dotfiles

Personal configuration for Arch Linux.

## Contents

| Directory | Application |
| --- | --- |
| `alacritty/` | Alacritty terminal |
| `fontconfig/` | Font aliases (Adwaita Sans, Iosevka) |
| `git/` | Git config and aliases |
| `hypr/` | Hyprland, hyprlock, hyprpaper |
| `nvim/` | Neovim |
| `quickshell/` | Quickshell status bar, wallpaper, and Niri lock screen |
| `tmux/` | tmux |

## Usage

Install packages (Arch only):

```sh
./scripts/install.sh
```

Symlink the configs into place (honors `XDG_CONFIG_HOME`, backs up existing files):

```sh
./scripts/config.sh
```
