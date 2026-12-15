#!/usr/bin/env bash
# Ensure ~/.gitconfig includes the chezmoi-managed XDG git config.
# Git only reads ~/.gitconfig OR ~/.config/git/config (not both).
# By injecting an [include], Chef/devpod/system defaults in ~/.gitconfig
# are preserved and our settings override via last-value-wins.
#
# Runs before any file is applied: once ~/.gitconfig exists, `git config
# --global` from other tools (the devpod's git-ai service) writes there rather
# than into the chezmoi-managed XDG file.

set -euo pipefail

# shellcheck source=/dev/null
source "${CHEZMOI_SOURCE_DIR:-$(chezmoi source-path)}/../scripts/lib/common.sh"

GITCONFIG="$HOME/.gitconfig"
INCLUDE_PATH="~/.config/git/config"
INCLUDE_LINE="	path = $INCLUDE_PATH"

# Create ~/.gitconfig if it doesn't exist
touch "$GITCONFIG"

# Add include if not already present
if ! grep -qF "$INCLUDE_PATH" "$GITCONFIG" 2>/dev/null; then
    log "Adding include for $INCLUDE_PATH to ~/.gitconfig"
    printf '\n[include]\n%s\n' "$INCLUDE_LINE" >> "$GITCONFIG"
fi
