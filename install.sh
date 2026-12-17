#!/usr/bin/env bash
# Sets up symlinks from dotfiles to their expected locations.
set -euo pipefail

REPO="$(cd "$(dirname "$0")" && pwd)"
# The personal lists (Brewfile, login items, apps to install by hand) live in the private repo.
PRIVATE="${DOTFILES_PRIVATE:-$HOME/projects/dotfiles-private}"

link() {
    local src="$1" dst="$2"
    mkdir -p "$(dirname "$dst")"
    if [ -e "$dst" ] && [ ! -L "$dst" ]; then
        echo "Backing up existing $dst → ${dst}.bak"
        mv "$dst" "${dst}.bak"
    fi
    ln -sfn "$src" "$dst"
    echo "  $dst → $src"
}

echo "Installing dotfiles symlinks..."
link "$REPO/.config"    "$HOME/.config"
link "$REPO/.claude"    "$HOME/.claude"
link "$REPO/.zshrc"     "$HOME/.zshrc"
link "$REPO/.tmux.conf" "$HOME/.tmux.conf"
link "$REPO/.hammerspoon" "$HOME/.hammerspoon"
for script in "$REPO"/.local/bin/*; do
    link "$script" "$HOME/.local/bin/$(basename "$script")"
done

if [ "$(uname -s)" = "Darwin" ]; then
    echo "Installing LaunchAgents..."
    for plist in "$REPO"/.config/launchd/*.plist; do
        [ -e "$plist" ] || continue
        label="$(basename "$plist" .plist)"
        target="$HOME/Library/LaunchAgents/$(basename "$plist")"
        link "$plist" "$target"
        launchctl bootout "gui/$UID/$label" 2>/dev/null || true
        launchctl bootstrap "gui/$UID" "$target"
    done
fi

if [ "${SKIP_BREW:-}" = "1" ]; then
    echo "Skipping brew bundle (SKIP_BREW=1)"
elif [ ! -f "$PRIVATE/Brewfile" ]; then
    echo "Skipping brew bundle: no Brewfile in $PRIVATE (clone dotfiles-private there first)"
elif command -v brew >/dev/null 2>&1; then
    echo "Installing Brewfile packages..."
    brew bundle --file="$PRIVATE/Brewfile"
else
    echo "  Skipping Brewfile — install Homebrew first: https://brew.sh"
fi

if [ "$(uname -s)" = "Darwin" ]; then
    echo "Installing the sudoers rule for the keep-awake cup (asks for your password)..."
    rule="$(mktemp)"
    sed "s/^USER /$USER /" "$REPO/macos/sudoers.d/pmset-disablesleep" > "$rule"
    if sudo visudo -cf "$rule" >/dev/null; then
        sudo install -m 0440 -o root -g wheel "$rule" /etc/sudoers.d/pmset-disablesleep
    else
        echo "  Skipped: the rule did not pass visudo"
    fi
    rm -f "$rule"

    echo "Adding login items..."
    items="$PRIVATE/macos/login-items.txt"
    [ -f "$items" ] || { echo "  Skipped: no $items"; items=/dev/null; }
    { grep -v '^#' "$items" || true; } | while IFS= read -r name; do
        [ -n "$name" ] || continue
        app=""
        for dir in /Applications "$HOME/Applications"; do
            [ -d "$dir/$name.app" ] && app="$dir/$name.app" && break
        done
        if [ -z "$app" ]; then
            echo "  $name: not installed, skipped"
            continue
        fi
        osascript -e "tell application \"System Events\" to if not (exists login item \"$name\") then make login item at end with properties {path:\"$app\", hidden:false}" >/dev/null
        echo "  $name"
    done
fi

cat <<EOF

Install by hand (Homebrew and the App Store cannot): see $PRIVATE/macos/by-hand.md
EOF

cat <<'EOF'

Not handled here (machine-local or private):
  ~/.gitconfig            — gitignored on purpose, write it per machine
  ~/.openai_api_key       — optional, read by .zshrc if present
  ~/.anthropic_api_key    — optional, read by .zshrc if present
  ~/.claude/CLAUDE.md     — run dotfiles-private/install.sh
  ~/.claude/skills        — run dotfiles-private/install.sh
  ~/.claude/hooks         — clone LiveNL/claude-tmux-hooks, then dotfiles-private/install.sh

Done.
EOF
