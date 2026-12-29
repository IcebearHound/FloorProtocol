extends RefCounted
## Labels are solved in a 900-high, square-pixel coordinate space. Only
## the final positions are converted into the stretched HUD canvas.
const NAMES=["tv","settings","new","continue","network","exit","identity","modes","tape"]
const MARKERS=["lamp","mug","pen","clock","chair","cabinet","desk","notice","sign","glass","door","keys"]
const CLEAR=["settings","tv","mug","lamp","clock","pen","network","new","continue","notice","sign","keys","chair","identity","modes","tape"]
const MARKER_POINTS={
	"tape":Vector3(.5,.92,1.),
	"lamp":Vector3(.5,.85,.5),"chair":Vector3(.44,.86,.5),
	"clock":Vector3(.836,.778,.5),"notice":Vector3(.84,.15,.5),
	"keys":Vector3(.436,.524,.99),"sign":Vector3(.918,.82,.5),
	"pen":Vector3(.865,.5,.5),"mug":Vector3(.195,.795,.5),
	"new":Vector3(.26,.38,.86),"continue":Vector3(.41,.53,.85),
	"identity":Vector3(.22,.48,.35),"modes":Vector3(.89,.48,.54)
}
# Preferred centre of the complete printed ticket relative to its pin.
const SIDES={
	"tape":Vector2(0,-59),
	"tv":Vector2(-119,-60),"settings":Vector2(-131,-63),"exit":Vector2(0,-60),
	"new":Vector2(-59,103),"continue":Vector2(-17,113),"network":Vector2(43,119),
	"identity":Vector2(-169,-52),"modes":Vector2(169,-52),
	"lamp":Vector2(92,-32),"mug":Vector2(-93,65),"pen":Vector2(2,87),
	"clock":Vector2(102,-55),"chair":Vector2(117,5),"cabinet":Vector2(-41,91),
	"desk":Vector2(-54,91),"notice":Vector2(86,31),"sign":Vector2(85,-73),
	"glass":Vector2(-101,-38),"door":Vector2(-93,95),"keys":Vector2(91,86)
}
var marker_anchors={}
var marker_centers={}
var hit_anchor=Vector2.ZERO
var offsets={}
var previous_size=Vector2.ZERO
var last_focus=""
var entries={}

func reset_layout():
	marker_centers.clear(); offsets.clear()
	entries.clear(); last_focus=""

func _project(stage,key: String) -> Rect2:
	var data=stage.props.items[key]
	# A rotated chair or phone has a much wider world-axis box than the
	# actual silhouette. Project its local mesh corners just once.
	var single=data.meshes.size()==1
	var part=data.meshes[0] if single else data.node
	var bounds=part.get_aabb() if single else data.label_bounds
	var result=Rect2()
	var first=true
	for i in 8:
		var world=part.to_global(bounds.get_endpoint(i))
		if stage.camera.is_position_behind(world): continue
		var point: Vector2=stage.camera.unproject_position(world)/stage.game.hud.canvas.scale.y
		if first: result=Rect2(point,Vector2.ZERO); first=false
		else: result=result.expand(point)
	return result

func marker_world(stage,key: String) -> Vector3:
	var data=stage.props.items[key]
	if key=="glass": return stage.to_global(stage.passage.point_at(Vector2(.245,.34)))
	if key=="door": return stage.to_global(stage.door.point_at(Vector2(.843,.532)))
	if key=="tv": return stage.tv_gallery.television.to_global(Vector3(-.258,.325,.217))
	if not marker_anchors.has(key):
		var box: AABB=data.label_bounds
		var local=box.position+box.size*MARKER_POINTS.get(key,Vector3(.5,.5,.5))
		if key=="cabinet":
			var front=data.node.find_child("FirstDrawerFront",true,false)
			local=data.node.to_local(front.to_global(front.get_aabb().get_center()))
		elif key=="settings": local=Vector3(-.038,.10,.066) # Ignore the whip antenna.
		elif key=="desk": local=Vector3(.922,.81,.395)
		elif key=="exit": local=Vector3(.03,-.492,.125)
		marker_anchors[key]=local
	return data.node.to_global(marker_anchors[key])

