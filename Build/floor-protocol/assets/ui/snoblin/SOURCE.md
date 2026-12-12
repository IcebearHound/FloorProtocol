# Snoblin-style status symbols with continuous bars

The health symbol uses unchanged Heart Red PNGs (`full`, `empty`,
`blink_full`, `shiny_full`) from:
`Library/AssetPack/HUD/Snoblin_Pixel-RPG_Animated_HUD_FREE/HUD Containers`.
The source README.pdf permits commercial/noncommercial use and modification;
attribution is optional. Standalone asset redistribution/resale is prohibited.

Hydration uses `hydration_icon.svg`, an exact pixel transfer of the third
(bright full blue orb) symbol in the user's supplied reference image
`codex-clipboard-c8e7947f-b2bf-4464-a103-22e9853b58f7.png`.
The 3x reference pixel grid is recovered without interpolation, preserving
the orb's cream rim, purple outline, blue body, and diagonal white glint.
Only the editor checkerboard is omitted to provide transparency. The 10x10
symbol is centred on a 12x12 canvas and displayed at integer 2x (20px art
inside the existing 24px icon slot). It is not the Armor Silver shield.
The original source file for this orb was not found in the local free pack;
the user-supplied reference is the source for this symbol.

The pack does not include drumstick or lightning symbols. `hunger_icon.svg`
and `stamina_icon.svg` are original code-authored 12x12 pixel icons with
transparent backgrounds, the pack's dark purple outline (#3d253b), and
separated highlights. The drumstick has a rounded orange meat section and
an ivory bone; the bolt has a sharp zigzag silhouette and a pale green fill.
Both render at 24x24 screen pixels (integer 2x), improving small-size clarity.
These SVGs are custom additions, not assets distributed by Snoblin.

Only the leading symbols use this style. Pack symbols use integer 3x scaling;
the custom symbols use integer 2x, all with nearest filtering.
Health can briefly blink on damage or play the six-frame
pack highlight on recovery. All symbols remain visible at zero stat values.

The trailing meters remain continuous red, warm yellow, blue, and green
strips, sampling the original Adwit frame/fill textures and custom hunger
fill from `../pixel_health_bar_2`. Their full native bounds remain 111x8
(333x24 screen pixels), including an 8x8 leading symbol, a gap, and a 98x8
strip. Live Range values, maxima, visibility, and nutrition-limited stamina
are unchanged. Grey hatching marks unavailable stamina on the continuous
track independently of recoverable empty stamina.
