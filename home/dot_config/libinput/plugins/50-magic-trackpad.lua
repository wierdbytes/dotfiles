-- Smooth pointer and scrolling on a Magic Trackpad over Bluetooth.
--
-- The trackpad samples the fingers every 11.25 ms, but some 7-10% of the
-- packets arrive one slot late: nothing for 22.5 ms, then two packets 1.5 ms
-- apart. The positions are fine, only their timing is not. libinput takes the
-- second packet for a touch jump and throws its movement away, so moving and
-- scrolling hitch about once a second. 89 packets/s also don't divide evenly
-- over the frames of a 120 Hz display.
--
-- This plugin puts the samples back on the trackpad's own clock and plays the
-- finger's path at a steady 240 Hz, `delay` behind real time, predicting it
-- for a moment when a packet is late. A finger that rests is held still, so
-- the pointer doesn't creep.
--
-- Installed to /etc/libinput/plugins by chezmoi; Hyprland loads it at login.
-- API: https://wayland.freedesktop.org/libinput/doc/latest/lua-plugins.html
-- Test: tests/trackpad/run.sh

libinput:register({ 1 })

local PERIOD = 11250 -- µs between the trackpad's samples
local TICK = 4167 -- µs between the frames we send
local DELAY = 7000 -- µs behind the trackpad's clock
local PREDICT = 18000 -- µs to predict past the last sample at most
local BLEND = 8000 -- µs time constant to blend out a wrong prediction
local IDLE = 60000 -- µs without packets before the ticks stop

-- Rest: a finger that moved less than REST_MM in REST_TIME is held until it
-- gets RELEASE_MM away.
local REST_MM = 0.10
local REST_TIME = 120000
local RELEASE_MM = 0.20

local X, Y = evdev.ABS_MT_POSITION_X, evdev.ABS_MT_POSITION_Y
local SLOT, ID = evdev.ABS_MT_SLOT, evdev.ABS_MT_TRACKING_ID
local devices = {}
local next_tick = nil

local function round(v) return math.floor(v + 0.5) end

-- When the trackpad took the sample that arrived at `now`. Packets are never
-- early, so an early one moves the clock; lateness only pulls it slowly.
local function sample_time(d, now)
  local t = d.clock and d.clock + PERIOD
  if not t or t > now or now - t > 2 * PERIOD then
    t = now
  else
    t = t + (now - t) * 0.05
  end
  d.clock = t
  return t
end

-- Where the finger was at `t`, from its last samples.
local function path(touch, t)
  local s = touch.samples
  local n = #s
  local last = s[n]
  if n == 1 then return last.x, last.y end
  if t >= last.t then
    local prev = s[n - 1]
    local k = math.min(t - last.t, PREDICT) / (last.t - prev.t)
    return last.x + (last.x - prev.x) * k, last.y + (last.y - prev.y) * k
  end
  for i = n - 1, 1, -1 do
    local a, b = s[i], s[i + 1]
    if t >= a.t then
      local k = (t - a.t) / (b.t - a.t)
      return a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k
    end
  end
  return s[1].x, s[1].y
end

-- The path without the step a new sample puts in it.
local function smooth_path(touch, now)
  local x, y = path(touch, now - DELAY)
  local k = math.exp(-(now - touch.err_t) / BLEND)
  return x + touch.err_x * k, y + touch.err_y * k
end