func arrange(stage,delta: float=1./60.):
	var canvas=stage.game.hud.canvas.scale
	var ratio=canvas.y/canvas.x
	var hud=Vector2(ratio,1)
	var span=Vector2(1440./ratio,900)
	var wide=stage.navigation.exploring
	var drawer=stage.drawer_inspecting
	if previous_size!=canvas:
		previous_size=canvas; reset_layout()
	var inset=36. if wide else stage.navigation.panel.position.x/ratio+336.
	var limits=Rect2(inset,52.,span.x-inset-32.,735.)
	var mouse=stage.cursor/canvas.y
	var focused=stage.hover
	if not stage.room_interactive() or (not wide and (not stage.pointer_mode or stage.navigation_contains(stage.cursor))):
		focused=""
	if last_focus!=focused:
		if last_focus in MARKERS or not wide: offsets.erase(last_focus)
		hit_anchor=Vector2.ZERO
		last_focus=focused
	var points={}
	var blocks: Array[Rect2]=[]
	var surfaces: Array[Rect2]=[]
	if not wide:
		blocks.append(Rect2(0,35,stage.navigation.panel.position.x/ratio+452.,220.))
	for key in stage.props.items:
		var item=stage.props.items[key]
		var button=stage.room_buttons[key] if key in stage.PRIMARY else stage.buttons[key]
		entries[key]=button
		if drawer!=(key in ["identity","modes"]) or not item.node.is_visible_in_tree() or (drawer and stage.drawer_blend<.94):
			button.hide(); continue
		var world=marker_world(stage,key)
		var target=stage.camera.unproject_position(world)/canvas.y
		if stage.camera.is_position_behind(world):
			button.hide(); continue
		if not wide:
			# The whole pane is interactive. Keep the title view clear while
			# tracing the fog, unless the pointer is near the left mullion.
			if key=="glass" and target.distance_to(mouse)>94. and not button.contains(stage.cursor):
				button.hide(); continue
			# A large or partly cropped surface can be hit far from its usual
			# pin. Latch that first hit so the caption never chases the cursor.
			if focused==key and hit_anchor==Vector2.ZERO:
				if not limits.grow(-9.).has_point(target) or (key in ["desk","exit","chair"] and target.distance_to(mouse)>95.):
					hit_anchor=mouse
			if focused==key and hit_anchor!=Vector2.ZERO:
				target=hit_anchor
			elif not limits.grow(-9.).has_point(target):
				button.hide(); continue
		var hint=item.hint
		if key=="continue":
			hint="尚无存档" if button.disabled else "继续调查  "+stage.buttons[key].text.get_slice("    /    ",1)
		button.prepare(ratio,(not wide and key!="tape") or key in MARKERS,hint,not wide and key=="tape")
		var pin=target.clamp(limits.position+Vector2.ONE*16,limits.end-Vector2.ONE*16)
		if button.marker and wide:
			var old=marker_centers.get(key,pin)
			var dt=clampf(delta,0.,.05)
			pin=old.move_toward(old.lerp(pin,1.-exp(-dt*35.)),360.*dt)
			marker_centers[key]=pin
		points[key]=pin
		blocks.append(Rect2(pin-Vector2.ONE*19,Vector2.ONE*38))
	# Protect the objects themselves, not just their hot spots. In
	# particular the whip antenna extends far above the radio's pin.
	if wide or focused!="":
		if not drawer:
			# Keep the red umbrella, handprint and reflection in the clear.
			var pane=stage.passage
			var a=stage.camera.unproject_position(stage.to_global(pane.point_at(Vector2(.36,.13))))
			var b=stage.camera.unproject_position(stage.to_global(pane.point_at(Vector2(.68,.92))))
			surfaces.append(Rect2(a/canvas.y,(b-a)/canvas.y))
			if wide:
				# Keep the service number and the opening beside the chain readable.
				a=stage.camera.unproject_position(stage.to_global(stage.door.point_at(Vector2(.14,.16))))
				b=stage.camera.unproject_position(stage.to_global(stage.door.point_at(Vector2(1.19,.43))))
				surfaces.append(Rect2(a/canvas.y,(b-a)/canvas.y))
		for key in CLEAR:
			if points.has(key): surfaces.append(_project(stage,key))
	# Visible names are stable across focus changes. Reserve space for
	# their verbs even before the player points at them.
	for key in NAMES:
		if not points.has(key): continue
		var button=entries[key]
		if button.marker: continue
		var pin=points[key]
		var ticket=_caption(key,button,pin,blocks,surfaces,limits)
		var card=Rect2(ticket.position+Vector2((ticket.size.x-button.size.x)*.5,0),button.size)
		button.place(pin*hud,_to_hud(card,hud),_to_hud(ticket,hud),key==focused,1.)
		blocks.append(ticket.grow(6))
	for key in points:
		var button=entries[key]
		if not button.marker: continue
		var pin=points[key]
		var hot=key==focused
		var alpha=1. if hot or wide else 1.-smoothstep(20.,84.,pin.distance_to(mouse))
		if not wide and (not stage.pointer_mode or stage.navigation_contains(stage.cursor)): alpha=0.
		var hit=Rect2(pin-button.size*.5,button.size)
		var ticket=_caption(key,button,pin,blocks,surfaces,limits) if hot else Rect2()
		button.place(pin*hud,_to_hud(hit,hud),_to_hud(ticket,hud),hot,alpha)

