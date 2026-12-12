extends PanelContainer
## Negative space anchors the titles to the room rather than boxing the whole menu.
var fade=GradientTexture2D.new()
func _init():
	var gradient=Gradient.new()
	gradient.offsets=PackedFloat32Array([0,.51,.78,1])
	gradient.colors=PackedColorArray([Color("#0e0f11fd"),Color("#121214eb"),Color("#111214a4"),Color("#12121400")])
	fade.gradient=gradient; fade.width=512; fade.height=1
	fade.fill_from=Vector2.ZERO; fade.fill_to=Vector2.RIGHT
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
func _draw():
	draw_texture_rect(fade,Rect2(-54,-62,640,900),false)
