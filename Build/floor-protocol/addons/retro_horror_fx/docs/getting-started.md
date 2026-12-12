# Getting Started

## Requirements

- Godot 4.2 or newer
- Compatibility or Forward+ renderer
- No third-party plug-ins

The Version 1 runtime, unchanged in 1.0.1, was tested with Godot 4.2.2 through 4.7.1.

## Install

1. Copy `addons/retro_horror_fx` into the root of your Godot project.
2. Open your project in Godot so the new resources are imported.
3. Drag any effect scene from `addons/retro_horror_fx/components` into your main scene.
4. Run the game and adjust the component's exported properties in the Inspector.

The component path is:

```text
res://addons/retro_horror_fx/components/retro_vhs_fx.tscn
res://addons/retro_horror_fx/components/retro_psx_fx.tscn
res://addons/retro_horror_fx/components/retro_crt_fx.tscn
res://addons/retro_horror_fx/components/retro_security_camera_fx.tscn
```

## Apply a bundled preset

```gdscript
@onready var vhs_fx: RetroVHSFX = $RetroVHSFX

func _ready() -> void:
    var preset := load(
        "res://addons/retro_horror_fx/presets/vhs_worn_tape.tres"
    )
    vhs_fx.apply_preset(preset)
```

## Enable, disable, and change intensity

```gdscript
vhs_fx.set_effect_enabled(true)
vhs_fx.set_parameter(&"intensity", 0.65)
vhs_fx.set_parameter(&"tracking_amount", 0.02)
```

## Use the effect-stack controller

For projects that combine multiple Retro Horror FX components:

1. Add a regular `Node` and attach `retro_fx_controller.gd`.
2. Add each effect component as a direct child.
3. Address effects through the controller by their stable effect ID.

```gdscript
@onready var retro_fx: RetroFXController = $RetroFXController

func show_clean_camera_feed() -> void:
    retro_fx.set_effect_parameter(&"vhs_analog", &"intensity", 0.35)

func bypass_all_effects() -> void:
    retro_fx.set_all_effects_enabled(false)
```

Stable effect IDs currently available through the controller are:

```text
vhs_analog
psx_pixelate
crt_display
security_camera
```

The controller assigns consecutive canvas layers in child order. Use
`set_effect_order()` when a game needs a different runtime order.

## Quality modes

- **Low:** one screen sample for color, lower-resolution procedural grain
- **Medium:** three color samples with RGB separation
- **High:** five color samples with smoother color bleed and finer grain

Start with Medium. Use Low for lower-power hardware or multiple stacked effects,
and High for close-up presentation or captured footage.

## Play the CRT power transition

```gdscript
@onready var crt_fx: RetroCRTFX = $RetroCRTFX

func turn_monitor_off() -> void:
    crt_fx.power_off()

func turn_monitor_on() -> void:
    crt_fx.power_on()
```

Both methods accept an optional duration in seconds. Pass `0.0` to change the
power state immediately.

## Configure and disrupt a security-camera feed

```gdscript
@onready var security_camera: RetroSecurityCameraFX = $RetroSecurityCameraFX

func enter_camera_view() -> void:
    security_camera.set_camera_labels("CAM 07", "SUBLEVEL B")
    security_camera.set_parameter(&"tint_mode", 1.0)

func interrupt_camera_feed() -> void:
    security_camera.trigger_signal_loss(0.8)
```
