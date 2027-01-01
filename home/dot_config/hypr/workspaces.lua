-- Workspace numbers owned by monitors, i3 style, in place of Omarchy's
-- per-monitor 1-10 blocks (default/hypr/monitor-workspaces.lua).
--
-- Every number belongs to one monitor. Super + N goes to workspace N wherever
-- it is, taking the focus to its monitor. A new workspace opens on the monitor
-- that owns its number, or on the focused one while that monitor is unplugged.
-- Unplugging a monitor moves its workspaces to the one left, under the same
-- numbers; plugging it back in returns them.
--
-- The bar widget (~/.config/omarchy/plugins/mentor.workspaces) reads which
-- numbers each plugged-in monitor owns from STATE_FILE.

local paths = require("default.hypr.paths")
local columns = require("hypr.scrolling")

-- Monitors by connector or by "desc:" + the start of their description
-- (hyprctl monitors). The first number of each is where the monitor starts.
local OWNERS = {
  { monitor = "eDP-1", workspaces = { 1, 2, 3 } },
  { monitor = "desc:Xiaomi Corporation Mi Monitor", workspaces = { 4, 5, 6, 7, 8, 9, 10 } },
}

local STATE_DIR = paths.state_home .. "/hypr"
local STATE_FILE = STATE_DIR .. "/workspace-owners"

local M = { owners = OWNERS }

-- Omarchy renumbers workspaces into per-monitor blocks on every monitor change
-- and config reload. Its handlers call this through the module table, so
-- replacing it switches that off; its other functions stay in use.
if o.workspaces then
  o.workspaces.reconcile = function() end
end

for _, entry in ipairs(OWNERS) do
  for index, id in ipairs(entry.workspaces) do
    hl.workspace_rule({ workspace = tostring(id), monitor = entry.monitor, default = index == 1 })
  end
end

local function regular(workspace)
  return workspace and not workspace.special and workspace.id and workspace.id > 0
end

-- The plugged-in monitor matching an OWNERS entry. `gone` names one Hyprland
-- still lists while it reports the monitor's removal.
local function monitor_of(entry, gone)
  local monitor = hl.get_monitor(entry.monitor)
  if monitor and not monitor.is_mirror and monitor.name ~= gone then
    return monitor
  end
  return nil
end

-- The plugged-in monitor that owns a workspace number, or nil.
local function owner(id, gone)
  for _, entry in ipairs(OWNERS) do
    for _, owned in ipairs(entry.workspaces) do
      if owned == id then
        return monitor_of(entry, gone)
      end
    end
  end
  return nil
end

local function owned_by(monitor)
  for _, entry in ipairs(OWNERS) do
    local candidate = monitor_of(entry)
    if candidate and candidate.name == monitor.name then
      return entry.workspaces
    end
  end
  return {}
end

local function owns(monitor, id)
  local home_monitor = owner(id)
  return home_monitor ~= nil and home_monitor.name == monitor.name
end

