# Pixel Health Bar Asset Pack 2

Author: Adwit Rahman. https://adwitr.itch.io/pixel-health-bar-asset-pack-2

All PNGs are unchanged copies from the local asset library:
`Library/AssetPack/HUD/Health_Bar_Asset_Pack_2_by_Adwit_Rahman/Health Bar Asset Pack 2 by Adwit Rahman/Health Bar Asset Pack 2 by Adwit Rahman`.

The previous HUD used the minimalist style shown in the user's reference.
The current HUD uses Snoblin-style leading symbols (see `../snoblin/SOURCE.md`)
with continuous meters sampled from this pack's frame and fill textures.
The white drumstick, drop, and bolt glyphs below are retained legacy assets;
the active symbols are the colored additions documented in that directory.

- `redblue (3).png`: `(13,47,111,8)` original frame with white cross;
  `(13,54,111,8)` original frame with white hollow square. Both include
  transparent interiors and the original icon shadows.
- `redblue (1).png`: `(13,68,109,6)` red fill, `(13,75,109,6)` blue fill.
- `greenbar (1).png`: `(18,22,100,6)` original solid green fill. Only the
  solid centre extends to the common interior width; frame/icon pixels stay fixed.
- Empty tracks use the original frame's brown pixel `(13,47,1,1)`.

Four rows retain their existing order: health, hunger, hydration, stamina.
Health uses the pack cross; hunger/hydration/stamina use matching custom drumstick/drop/bolt icons. Fill colors
are red/warm flesh-yellow/blue/green. Every bar is 111x8 native pixels, uniformly displayed
at 3x with nearest filtering. Icons stay visible at zero value.
No text, numbers, external icons, bottles, medallions, or ornate frames remain.

Earlier RPG/dark/bottle sheets remain available but are not referenced by this HUD.

## Custom drop and bolt icons

`hydration_drop.svg` and `stamina_bolt.svg` are original code-authored pixel
icons for this HUD, not assets supplied by Adwit Rahman. They replace the
hollow squares at the user's request. Each uses the original symbol's 9x9
screen-pixel slot and 3px lower shadow, white fill, integer pixel edges, and
nearest filtering. The 9x12 texture is placed at native bar offset (2,2),
with its parent scale compensated so it retains exactly that screen size.
These static child icons remain visible when the status value reaches zero.

`hunger_drumstick.svg` is an original code-authored pixel drumstick using the same 9x9 symbol and 3px shadow convention.

`hunger_fill.svg` is a custom warm flesh-yellow fill requested for satiety:
body `#d8ad70`, one-pixel upper shade `#b58a52`. It retains the existing
flat pixel-strip dimensions, border, clipping and white drumstick icon.
