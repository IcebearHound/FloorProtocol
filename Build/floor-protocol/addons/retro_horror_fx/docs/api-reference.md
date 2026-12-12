# API Reference

## Common component API

Every effect component implements:

```gdscript
get_effect_id() -> StringName
set_effect_enabled(enabled: bool) -> void
is_effect_enabled() -> bool
set_quality(quality: int) -> void
get_quality() -> int
set_parameter(parameter: StringName, value: float) -> void
get_parameter(parameter: StringName) -> float
apply_preset(preset: Resource) -> bool
reset_to_defaults() -> void
```

`apply_preset()` returns `false` and leaves the component unchanged when the
resource belongs to another effect. Numeric runtime parameters are clamped to
the same documented limits used by the Inspector.

Quality values are `0` (Low), `1` (Medium), and `2` (High).

## Stable effect IDs

| Component | Effect ID |
|---|---|
| `RetroVHSFX` | `vhs_analog` |
| `RetroPSXFX` | `psx_pixelate` |
| `RetroCRTFX` | `crt_display` |
| `RetroSecurityCameraFX` | `security_camera` |

## Effect-stack controller

```gdscript
@onready var retro_fx: RetroFXController = $RetroFXController

func _ready() -> void:
    retro_fx.set_effect_enabled(&"vhs_analog", true)
    retro_fx.set_effect_parameter(&"vhs_analog", &"intensity", 0.7)
```

Controller methods:

```gdscript
refresh_effects() -> void
get_effect(effect_id: StringName) -> Node
get_effect_ids() -> Array[StringName]
set_effect_enabled(effect_id: StringName, enabled: bool) -> void
set_all_effects_enabled(enabled: bool) -> void
set_effect_parameter(effect_id: StringName, parameter: StringName, value: float) -> void
set_effect_order(effect_ids: Array[StringName]) -> bool
```

`set_effect_order()` rejects unknown or duplicate IDs. Registered effects not
listed in a partial order are appended in their existing registration order.
Each bundled component refreshes the screen back buffer before processing, so
later canvas layers receive the output of earlier effects instead of a stale
copy. Every added full-screen effect still has a performance cost; profile the
exact combinations used by the game.

## CRT transition

```gdscript
crt_fx.power_off(0.55)
crt_fx.power_on(0.42)
```

Calling either method during an active transition safely replaces the previous
animation. `power_state_changed(powered_on)` announces the requested state.

## Security-camera API

```gdscript
camera_fx.set_camera_labels("CAM 07", "SUBLEVEL B")
camera_fx.trigger_signal_loss(0.8)
```

Repeated signal-loss calls replace the active burst. The
`signal_burst_finished` signal fires after the final burst restores the feed.
