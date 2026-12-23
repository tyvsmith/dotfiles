#!/usr/bin/env python3
"""Keep Omarchy's entrypoint and migrations. Only supply our ordered imports."""
from pathlib import Path
import sys

base = sys.stdin.read() or Path('/usr/share/omarchy/config/hypr/hyprland.lua').read_text()
lines = base.splitlines()
imports = [line.strip() for line in lines]
monitors = 'require("hypr.monitors")'
toggles = 'require("default.hypr.toggles")'
panels = ['require("hypr.hlsovpp")', 'require("hypr.omacontrol")']
policy = ['require("hypr.windows")', 'launch_policy = require("hypr.launch_policy").setup()']

if [line for line in imports if line in (monitors, toggles)] != [monitors, toggles]:
    sys.exit('Expected one monitor import followed by one toggle import in hyprland.lua')

# A monitor rule after the toggles can re-enable a disabled laptop display.
# Start the launch policy only after monitor and window registration.
expected = [monitors] + panels + [toggles] + policy
if [line for line in imports if line in expected] == expected:
    sys.stdout.write(base)
else:
    lines = [line for line in lines if line.strip() not in panels + policy]
    at = next(i for i, line in enumerate(lines) if line.strip() == toggles)
    lines[at:at] = panels
    print('\n'.join(lines + policy))
