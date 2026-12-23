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
launch.process_start = function(pid) return starts[pid] end
launch.read = function(pid) return { hdr = pid == 30 } end
local monitor = { name = "DP-1", enabled = true, dpms_status = true, cm = "srgb" }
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
    assert(rule.output == "DP-1", "touch only the gaming output")
    for k in pairs(rule) do assert(k == "output" or k == "cm", "only change color mode") end
    changes[#changes + 1] = rule
    if deferred then pending = rule.cm else monitor.cm = rule.cm end
  end,
}
local function setup()
  return dofile("home/dot_config/hypr/dotfiles/hdr.lua").setup()
end
local controller = setup()
monitor.cm = "wide"
tick()
assert(#changes == 0, "idle desktop belongs to its monitor manager")
controller.acquire(10)
assert(monitor.cm == "hdr" and controller.ready(), "prepare local HDR before launch")
assert(stream.cm == "srgb" and other.cm == "srgb", "leave other displays unchanged")
controller.acquire(20)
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
monitor.cm = "hdr"
before = #changes
controller.acquire(10)
controller.release(10)
assert(#changes == before, "leave pre-existing HDR enabled")
monitor.cm = "srgb"
controller.acquire(10)
monitor.dpms_status = false
controller.release(10)
assert(monitor.cm == "hdr" and not controller.ready(), "defer restoration while asleep")
controller = setup()
monitor.dpms_status = true
tick()
assert(monitor.cm == "srgb", "restore on wake even after a reload")
windows = { { pid = 30, mapped = true, monitor = monitor, workspace = {} } }
events["window.open"]()
assert(monitor.cm == "srgb", "window without a workspace ID must not crash or enable HDR")
windows[1].workspace.id = 6
events["window.open"]()
assert(monitor.cm == "hdr", "unwrapped marked local window opts in")
windows[1].monitor = { name = "PF-1" }
tick()
assert(monitor.cm == "srgb", "stream windows must not enable local HDR")
windows = {}
controller.acquire(10)
starts[10] = nil
tick()
assert(monitor.cm == "srgb", "dead launcher must release HDR without an exit hook")
tick()
deferred = true
local function render()
  monitor.cm, pending = pending or monitor.cm, nil
  tick()
end
controller.acquire(20)
assert(not controller.ready(), "wait for the compositor to apply HDR")
controller.release(20)
render()
assert(monitor.cm == "srgb", "a launch timeout must cancel pending HDR")
controller.acquire(20)
render()
assert(controller.ready())
controller.release(20)
controller.acquire(20)
render()
assert(controller.ready(), "a relaunch must cancel pending restoration")
controller.release(20)
render()
assert(monitor.cm == "srgb", "a relaunch must retain the original desktop preset")
monitor.name, monitor.cm = "UNREGISTERED-1", "srgb"
connected = { monitor, stream }
assert(not controller.ready(), "no registered output available")
starts[10] = "100"
before = #changes
controller.acquire(10)
assert(#changes == before, "do not touch unregistered outputs regardless of their name")
controller.release(10)
assert(not pcall(controller.acquire, 99), "reject missing processes")
assert(not events["window.fullscreen"], "tracker must not enforce fullscreen")
os.getenv = getenv
assert(os.remove(runtime .. "/hypr/test/hdr-launches"))
assert(os.remove(runtime .. "/hypr/test"))
assert(os.remove(runtime .. "/hypr"))
assert(os.remove(runtime))
print("HDR prototype: launch ownership, reload, wake, PID reuse, and stream isolation passed")