-- One line per plugged-in monitor: its connector, then its numbers.
local function save(gone)
  local lines = {}
  for _, entry in ipairs(OWNERS) do
    local monitor = monitor_of(entry, gone)
    if monitor then
      local ids = {}
      for _, id in ipairs(entry.workspaces) do
        ids[#ids + 1] = tostring(id)
      end
      lines[#lines + 1] = monitor.name .. "\t" .. table.concat(ids, " ")
    end
  end
  local content = table.concat(lines, "\n") .. "\n"

  local current = io.open(STATE_FILE, "r")
  if current then
    local old = current:read("a")
    current:close()
    if old == content then
      return
    end
  end

  local file = io.open(STATE_FILE, "w")
  if not file then
    os.execute("mkdir -p " .. o.shell_quote(STATE_DIR))
    file = io.open(STATE_FILE, "w")
  end
  if file then
    file:write(content)
    file:close()
  end
end

-- Show a workspace on a monitor, bringing it over from another or creating it.
local function show(monitor, id)
  local workspace = hl.get_workspace(id)

  if workspace and workspace.monitor and workspace.monitor.name ~= monitor.name then
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
    workspace = hl.get_workspace(id)
  end

  if workspace then
    hl.get_monitor(monitor.name):set_workspace({ workspace = workspace.name })
  else
    hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
  end
end

-- Moving a monitor's visible workspace away leaves Hyprland to fill the gap
-- with any number, so put a monitor showing an empty workspace that isn't its
-- own back on the lowest of its own it holds, or its first.
local function settle(name)
  local monitor = hl.get_monitor(name)
  if not monitor or monitor.is_mirror then
    return false
  end

  local active = monitor.active_workspace
  if not regular(active) or owns(monitor, active.id) or (active.windows or 0) > 0 then
    return false
  end

  local best = nil
  for _, workspace in ipairs(hl.get_workspaces()) do
    if regular(workspace) and workspace.monitor and workspace.monitor.name == monitor.name
      and owns(monitor, workspace.id) and (not best or workspace.id < best) then
      best = workspace.id
    end
  end
  best = best or owned_by(monitor)[1]

  if not best then
    return false
  end
  show(monitor, best)
  return true
end

-- Send workspaces back to the monitors that own them (only to `only` when
-- given), and every monitor onto a workspace of its own.
function M.reconcile(only, gone)
  local focused_window = hl.get_active_window()
  local focused_monitor = hl.get_active_monitor()
  local focused_name = focused_monitor and focused_monitor.name
  local changed = false

  for _, workspace in ipairs(hl.get_workspaces()) do
    if regular(workspace) and workspace.monitor then
      local home_monitor = owner(workspace.id, gone)
      if home_monitor and home_monitor.name ~= workspace.monitor.name and (not only or home_monitor.name == only) then
        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(workspace.id), monitor = home_monitor.name }))
        changed = true
      end
    end
  end

  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name ~= gone and settle(monitor.name) then
      changed = true
    end
  end

  save(gone)

  if changed then
    if focused_window and hl.get_window("address:" .. focused_window.address) then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. focused_window.address }))
    elseif focused_name and focused_name ~= gone and hl.get_monitor(focused_name) then
      hl.dispatch(hl.dsp.focus({ monitor = focused_name }))
    end
  end
end

-- Move the active workspace to the monitor in a direction. It keeps its number
-- and stays there until its own monitor is plugged in again.
function M.move_to_monitor(direction)
  local function move()
    local workspace = hl.get_active_workspace()
    local target = hl.get_monitor(direction)
    local from = hl.get_active_monitor()
    if not regular(workspace) or not target or not from or target.name == from.name then
      return
    end

    local id = workspace.id
    hl.dispatch(hl.dsp.workspace.move({ monitor = target.name }))
    settle(from.name)
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
  end

  o.bind_expressions[move] = "o.owned_workspaces.move_to_monitor(" .. string.format("%q", direction) .. ")"
  return move
end

-- Move the focused window to a workspace. Its column stays as wide as it was.
function M.move_window(id, follow)
  local function move()
    columns.keep_width(hl.dsp.window.move({ workspace = tostring(id), follow = follow }))
  end

  o.bind_expressions[move] = string.format("o.owned_workspaces.move_window(%d, %s)", id, tostring(follow))
  return move
end

for workspace = 1, 10 do
  local key = "code:" .. tostring(workspace + 9)
  local id = tostring(workspace)
  o.rebind("SUPER + " .. key, "Switch to workspace " .. workspace, hl.dsp.focus({ workspace = id }))
  o.rebind("SUPER + SHIFT + " .. key, "Move window to workspace " .. workspace, M.move_window(workspace, true))
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. workspace, M.move_window(workspace, false))
end

o.rebind("SUPER + SHIFT + ALT + LEFT", "Move workspace to left monitor", M.move_to_monitor("l"))
o.rebind("SUPER + SHIFT + ALT + RIGHT", "Move workspace to right monitor", M.move_to_monitor("r"))
o.rebind("SUPER + SHIFT + ALT + UP", "Move workspace to up monitor", M.move_to_monitor("u"))
o.rebind("SUPER + SHIFT + ALT + DOWN", "Move workspace to down monitor", M.move_to_monitor("d"))

hl.on("hyprland.start", function()
  M.reconcile()
end)

hl.on("config.reloaded", function()
  save()
end)

hl.on("monitor.added", function(monitor)
  M.reconcile(monitor and monitor.name)
end)

-- Hyprland itself moves the workspaces of an unplugged monitor to another one.
-- It reports the removal from inside the monitor's teardown, where switching
-- workspaces can crash it (see Omarchy's monitor-workspaces.lua), so tidy up
-- once the teardown has returned.
hl.on("monitor.removed", function(monitor)
  local name = monitor and monitor.name
  hl.timer(function()
    for _, remaining in ipairs(hl.get_monitors()) do
      if remaining.name ~= name then
        settle(remaining.name)
      end
    end
    save(name)
  end, { type = "oneshot", timeout = 1 })
end)

o.owned_workspaces = M

return M
