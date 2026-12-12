extends Control

var stains=[]
var elapsed=0.0
var serial=0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func impact(point: Vector2,index: int):
	var rng=RandomNumberGenerator.new(); rng.seed=7919+index*217+serial*43
	serial+=1
	var size=get_viewport_rect().size
	point=point.clamp(size*.14,size*.86)
	for i in range(15):
		var pos=point+Vector2(rng.randf_range(-.29,.29)*size.x,rng.randf_range(-.25,.25)*size.y)
		# Keep the central face readable while peripheral drops streak down.
		if pos.distance_to(size*.5)<size.y*.12: pos.x+=size.x*.19
		var radius=rng.randf_range(3,15)
		var shape=PackedVector2Array()
		for j in range(10): shape.append(Vector2.from_angle(j*TAU/10)*radius*rng.randf_range(.6,1.35))
		stains.append({"pos":pos,"shape":shape,"born":elapsed,"speed":rng.randf_range(8,32),"radius":radius})
	if stains.size()>60: stains=stains.slice(-60)
	queue_redraw()

func clear():
	stains.clear(); queue_redraw()

func _process(delta):
	elapsed+=delta
	var had_stains=not stains.is_empty()
	stains=stains.filter(func(s): return elapsed-s.born<2.6)
	if had_stains: queue_redraw()

func _draw():
	for s in stains:
		var age=elapsed-s.born; var alpha=.78*(1-smoothstep(1.1,2.6,age))
		var pos=s.pos+Vector2(0,age*s.speed)
		draw_set_transform(pos)
		draw_colored_polygon(s.shape,Color(.25,.008,.018,alpha))
		draw_line(Vector2(0,-age*s.speed),Vector2.ZERO,Color(.34,.014,.019,alpha*.6),maxf(1,s.radius*.28),true)
	draw_set_transform(Vector2.ZERO)
