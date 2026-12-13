# Omarchy + Glyph dotfiles

My day-to-day setup: [Omarchy](https://omarchy.org/) 4.x (Arch + Hyprland)
with the [Glyph rice](https://github.com/Nebelung-cloud/glyph-rice) (Hyprland-Lua +
Quickshell shell) on top, plus custom themes, Neovim (LazyVim) and dev-tool configs.
Plain git repo, no dotfile manager: `install.sh` symlinks everything into place.

## Install

On a fresh Omarchy install:

```sh
git clone https://github.com/AnitusA/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run        # preview, changes nothing
./install.sh --with-themes    # real install + Omarchy themes from themes.txt
```

What it does:

1. Clones Glyph to `~/.local/share/glyph` (pinned commit, see below), UI-only
   via its `install.sh --links`, and applies `glyph-local.patch`.
2. Symlinks `config/*` → `~/.config/*` and `home/*` → `~/`
   (children only for `omarchy/` and `quickshell/`, so stock subdirs survive).
   Anything replaced is backed up to `~/.dots-backup-<timestamp>/`.
3. Optional: themes (`--with-themes`), package lists are reference only
   (`packages/pacman-explicit.txt`, `packages/aur.txt` — Omarchy/Glyph install theirs).

Then: `git config user.name/email …` (not stored here), `omarchy-theme-set Yuugure`,
re-login / `hyprctl reload`. For Glyph's packages, services and SDDM theme on a
truly fresh machine, also run `~/.local/share/glyph/install.sh` (full mode).

## What's inside

| Path | What |
|---|---|
| `config/hypr`, `config/kitty`, `config/fish`, `config/qtengine`, starship/btop/fastfetch/cava | Provided by **Glyph** (symlinked by its installer), not copied here |
| `glyph-local.patch` | My 3 local Glyph changes: Super+B browser / Super+Tab altar keybinds, launcher-open shortcut, `ear` Bluetooth python fix |
| `config/quickshell/{bar,bin,dock-search}` | Omarchy Quickshell bar overlay |
| `config/waybar` | Waybar config + themes |
| `config/omarchy` | `shell.json/toml`, hooks (incl. `omazed` theme hook), extensions, branding |
| `themes.txt` | Omarchy themes to install (current: Yuugure) — wallpaper-heavy theme repos are cloned from upstream, not vendored |
| `config/nvim` | LazyVim, incl. ClaudeCode/Sidekick/Avante/Copilot extras (`lazy-lock.json` pins plugins) |
| `config/opencode` | OpenCode config only (no `node_modules`, accounts or auth) |
| `config/{alacritty,ghostty,foot,zed,tmux,lazygit,lazydocker,mise,mpv,herdr,wireplumber,git,…}` | App/dev-tool configs |
| `home/` | `.bashrc`, `.profile`, `.zshrc` |

Excluded on purpose: secrets and auth state (browser/1Password/gh/AI-CLI
accounts), caches, `node_modules`, upgrade `*.bak` files, theme wallpapers
(343 MB — reinstall via `themes.txt`), and git identity (`user.name/email`
scrubbed from `config/git/config`).

## Updating this repo after changing config

Live configs are symlinks into this repo, so edits land here directly —
except Glyph files, which live in the Glyph clone. After changing those:

```sh
git -C ~/.local/share/glyph diff > ~/dotfiles/glyph-local.patch
```

Regenerate package lists after installs: `pacman -Qqe > packages/pacman-explicit.txt`,
`pacman -Qqm > packages/aur.txt`.

## Notes

- Glyph pinned at `35aa0c3` (v0.4.0-pre); bump `GLYPH_COMMIT` in `install.sh`
  and regenerate the patch when moving upstream.
- `config/omarchy/hooks/theme-set` calls `omazed` — install/adjust if you
  don't use it.
