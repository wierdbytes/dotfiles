-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
-- hl.config({
--   input = {
--     -- Use multiple keyboard layouts and switch between them with Left Alt + Right Alt.
--     kb_layout = "us,dk,eu",
--     kb_options = "omarchy:shift_caps_compose,grp:alts_toggle",
--
--     -- Use a specific keyboard variant if needed (e.g. intl for international keyboards).
--     kb_variant = "intl",
--
--     -- Change speed of keyboard repeat.
--     repeat_rate = 40,
--     repeat_delay = 250,
--
--     -- Start with numlock on by default.
--     numlock_by_default = true,
--
--     -- Increase sensitivity for mouse/trackpad (default: 0).
--     sensitivity = 0.35,
--
--     -- Turn off mouse acceleration (default: adaptive).
--     accel_profile = "flat",
--
--     touchpad = {
--       -- Use natural (inverse) scrolling.
--       natural_scroll = true,
--
--       -- Use two-finger clicks for right-click instead of lower-right corner.
--       clickfinger_behavior = true,
--
--       -- Control the speed of your scrolling.
--       scroll_factor = 0.4,
--
--       -- Enable the touchpad while typing.
--       disable_while_typing = false,
--
--       -- Left-click-and-drag with three fingers. Turn off Omarchy's
--       -- three-finger gestures with omarchy_default_gestures = false first.
--       drag_3fg = 1,
--
--       -- Make taps only click: a tap followed by a touch-and-move no longer
--       -- starts a drag or a text selection.
--       tap_and_drag = false,
--     },
--   },
-- })

-- Ignore the touchpad's three-finger tap. It is a middle click, which pastes
-- the last selected text in most apps. Limited to the touchpad, so a mouse's
-- middle button keeps working. Find your touchpad's name with: hyprctl devices
-- hl.bind("mouse:274", function() end, {
--   device = { inclusive = true, list = { "your-touchpad-name" } },
-- })

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty)", { scroll_touchpad = 1.5 })
-- o.window("foot", { scroll_touchpad = 2.0 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- Change one of Omarchy's touchpad gestures by unsetting it first, since
-- Hyprland rejects a second gesture on the same fingers and direction. This
-- makes a three-finger swipe move focus instead (helpful on scrolling layout).
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers = 3, direction = "left", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "right", action = "unset" })
-- hl.gesture({ fingers = 3, direction = "left", action = function() hl.dispatch(hl.dsp.focus({ direction = "l" })) end })
-- hl.gesture({ fingers = 3, direction = "right", action = function() hl.dispatch(hl.dsp.focus({ direction = "r" })) end })

-- Keyboard layouts: the "wierd" XKB layouts in ~/.config/xkb, the Mac us/ru
-- layouts plus the M3 symbol layer on F23 (ported from karabiner; kanata maps
-- the MacBook's keys, see ~/.config/kanata). Caps Lock switches layouts
-- (Shift + Caps Lock types capitals lock); both keyboards send it only from the
-- F+G chord. wierd:fkeys keeps F20-F24 from muting the mic or turning off the
-- touchpad.
hl.config({
  input = {
    kb_rules = "wierd",
    kb_layout = "wierd,wierd",
    kb_variant = "us,ru",
    kb_options = "grp:caps_toggle,wierd:fkeys",
    -- macOS-style (natural) touchpad scrolling.
    -- macOS-style clicking: no tap-to-click, only a real press clicks.
    -- Right click = press with two fingers (clickfinger_behavior, Omarchy default).
    touchpad = { natural_scroll = true, scroll_factor = 0.10, tap_to_click = false },
    -- Hovering doesn't focus a window; clicking does. Scrolling still goes
    -- to the window under the cursor.
    follow_mouse = 2,
    -- Pointer speed for every mouse and touchpad (-1.0 slow .. 1.0 fast).
    sensitivity = -0.1,
  },
})

-- The WierdLily58 (ZMK): ` and ~ left of A, right Alt is plain Alt (for its
-- Hyper), and in Russian з and х sit one key to the left.
hl.device({
  name = "wierdlily58-keyboard",
  kb_rules = "wierd",
  kb_layout = "wierd,wierd",
  kb_variant = "us_zmk,ru_zmk",
  kb_options = "grp:caps_toggle,wierd:fkeys",
})

-- Three-finger horizontal swipe smoothly scrolls the strip of columns on
-- scrolling-layout workspaces. Four-finger horizontal swipe switches
-- workspaces (replaces Omarchy's four-finger "move window to workspace").
hl.gesture({ fingers = 3, direction = "left", action = "unset" })
hl.gesture({ fingers = 3, direction = "right", action = "unset" })
hl.gesture({ fingers = 4, direction = "left", action = "unset" })
hl.gesture({ fingers = 4, direction = "right", action = "unset" })
hl.gesture({ fingers = 3, direction = "horizontal", action = "scroll_move", scale = 2 })
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace", scale = 1 })
-- Let the strip stop wherever the swipe ends instead of snapping to a column.
-- Don't warp the cursor to the column in the middle on release either.
hl.config({ gestures = { scrolling = { move_snap_to_grid = false, move_snap_cursor = false } } })

-- Keep the cursor where it is when focus moves to another window by keyboard.
hl.config({ cursor = { no_warps = false } })
