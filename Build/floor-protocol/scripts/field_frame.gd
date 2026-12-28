extends Control
## The 3-D viewport already expands with the display. Keep one square unit
## per authored HUD unit, center the aiming plane and dock the instruments
## to the four actual corners. The title scene has its own camera fit.
const REFERENCE=Vector2(1440,900)
const SHEET=Rect2(Vector2.ZERO,REFERENCE)
const NW=Vector2(-1,-1)
const NE=Vector2(1,-1)
const SW=Vector2(-1,1)
const SE=Vector2(1,1)

func fit(field: bool):
	var span=get_viewport_rect().size
	if span.x<=0. or span.y<=0.: return
	var ratio=span/REFERENCE
	scale=Vector2.ONE*minf(ratio.x,ratio.y) if field else ratio
	position=(span-REFERENCE*scale)*.5
	queue_redraw()

static func screen(surface: Control) -> Rect2:
	# Do not leave strips of world visible beside a fade or a modal.
	return surface.get_global_transform_with_canvas().affine_inverse()*surface.get_viewport_rect()

static func offset(surface: Control,corner: Vector2) -> Vector2:
	return corner*surface.position/surface.scale

static func dock(surface: Control,corner=Vector2.ZERO):
	surface.draw_set_transform(offset(surface,corner))
