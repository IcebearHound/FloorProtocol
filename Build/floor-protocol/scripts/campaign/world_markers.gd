extends Control
const Bearing=preload("res://scripts/travel_bearing.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
var chapter
var marker_shapes=[]
var marker_labels=[]
var reserved=Rect2()
var bend=Vector2.INF
var bend_direction=Vector2.UP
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
	bend=Vector2.INF
	marker_labels.clear()
	if not visible:
		if is_instance_valid(chapter) and chapter.active and chapter.Layout.active(chapter): chapter.instrument.clear_leg()
		return
	reserve_panel(chapter.objective_hud)
	var camera=chapter.game.get_viewport().get_camera_3d()
	if camera and is_instance_valid(chapter.game.local_player):
		# Taking the rod means stepping off the pedal. Guide the free
		# partner to it without hiding explicit teammate pins.
		var busy=chapter.public.get("five_day",{}).get("event","")=="D5-06" and chapter.five_day.hatch_struggle.holding_for_crew()
		# The paired dots show both feet and the remaining span. Don't put
		# a second "support" target on the patient's own shoulder.
		var cue=chapter.interaction_indicator
		# A clue on the far side of the glass should not have a flag
		# printed on top. Teammates' explicit pins still paint below.
		if chapter.detail_focus>.5 or (is_instance_valid(cue) and cue.visible and cue.current.has("crossing")): busy=true
		# The trip dial points to the next rideable street. Do not also
		# draw the pedestrian shortcut, but keep explicit teammate pins.
		var rider=chapter.rides.riders.get(chapter.game.local_player.peer_id)
		if rider!=null and chapter.rides.Round.assignment(chapter.public,rider.v.key): busy=true
		var key="" if busy else chapter.handbook.destination()
		if key=="five_evac_support" and chapter.game.players.size()>1 and chapter.five_day.evacuation.route.pair.near(chapter.game.local_player):
			busy=true; key=""
		var route={} if busy else chapter.handbook.navigation_route()
		var here=chapter.game.local_player.global_position
		var detour: Dictionary=route.get("detour",{})
		if route.get("key","")!=key: detour={}
		var active=false
		var level_hint=""
		var station=Vector3.INF
		var manual=bool(route.get("pin",false))
		var ready=route.get("status")=="ready"
		var lead=detour_marker(route,here,detour) if not detour.is_empty() else road_marker(route,here)
		if not lead.is_finite():
			var approach=staged_road_marker(route,here)
			if approach.is_finite() and chapter.handbook.wants_staged_approach(str(route.get("key",""))): lead=approach
		# A route is a single signal. A destination behind a wall must not
		# compete with the first bend. Keep deliberate teammate pins separate.
		if not manual and detour.is_empty() and is_instance_valid(chapter.targets.get(key)):
			var target=chapter.targets[key]
			station=target.global_position
			# The dial already measures walking distance to the socket.
			# A second distance to the ceiling is not a second route.
			var socket=key.begins_with("camera_") and chapter.public.get("five_day",{}).get("event")=="D4-02"
			var title="" if socket else chapter.handbook.marker_title(key)
			var bay=key=="five_fuel_window" and chapter.Reach.accessible(chapter.game.local_player,target)
			if bay:
				station=chapter.five_day.fuel.inspection_point(); title="三号位"
			var near=here.distance_squared_to(station)<21.16
			var aimed=(bay or near) and chapter.presentation_aim()==key
			if route.has("recover"):
				station=route.goal+Vector3.UP*.17
				title=route.title
				near=here.distance_squared_to(station)<21.16
				aimed=near and chapter.game.ground.target(chapter.game.local_player)==route.recover
			active=aimed and (bay or not chapter.prompt.text.is_empty() or (is_instance_valid(cue) and cue.visible))
			# Keep the mesh and rail in view. Their own lights take over from
			# the destination label, not from deliberate map pins.
			# Once we have seen her, the offered hands and her voice should
			# hold our gaze, not an offscreen arrow over the number on 101.
			if near and key=="five_aunt" and chapter.five_day.invitation.greeted: active=true
			if key=="five_evac_steps" and aimed: active=true
			if near and key in ["pipe","five_wired_speaker"] and chapter.public.get("five_day",{}).get("event","")=="D5-05":
				# The amber/green pools already identify the two inputs here.
				# Leave the cue on approach, never on top of a neighbouring dial.
				var delta_to_shelf=station-camera.global_position
				if delta_to_shelf.length_squared()<4.6 and -camera.global_basis.z.dot(delta_to_shelf.normalized())>.70 and chapter.Reach.accessible(chapter.game.local_player,target,3.1):
					active=true
			if key=="five_evac_support" and here.distance_to(station)<1.7: active=true
			if key.begins_with("five_well_") and here.distance_to(station)<1.8: active=true
			if key=="five_hatch" and chapter.public.get("five_day",{}).get("event","")=="D5-02" and here.distance_to(station)<2.25: active=true
			# While the route is being reacquired, do not project a doorway
			# through another floor or replace walking metres with a short chord.
			var endpoint: Vector3=route.get("final_goal",route.get("goal",station-Vector3.UP))
			if not active and not ready and absf(endpoint.y-here.y)>2.5:
				level_hint="楼上" if endpoint.y>here.y else "楼下"
				if not title.is_empty() and not title in chapter.objective.text: level_hint+="  ·  "+title
			elif not active and not lead.is_finite() and (not ready or not route.get("staged",false)):
				var nudge=Vector2(80,-66)*(size.y/900.0) if aimed else Vector2.ZERO
				marker(station,title,Color("ffd277"),camera,nudge,Signs.symbol(key),not ready)
		var dial=chapter.instrument
		if busy or not ready and not station.is_finite():
			dial.clear_leg(route.get("mobile",false))
		else:
			var via=level_hint
			var aim=Vector3.INF
			if ready and not active:
				if lead.is_finite():
					aim=lead
					var ground=lead+Vector3.UP*.18
					if not camera.is_position_behind(ground):
						var screen=camera.unproject_position(ground)
						if Rect2(size*Vector2(.15,.23),size*Vector2(.70,.52)).has_point(screen):
							bend=screen
							bend_direction=project_leg(camera,ground,leg_tangent(route.path,here,lead))
				elif station.is_finite() and not route.get("staged",false): aim=station
				else: aim=route.goal
				if not detour.is_empty(): via=str(detour.title)
				elif manual: via="我的标点"
				elif key.begins_with("camera_"): via=str(route.title).get_slice(" · ",0) if chapter.objective.text.begins_with("抬头") else ""
				elif not chapter.handbook.tracked_place.is_empty() or route.get("staged",false): via=str(route.title).get_slice(" · ",0)
				# Same-room jobs often already name the pane in the verb line.
				if not via.is_empty() and via in chapter.objective.text: via=""
				var rise=route.goal.y-here.y
				if absf(rise)>2.5:
					via=("上楼" if rise>0 else "下楼")+("  ·  "+via if not via.is_empty() else "")
			dial.lead(chapter.game.local_player,str(route.get("key",key)),aim,float(route.get("distance",0)),via,manual,active)
		for id in chapter.map_pins:
			# A saved pin stays on the map. Only show its bearing when it
			# actually leads along our route. Other players keep their calls.
			var own=str(id)==str(chapter.game.multiplayer.get_unique_id())
			if own and (not manual or lead.is_finite()): continue
			var pin=chapter.map_pins[id]
			var point=chapter.handbook.map_pin_position(pin)
			if point.is_finite(): marker(point+Vector3.UP*.55,"我的标点" if own else str(pin.get("name","队友"))+" 标点",Color("8bc9ff"),camera,Vector2.ZERO,"pin")
	while marker_shapes.size()>marker_labels.size(): marker_shapes.pop_back().queue_free()
	queue_redraw()
# A map query may be reused across .65 m of walking. Project onto
# its first legs before advancing; otherwise the arrow points backwards
# just past a bend. Do not skip a close corner beside a banister or jamb.
static func next_leg(path: PackedVector3Array,here: Vector3) -> int:
	if path.size()<2: return path.size()
	var nearest=INF; var index=1
	var left=here.distance_to(path[0])+.65
	for i in range(1,path.size()):
		var length=path[i].distance_to(path[i-1])
		if length<.001: continue
		var foot=Geometry3D.get_closest_point_to_segment(here,path[i-1],path[i])
		var dist=foot.distance_squared_to(here)
		if dist<=nearest:
			nearest=dist
			index=i
		left-=length
		if left<=0.: break
	while index<path.size():
		var delta=path[index]-here
		if absf(delta.y)>.75 or Vector2(delta.x,delta.z).length()>.21: break
		index+=1
	return index

# The dial points to the corner. The two painted marks on the floor
# face along the outgoing leg, not back along the player's approach.
static func leg_tangent(path: PackedVector3Array,here: Vector3,lead: Vector3) -> Vector3:
	var direction=lead-here
	var index=next_leg(path,here)
	if index<path.size() and path[index].distance_squared_to(lead)<.01:
		for i in range(index+1,path.size()):
			var after=path[i]-lead
			if Vector2(after.x,after.z).length_squared()>.01:
				direction=after; break
	direction.y=0
	return direction.normalized()

static func project_leg(camera: Camera3D,at: Vector3,heading: Vector3) -> Vector2:
	var end=at+heading*.4
	if at.y<camera.global_position.y-.1 and not camera.is_position_behind(end):
		var line=camera.unproject_position(end)-camera.unproject_position(at)
		if line.length_squared()>.01: return line.normalized()
	var view=camera.global_basis.z
	return Bearing.planar(heading,atan2(view.x,view.z)) if not heading.is_zero_approx() else Vector2.UP

static func detour_marker(route: Dictionary,here: Vector3,detour: Dictionary) -> Vector3:
	var path: PackedVector3Array=route.path
	var i=next_leg(path,here)
	return path[i] if i<int(detour.before) else detour.position

static func road_marker(route: Dictionary,here: Vector3) -> Vector3:
	if route.get("status")!="ready": return Vector3.INF
	var path: PackedVector3Array=route.path
	var i=next_leg(path,here)
	if i>=path.size()-1 or path[i].distance_to(route.goal)<.75: return Vector3.INF
	return path[i]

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
	ring.draw.connect(func():
		ring.draw_circle(Vector2.ZERO,14,Color("10171cfa"),true,-1,true)
		ring.draw_arc(Vector2.ZERO,13,0,TAU,32,Color.WHITE,1.6,true))
	var arrow=Node2D.new(); ring.add_child(arrow)
	arrow.draw.connect(func():
		var path=PackedVector2Array([Vector2(16,-5),Vector2(21,0),Vector2(16,5)])
		arrow.draw_polyline(path,Color("10171c"),5,true)
		arrow.draw_polyline(path,Color.WHITE,2.5,true))
	var glyph=Sprite2D.new(); glyph.scale=Vector2.ONE*(18./96.)
	glyph.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ring.add_child(glyph)
	marker_shapes.append(ring)
	return ring
func label_layout(edge: Vector2,title: String,suffix: String,font: Font) -> Dictionary:
	var limit=maxf(1,size.x-116)
	var label=title+suffix
	if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>limit:
		while not title.is_empty() and font.get_string_size(title+"…"+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>limit:
			title=title.left(title.length()-1)
		label=title+"…"+suffix
	var width=minf(limit,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)
	var at=edge+Vector2(26,5)
	if at.x+width>size.x-32: at.x=edge.x-26-width
	at.x=clampf(at.x,32,maxf(32,size.x-32-width))
	return {"text":label,"origin":at,"width":width}
func clamp_marker(point: Vector2) -> Vector2:
	var edge=point.clamp(Vector2(60,155),size-Vector2(160,110))
	# Reserve the two bottom corners for personal status and quick slots.
	if edge.x<330: edge.y=minf(edge.y,size.y-244)
	if edge.x>size.x-470: edge.y=minf(edge.y,size.y-164)
	return edge

# The dial, progress bar and latest receipt form one live obstacle. A pin
# can point off-screen without covering either line of the current objective.
func reserve_panel(panel: Control):
	reserved=Rect2()
	if is_instance_valid(panel) and panel.is_visible_in_tree():
		var local=get_global_transform_with_canvas().affine_inverse()*panel.get_global_transform_with_canvas()
		reserved=(local*Rect2(Vector2.ZERO,panel.size.max(panel.get_combined_minimum_size()))).grow(7.)

# Keep the bearing and avoid changing sides as neighbouring pins enter
# the frame. Try the nearest free row above and below the projected one.
func free_row(box: Rect2,sign_y: int) -> float:
	for attempt in marker_labels.size()+2:
		var obstacle=Rect2()
		if reserved.has_area() and box.intersects(reserved):
			obstacle=reserved
		else:
			for other in marker_labels:
				if box.intersects(other.bounds):
					obstacle=other.bounds
					break
		if not obstacle.has_area(): return box.position.y
		box.position.y=ceilf(obstacle.end.y+3.) if sign_y>0 else floorf(obstacle.position.y-box.size.y-3.)
		if box.position.y<28. or box.end.y>size.y-95.: break
	return INF

func place_label(edge: Vector2,label: Dictionary,arrow: bool) -> Vector2:
	var dx=24. if arrow else 16.
	var box=Rect2(edge-Vector2(dx,dx),Vector2.ONE*dx*2.)
	if not label.text.is_empty():
		box=box.merge(Rect2(label.origin-Vector2(4,18),Vector2(label.width+9,26)))
	var down=free_row(box,1)
	if down!=box.position.y:
		var up=free_row(box,-1)
		var row=up if is_finite(up) and (not is_finite(down) or box.position.y-up<down-box.position.y) else down
		if is_finite(row):
			var shift=row-box.position.y
			edge.y+=shift; label.origin.y+=shift; box.position.y=row
	label.bounds=box
	return edge

func marker(at: Vector3,text: String,color: Color,camera: Camera3D,screen_offset: Vector2=Vector2.ZERO,kind: String="flag",show_range: bool=true):
	var font=chapter.game.hud.theme.default_font
	var here=chapter.game.local_player.global_position
	var delta=at-here
	var facing=camera.global_basis.z
	var heading=Bearing.planar(delta,atan2(facing.x,facing.z))
	var behind=camera.is_position_behind(at)
	var point=camera.unproject_position(at)+screen_offset if not behind else Vector2.INF
	var edge=clamp_marker(point)
	var offscreen=behind or not point.is_equal_approx(edge)
	var direction_to_point=Vector2.DOWN if behind else (point-size*.5).normalized()
	var straight=false
	# Off-camera feet use the ground plane, never the reflected camera Y.
	# Keep true screen projection for a nearby high socket or low pickup.
	var walking=Vector2(delta.x,delta.z).length_squared()>4.84 or kind=="pin"
	if offscreen and not heading.is_zero_approx() and (walking or heading.y>=0.):
		direction_to_point=heading
		straight=absf(Bearing.turn(heading))<=Bearing.FORWARD_CONE
		if straight:
			edge=clamp_marker(size*Vector2(.5+heading.x*.55,.69))
			text="前方" if text.is_empty() else "前方  ·  "+text
		else:
			# Intersect a ray with the HUD, rather than pinning a
			# diagonal direction to the wrong corner as the view pitches.
			var safe_size=size*.5-Vector2(110,132)
			var reach=minf(safe_size.x/maxf(.001,absf(heading.x)),safe_size.y/maxf(.001,absf(heading.y)))
			edge=clamp_marker(size*.5+heading*maxf(0.,reach))
	# The instrument already gives walking metres. Only show a direct
	# range on free pins or when no route to this destination is ready.
	var suffix="" if not show_range or text.is_empty() else " · %s m"%roundi(chapter.game.local_player.global_position.distance_to(at))
	var label=label_layout(edge,text,suffix,font)
	edge=place_label(edge,label,offscreen and not straight)
	var ring=shape(marker_labels.size()); ring.position=edge; ring.modulate=color
	ring.get_child(1).texture=Signs.icon(kind)
	var arrow=ring.get_child(0); arrow.visible=offscreen and not straight
	if arrow.visible: arrow.rotation=direction_to_point.angle()
	label.color=color; marker_labels.append(label)
func _draw():
	if not is_instance_valid(chapter) or not is_instance_valid(chapter.game.local_player): return
	if not available(): return
	if bend.is_finite():
		var wing=bend_direction.orthogonal()*9.
		for offset in [0,8]:
			var pos=bend-bend_direction*offset
			var base=pos-bend_direction*6.
			var path=PackedVector2Array([base-wing,pos,base+wing])
			draw_polyline(path,Color("0f1315bf"),5.,true)
			draw_polyline(path,Color("86ded2") if chapter.instrument.pin else Color("ffc185"),2.3,true)
	var font=chapter.game.hud.theme.default_font
	for label in marker_labels:
		if label.text.is_empty(): continue
		draw_rect(Rect2(label.origin-Vector2(4,17),Vector2(label.width+9,24)),Color("0a1116c4"))
		draw_string_outline(font,label.origin,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,14,2,Color("101715"))
		draw_string(font,label.origin,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,14,label.color)
