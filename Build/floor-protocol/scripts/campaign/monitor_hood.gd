extends ColorRect
## A rubber surround, not a translucent pause screen. Large camera views
## replace the player's draw; physics, audio and the live SubViewports stay on.
const DIM=Color(0,0,0,.18)
const RAIL=Color("232729")
const EDGE=Color("474949")
const GASKET=Color("0a0c0e")
var enclosed=false
var bag=false
var face: Control
var transition
var suspended: Viewport

func _ready():
	visibility_changed.connect(reconcile)

func present(large: bool,panel: Control,loader,open_bag:=false):
	# Restore the ordinary scrim before another app borrows it (QR scanner).
	if face!=panel:
		if is_instance_valid(face):
			face.visibility_changed.disconnect(reconcile)
			face.item_rect_changed.disconnect(reframe)
		face=panel
		face.visibility_changed.connect(reconcile)
		face.item_rect_changed.connect(reframe)
	transition=loader
	if open_bag!=bag:
		bag=open_bag
		queue_redraw()
	if large!=enclosed:
		enclosed=large
		color=GASKET if large else DIM
		queue_redraw()
	show()
	reconcile()

func reframe():
	if enclosed or bag: queue_redraw()

func reconcile():
	if not visible and bag:
		bag=false
		queue_redraw()
	var full=enclosed and is_inside_tree() and is_visible_in_tree() and is_instance_valid(face) and face.is_visible_in_tree()
	if full:
		var target=get_viewport()
		if target.disable_3d or (is_instance_valid(transition) and transition.background_paused): return
		target.disable_3d=true
		suspended=target
	else:
		release_view()

func release_view():
	if is_instance_valid(suspended):
		if is_instance_valid(transition) and transition.background_paused:
			# A map change began over the feed and saw our temporary flag.
			# Leave its blind up, but give it the true state to restore.
			transition.previous_disable_3d=false
		else: suspended.disable_3d=false
	suspended=null

func _exit_tree():
	release_view()

func rim(area: Rect2,grow: float,radius: int,tint: Color):
	var wrap=StyleBoxFlat.new()
	wrap.bg_color=tint; wrap.set_corner_radius_all(radius)
	draw_style_box(wrap,area.grow(grow))

func _draw():
	if not is_instance_valid(face): return
	var area=face.get_rect()
	if bag:
		draw_rect(Rect2(Vector2.ZERO,size),Color("070b0d5a"))
		var shadow=StyleBoxFlat.new()
		shadow.bg_color=Color("151510")
		shadow.set_corner_radius_all(65)
		shadow.shadow_size=39
		shadow.shadow_color=Color("000000d8")
		shadow.shadow_offset=Vector2(3,17)
		draw_style_box(shadow,area.grow(5))
	if not enclosed: return
	# The phone screen always holds a 24 px top/bottom inset. Draw inside
	# the available lip, including when the parent resizes during a rebuild.
	var width=minf(minf(area.position.x,area.position.y),minf(size.x-area.end.x,size.y-area.end.y))
	if width<10.: return
	var lip=minf(width-3.,16.)
	rim(area,lip,18,EDGE)
	rim(area,lip-1.,17,RAIL)
	rim(area,5.,10,GASKET)
	if lip<14.: return
	var mid=area.get_center()
	var slot=Vector2(mid.x,area.position.y-10.)
	draw_line(slot-Vector2(37,0),slot+Vector2(37,0),GASKET,5.,true)
	for i in 24:
		draw_circle(slot+Vector2(i*3-34.5,0),.88,EDGE,true,-1.,true)
	var eye=Vector2(area.position.x-10.,mid.y)
	draw_circle(eye,5.,EDGE,true,-1.,true)
	draw_circle(eye,4.,GASKET,true,-1.,true)
	draw_circle(eye,2.6,Color("253d47"),true,-1.,true)
	draw_circle(eye-Vector2(.7,.9),.78,Color("77a4ad"),true,-1.,true)
	for y in [-1.,1.]:
		var origin=Vector2(area.end.x+10.,mid.y+y*43.)
		for k in 9:
			draw_line(origin+Vector2(-2.5,k*3),origin+Vector2(2.5,k*3),GASKET,1.)
