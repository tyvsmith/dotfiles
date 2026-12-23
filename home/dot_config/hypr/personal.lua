-- Register windows before starting policies. Panels can then override geometry
-- and VRR, while hdr.lua retains control of color mode.
require("hypr.windows")
launch_policy = require("hypr.launch_policy").setup()
require("hypr.hlsovpp")
require("hypr.omacontrol")
