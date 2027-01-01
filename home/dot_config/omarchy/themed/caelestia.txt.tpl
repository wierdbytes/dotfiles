// caelestia's colour scheme in the colours of the current Omarchy theme. Omarchy
// fills this in on every theme change; hooks/theme-set.d/20-caelestia applies it.
background {{ background }}
onBackground {{ foreground }}
surface {{ background }}
surfaceDim {{ dark_background }}
surfaceBright {{ mix background foreground 18% }}
surfaceContainerLowest {{ dark_background }}
surfaceContainerLow {{ mix background foreground 4% }}
surfaceContainer {{ mix background foreground 6% }}
surfaceContainerHigh {{ mix background foreground 10% }}
surfaceContainerHighest {{ mix background foreground 15% }}
onSurface {{ foreground }}
onSurfaceVariant {{ mix foreground background 15% }}
outline {{ mix foreground background 34% }}
outlineVariant {{ mix background foreground 20% }}
inverseSurface {{ foreground }}
inverseOnSurface {{ background }}

primary {{ accent }}
onPrimary {{ background }}
primaryContainer {{ mix background accent 25% }}
onPrimaryContainer {{ mix accent foreground 60% }}
inversePrimary {{ mix accent background 30% }}
primaryFixed {{ mix accent foreground 35% }}
primaryFixedDim {{ accent }}
onPrimaryFixed {{ background }}
onPrimaryFixedVariant {{ mix background accent 25% }}

// The text and icons in the bar, which Omarchy draws in the foreground.
secondary {{ foreground }}
onSecondary {{ background }}
secondaryContainer {{ mix background foreground 18% }}
onSecondaryContainer {{ foreground }}
secondaryFixed {{ foreground }}
secondaryFixedDim {{ mix foreground background 25% }}
onSecondaryFixed {{ background }}
onSecondaryFixedVariant {{ mix background foreground 18% }}

tertiary {{ magenta }}
onTertiary {{ background }}
tertiaryContainer {{ mix background magenta 25% }}
onTertiaryContainer {{ mix magenta foreground 60% }}
tertiaryFixed {{ mix magenta foreground 35% }}
tertiaryFixedDim {{ magenta }}
onTertiaryFixed {{ background }}
onTertiaryFixedVariant {{ mix background magenta 25% }}

error {{ red }}
onError {{ background }}
errorContainer {{ mix background red 25% }}
onErrorContainer {{ mix red foreground 60% }}
success {{ green }}
onSuccess {{ background }}
successContainer {{ mix background green 25% }}
onSuccessContainer {{ mix green foreground 60% }}

primaryPaletteKeyColour {{ accent }}
secondaryPaletteKeyColour {{ foreground }}
tertiaryPaletteKeyColour {{ magenta }}
neutralPaletteKeyColour {{ background }}
neutralVariantPaletteKeyColour {{ muted }}
errorPaletteKeyColour {{ red }}

term0 {{ background }}
term1 {{ red }}
term2 {{ green }}
term3 {{ yellow }}
term4 {{ blue }}
term5 {{ magenta }}
term6 {{ cyan }}
term7 {{ foreground }}
term8 {{ muted }}
term9 {{ bright_red }}
term10 {{ bright_green }}
term11 {{ bright_yellow }}
term12 {{ bright_blue }}
term13 {{ bright_magenta }}
term14 {{ bright_cyan }}
term15 {{ bright_foreground }}

rosewater {{ bright_foreground }}
flamingo {{ bright_red }}
pink {{ bright_magenta }}
mauve {{ magenta }}
red {{ red }}
maroon {{ bright_red }}
peach {{ orange }}
yellow {{ yellow }}
green {{ green }}
teal {{ bright_cyan }}
sky {{ bright_cyan }}
sapphire {{ cyan }}
blue {{ blue }}
lavender {{ bright_blue }}
klink {{ blue }}
klinkSelection {{ blue }}
kvisited {{ magenta }}
kvisitedSelection {{ magenta }}
knegative {{ red }}
knegativeSelection {{ red }}
kneutral {{ yellow }}
kneutralSelection {{ yellow }}
kpositive {{ green }}
kpositiveSelection {{ green }}
