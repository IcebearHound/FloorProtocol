# CRT Display Reference

## Purpose

The CRT effect makes a game view resemble a curved cathode-ray display. It
combines barrel distortion, scanlines, an RGB phosphor mask, edge-dependent
color separation, brightness flicker, fine noise, rounded-edge darkening, and
an animated power collapse.

It is useful for in-world monitors, surveillance rooms, title screens, arcade
displays, terminal interfaces, or a full-game retro presentation.

## Parameters

| Property | Purpose | Range |
|---|---|---:|
| `intensity` | Blends between the original and processed image | 0–1 |
| `curvature` | Warps the image toward curved glass | 0–0.25 |
| `scanline_amount` | Controls horizontal scanline darkness | 0–1 |
| `scanline_density` | Sets the number and spacing of scanlines | 120–1080 |
| `mask_amount` | Controls the repeating RGB phosphor pattern | 0–1 |
| `chromatic_aberration` | Separates red and blue toward the edges | 0–0.012 |
| `flicker_amount` | Controls animated tube instability and fine noise | 0–0.3 |
| `vignette_amount` | Darkens and rounds the display edges | 0–1 |
| `power_progress` | Manual power-collapse position | 0–1 |

## Bundled presets

- **Arcade Glass:** colorful, high-quality phosphor treatment
- **Security Monitor:** balanced default for surveillance gameplay
- **Dying Tube:** severe curvature, scanlines, separation, and flicker

## Power transition API

```gdscript
@onready var crt_fx: RetroCRTFX = $RetroCRTFX

func close_terminal() -> void:
    crt_fx.power_off(0.55)

func open_terminal() -> void:
    crt_fx.power_on(0.42)
```

`power_progress` can also be animated manually from an AnimationPlayer. A value
of `0.0` is fully on and `1.0` is fully off.

## Quality modes

- **Low:** one screen sample; scanlines, mask, curvature, and power transition remain active
- **Medium:** separate red, green, and blue samples for chromatic aberration
- **High:** adds two neighboring samples for a subtly softened tube image
