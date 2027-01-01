-- The swipe along the strip of columns on the scrolling layout. The strip
-- follows the fingers. A swipe that gets to another window, or a flick towards
-- one, focuses it and brings it into view just as Super + Left/Right does.
-- Otherwise the strip stays where the fingers leave it, past its ends as well:
-- the first, the last or the only window can be pulled to either side. A window
-- left close to a side of the screen sticks to it.
--
-- Hyprland's own scroll_move can't do that. Its layout puts the strip back at
-- the edge, or in the middle when it is narrower than the screen, each time it
-- places the windows. So the layout's strip stays as it is here, and all of the
-- workspace's windows are drawn to the side of it: a gap inside a window's place
-- that is wider on one side by what it is narrower on the other moves the window
-- and leaves its size alone.
--
-- Focusing another window, or using a column bind (hypr/scrolling.lua), puts the
-- windows back where the layout has them.

local SPEED = 2 -- how far the strip goes for the travel of the fingers
local INERTIA = 0.25 -- how long the strip goes on at the speed it had, in seconds
local FLICK = 800 -- the speed that makes it a flick to the next window, in pixels a second
local KEEP = 0.2 -- the part of the screen the strip never leaves
local STICKY = 0.1 -- how close to a side of the screen a window sticks to it, in parts of the screen

local M = {}

-- How far each workspace's windows are off their places, in pixels to the
-- right, and the window that had the focus then.
local shifts = {}
local swipe = nil

local function current_workspace()
  return hl.get_active_special_workspace() or hl.get_active_workspace()
end

local function shift(workspace, px)
  local gaps = hl.get_config("general.gaps_in")
  px = math.floor(px + 0.5)
  hl.workspace_rule({
    workspace = workspace.addressable_name,
    gaps_in = { top = gaps.top, bottom = gaps.bottom, left = gaps.left + px, right = gaps.right - px },
  })
end

-- Put a workspace's windows back in their places.
function M.release(workspace)
  workspace = workspace or current_workspace()
  if workspace and shifts[workspace.addressable_name] then
    shifts[workspace.addressable_name] = nil
    shift(workspace, 0)
  end
end

