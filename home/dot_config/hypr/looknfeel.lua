-- Change the default Omarchy look'n'feel.

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
-- hl.config({
--   general = {
--     -- No gaps between windows or borders.
--     gaps_in = 0,
--     gaps_out = 0,
--     border_size = 0,
--
--     -- Change to niri-like side-scrolling layout.
--     layout = "scrolling",
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
-- hl.config({
--   decoration = {
--     -- Use round window corners.
--     rounding = 8,
--
--     -- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
--     dim_inactive = true,
--     dim_strength = 0.15,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
-- hl.config({
--   animations = {
--     -- Disable all animations.
--     enabled = false,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })

-- Scrolling layout, as in niri: a new window opens as its own column at 80% of
-- the screen width and keeps that width, alone on the workspace or not.
-- Super + R cycles through explicit_column_widths. Focusing and moving columns
-- stops at the ends of the strip instead of wrapping around.
hl.config({
  scrolling = {
    column_width = 0.8,
    fullscreen_on_one_column = false,
    explicit_column_widths = "0.333, 0.5, 0.8, 1.0",
    wrap_focus = false,
    wrap_swapcol = false,
  },
})

-- Windows move, resize and scroll on niri's spring: critically damped, so it
-- never overshoots. The speed is required, but a spring ignores it.
hl.curve("niri", { type = "spring", mass = 1, stiffness = 800, damping = 56.57 })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1, spring = "niri" })

-- Animate between workspaces (Omarchy turns this off), so a four-finger swipe
-- finishes smoothly. "slidefade 20%" moves workspaces only a fifth of the
-- screen while cross-fading, so scrolling-layout columns hidden past the
-- screen edge don't slide over the neighbouring workspace.
hl.animation({ leaf = "workspaces", enabled = true, speed = 2, bezier = "easeOutQuint", style = "slidefade 20%" })

-- Tighter gaps: 3px around each window, so 6px between neighbouring windows
-- and 6px to the screen edge.
hl.config({ general = { gaps_in = 3, gaps_out = 6 } })

-- The scrolling layout adds gaps_in on top of gaps_out at the left and right
-- screen edges (9px instead of 6px). On scrolling workspaces, take those 3px
-- off the side gaps_out so every gap comes out the same 6px. Wrapping
-- o.workspace_mode keeps this in step with saved layouts and with switching a
-- workspace's layout later.
local gaps_out_scrolling = { top = 6, right = 3, bottom = 6, left = 3 }
-- Load Omarchy's definition first, or it would replace this wrapper later.
require("default.hypr.workspace-modes")
local workspace_mode = o.workspace_mode
function o.workspace_mode(spec)
  workspace_mode(spec)
  if spec.default then
    hl.config({ general = { gaps_out = spec.default == "scrolling" and gaps_out_scrolling or 6 } })
  else
    hl.workspace_rule({
      workspace = tostring(spec.workspace),
      gaps_out = spec.mode == "scrolling" and gaps_out_scrolling or 6,
    })
  end
end