func _to_hud(rect: Rect2,hud: Vector2) -> Rect2:
	return Rect2(rect.position*hud,rect.size*hud)

func _caption(key: String,button,pin: Vector2,blocks: Array[Rect2],surfaces: Array[Rect2],limits: Rect2) -> Rect2:
	var size=button.ticket_size()
	var preferred: Vector2=SIDES[key]
	# Camera drift must not send a readable ticket to another side. Keep
	# a small amount of hysteresis at the edges of the neighbouring pins.
	if offsets.has(key):
		var remembered=_fit(pin+offsets[key],size,limits)
		if _cost(remembered.grow(-3.),blocks)==0.: return remembered
	var candidates=[preferred,preferred*Vector2(-1,1),Vector2(0,-88),Vector2(0,91),
		Vector2(-115,-51),Vector2(115,-51),Vector2(-113,65),Vector2(113,65),
		Vector2(-142,5),Vector2(142,5),Vector2(0,-134),Vector2(-91,120),
		Vector2(91,120),Vector2(0,138),Vector2(-122,-105),Vector2(122,-105)]
	# On a 4:3 display the tape ticket occupies the left of the notice.
	# The remaining gap is between the exit pin and the chair.
	if key=="notice": candidates.append(Vector2(96,50))
	var best=Rect2(); var minimum=INF
	for offset in candidates:
		var box=_fit(pin+offset,size,limits)
		# Other hit targets always outrank avoiding a decorative edge.
		var cost=_cost(box,blocks)*10000.+_cost(box,surfaces)
		if cost<minimum:
			minimum=cost; best=box
		if cost==0.: break
	# On narrow views the record book and tape can leave no clear pen
	# slot. Fit the slip beside the live lamp pin, between the TV and mug.
	if key=="pen" and marker_centers.has("lamp") and _cost(best,blocks)>0.:
		var gap=(size.x+entries.lamp.size.x)*.5+8.
		var beside=_fit(marker_centers.lamp-Vector2(gap,0),size,limits)
		if _cost(beside,blocks)==0.: best=beside
	offsets[key]=best.get_center()-pin
	return best

func _fit(center: Vector2,size: Vector2,limits: Rect2) -> Rect2:
	return Rect2((center-size*.5).clamp(limits.position,limits.end-size),size)

func _cost(rect: Rect2,blocks: Array[Rect2]) -> float:
	var cost=0.
	for block in blocks:
		if rect.intersects(block): cost+=rect.intersection(block).get_area()
	return cost

