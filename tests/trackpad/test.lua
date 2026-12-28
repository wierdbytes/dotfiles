-- A mock of libinput's plugin API: feeds packets in, runs the plugin's timer,
-- and collects the finger positions that come out.
local function A(code) return (3 << 16) | code end
local SLOT, X, Y, ID = A(0x2f), A(0x35), A(0x36), A(0x39)
local RES_X, RES_Y = 47, 44

local function run(packets)
  local now, timer, on, on_dev, out = 0, nil, {}, {}, {}
  local x, y
  local function collect(frame)
    local moved
    for _, e in ipairs(frame) do
      if e.usage == X then x, moved = e.value, true elseif e.usage == Y then y, moved = e.value, true end
    end
    if moved then out[#out + 1] = { t = now, x = x / RES_X, y = y / RES_Y } end
  end
  local device = {
    info = function() return { bustype = 5 } end,
    name = function() return "Apple Inc. Magic Trackpad" end,
    absinfos = function() return { [X] = { resolution = RES_X }, [Y] = { resolution = RES_Y } } end,
    connect = function(_, name, f) on_dev[name] = f end,
    append_frame = function(_, frame) collect(frame) end,
  }
  local libinput = {
    register = function() return 1 end,
    log_info = function() end,
    connect = function(_, name, f) on[name] = f end,
    timer_set_absolute = function(_, t) timer = t end,
  }
  local evdev = {
    BUS_BLUETOOTH = 5, ABS_X = A(0), ABS_Y = A(1), ABS_MT_SLOT = SLOT, ABS_MT_TRACKING_ID = ID,
    ABS_MT_POSITION_X = X, ABS_MT_POSITION_Y = Y,
  }
  local env = { libinput = libinput, evdev = evdev, math = math, table = table, ipairs = ipairs, pairs = pairs, next = next }
  assert(loadfile(arg[1], "t", env))()
  on["new-evdev-device"](device)
  for _, p in ipairs(packets) do
    while timer and timer <= p.t do
      now, timer = timer + 50, nil
      on["timer-expired"](now)
    end
    now = p.t
    collect(on_dev["evdev-frame"](device, p.frame, p.t) or p.frame)
  end
  return out
end

-- `pos(i)` is the finger in mm at sample i. Every tenth packet is a slot late.
local function packets(n, pos)
  local list = {}
  for i = 0, n - 1 do
    local x, y = pos(i)
    local frame = { { usage = X, value = math.floor(x * RES_X + 0.5) }, { usage = Y, value = math.floor(y * RES_Y + 0.5) } }
    if i == 0 then table.insert(frame, 1, { usage = ID, value = 1 }) end
    list[#list + 1] = { t = 1000000 + i * 11250 + (i % 10 == 5 and 11250 or i % 10 == 6 and 1500 or 0), frame = frame }
  end
  return list
end

local failed = false
local function check(name, ok, detail)
  print((ok and "ok    " or "FAIL  ") .. name .. "  (" .. detail .. ")")
  failed = failed or not ok
end

-- 200 mm/s: libinput drops a step faster than 7 mm per 12 ms over the last one.
local out = run(packets(100, function(i) return i * 2.25, 0 end))
local worst, last, jumps = 0, 0, 0
for i = 2, #out do
  local v = (out[i].x - out[i - 1].x) / (out[i].t - out[i - 1].t) * 12000
  if v - last > 7 then jumps = jumps + 1 end
  if out[i].t > 1100000 then worst = math.max(worst, math.abs(v / 2.4 - 1)) end
  last = v
end
check("late packets make no jumps", jumps == 0, jumps .. " jumps")
check("steady finger, steady movement", worst < 0.1, string.format("speed off by at most %.0f%%", worst * 100))
check("keeps up with the finger", 99 * 2.25 - out[#out].x < 5, string.format("%.1f mm behind", 99 * 2.25 - out[#out].x))

-- A resting finger trembles by one unit and creeps 0.1 mm.
out = run(packets(300, function(i) return 50 + (i * 7 % 3 - 1) / RES_X + i / 3000, 50 end))
local moves = 0
for _, p in ipairs(out) do if p.t > 1300000 then moves = moves + 1 end end
check("a resting finger is held still", moves <= 2, moves .. " moves")

-- It moves on from rest at 20 mm/s without a step.
out = run(packets(300, function(i) return 50 + math.max(0, i - 150) * 0.225, 50 end))
local step = 0
for i = 2, #out do step = math.max(step, out[i].x - out[i - 1].x) end
check("leaves rest without a step", step < 0.15, string.format("largest step %.2f mm", step))
check("and follows", out[#out].x - 50 > 149 * 0.225 - 0.8, string.format("%.1f of %.1f mm", out[#out].x - 50, 149 * 0.225))

os.exit(not failed)
