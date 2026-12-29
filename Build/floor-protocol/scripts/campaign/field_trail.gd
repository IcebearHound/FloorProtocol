extends RefCounted
## The current navigable leg only. Never connect a door, lift or detour
## to the next stage by a straight line through the building.
const Bearing=preload("res://scripts/travel_bearing.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const LIGHT=Color("bed6ff")
const SHADOW=Color("09101c")
const STRIDE=.76
const PREVIEW=10.
var strokes: Array[PackedVector2Array]=[]
var anchor=Vector2.INF
var badge=Vector2.INF
var heading=Vector2.ZERO
var bounds=Rect2()
var caption=""
var instruction=""
var face=FontVariation.new()
var baseline=Vector2.ZERO
var width=0.

func _init():
	face.base_font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	face.variation_embolden=.5

func clear():
	strokes.clear()
	anchor=Vector2.INF
	badge=Vector2.INF
	bounds=Rect2()
	caption=""; instruction=""

static func metres(length: float) -> String:
	# Rotating the same ten-metre leg can produce 9.999999 at world scale.
	return ("%.1f m"%length) if roundi(length*10.)<100 else ("%d m"%roundi(length))

# Measure a turn over about one stride on each side of the vertex. The
# triangulation of a flat pavement can add very short zigzags to the path.
static func next_turn(points: PackedVector3Array) -> String:
	var distance=0.
	for i in range(1,points.size()-1):
		distance+=points[i].distance_to(points[i-1])
		if distance>20.: break
		var before=i-1; var after=i+1
		while before>0 and points[i].distance_squared_to(points[before])<.81: before-=1
		while after<points.size()-1 and points[i].distance_squared_to(points[after])<.81: after+=1
		var a=points[i]-points[before]; var b=points[after]-points[i]
		var incoming=Vector2(a.x,a.z); var outgoing=Vector2(b.x,b.z)
		if incoming.length()<.2 or outgoing.length()<.4: continue
		var angle=incoming.angle_to(outgoing)
		if absf(angle)<.68: continue
		var turn="回头" if absf(angle)>2.68 else "左转" if angle<0. else "右转"
		return metres(distance)+" 后"+turn if distance>=.6 else "现在"+turn
	return ""

func trace(hud,camera: Camera3D,route: Dictionary,here: Vector3,index: int):
	var path: PackedVector3Array=route.path
	if index>=path.size(): return
	var points=PackedVector3Array([here])
	var length=0.
	for i in range(index,path.size()):
		var span=points[-1].distance_to(path[i])
		if span<.01: continue
		length+=span
		points.append(path[i])
	if length<1.65: return
	var view=camera.global_basis.z
	heading=Bearing.planar(points[1]-here,atan2(view.x,view.z))
	if heading.is_zero_approx(): return
	var destination=str(route.title).strip_edges()
	if route.get("pin",false): destination="我的标点"
	if not route.get("detour",{}).is_empty(): destination=route.detour.title
	caption=destination if route.has("recover") or destination.begins_with("前往") else "前往"+destination
	instruction=next_turn(points)
	if instruction.is_empty():
		var climb=points[-1].y-here.y
		var verb="上楼" if climb>2.5 else "下楼" if climb< -2.5 else "沿路" if route.get("staged",false) else "剩余"
		instruction=verb+" "+metres(length)
	# Don't show a later section that happens to be in the player's field
	# of view while the first leg is behind them.
	if heading.y<-.24:
		project(hud,camera,points,atan2(view.x,view.z))
	if not anchor.is_finite():
		strokes.clear()
		badge=hud.steering_edge(heading)
		instruction=Bearing.instruction(Bearing.turn(heading))+"  ·  "+metres(length)
	else:
		badge=anchor-Vector2(0,64)

func project(hud,camera: Camera3D,points: PackedVector3Array,yaw: float):
	var viewport: Vector2=hud.size
	var safe=Rect2(Vector2(34,65),viewport-Vector2(68,164))
	var along=0.; var sample=1.35
	var best=INF
	var last=Vector2.INF
	for i in range(1,points.size()):
		var delta=points[i]-points[i-1]
		var length=delta.length()
		var forward=delta/length
		var walking=Bearing.planar(forward,yaw)
		while sample<=along+length:
			if sample>PREVIEW: return
			var ground=points[i-1]+forward*(sample-along)+Vector3.UP*.09
			sample+=STRIDE
			if camera.is_position_behind(ground): continue
			var screen=camera.unproject_position(ground)
			if not safe.has_point(screen) or hud.reserved.has_point(screen): continue
			if hud.clamp_marker(screen).distance_to(screen)>2.: continue
			if last.distance_to(screen)<11.: continue
			if not hud.chapter.game.clear_line(camera.global_position,ground): return
			var direction=hud.project_leg(camera,ground,forward)
			if direction.is_zero_approx(): continue
			# Perspective alone can make a nearly straight path point
			# sideways towards the vanishing point. Preserve its real yaw.
			if walking.y<0.:
				direction=direction.lerp(walking,.78*smoothstep(.45,.95,-walking.y)).normalized()
			# Perspective shrinks both strokes with distance, but leaves
			# enough depth to read a horizontal turn from a low camera.
			var radius=clampf(viewport.y*.085/camera.global_position.distance_to(ground),7.,25.)
			var wing=direction.orthogonal()*radius
			var base=screen-direction*radius*.63
			strokes.append(PackedVector2Array([base-wing,screen,base+wing]))
			last=screen
			var score=absf(screen.y-viewport.y*.745)+absf(screen.x-viewport.x*.50)*.13
			if score<best and screen.y>viewport.y*.29:
				best=score
				anchor=screen
		along+=length

func place(hud):
	if not badge.is_finite(): return
	var limit=minf(270.,hud.size.x*.37)
	var line=caption
	while line.length()>1 and face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x>limit:
		line=line.left(-1)
	if line!=caption: caption=line+"…"
	width=ceilf(maxf(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x,face.get_string_size(instruction,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x))
	var at=badge+Vector2(29,-3)
	if at.x+width>hud.size.x-26 or (not anchor.is_finite() and heading.x>.55):
		at.x=badge.x-29-width
	at.x=clampf(at.x,26,hud.size.x-26-width)
	var label={"origin":at,"width":width,"text":caption}
	badge=hud.place_label(badge,label,not anchor.is_finite())
	bounds=label.bounds.grow(6.)
	baseline=label.origin.round()

func paint(canvas: Control):
	if not badge.is_finite(): return
	for i in strokes.size():
		var path=strokes[i]
		var alpha=clampf(1.-.075*i,.36,.98)
		if bounds.has_point(path[1]): alpha*=.32
		var thickness=clampf(path[0].distance_to(path[2])*.07,1.8,3.4)
		canvas.draw_polyline(path,Color(SHADOW,.86*alpha),thickness+3.,true)
		canvas.draw_polyline(path,Color(LIGHT,alpha),thickness,true)
	var edge=badge.direction_to(anchor) if anchor.is_finite() else heading
	if anchor.is_finite():
		var tip=anchor+Vector2.UP*5
		canvas.draw_line(badge+edge*18.,tip,Color(SHADOW,.65),3.,true)
		canvas.draw_line(badge+edge*18.,tip,LIGHT,1.2,true)
		canvas.draw_colored_polygon(diamond(tip,4.),LIGHT)
	else:
		var tip=badge+edge*32.
		var back=tip-edge*10.
		var side=edge.orthogonal()*10.
		var arrow=PackedVector2Array([back-side,tip,back+side])
		canvas.draw_polyline(arrow,SHADOW,6.,true)
		canvas.draw_polyline(arrow,LIGHT,3.,true)
	Ink.shade(canvas,Rect2(baseline-Vector2(3,14),Vector2(width+6,38)))
	var rim=diamond(badge,19.)
	canvas.draw_colored_polygon(rim,Color("101929de"))
	canvas.draw_polyline(rim,Color(SHADOW,.8),4.,true)
	canvas.draw_polyline(rim,LIGHT,1.6,true)
	Signs.stamp(canvas,badge,"steps",19,LIGHT)
	for row in 2:
		var text=instruction if row else caption
		var pos=baseline+Vector2.DOWN*22*row
		canvas.draw_string_outline(face,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17-row,4,Color("070c16ca"))
		canvas.draw_string(face,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17-row,LIGHT if row else Color("fff3da"))

static func diamond(center: Vector2,r: float) -> PackedVector2Array:
	return PackedVector2Array([center+Vector2.UP*r,center+Vector2.RIGHT*r,center+Vector2.DOWN*r,center+Vector2.LEFT*r,center+Vector2.UP*r])
