#!/bin/bash

command -v topgrade >/dev/null 2>&1 || exit 0

# Omarchy owns system and mise updates; gcloud, antigravity-cli, cursor-cli and
# claude-code are package-managed (agy's self-update fails on its root-owned
# /usr/lib dir, cursor-agent's installs a second copy plus a `cursor` shim in
# ~/.local that topgrade then mistakes for the Cursor IDE, and claude's is
# disabled by the package). The containers step pulls every local image,
# including ones that were only ever built here.
printf '\n── Topgrade — updating additional tools ──\n'
args=(--disable system mise gcloud antigravity_cli cursor_agent claude_code containers)
if [[ ${OMARCHY_UPDATE_UNATTENDED:-0} == 1 ]]; then
    args+=(--yes --no-ask-retry)
else
    # A Flatpak prompt otherwise parks the whole update until someone answers.
    args+=(--yes flatpak)
fi
exec topgrade "${args[@]}"
