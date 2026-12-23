#!/usr/bin/env python3
"""Keep Omarchy's entrypoint, with one personal import before display toggles."""
import os
from pathlib import Path
import re
import sys

omarchy = Path(os.environ.get("OMARCHY_PATH") or "/usr/share/omarchy")
base = sys.stdin.read() or (omarchy / "config/hypr/hyprland.lua").read_text()
# Remove only the original generated comments, preserving any local edits.
base = base.replace("""-- ScrollOverview settings, also editable through its Omarchy panel.
require("hypr.hlsovpp")

""", "").replace("""-- Load settings written by OmaControl (omacontrol:managed).
-- It belongs above the toggles below: those turn the laptop
-- display off with a monitor rule, and a rule of ours read
-- afterwards would replace it and put the display back on.
require("hypr.omacontrol")

""", "")
monitor, toggles = "hypr.monitors", "default.hypr.toggles"
personal = {"hypr.personal", "hypr.windows", "hypr.hlsovpp", "hypr.omacontrol"}
anchors = []
output = []

for line in base.splitlines(keepends=True):
    code = line.partition("--")[0].strip()
    match = re.fullmatch(r"""require\s*\(\s*["']([\w.]+)["']\s*\)\s*;?""", code)
    module = match[1] if match else None
    if module in personal or code == 'launch_policy = require("hypr.launch_policy").setup()':
        continue
    if module in (monitor, toggles):
        anchors.append(module)
    if module == toggles:
        # OmaControl checks for its literal import on every save.
        output.append('require("hypr.personal") -- loads require("hypr.omacontrol")\n')
    output.append(line)

if anchors != [monitor, toggles]:
    sys.exit("Expected one monitor import before one toggle import in hyprland.lua")
sys.stdout.writelines(output)
