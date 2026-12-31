extends RefCounted
## The current navigable leg only. Never connect a door, lift or detour
## to the next stage by a straight line through the building.
const Bearing=preload("res://scripts/travel_bearing.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Ink=preload("res://scripts/campaign/field_ink.gd")
const LIGHT=Color("bed6ff")
const SHADOW=Color("09101c")
const STRIDE=.76
const PREVIEW=10.
const HALF_WIDTH=.14
const DEPTH=.15
enum Mode { WALK, HELMET, CHASE }
var mode=Mode.WALK
var sampled_mode=Mode.WALK
var floor_path=PackedVector3Array()
var footprints={}
var sampled_at=0
var strokes: Array[PackedVector2Array]=[]
var anchor=Vector2.INF
var badge=Vector2.INF
var previous_badge=Vector2.INF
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
	previous_badge=badge if mode==Mode.CHASE and anchor.is_finite() else Vector2.INF
	mode=Mode.WALK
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

func trace(hud,camera: Camera3D,route: Dictionary,here: Vector3,index: int,street: String=""):
	var path: PackedVector3Array=route.path
	# Never join across a missing point: that would paint a shortcut through
	# a wall. The previous vertex also supports the foot of this segment.
	if index<1 or index>=path.size() or not path[index-1].is_finite(): return
	var points=PackedVector3Array([here])
	var length=0.
	for i in range(index,path.size()):
		var span=points[-1].distance_to(path[i])
		if not is_finite(span): return
		if span<.01: continue
		length+=span
		points.append(path[i])
	if length<1.65: return
	var view=camera.global_basis.z
	var foot=Geometry3D.get_closest_point_to_segment(here,path[index-1],path[index])
	var rejoin=not street.is_empty() and foot.distance_squared_to(here)>16.
	heading=Bearing.planar((foot if rejoin else points[1])-here,atan2(view.x,view.z))
	if heading.is_zero_approx(): return
	var destination=str(route.title).strip_edges()
	if route.get("pin",false): destination="我的标点"
	if not route.get("detour",{}).is_empty(): destination=route.detour.title
	caption=destination if route.has("recover") or destination.begins_with("前往") else "前往"+destination
	if route.has("caption"): caption=route.caption
	instruction=next_turn(points)
	if instruction.is_empty() and not street.is_empty() and street!=destination:
		instruction=street+"  ·  "+metres(here.distance_to(points[1]))
	if instruction.is_empty():
		var climb=points[-1].y-here.y
		var verb="上楼" if climb>2.5 else "下楼" if climb< -2.5 else "沿路" if route.get("staged",false) else "剩余"
		instruction=verb+" "+metres(length)
	# Don't show a later section that happens to be in the player's field
	# of view while the first leg is behind them.
	if heading.y<-.24 and not rejoin:
		# Keep walking distances relative to the player, but lay the paint
		# along the actual route, not a rubber band from the camera.
		var remaining=length+foot.distance_to(points[1])-here.distance_to(points[1])
		points[0]=foot
		project(hud,camera,points,path,remaining)
	if not anchor.is_finite():
		strokes.clear()
		badge=hud.steering_edge(heading)
		instruction=Bearing.instruction(Bearing.turn(heading))+"  ·  "+("回到巡线路段" if rejoin else metres(length))
	else:
		badge=anchor-Vector2(0,64)
		# Keep the instruction beside the rider rather than on their helmet.
		if mode==Mode.CHASE:
			var side=1. if anchor.x<hud.size.x*.72 else -1.
			badge.x=clampf(anchor.x+side*46.,60.,hud.size.x-60.)
			badge.y=maxf(90.,badge.y)
			# At speed the nearest tip changes several times a second.
			# Ease just the words, never slide the paint off the pavement.
			if previous_badge.distance_squared_to(badge)<120.*120.:
				badge=previous_badge.lerp(badge,1.-exp(-8.*hud.get_process_delta_time()))

static func floor_stroke(chapter,guess: Vector3,forward: Vector3,scale=1.) -> PackedVector3Array:
	# The navmesh is a walking envelope, not the pavement. Fit the whole
	# chevron in metres on the supporting plane, including its two wings.
	var hit=Ground.floor_hit(chapter,guess,.32,.65)
	if hit.is_empty(): return PackedVector3Array()
	var normal: Vector3=hit.normal
	var toe: Vector3=hit.position
	var along=forward.slide(normal).normalized()
	if along.is_zero_approx(): return PackedVector3Array()
	var base=toe-along*DEPTH*scale
	var side=along.cross(normal)*HALF_WIDTH*scale
	var stroke=PackedVector3Array([base-side,toe,base+side])
	for i in [0,2]:
		# Don't bridge the edge of a stair or run up a skirting board.
		var at=Ground.floor_at(chapter,stroke[i],.08,.08)
		if not at.is_finite() or absf(at.y-stroke[i].y)>.035: return PackedVector3Array()
		stroke[i]=at
	return stroke

func add_stroke(hud,camera: Camera3D,stroke: PackedVector3Array,tip: Vector2=Vector2.INF) -> bool:
	var line=PackedVector2Array()
	line.resize(stroke.size())
	var eye=camera.global_position
	var game=hud.chapter.game
	for i in stroke.size():
		var point=stroke[i]
		if not point.is_finite(): return false
		# project() already checked and projected the tip for spacing.
		if i==1 and tip.is_finite(): line[i]=tip
		else:
			if camera.is_position_behind(point): return false
			line[i]=camera.unproject_position(point)
			if not line[i].is_finite() or hud.reserved.has_point(line[i]): return false
		if not game.clear_line(eye,point+Vector3.UP*.025): return false
	strokes.append(line)
	return true

func project(hud,camera: Camera3D,points: PackedVector3Array,path: PackedVector3Array,remaining: float):
	var viewport: Vector2=hud.size
	var safe=Rect2(Vector2(34,65),viewport-Vector2(68,164))
	# Number the marks from the destination. Walking along the path or
	# recalculating its start won't drag the pattern along with the player.
	# Look farther down the road without doing more ground probes per
	# frame. The wider spacing also keeps the marks distinct at speed.
	var riding=mode!=Mode.WALK
	var stride=1.6 if riding else STRIDE
	var preview=20. if riding else PREVIEW
	var step=floori((remaining-(2.2 if riding else 1.))/stride)
	var sample=remaining-step*stride
	var along=0.
	var now=Time.get_ticks_msec()
	if mode!=sampled_mode or path!=floor_path or now-sampled_at>750:
		footprints.clear()
		floor_path=path
		sampled_mode=mode
		sampled_at=now
	var best=INF
	var last=Vector2.INF
	for i in range(1,points.size()):
		var delta=points[i]-points[i-1]
		var length=delta.length()
		if length<.001: continue
		var forward=delta/length
		while sample<=along+length+.0001:
			if sample>preview: return
			if not footprints.has(step):
				var offset=sample-along
				var at=points[i-1]+forward*offset
				# In third person the centreline runs straight through the
				# rider. Pull a single ribbon to the right, tapering back to
				# each bend, and keep both wings on supported pavement.
				if mode==Mode.CHASE:
					var shift=.95*smoothstep(0.,1.4,minf(offset,length-offset))
					at+=forward.cross(Vector3.UP)*shift
				footprints[step]=floor_stroke(hud.chapter,at,forward,2.2 if riding else 1.)
			var stroke: PackedVector3Array=footprints[step]
			sample+=stride
			step-=1
			if stroke.is_empty(): continue
			var ground=stroke[1]
			if camera.is_position_behind(ground): continue
			var screen=camera.unproject_position(ground)
			if not screen.is_finite() or not safe.has_point(screen) or hud.reserved.has_point(screen): continue
			if hud.clamp_marker(screen).distance_to(screen)>2.: continue
			if last.distance_to(screen)<11.: continue
			if not add_stroke(hud,camera,stroke,screen):
				# A close helmet view can see the bike's nose between
				# the lens and the first mark. Later marks still test LOS.
				if riding and sample-stride<4.5: continue
				return
			last=screen
			# Prefer a near tip: the badge should leave the tighter grouping
			# at the far end of the trail visible, especially around a turn.
			var score=absf(screen.y-viewport.y*.79)+absf(screen.x-viewport.x*.50)*.13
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
	var label={"origin":at,"width":width,"text":caption,"second_line":true}
	badge=hud.place_label(badge,label,not anchor.is_finite())
	bounds=label.bounds.grow(6.)
	baseline=label.origin.round()

func paint(canvas: Control):
	for i in strokes.size():
		var path=strokes[i]
		if canvas.masked(Rect2(path[0],Vector2.ZERO).expand(path[1]).expand(path[2]).grow(3.)): continue
		var alpha=clampf(.84-.055*i,.38,.84)
		if bounds.has_point(path[1]): alpha*=.32
		var span=path[0].distance_to(path[1])+path[1].distance_to(path[2])
		var thickness=clampf(span*.046,1.6,4.)
		canvas.draw_polyline(path,Color(SHADOW,.8*alpha),thickness*1.8,true)
		canvas.draw_polyline(path,Color(LIGHT,alpha),thickness,true)
	if not badge.is_finite(): return
	var edge=badge.direction_to(anchor) if anchor.is_finite() else heading
	if anchor.is_finite():
		var tip=anchor+Vector2.UP*5
		if not canvas.masked(Rect2(badge,Vector2.ZERO).expand(tip).grow(5.)):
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
	if mode==Mode.WALK:
		Ink.shade(canvas,Rect2(baseline-Vector2(3,14),Vector2(width+6,38)))
		var rim=diamond(badge,19.)
		canvas.draw_colored_polygon(rim,Color("101929de"))
		canvas.draw_polyline(rim,Color(SHADOW,.8),4.,true)
		canvas.draw_polyline(rim,LIGHT,1.6,true)
		Signs.stamp(canvas,badge,"steps",19,LIGHT)
	else:
		Signs.stamp(canvas,badge+Vector2(0,1),"route",26,SHADOW)
		Signs.stamp(canvas,badge,"route",24,Color("55e2ff"))
	for row in 2:
		var text=instruction if row else caption
		var pos=baseline+Vector2.DOWN*22*row
		canvas.draw_string_outline(face,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17-row,4,Color("070c16ca"))
		canvas.draw_string(face,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17-row,LIGHT if row else Color("fff3da"))

static func diamond(center: Vector2,r: float) -> PackedVector2Array:
	return PackedVector2Array([center+Vector2.UP*r,center+Vector2.RIGHT*r,center+Vector2.DOWN*r,center+Vector2.LEFT*r,center+Vector2.UP*r])