local function add_sample(touch, t, now)
  local x, y = smooth_path(touch, now)
  local s = touch.samples
  if t <= s[#s].t then t = s[#s].t + 1 end
  s[#s + 1] = { t = t, x = touch.x, y = touch.y }
  if #s > 4 then table.remove(s, 1) end
  local nx, ny = path(touch, now - DELAY)
  touch.err_x, touch.err_y, touch.err_t = x - nx, y - ny, now
end

-- Hold a resting finger. The way it creeps meanwhile goes into an offset, so
-- it moves on from where it was held, without a step.
local function hold(d, touch, x, y, now)
  local function mm(ax, ay) return math.sqrt(((x - ax) / d.res_x) ^ 2 + ((y - ay) / d.res_y) ^ 2) end
  if touch.held then
    if mm(touch.rest_x, touch.rest_y) < RELEASE_MM then return touch.held_x, touch.held_y end
    touch.held = false
    touch.off_x, touch.off_y = touch.held_x - x, touch.held_y - y
    touch.rest_x, touch.rest_y, touch.rest_t = x, y, now
  elseif mm(touch.rest_x, touch.rest_y) > REST_MM then
    touch.rest_x, touch.rest_y, touch.rest_t = x, y, now
  elseif now - touch.rest_t > REST_TIME then
    touch.held = true
    touch.held_x, touch.held_y = x + touch.off_x, y + touch.off_y
    touch.rest_x, touch.rest_y = x, y
    return touch.held_x, touch.held_y
  end
  return x + touch.off_x, y + touch.off_y
end

local function new_touch(x, y, t, now)
  return {
    x = x, y = y, out_x = x, out_y = y,
    samples = { { t = t, x = x, y = y } },
    err_x = 0, err_y = 0, err_t = now,
    off_x = 0, off_y = 0,
    held = false, rest_x = x, rest_y = y, rest_t = now,
    axes = {},
  }
end

local function put(frame, usage, value) frame[#frame + 1] = { usage = usage, value = value } end

local function put_axes(frame, touch)
  for usage, value in pairs(touch.axes) do put(frame, usage, value) end
  touch.axes = {}
end

local function tick(now)
  next_tick = nil
  local busy = false
  for device, d in pairs(devices) do
    local frame = {}
    for slot, touch in pairs(d.touches) do
      local x, y = smooth_path(touch, now)
      x, y = hold(d, touch, x, y, now)
      x, y = round(x), round(y)
      if x ~= touch.out_x or y ~= touch.out_y or next(touch.axes) then
        put(frame, SLOT, slot)
        if x ~= touch.out_x then put(frame, X, x) end
        if y ~= touch.out_y then put(frame, Y, y) end
        put_axes(frame, touch)
        touch.out_x, touch.out_y = x, y
      end
    end
    if #frame > 0 then device:append_frame(frame) end
    if next(d.touches) and now - d.arrived < IDLE then busy = true end
  end
  return busy
end

libinput:connect("timer-expired", function(now)
  local due = next_tick or now
  if tick(now) then
    next_tick = due + TICK
    if next_tick <= now then next_tick = now + TICK end
    libinput:timer_set_absolute(next_tick)
  end
end)

local function on_frame(device, frame, now)
  local d = devices[device]
  if not d then return nil end
  local t = sample_time(d, now)
  d.arrived = now

  -- Fingers landing and lifting, and buttons, go through right away. Movement
  -- and the rest wait for the next tick.
  local out, started = {}, {}
  for _, e in ipairs(frame) do
    local u, v = e.usage, e.value
    local touch = d.touches[d.slot]
    if u == SLOT then
      d.slot = v
    elseif u == ID then
      put(out, SLOT, d.slot)
      put(out, ID, v)
      if v >= 0 then
        -- The kernel leaves out a coordinate the slot already had.
        local at = d.last[d.slot] or { x = 0, y = 0 }
        d.touches[d.slot] = new_touch(at.x, at.y, t, now)
        started[d.slot] = true
      else
        d.touches[d.slot] = nil
      end
    elseif u == X or u == Y then
      local at = d.last[d.slot] or { x = 0, y = 0 }
      d.last[d.slot] = at
      if u == X then at.x = v else at.y = v end
      if touch then touch.x, touch.y = at.x, at.y end
    elseif u == evdev.ABS_X or u == evdev.ABS_Y then
      -- The first finger again, for programs without multitouch.
    elseif (u >> 16) == 3 then
      if touch then touch.axes[u] = v end
    else
      put(out, u, v)
    end
  end

  for slot, touch in pairs(d.touches) do
    if started[slot] then
      d.touches[slot] = new_touch(touch.x, touch.y, t, now)
      d.touches[slot].axes = touch.axes
      put(out, SLOT, slot)
      put(out, X, touch.x)
      put(out, Y, touch.y)
      put_axes(out, d.touches[slot])
    else
      add_sample(touch, t, now)
    end
  end

  if next(d.touches) and not next_tick then
    next_tick = now + TICK
    libinput:timer_set_absolute(next_tick)
  end
  return out
end

libinput:connect("new-evdev-device", function(device)
  local info = device:info()
  if info.bustype ~= evdev.BUS_BLUETOOTH or not device:name():find("Magic Trackpad", 1, true) then return end
  local abs = device:absinfos()
  if not abs[X] or not abs[Y] or abs[X].resolution == 0 or abs[Y].resolution == 0 then return end

  devices[device] = {
    slot = 0, touches = {}, last = {}, arrived = 0,
    res_x = abs[X].resolution, res_y = abs[Y].resolution,
  }
  device:connect("evdev-frame", on_frame)
  device:connect("device-removed", function(dev) devices[dev] = nil end)
  libinput:log_info("magic-trackpad: smoothing " .. device:name())
end)
