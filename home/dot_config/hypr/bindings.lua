-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- Switch monitors like Cmd+` on macOS (` is the key left of Z on this ISO keyboard).
o.bind("SUPER + GRAVE", "Focus on next monitor", hl.dsp.focus({ monitor = "+1" }))
o.bind("SUPER + SHIFT + GRAVE", "Focus on previous monitor", hl.dsp.focus({ monitor = "-1" }))

-- The WierdLily58's ` key sits left of A and sends KEY_GRAVE (code 49), the
-- MacBook's § key. Hyprland matches binds against the global keymap, not the
-- keyboard's own (hypr/input.lua), so for binds that key is § even though it
-- types `. Give it the monitor binds by keycode, on that keyboard only (its
-- Bluetooth and USB names).
local function only_zmk(inclusive)
  return { device = { inclusive = inclusive, list = { "wierdlily58-keyboard", "zmk-project-wierdlily58-keyboard" } } }
end

-- Omarchy binds the Quake console to SUPER + code:49 as well. Toggle it with
-- Hyper + T instead, and move a window to it with SUPER + SHIFT + § on the
-- MacBook (matched by symbol, so it stays off the ZMK's ` key).
hl.unbind("SUPER + code:49")
hl.unbind("SUPER + SHIFT + code:49")
o.bind("SUPER + code:49", "Focus on next monitor", hl.dsp.focus({ monitor = "+1" }), only_zmk(true))
o.bind("SUPER + SHIFT + code:49", "Focus on previous monitor", hl.dsp.focus({ monitor = "-1" }), only_zmk(true))
o.bind("SUPER + CTRL + ALT + SHIFT + T", "Toggle Quake console", hl.dsp.workspace.toggle_special("qconsole"))
o.bind("SUPER + SHIFT + section", "Move window to Quake console", hl.dsp.window.move({ workspace = "special:qconsole", follow = false }), only_zmk(false))

-- On a scrolling workspace, Super + Shift + Left/Right walks the window through
-- the columns, niri style, instead of swapping it. Alone in its column, it joins
-- the neighbouring column at the bottom; sharing a column, it leaves for a column
-- of its own on that side. Each press alternates: into the column, then past it.
-- Other layouts and floating windows keep Omarchy's swap.
function o.column_move(direction)
  local message = direction == "l" and "consume_or_expel prev" or "consume_or_expel next"

  local function move()
    local window = hl.get_active_window()
    local workspace = window and window.workspace
    if workspace and workspace.tiled_layout == "scrolling" and not window.floating then
      hl.dispatch(hl.dsp.layout(message))
    else
      hl.dispatch(hl.dsp.window.swap({ direction = direction }))
    end
  end

  o.bind_expressions[move] = "o.column_move(" .. string.format("%q", direction) .. ")"
  return move
end

o.rebind("SUPER + SHIFT + LEFT", "Move window to the left column", o.column_move("l"))
o.rebind("SUPER + SHIFT + RIGHT", "Move window to the right column", o.column_move("r"))

-- Workspace numbers owned by monitors (laptop 1-3, Xiaomi 4-0), i3 style,
-- instead of Omarchy's per-monitor 1-10. See hypr/workspaces.lua.
require("hypr.workspaces")
