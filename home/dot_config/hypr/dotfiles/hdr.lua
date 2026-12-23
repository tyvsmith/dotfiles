-- Borrow the local display for HDR games. Punktfunk owns its virtual outputs.
local launch = require("hypr.dotfiles.launch_options")
local M = {}

-- Use a named DP-1 desktop rule so partial updates inherit its geometry.
local function eligible(monitor)
  return monitor and monitor.name == "DP-1"
end

function M.setup()
  local previous, requested
  local runtime = assert(os.getenv("XDG_RUNTIME_DIR"))
  local instance = assert(os.getenv("HYPRLAND_INSTANCE_SIGNATURE"))
  local path = runtime .. "/hypr/" .. instance .. "/hdr-launches"
  local owners = {}
  local file = io.open(path, "r")
  if file then
    for line in file:lines() do
      previous = line:match("^previous (%S+)$") or previous
      local pid, started = line:match("^(%d+) (%d+)$")
      if pid then owners[tonumber(pid)] = started end
    end
    file:close()
  end

  local function save()
    local out = assert(io.open(path .. ".tmp", "w"))
    if previous then assert(out:write("previous ", previous, "\n")) end
    for pid, started in pairs(owners) do
      assert(out:write(string.format("%d %s\n", pid, started)))
    end
    assert(out:close())
    assert(os.rename(path .. ".tmp", path))
  end

  local function wanted()
    local changed = false
    for pid, started in pairs(owners) do
      if launch.process_start(pid) ~= started then
        owners[pid], changed = nil, true
      end
    end
    if changed then save() end
    if next(owners) then return true end
    -- Unwrapped launches can opt in too, but only while their local windows exist.
    for _, window in ipairs(hl.get_windows()) do
      local monitor, workspace = window.monitor, window.workspace
      if window.mapped and not window.hidden and eligible(monitor)
        and workspace and workspace.id and workspace.id > 0 then
        local options = launch.read(window.pid)
        if options and options.hdr then return true end
      end
    end
    return false
  end

  local function awake_output()
    for _, monitor in ipairs(hl.get_monitors()) do
      if eligible(monitor) and monitor.enabled and monitor.dpms_status then return monitor end
    end
  end

  local controller = {}
  function controller.reconcile()
    local enabled = wanted()
    if not enabled and not previous then return end
    local monitor = awake_output()
    if not monitor or not monitor.cm then return end

    if not previous then
      previous = monitor.cm
      save()
    end
    -- Rules commit asynchronously. Supersede a pending rule even when the
    -- visible preset still matches the new target.
    local target = enabled and "hdr" or previous
    if monitor.cm ~= target or (requested ~= target and previous ~= "hdr") then
      hl.monitor({ output = monitor.name, cm = target })
      requested = target
    elseif not enabled then
      previous, requested = nil, nil
      save()
    end
  end

  function controller.ready()
    local monitor = awake_output()
    return monitor ~= nil and monitor.cm == "hdr"
  end

  function controller.acquire(pid)
    local started = assert(launch.process_start(pid), "HDR launch process is unavailable")
    owners[pid] = started
    save()
    controller.reconcile()
  end

  function controller.release(pid)
    owners[pid] = nil
    save()
    controller.reconcile()
  end

  for _, event in ipairs({ "config.reloaded", "monitor.added", "window.open",
    "window.destroy", "window.move_to_workspace" }) do
    hl.on(event, controller.reconcile)
  end
  -- No documented DPMS event: also covers missed exits and actual-state drift.
  hl.timer(controller.reconcile, { timeout = 1000, type = "repeat" })
  return controller
end

return M