-- The windows in the strip, and its left and right end.
local function strip(workspace)
  local windows, left, right = {}, math.huge, -math.huge
  for _, window in ipairs(workspace:get_windows()) do
    local layout = window.layout
    if layout and layout.name == "scrolling" and layout.column then
      windows[#windows + 1] = window
      left = math.min(left, window.at.x)
      right = math.max(right, window.at.x + window.size.x)
    end
  end
  return windows, left, right
end

-- Where the windows at the ends of a strip that fills the screen have their
-- outer sides.
local function screen(monitor)
  local outer, inner = hl.get_config("general.gaps_out"), hl.get_config("general.gaps_in")
  local border, reserved = hl.get_config("general.border_size"), monitor.reserved or {}
  local width = (monitor.transform or 0) % 2 == 1 and monitor.height or monitor.width
  return monitor.x + (reserved.left or 0) + outer.left + inner.left + border,
    monitor.x + width / monitor.scale - (reserved.right or 0) - outer.right - inner.right - border
end

local function clamp(value, low, high)
  return math.max(low, math.min(high, value))
end

local function start()
  swipe = nil
  local workspace = current_workspace()
  if not workspace or not workspace.monitor then
    return
  end
  local windows, left, right = strip(workspace)
  if #windows == 0 then
    return
  end

  -- A fullscreen window has no gaps to move it by, so with one in the strip a
  -- swipe goes to the next column instead.
  local fullscreen = false
  for _, window in ipairs(windows) do
    fullscreen = fullscreen or window.fullscreen == 2
  end

  local held = shifts[workspace.addressable_name]
  local px = held and held.px or 0
  local screen_left, screen_right = screen(workspace.monitor)
  local keep = (screen_right - screen_left) * KEEP
  -- The shifts that bring either end of the strip to that side of the screen.
  local to_left, to_right = screen_left - (left - px), screen_right - (right - px)

  swipe = {
    workspace = workspace,
    px = px,
    min = screen_left + keep - (right - px),
    max = screen_right - keep - (left - px),
    flick_min = math.min(to_left, to_right),
    flick_max = math.max(to_left, to_right),
    left = screen_left,
    right = screen_right,
    speed = 0,
    travel = 0,
    fullscreen = fullscreen,
  }
end

local function update(event)
  if not swipe then
    return
  end

  local step = event.delta.x * SPEED
  local seconds = swipe.time and (event.time_ms - swipe.time) / 1000 or 0
  if seconds > 0 then
    swipe.speed = swipe.speed * 0.65 + step / seconds * 0.35
  end
  swipe.time = event.time_ms
  swipe.travel = swipe.travel + step

  if not swipe.fullscreen then
    swipe.px = clamp(swipe.px + step, swipe.min, swipe.max)
    shift(swipe.workspace, swipe.px)
  end
end

-- How far to go for the window nearest to a side of the screen to stick to it,
-- or 0 with none close enough.
local function to_side(windows, left, right)
  local best, reach = 0, (right - left) * STICKY
  for _, window in ipairs(windows) do
    for _, distance in ipairs({ left - window.at.x, right - (window.at.x + window.size.x) }) do
      if math.abs(distance) < reach then
        best, reach = distance, math.abs(distance)
      end
    end
  end
  return best
end

-- The window with the smallest cost, and of equals the one focused last. A cost
-- of nil leaves a window out.
local function pick(windows, cost)
  local best, best_cost
  for _, window in ipairs(windows) do
    local value = cost(window)
    if value and (not best or value < best_cost
      or (value == best_cost and window.focus_history_id < best.focus_history_id)) then
      best, best_cost = window, value
    end
  end
  return best
end

-- Focus a window and leave the cursor where it is.
local function focus(window)
  local no_warps = hl.get_config("cursor.no_warps")
  hl.config({ cursor = { no_warps = true } })
  hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
  hl.config({ cursor = { no_warps = no_warps } })
end

local function finish(event)
  local done = swipe
  if not done then
    return
  end

  if done.fullscreen then
    swipe = nil
    if math.abs(done.travel) > 100 then
      hl.dispatch(hl.dsp.layout(done.travel > 0 and "focus l" or "focus r"))
    end
    return
  end

  local workspace, px = done.workspace, done.px
  shift(workspace, px)
  hl.exec_scheduled_prop_refresh_immediately()

  -- Fingers that stopped before they left the touchpad have no speed.
  local speed = done.speed
  if event.cancelled or not done.time or event.time_ms - done.time >= 80 then
    speed = 0
  end
  local glide = clamp(px + speed * INERTIA, math.min(px, done.flick_min), math.max(px, done.flick_max)) - px

  local windows = strip(workspace)
  local current = pick(windows, function() return 0 end)
  local middle = (done.left + done.right) / 2 - glide
  local target = pick(windows, function(window)
    return math.max(window.at.x - middle, middle - window.at.x - window.size.x, 0)
  end)

  -- A flick too short to get there still goes to the next window, unless it
  -- only takes this one back from where an earlier swipe left it.
  if target and target.address == current.address and math.abs(speed) >= FLICK and speed * px > 0 then
    local index = current.layout.column.index + (speed > 0 and -1 or 1)
    target = pick(windows, function(window)
      return window.layout.column.index == index and 0 or nil
    end) or target
  end

  if target and target.address ~= current.address then
    shifts[workspace.addressable_name] = nil
    shift(workspace, 0)
    focus(target)
  elseif target then
    px = px + glide + to_side(windows, done.left - glide, done.right - glide)
    shift(workspace, px)
    if not target.active then
      focus(target)
    end
    shifts[workspace.addressable_name] = { px = px, window = target.address }
  end
  swipe = nil
end

M.gesture = { start = start, update = update, finish = finish }

hl.on("window.active", function(window)
  local workspace = window and window.workspace
  local held = workspace and shifts[workspace.addressable_name]
  if held and not swipe and not window.floating and window.address ~= held.window then
    M.release(workspace)
  end
end)

for _, event in ipairs({ "window.close", "window.fullscreen" }) do
  hl.on(event, function(window)
    if window and window.workspace and not window.floating and not swipe then
      M.release(window.workspace)
    end
  end)
end

return M
