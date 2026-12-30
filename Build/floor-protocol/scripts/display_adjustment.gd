extends CanvasLayer
## Final world exposure after the horror effects, below readable HUD controls.
var film_layer: CanvasLayer
var material: ShaderMaterial
var graded := false

func _ready():
	layer=3; name="DisplayBrightness"
	var copy=BackBufferCopy.new(); copy.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT; add_child(copy)
	var screen=ColorRect.new(); screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	material=ShaderMaterial.new(); material.shader=preload("res://shaders/display_brightness.gdshader"); screen.material=material; add_child(screen)

# An opaque monitor, phone camera or curtain has already suspended the
# main world. Its replacement feed is on another viewport above this stack.
func _process(_delta: float):
	var showing := not get_viewport().disable_3d
	if film_layer and film_layer.visible!=showing: film_layer.visible=showing
	if visible!=(graded and showing): visible=graded and showing

func set_grade(brightness: float, contrast: float, saturation: float):
	var gain := clampf(brightness,.65,1.5)
	material.set_shader_parameter("brightness",gain)
	material.set_shader_parameter("contrast",contrast)
	material.set_shader_parameter("saturation",saturation)
	# Hide the copy as well as the color pass when the grade is the identity.
	graded = not Vector3(gain,contrast,saturation).is_equal_approx(Vector3.ONE)
	visible = graded and not get_viewport().disable_3d
