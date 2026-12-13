extends Control
var chapter
var marker_shapes=[]
var marker_labels=[]
func _ready(): mouse_filter=Control.MOUSE_FILTER_IGNORE
func available() -> bool:
	if is_instance_valid(chapter) and is_instance_valid(chapter.actions.textbox) and chapter.actions.textbox.is_visible_in_tree(): return false
	if is_instance_valid(chapter):
		if is_instance_valid(chapter.game.local_player) and chapter.game.local_player.hidden: return false
		var f=chapter.public.get("five_day",{})
		if f.get("event","")=="D5-03" and is_instance_valid(chapter.game.local_player) and chapter.game.local_player.traversing: return false
		if f.get("event","")=="D3-03" and f.get("world",{}).get("pizza",{}).get("active",false): return false
		if f.get("event","")=="D2-04" and f.get("world",{}).get("actors",{}).get("alley_figure",{}).get("phase","") in ["wall","turn"]: return false
		if chapter.five_day.preparation.reserve.packing.active(): return false
		if chapter.five_day.night.quiet_hud(chapter.public): return false
		if is_instance_valid(chapter.interaction_indicator) and chapter.interaction_indicator.visible and chapter.interaction_indicator.current.get("source","")=="escape": return false
		var transit=chapter.public.get("five_day",{}).get("world",{}).get("evacuation",{})
		if transit.get("boarded",false) and not transit.get("arrived",false): return false
	return is_instance_valid(chapter) and chapter.active and chapter.Layout.active(chapter) and not chapter.game.pointer.blocked()
func _process(_delta):
	visible=available()
	if not visible: return
	marker_labels.clear()
	var camera=chapter.game.get_viewport().get_camera_3d()
	if camera and is_instance_valid(chapter.game.local_player):
		# Taking the rod means stepping off the pedal. Guide the free
		# partner to it without hiding explicit teammate pins.
		var busy=chapter.public.get("five_day",{}).get("event","")=="D5-06" and chapter.five_day.hatch_struggle.holding_for_crew()
		# The paired dots show both feet and the remaining span. Don't put
		# a second "support" target on the patient's own shoulder.
		var cue=chapter.interaction_indicator
		if is_instance_valid(cue) and cue.visible and cue.current.has("crossing"): busy=true
		var key="" if busy else chapter.handbook.destination()
		if key=="five_evac_support" and chapter.game.players.size()>1 and chapter.five_day.evacuation.route.pair.near(chapter.game.local_player):
			busy=true; key=""
		var route={} if busy else chapter.handbook.navigation_route()
		var here=chapter.game.local_player.global_position
		var detour: Dictionary=route.get("detour",{})
		if route.get("key","")!=key: detour={}
		if detour.is_empty() and is_instance_valid(chapter.targets.get(key)):
			var target=chapter.targets[key]; var at: Vector3=target.global_position
			var title=chapter.handbook.marker_title(key)
			var bay=key=="five_fuel_window" and chapter.Reach.accessible(chapter.game.local_player,target)
			if bay:
				at=chapter.five_day.fuel.inspection_point(); title="三号位"
			# Once the reticle gives an action, let the prop occupy the focus
			# area. Keep peer pins and detours independent of the local target.
			var aimed=(bay or here.distance_squared_to(at)<21.16) and chapter.presentation_aim()==key
			var active=aimed and (bay or not chapter.prompt.text.is_empty() or (is_instance_valid(chapter.interaction_indicator) and chapter.interaction_indicator.visible))
			if key in ["five_well_plate","five_well_module","five_well_mark","five_well_crank","five_well_rubbing"] and here.distance_to(at)<1.8:
				active=true # Do not print a second nameplate across the mechanism.
			if key=="five_hatch" and chapter.public.get("five_day",{}).get("event","")=="D5-02" and here.distance_to(at)<2.25:
				active=true # Keep the three catches visible under the reticle.
			if not active:
				var nudge=Vector2(80,-66)*(size.y/900.0) if aimed else Vector2.ZERO
				marker(at,title,Color("ffd277"),camera,nudge)
		var next=detour_marker(route,here,detour) if not detour.is_empty() else road_marker(route,here)
		if not next.is_finite():
			var approach=staged_road_marker(route,here)
			if approach.is_finite() and chapter.handbook.wants_staged_approach(str(route.get("key",""))): next=approach
		if next.is_finite(): marker(next+Vector3.UP*.2,str(detour.get("title","沿路前进")),Color("64b6ff"),camera)

		for pin in chapter.map_pins.values():
			var point=chapter.handbook.map_pin_position(pin)
			if point.is_finite(): marker(point+Vector3.UP*.55,str(pin.get("name","队友"))+" 标点",Color("8bc9ff"),camera)
	while marker_shapes.size()>marker_labels.size(): marker_shapes.pop_back().queue_free()
	queue_redraw()
