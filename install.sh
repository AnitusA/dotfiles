#!/usr/bin/env bash
# Omarchy + Glyph dotfiles installer.
# Symlinks config/ -> ~/.config/ and home/ -> ~/ , backs up anything replaced
# to ~/.dots-backup-<timestamp>/, installs the Glyph rice (pinned) + local patch.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GLYPH_DIR="$HOME/.local/share/glyph"
GLYPH_REPO="https://github.com/Nebelung-cloud/glyph-rice.git"
GLYPH_COMMIT="35aa0c357c9ba06468354f983157f9e84863f9dd" # pinned: glyph-local.patch targets this
BACKUP="$HOME/.dots-backup-$(date +%F_%H-%M-%S)"

DRY_RUN=0 WITH_THEMES=0 WITH_PACKAGES=0 SKIP_GLYPH=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --with-themes) WITH_THEMES=1 ;;
    --with-packages) WITH_PACKAGES=1 ;;
    --skip-glyph) SKIP_GLYPH=1 ;;
    -h|--help) echo "usage: $0 [--dry-run] [--with-themes] [--with-packages] [--skip-glyph]"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 1 ;;
  esac
done

run() {
  if [ "$DRY_RUN" = 1 ]; then printf '[dry-run] %s\n' "$*"; else printf '+ %s\n' "$*"; "$@"; fi
}
say() { printf '\n==> %s\n' "$*"; }

# link_item SRC DST — symlink SRC to DST, backing up any existing DST.
link_item() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
    echo "  ok (already linked): $dst"; return
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    run mkdir -p "$BACKUP/$(dirname "${dst#"$HOME"/}")"
    run mv "$dst" "$BACKUP/${dst#"$HOME"/}"
    echo "  backed up: $dst -> $BACKUP/${dst#"$HOME"/}"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
}

# ---------------------------------------------------------------- Glyph rice
if [ "$SKIP_GLYPH" = 0 ]; then
  say "Glyph rice -> $GLYPH_DIR"
  if [ ! -d "$GLYPH_DIR/.git" ]; then
    run git clone "$GLYPH_REPO" "$GLYPH_DIR"
    run git -C "$GLYPH_DIR" checkout "$GLYPH_COMMIT"
  else
    echo "  exists, keeping repo as-is"
  fi
  if [ -f "$DOTFILES/glyph-local.patch" ] && [ "$DRY_RUN" = 0 ]; then
    if git -C "$GLYPH_DIR" apply --check "$DOTFILES/glyph-local.patch" 2>/dev/null; then
      run git -C "$GLYPH_DIR" apply "$DOTFILES/glyph-local.patch"
    elif git -C "$GLYPH_DIR" apply --reverse --check "$DOTFILES/glyph-local.patch" 2>/dev/null; then
      echo "  local patch already applied"
    else
      echo "  WARNING: glyph-local.patch does not apply cleanly (upstream drift?)" >&2
    fi
  fi
  run bash "$GLYPH_DIR/install.sh" --links
fi

# ------------------------------------------------------------------- configs
say "Linking ~/.config/"
for item in "$DOTFILES"/config/*; do
  name="$(basename "$item")"
  case "$name" in
    omarchy|quickshell)
      # Partial overlays: link children so stock dirs (themes/, glyph links) survive.
      run mkdir -p "$HOME/.config/$name"
      for child in "$item"/*; do
        [ -e "$child" ] || continue
        link_item "$child" "$HOME/.config/$name/$(basename "$child")"
      done ;;
    *) link_item "$item" "$HOME/.config/$name" ;;
  esac
done

# Neovim follows the Omarchy theme via a generated file (gitignored in repo).
THEME_LUA="$HOME/.local/state/omarchy/current/theme/neovim.lua"
if [ -e "$THEME_LUA" ]; then
  link_item "$THEME_LUA" "$HOME/.config/nvim/lua/plugins/theme.lua"
fi

say "Linking home files"
for f in .bashrc .profile .zshrc; do
  [ -e "$DOTFILES/home/$f" ] && link_item "$DOTFILES/home/$f" "$HOME/$f"
done

# -------------------------------------------------------------------- themes
if [ "$WITH_THEMES" = 1 ]; then
  say "Omarchy themes (themes.txt)"
  while read -r tname turl; do
    case "$tname" in ''|'#'*) continue ;; esac
    if [ -d "$HOME/.config/omarchy/themes/$tname" ]; then
      echo "  ok: $tname"; continue
    fi
    run omarchy-theme-install "$turl"
  done < "$DOTFILES/themes.txt"
fi

# ------------------------------------------------------------------ packages
if [ "$WITH_PACKAGES" = 1 ]; then
  say "Packages (reference lists in packages/)"
  echo "  Explicit pacman packages: $(grep -c . "$DOTFILES/packages/pacman-explicit.txt")"
  echo "  AUR packages:             $(grep -c . "$DOTFILES/packages/aur.txt")"
  echo "  Not auto-installed: Omarchy/Glyph install their own set."
  echo "  Install the rest manually, e.g.: sudo pacman -S --needed \$(cat packages/pacman-explicit.txt)"
  echo "                                   yay  -S --needed \$(cat packages/aur.txt)"
fi

say "Done."
echo "Backups (replaced files): $BACKUP"
echo "Next: set git identity (not stored in this repo), pick theme: omarchy-theme-set Yuugure"
echo "Reload: hyprctl reload (Hyprland), omarchy-restart-waybar / -walker if you use them."
