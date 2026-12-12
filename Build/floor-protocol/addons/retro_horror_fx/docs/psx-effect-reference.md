# PSX Pixelation and Color Reduction Reference

## Purpose

The PSX effect converts a modern rendered scene into a deliberately constrained
retro image. It combines screen-space pixelation, reduced color precision,
dithering, frame jitter, contrast shaping, desaturation, and vignette.

This is a post-processing effect. It does not change a game's 3D models,
textures, lighting, or camera projection.

## Parameters

| Property | Purpose | Range |
|---|---|---:|
| `intensity` | Blends between the original and processed image | 0–1 |
| `pixel_size` | Groups source pixels into larger screen pixels | 1–12 |
| `color_levels` | Number of available values per RGB channel | 4–64 |
| `dither_amount` | Uses a patterned offset before color quantization | 0–1 |
| `jitter_amount` | Alternates the image horizontally between frames | 0–2 |
| `contrast` | Expands or compresses image contrast | 0.5–1.5 |
| `saturation` | Controls color intensity | 0–1.5 |
| `vignette_amount` | Darkens the edges of the frame | 0–1 |

## Bundled presets

- **Soft PSX:** restrained pixelation that preserves scene readability
- **Survival 1998:** balanced default for survival-horror gameplay
- **Crushed Palette:** aggressive eight-level color treatment for visions,
  flashbacks, menus, or stylized transitions

## Quality modes

- **Low:** one screen sample per reduced pixel
- **Medium:** two samples for a slightly softer pixel average
- **High:** four samples for stable high-resolution source material

The color-reduction and dither behavior remains available in every mode.

## Runtime example

```gdscript
@onready var psx_fx: RetroPSXFX = $RetroPSXFX

func enter_flashback() -> void:
    psx_fx.set_parameter(&"pixel_size", 6.0)
    psx_fx.set_parameter(&"color_levels", 8.0)
    psx_fx.set_parameter(&"dither_amount", 1.0)
```

