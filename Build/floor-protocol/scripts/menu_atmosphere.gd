extends Control
## Screen decoration only. Room dust is owned by menu_dust.gd in world space.

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	size=Vector2(1440,900)

func _draw():
	# Fine frame lines leave the composition open.
	draw_line(Vector2(72,823),Vector2(1368,823),Color(.78,.75,.71,.27),1,true)
