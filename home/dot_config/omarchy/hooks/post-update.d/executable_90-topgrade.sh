#!/bin/bash

command -v topgrade >/dev/null 2>&1 || exit 0

# Which steps run is the allowlist in ~/.config/topgrade.toml, so a bare
# `topgrade` does exactly what this hook does. Omarchy's update owns the rest.
printf '\n── Topgrade — updating additional tools ──\n'
if [[ ${OMARCHY_UPDATE_UNATTENDED:-0} == 1 ]]; then
    args=(--yes --no-ask-retry)
else
    # A Flatpak prompt otherwise parks the whole update until someone answers.
    args=(--yes flatpak)
fi
exec topgrade "${args[@]}"
