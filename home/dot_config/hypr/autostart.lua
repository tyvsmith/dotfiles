local function exec_on_start(command)
  hl.on("hyprland.start", function() hl.exec_cmd(command) end)
end

local startup_id = 0
local function tray_app_on_start(command)
  startup_id = startup_id + 1
  -- Retain a marked parent when Electron rewrites environ and changes scopes.
  exec_on_start("uwsm app -s b -t scope -u app-hypr-autostart-" .. startup_id
    .. ".scope -- env HYPR_AUTOSTART=1 sh -c 'wait-for-sni \"$@\"; exit $?' sh " .. command)
end

exec_on_start("hyprpm reload -n")

-- Wait for the tray watcher before Chromium initializes its tray integration.
tray_app_on_start("beeper")
tray_app_on_start("vesktop")
tray_app_on_start("flatpak run com.slack.Slack -b")
-- tray_app_on_start("steam")
tray_app_on_start("protonplus")
-- Its desktop autostart remains masked to prevent duplicate USB claims.
tray_app_on_start("flatpak run com.core447.StreamController -b")
tray_app_on_start("lan-mouse")

-- Omarchy loads this after monitors and before display toggles.
-- Panel rules can override geometry and VRR. hdr.lua retains control of color mode.
require("hypr.windows")
launch_policy = require("hypr.launch_policy").setup()
require("hypr.hlsovpp")
require("hypr.omacontrol")
