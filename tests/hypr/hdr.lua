-- Offline prototype smoke test; state files live only in a temporary runtime.
package.path = "home/dot_config/?.lua;" .. package.path
local runtime = os.tmpname()
assert(os.remove(runtime))
assert(os.execute("mkdir -p " .. string.format("%q", runtime .. "/hypr/test")))
local getenv = os.getenv
os.getenv = function(key)
  if key == "XDG_RUNTIME_DIR" then return runtime end
  if key == "HYPRLAND_INSTANCE_SIGNATURE" then return "test" end
  return getenv(key)
end
local launch = require("hypr.dotfiles.launch_options")
local starts = { [10] = "100", [20] = "200" }
local env, state = "HYPR_HDR=1\0", "S"
launch.read_proc = function(pid, file)
  if pid == 30 and file == "environ" then return env end
  if file == "stat" and starts[pid] then
    -- /proc stat allows parentheses in the name. Start time is field 22.
    return pid .. " (game (x) y) " .. state .. string.rep(" 7", 18) .. " " .. starts[pid] .. " 0 0\n"
  end
end
local monitor = { name = "HDMI-A-2", enabled = true, dpms_status = true, cm = "srgb" }
local other = { name = "DP-9", enabled = true, dpms_status = true, cm = "srgb" }
local stream = { name = "PF-1", enabled = true, dpms_status = true, cm = "srgb" }
local connected = { monitor, other, stream }
local windows, changes, events, tick = {}, {}, {}
local deferred, pending
hl = {
  get_windows = function() return windows end,
  get_monitors = function() return connected end,
  on = function(event, callback) events[event] = callback end,
  timer = function(callback) tick = callback end,
  monitor = function(rule)
    assert(rule.output ~= stream.name, "never configure a stream")
    for k in pairs(rule) do assert(k == "output" or k == "cm", "only change color mode") end
    changes[#changes + 1] = rule
    if deferred then pending = rule.cm else
      local output = rule.output == monitor.name and monitor or other
      assert(output.name == rule.output)
      output.cm = rule.cm
    end
  end,
}
local function setup()
  return dofile("home/dot_config/hypr/dotfiles/hdr.lua").setup()
end
local controller = setup()
monitor.cm = "wide"
tick()
assert(#changes == 0, "idle desktop belongs to its monitor manager")
controller.acquire(10, monitor.name)
assert(monitor.cm == "hdr" and controller.ready(monitor.name), "prepare local HDR before launch")
assert(stream.cm == "srgb" and other.cm == "srgb", "leave other displays unchanged")
controller.acquire(20, monitor.name)
controller.release(10)
assert(monitor.cm == "hdr", "one exit must not reset another game's HDR")
monitor.cm = "srgb"
controller = setup()
events["config.reloaded"]()
assert(monitor.cm == "hdr", "reload must recover a live launch without windows")
monitor.dpms_status, monitor.cm = false, "srgb"
local before = #changes
tick()
assert(#changes == before, "never wake a sleeping monitor")
monitor.dpms_status = true
tick()
assert(monitor.cm == "hdr", "restore actual state after wake")
starts[20] = "201"
tick()
assert(monitor.cm == "wide", "restore the pre-game mode across reload and PID reuse")
tick() -- confirm restoration before changing the desktop preset
controller = setup() -- a finished request must not survive reload
monitor.cm = "hdr"
before = #changes
controller.acquire(10, monitor.name)
controller.release(10)
assert(#changes == before, "leave pre-existing HDR enabled")
monitor.cm = "srgb"
controller.acquire(10, monitor.name)
monitor.dpms_status = false
controller.release(10)
assert(monitor.cm == "hdr" and not controller.ready(monitor.name), "defer restoration while asleep")
controller = setup()
monitor.dpms_status = true
tick()
assert(monitor.cm == "srgb", "restore on wake even after a reload")
windows = { { pid = 30, mapped = true, monitor = monitor, workspace = {} } }
events["window.open"]()
assert(monitor.cm == "srgb", "window without a workspace ID must not crash or enable HDR")
windows[1].workspace.id = 6
env = "HYPR_HDR=0\0"
events["window.open"]()
assert(monitor.cm == "srgb", "opted-out windows must not enable HDR")
env = "HYPR_HDR=1\0"
events["window.open"]()
assert(monitor.cm == "hdr", "unwrapped marked local window opts in")
windows[1].monitor = { name = "PF-1" }
tick()
assert(monitor.cm == "srgb", "stream windows must not enable local HDR")
windows = {}
controller.acquire(10, monitor.name)
state = "Z"
tick()
assert(monitor.cm == "srgb", "dead launcher must release HDR without an exit hook")
tick()
state = "S"
deferred = true
local function render()
  monitor.cm, pending = pending or monitor.cm, nil
  tick()
end
controller.acquire(20, monitor.name)
assert(not controller.ready(monitor.name), "wait for the compositor to apply HDR")
controller.release(20)
render()
assert(monitor.cm == "srgb", "a launch timeout must cancel pending HDR")
controller.acquire(20, monitor.name)
render()
assert(controller.ready(monitor.name))
controller.release(20)
controller.acquire(20, monitor.name)
render()
assert(controller.ready(monitor.name), "a relaunch must cancel pending restoration")
pending = "srgb" -- reload drops the runtime rule before the visible preset changes
controller = setup()
events["config.reloaded"]()
render()
assert(monitor.cm == "hdr", "reload must not drop a live game out of HDR")
controller.release(20)
render()
assert(monitor.cm == "srgb", "a relaunch must retain the original desktop preset")
deferred = false
other.cm = "wide"
controller.acquire(10, other.name)
assert(controller.ready(other.name) and not controller.ready(monitor.name))
controller.acquire(20, monitor.name)
monitor.focused = true
controller = setup()
events["config.reloaded"]()
controller.release(10)
assert(other.cm == "wide" and monitor.cm == "hdr", "restore each output independently")
controller.release(20)
tick()
assert(monitor.cm == "srgb")
windows = { { pid = 30, mapped = true, monitor = other, workspace = { id = 1 } } }
tick()
assert(other.cm == "hdr" and monitor.cm == "srgb", "unwrapped window selects its monitor")
env = env .. "HYPR_HDR_OUTPUT=" .. monitor.name .. "\0"
tick()
assert(other.cm == "wide" and monitor.cm == "hdr", "SCB child keeps its selected output")
windows = {}
tick()
assert(monitor.cm == "srgb")
assert(not pcall(controller.acquire, 10, stream.name), "reject stream outputs")
assert(not pcall(controller.acquire, 99, other.name), "reject missing processes")
os.getenv = getenv
assert(os.remove(runtime .. "/hypr/test/hdr-launches"))
assert(os.remove(runtime .. "/hypr/test"))
assert(os.remove(runtime .. "/hypr"))
assert(os.remove(runtime))
print("HDR prototype: launch ownership, reload, wake, PID reuse, and stream isolation passed")
