extends CanvasLayer
## Final world exposure after the horror effects, below readable HUD controls.
var material: ShaderMaterial
func _ready():
	layer=3; name="DisplayBrightness"
	var copy=BackBufferCopy.new(); copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT; add_child(copy)
	var screen=ColorRect.new(); screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	material=ShaderMaterial.new(); material.shader=preload("res://shaders/display_brightness.gdshader"); screen.material=material; add_child(screen)
func set_brightness(value: float):
	material.set_shader_parameter("brightness",clampf(value,.65,1.5))
