-- Borrow the local display for HDR games. Punktfunk owns its virtual outputs.
local launch = require("hypr.dotfiles.launch_options")
local M = {}

local function eligible(name)
  return name and name:match("^[%w_.:-]+$") and not name:match("^PF%-")
end

function M.setup()
  local previous, requested = {}, {}
  local runtime = assert(os.getenv("XDG_RUNTIME_DIR"))
  local instance = assert(os.getenv("HYPRLAND_INSTANCE_SIGNATURE"))
  local path = runtime .. "/hypr/" .. instance .. "/hdr-launches"
  local owners = {}
  local file = io.open(path, "r")
  if file then
    for line in file:lines() do
      local key, value, name = line:match("^(%S+) (%S+) (%S+)$")
      if eligible(name) then
        if key == "previous" then previous[name] = value
        elseif tonumber(key) then owners[tonumber(key)] = { started = value, output = name } end
      end
    end
    file:close()
  end

  local function save()
    local out = assert(io.open(path .. ".tmp", "w"))
    for name, cm in pairs(previous) do
      assert(out:write("previous ", cm, " ", name, "\n"))
    end
    for pid, owner in pairs(owners) do
      assert(out:write(string.format("%d %s %s\n", pid, owner.started, owner.output)))
    end
    assert(out:close())
    assert(os.rename(path .. ".tmp", path))
  end

  local function wanted()
    local outputs, changed = {}, false
    for pid, owner in pairs(owners) do
      if launch.process_start(pid) ~= owner.started then
        owners[pid], changed = nil, true
      else
        outputs[owner.output] = true
      end
    end
    if changed then save() end
    -- SCB children retain their launch output. Unwrapped windows follow their monitor.
    for _, window in ipairs(hl.get_windows()) do
      local monitor, workspace = window.monitor, window.workspace
      if window.mapped and not window.hidden and monitor and eligible(monitor.name)
        and workspace and workspace.id and workspace.id > 0 then
        local options = launch.read(window.pid)
        if options and options.hdr then
          local name = options.hdr_output or monitor.name
          if eligible(name) then outputs[name] = true end
        end
      end
    end
    return outputs
  end

  local function update(monitor, enabled)
    local name = monitor.name
    if not enabled and not previous[name] then return end
    if not monitor.enabled or not monitor.dpms_status or not monitor.cm then return end
    if not previous[name] then
      previous[name] = monitor.cm
      save()
    end
    -- Supersede pending rules even if the visible preset still matches.
    local target = enabled and "hdr" or previous[name]
    if monitor.cm ~= target or (requested[name] ~= target and previous[name] ~= "hdr") then
      hl.monitor({ output = name, cm = target })
      requested[name] = target
    elseif not enabled then
      previous[name], requested[name] = nil, nil
      save()
    end
  end

  local controller = {}
  function controller.reconcile()
    local outputs = wanted()
    if not next(outputs) and not next(previous) then return end
    for _, monitor in ipairs(hl.get_monitors()) do
      update(monitor, outputs[monitor.name])
    end
  end

  function controller.ready(name)
    for _, monitor in ipairs(hl.get_monitors()) do
      if monitor.name == name and eligible(name) then
        return monitor.enabled and monitor.dpms_status and monitor.cm == "hdr"
      end
    end
    return false
  end

  function controller.acquire(pid, name)
    assert(eligible(name), "expected a local HDR output")
    local started = assert(launch.process_start(pid), "HDR launch process is unavailable")
    owners[pid] = { started = started, output = name }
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
