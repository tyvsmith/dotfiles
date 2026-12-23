package.path = "home/dot_config/?.lua;" .. package.path
local starts, rules, events = {}, {}, {}
local hdr = { acquire = function() end, release = function() end, ready = function() end }
package.loaded["hypr.dotfiles.hdr"] = { setup = function()
  starts.hdr = (starts.hdr or 0) + 1
  return hdr
end }
package.loaded["hypr.dotfiles.dnd"] = { setup = function() starts.dnd = (starts.dnd or 0) + 1 end }
local function noop() end
local bound = false
hl = {
  plugin = {}, config = noop, unbind = noop, curve = noop, animation = noop,
  get_loaded_plugins = function() return {} end,
  on = function(event, fn)
    if event == "hyprland.start" then return end
    assert(not events[event], "duplicate event handler: " .. event)
    events[event] = fn
  end,
  get_active_workspace = function() return { id = 1 } end,
  dispatch = function(action) rules[#rules + 1] = action end,
  dsp = { focus = function(action) return action end, layout = noop, window = { move = noop } },
}
o = { window = noop, rebind = noop, bind = function() bound = true end }
-- Keep optional plugins in the user's home out of the offline test.
local getenv = os.getenv
os.getenv = function(key) return key == "HOME" and "/dev/null" or getenv(key) end
local panel = false
package.preload["hypr.hlsovpp"] = function() panel = true end
local policy = require("hypr.dotfiles.launch_policy")
assert(next(starts) == nil and next(events) == nil, "declarations must not start trackers")
require("hypr.dotfiles")
os.getenv = getenv
assert(bound, "register personal key bindings")
assert(panel, "load the panel-owned overview settings")
assert(lan_mouse.enter and lan_mouse.leave, "publish LAN Mouse hooks")
assert(launch_policy == policy, "publish the launcher interface")
policy.setup()
assert(starts.hdr == 1 and starts.dnd == 1, "initialize each tracker once")
assert(policy.hdr == hdr, "expose HDR readiness and ownership through the policy")
assert(events["window.open"], "initialize placement")
local options = require("hypr.dotfiles.launch_options")
options.read = function() return {} end
options.is_startup = function() return false end
events["window.open"]({ address = "0x123", class = "Beeper", pid = 123,
  workspace = { id = 4 }, floating = false })
assert(#rules == 1 and rules[1].window == "address:0x123", "preserve managed app declarations")
print("Launch policy: deferred initialization, idempotence, HDR interface, and window registration passed")