static func detour_marker(route: Dictionary,here: Vector3,detour: Dictionary) -> Vector3:
	var path: PackedVector3Array=route.path
	for i in range(int(detour.before)):
		if path[i].distance_to(here)>1.2: return path[i]
	return detour.position


static func road_marker(route: Dictionary,here: Vector3) -> Vector3:
	if route.get("status")!="ready": return Vector3.INF
	var path: PackedVector3Array=route.path
	for point in path:
		if point.distance_to(here)<=1.2: continue
		if point.distance_to(route.goal)>2: return point
		break
	return Vector3.INF

static func staged_road_marker(route: Dictionary,here: Vector3) -> Vector3:
	# Old bends win before the task opt-in check. A short, straight stage
	# can still point at its reachable projected endpoint.
	if route.get("status")!="ready" or not route.get("staged",false) or route.get("pin",false): return Vector3.INF
	var path: PackedVector3Array=route.path
	if path.is_empty(): return Vector3.INF
	var end=path[-1]
	if end.is_finite() and end.distance_to(here)>1.2 and end.distance_to(route.goal)<=.65: return end
	return Vector3.INF

func shape(index: int) -> Node2D:
	if index<marker_shapes.size(): return marker_shapes[index]
	# Keep these draw commands alive. Rebuilding a stroked arc every frame
	# forces expensive native canvas geometry updates even when it is unchanged.
	var ring=Node2D.new(); ring.show_behind_parent=true; add_child(ring)
	ring.draw.connect(func(): ring.draw_arc(Vector2.ZERO,7,0,TAU,16,Color.WHITE,2))
	var arrow=Node2D.new(); ring.add_child(arrow)
	arrow.draw.connect(func(): arrow.draw_line(Vector2.ZERO,Vector2(13,0),Color.WHITE,2))
	marker_shapes.append(ring)
	return ring
func label_layout(edge: Vector2,title: String,suffix: String,font: Font) -> Dictionary:
	var limit=maxf(1,size.x-96)
	var label=title+suffix
	if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>limit:
		while not title.is_empty() and font.get_string_size(title+"…"+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>limit:
			title=title.left(title.length()-1)
		label=title+"…"+suffix
	var width=minf(limit,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
	var at=edge+Vector2(11,5)
	if at.x+width>size.x-32: at.x=edge.x-11-width
	at.x=clampf(at.x,32,maxf(32,size.x-32-width))
	return {"text":label,"origin":at,"width":width}
func marker(at: Vector3,text: String,color: Color,camera: Camera3D,screen_offset: Vector2=Vector2.ZERO):
	var font=chapter.game.hud.theme.default_font
	var behind=camera.is_position_behind(at)
	var local=camera.to_local(at); var bearing=Vector2(local.x,-local.y)
	if bearing.length_squared()<.001: bearing=Vector2.DOWN
	var point=camera.unproject_position(at) if not behind else size*.5+bearing.normalized()*size.length()
	point+=screen_offset
	var edge=point.clamp(Vector2(60,155),size-Vector2(160,110))
	# Reserve the two bottom corners for personal status and quick slots.
	if edge.x<330: edge.y=minf(edge.y,size.y-218)
	if edge.x>size.x-470: edge.y=minf(edge.y,size.y-164)
	var offscreen=behind or not point.is_equal_approx(edge)
	var suffix=" · %s m"%roundi(chapter.game.local_player.global_position.distance_to(at))
	var label=label_layout(edge,text,suffix,font)
	# Different objectives can share a screen edge. Keep the true destination
	# closest to its projection; shift subsequent breadcrumbs by whole lines.
	var box=Rect2(Vector2(minf(edge.x-9,label.origin.x),edge.y-11),Vector2(label.width+22,22))
	var direction=1 if edge.y<size.y*.5 else -1
	for _i in marker_labels.size():
		if not marker_labels.any(func(previous): return box.intersects(previous.bounds)): break
		box.position.y+=direction*26; edge.y+=direction*26; label.origin.y+=direction*26
	label.bounds=box
	var ring=shape(marker_labels.size()); ring.position=edge; ring.modulate=color
	var arrow=ring.get_child(0); arrow.visible=offscreen
	if offscreen: arrow.rotation=(point-size*.5).angle()
	label.color=color; marker_labels.append(label)
func _draw():
	if not is_instance_valid(chapter) or not is_instance_valid(chapter.game.local_player): return
	if not available(): return
	var font=chapter.game.hud.theme.default_font
	for label in marker_labels:
		draw_string_outline(font,label.origin,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,14,4,Color("101715"))
		draw_string(font,label.origin,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,14,label.color)
