# VHS / Analog Signal Reference

## Parameters

| Property | Purpose | Range |
|---|---|---:|
| `intensity` | Blends between the original and processed image | 0–1 |
| `noise_amount` | Adds animated analog grain | 0–0.5 |
| `scanline_amount` | Darkens alternating horizontal rows | 0–1 |
| `tracking_amount` | Offsets unstable horizontal lines | 0–0.08 |
| `color_bleed` | Separates red and blue sampling positions | 0–0.02 |
| `vignette_amount` | Darkens the screen edges | 0–1 |
| `flicker_amount` | Modulates frame brightness | 0–0.25 |
| `signal_speed` | Controls temporal animation speed | 0–5 |

## Bundled presets

- **Clean Tape:** restrained analog character for normal gameplay
- **Worn VHS:** balanced default for retro-horror scenes
- **Lost Signal:** strong distortion for scares, interruptions, and transitions

Preset resources are ordinary `.tres` files. Duplicate one in the Godot FileSystem
dock and edit the copy to create a project-specific preset.

## Bypass and accessibility

Games should let players reduce or disable strong distortion. The component can
be bypassed without removing it:

```gdscript
vhs_fx.set_effect_enabled(false)
```

Avoid using rapid flicker as the only way to communicate critical information.

