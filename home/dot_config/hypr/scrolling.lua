-- niri's way with windows on Hyprland's scrolling layout. The binds here work on
-- columns while the focused window is tiled on a scrolling workspace. On other
-- layouts, and for floating windows, they do what Omarchy's own binds do.
--
-- Loaded by hypr/bindings.lua; hypr/workspaces.lua uses keep_width from here.

local swipe = require("hypr.swipe")

local M = {}

-- A column bind. It starts from where the layout has the windows, wherever a
-- swipe left them. The Omarchy keybindings menu runs it by its Lua expression.
local function action(fn, expression)
  local function run()
    swipe.release()
    fn()
  end

  o.bind_expressions[run] = "o.columns." .. expression
  return run
end

-- The focused window's column and the window, or nil off the scrolling layout.
local function focused_column()
  local window = hl.get_active_window()
  local layout = window and window.layout
  if layout and layout.name == "scrolling" and layout.column then
    return layout.column, window
  end
  return nil
end

-- How wide the column is, or will be again once its window leaves fullscreen or
-- maximized: until then it spans the screen and only leaving tells.
local function own_width(column, window)
  local internal, client = window.fullscreen or 0, window.fullscreen_client or 0
  if internal == 0 then
    return column.width
  end

  hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = client, action = "set" }))
  local width = window.layout.column.width
  hl.dispatch(hl.dsp.window.fullscreen_state({ internal = internal, client = client, action = "set" }))
  return width
end

-- Run a dispatcher that puts the focused window in a new column, at the width
-- its column has now. Hyprland would give it scrolling.column_width, so that is
-- what changes for the moment of the move.
function M.keep_width(dispatcher)
  swipe.release()
  local column, window = focused_column()
  if not column then
    hl.dispatch(dispatcher)
    return
  end

  local default = hl.get_config("scrolling.column_width")
  hl.config({ scrolling = { column_width = own_width(column, window) } })
  hl.dispatch(dispatcher)
  hl.config({ scrolling = { column_width = default } })
end

-- Focus the neighbouring column and stop at the ends of the strip. Hyprland's
-- own focus goes on to the next monitor there, and finds no way out of a
-- fullscreen window.
function M.focus(direction)
  return action(function()
    if focused_column() then
      hl.dispatch(hl.dsp.layout("focus " .. direction))
    else
      hl.dispatch(hl.dsp.focus({ direction = direction }))
    end
  end, string.format("focus(%q)", direction))
end

-- Walk the window through the columns. Alone in its column, it joins the
-- neighbouring column at the bottom; sharing a column, it leaves for a column
-- of its own on that side, as wide as the one it left. Each press alternates:
-- into the column, then past it. Other layouts and floating windows swap.
function M.move_window(direction)
  local message = direction == "l" and "consume_or_expel prev" or "consume_or_expel next"

  return action(function()
    if focused_column() then
      M.keep_width(hl.dsp.layout(message))
    else
      hl.dispatch(hl.dsp.window.swap({ direction = direction }))
    end
  end, string.format("move_window(%q)", direction))
end

-- Move the whole column. Other layouts keep Omarchy's move into a group.
function M.move(direction)
  return action(function()
    if focused_column() then
      hl.dispatch(hl.dsp.layout("swapcol " .. direction))
    else
      hl.dispatch(hl.dsp.window.move({ into_group = direction }))
    end
  end, string.format("move(%q)", direction))
end

-- Change the column's width by a part of the screen. Hyprland's resize stops at
-- the edge of the screen, where the focused column often is; this one scrolls
-- the strip to make room. Other layouts and floating windows resize by `pixels`.
function M.resize(part, pixels)
  return action(function()
    if focused_column() then
      hl.dispatch(hl.dsp.layout(string.format("colresize %+.3f", part)))
    else
      hl.dispatch(hl.dsp.window.resize({ x = pixels, y = 0, relative = true }))
    end
  end, string.format("resize(%s, %s)", part, pixels))
