# Security Camera Effect Reference

## Purpose

The Security Camera effect turns a normal game view into a configurable CCTV
feed. Its screen treatment combines lens distortion, zoom, monochrome and tint
modes, digital noise, horizontal tearing, color separation, a rolling brightness
bar, vignette, and animated signal loss.

A responsive HUD adds recording state, camera and location labels, elapsed
timestamp, and a safe-frame border. The HUD can be hidden independently when a
project supplies its own interface.

## Parameters

| Property | Purpose | Range |
|---|---|---:|
| `intensity` | Blends between the original and processed image | 0–1 |
| `monochrome_amount` | Removes source color before tinting | 0–1 |
| `tint_mode` | Neutral, green, or cold-blue display tint | 0–2 |
| `noise_amount` | Controls animated per-pixel noise | 0–0.5 |
| `interference_amount` | Controls tearing, channel separation, and rolling bar | 0–1 |
| `lens_distortion` | Warps the camera lens toward the edges | 0–0.22 |
| `zoom_amount` | Crops inward to simulate a fixed camera lens | 0–0.2 |
| `vignette_amount` | Darkens the edges of the feed | 0–1 |
| `signal_loss` | Controls snow, dropouts, and severe tearing | 0–1 |

## Overlay properties

- `hud_visible`
- `camera_label`
- `location_label`
- `recording`
- `show_timestamp`
- `timestamp_start_seconds`

## Bundled presets

- **Clean CCTV:** readable cold-blue feed for modern facilities
- **Abandoned Facility:** green industrial surveillance treatment
- **Lost Signal:** aggressive monochrome snow, tearing, and unstable labels

## Runtime examples

```gdscript
@onready var camera_fx: RetroSecurityCameraFX = $RetroSecurityCameraFX

func activate_sublevel_camera() -> void:
    camera_fx.set_camera_labels("CAM 07", "SUBLEVEL B")
    camera_fx.recording = true

func damage_camera_connection() -> void:
    camera_fx.trigger_signal_loss(0.8)
```

`trigger_signal_loss()` animates to maximum disruption and restores the previous
feed automatically. Listen for `signal_burst_finished` when gameplay must wait
for the transition.

## Quality modes

- **Low:** one screen sample
- **Medium:** separate red, green, and blue samples during interference
- **High:** adds four neighboring samples for a slightly softer camera image

Noise, distortion, overlays, and signal loss remain active in every mode.