end

-- The next of scrolling.explicit_column_widths (hypr/looknfeel.lua).
function M.cycle_width()
  return action(function()
    if focused_column() then
      hl.dispatch(hl.dsp.layout("colresize +conf"))
    end
  end, "cycle_width()")
end

-- Show the column's windows as tabs, or stack them again. Hyprland's tabs are a
-- window group, which takes one place in the column.
local function tab(column, window)
  local windows = column.windows
  hl.dispatch(hl.dsp.group.toggle())
  for index, other in ipairs(windows) do
    if other.address ~= window.address then
      window.group:add(other, math.min(index, window.group.size + 1))
    end
  end
  hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
end

local function untab(window)
  local members = window.group.members
  local position = 1
  for index, member in ipairs(members) do
    if member.address == window.address then
      position = index
    end
  end

  -- Each window taken out opens a column right after this one, so go backwards
  -- to have them there in order, and then pull them in from the top.
  for index = #members, 1, -1 do
    if index ~= position then
      window.group:remove(members[index])
    end
  end
  hl.dispatch(hl.dsp.group.toggle())
  hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
  for _ = 2, #members do
    hl.dispatch(hl.dsp.layout("consume"))
  end
  for _ = 2, position do
    hl.dispatch(hl.dsp.window.move({ direction = "d" }))
  end
end

function M.toggle_tabs()
  return action(function()
    local column, window = focused_column()
    if not column then
      hl.dispatch(hl.dsp.group.toggle())
    elseif window.group then
      untab(window)
    else
      tab(column, window)
    end
  end, "toggle_tabs()")
end

-- Move the window to the monitor in a direction (Omarchy's), keeping its width.
function M.move_window_to_monitor(direction)
  local move = o.workspaces.move_window_to_monitor(direction)
  return action(function()
    M.keep_width(move)
  end, string.format("move_window_to_monitor(%q)", direction))
end

o.columns = M

o.rebind("SUPER + LEFT", "Focus on left column", M.focus("l"))
o.rebind("SUPER + RIGHT", "Focus on right column", M.focus("r"))

o.rebind("SUPER + SHIFT + LEFT", "Move window to the left column", M.move_window("l"))
o.rebind("SUPER + SHIFT + RIGHT", "Move window to the right column", M.move_window("r"))
o.rebind("SUPER + ALT + LEFT", "Move column left", M.move("l"))
o.rebind("SUPER + ALT + RIGHT", "Move column right", M.move("r"))

o.rebind("SUPER + G", "Toggle tabs in the column", M.toggle_tabs())
o.bind("SUPER + R", "Cycle column width", M.cycle_width())

-- Super + - and Super + = (codes 20 and 21).
o.rebind("SUPER + code:20", "Shrink column", M.resize(-0.1, -100))
o.rebind("SUPER + code:21", "Expand column", M.resize(0.1, 100))
o.rebind("SUPER + ALT + code:20", "Shrink column a little", M.resize(-0.025, -25))
o.rebind("SUPER + ALT + code:21", "Expand column a little", M.resize(0.025, 25))
o.rebind("SUPER + CTRL + code:20", "Shrink column a lot", M.resize(-0.25, -300))
o.rebind("SUPER + CTRL + code:21", "Expand column a lot", M.resize(0.25, 300))

o.rebind("SUPER + SHIFT + CTRL + LEFT", "Move window to left monitor", M.move_window_to_monitor("l"))
o.rebind("SUPER + SHIFT + CTRL + RIGHT", "Move window to right monitor", M.move_window_to_monitor("r"))
o.rebind("SUPER + SHIFT + CTRL + UP", "Move window to up monitor", M.move_window_to_monitor("u"))
o.rebind("SUPER + SHIFT + CTRL + DOWN", "Move window to down monitor", M.move_window_to_monitor("d"))

return M
