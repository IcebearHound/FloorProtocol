extends Control
const Bearing=preload("res://scripts/travel_bearing.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const AMBER=Color("ffd184")
const INK=Color("0b1014")
const TEXT_SIZE=16
const Ink=preload("res://scripts/campaign/field_ink.gd")
const Point=preload("res://scripts/campaign/inspection_point.gd")
const Lanes=preload("res://scripts/campaign/field_lanes.gd")
var trail=preload("res://scripts/campaign/field_trail.gd").new()
enum Guide { DIRECT, BEYOND_TURN, LOOK }
var chapter
var marker_shapes=[]
var marker_labels=[]
var reserved=Rect2()
var overlays: Array[Rect2]=[]
var dash_top=INF
var bend=Vector2.INF
var bend_direction=Vector2.UP
var contact=Vector2.INF
var paper_pin=Vector2.INF
var reading=""

func inspect() -> bool:
	if reading.is_empty() or not is_visible_in_tree() or not available() or chapter.aim()!=reading: return false
	var face=chapter.five_day.interaction.field_paper(reading)
	var p=chapter.game.local_player
	if not Point.project(self,p.camera,face,p).is_finite(): return false
	# One short look, then release the walking lens even if the player
	# turned away. Only the ordinary host observation tick awards a clue.
	p.study.inspection_time=p.study.IN_TIME+chapter.five_day.delivery.OBSERVE_SECONDS+.2
	return true

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Dynamic props (the bag, the lever and the camera) apply their pose
	# at the normal priority. Project the final pose of this very frame.
	process_priority=10
func available() -> bool:
	# The HUD is wired while the street is still hidden. Asking for
	# chapter.five_day here would compile the story on the drawing thread.
	if not is_instance_valid(chapter) or not chapter.active: return false
	if is_instance_valid(chapter.actions.textbox) and chapter.actions.textbox.is_visible_in_tree(): return false
	var player=chapter.game.local_player
	if is_instance_valid(player) and (player.hidden or player.lost): return false
	if chapter.safe07.enabled():
		return chapter.objective_hud.visible and not chapter.game.pointer.blocked()
	if chapter.five_day.enabled() and chapter.five_day.seventh.in_scene(): return false
	var f=chapter.public.get("five_day",{})
	if f.get("event","")=="D2-03" and f.get("world",{}).get("fuel",{}).has("road"): return false
	if f.get("event","")=="D5-03" and is_instance_valid(chapter.game.local_player) and chapter.game.local_player.traversing: return false
	if f.get("event","")=="D3-03" and f.get("world",{}).get("pizza",{}).get("active",false): return false
	if chapter.five_day.preparation.reserve.packing.active(): return false
	if chapter.five_day.night.quiet_hud(chapter.public): return false
	if is_instance_valid(chapter.interaction_indicator) and chapter.interaction_indicator.visible and chapter.interaction_indicator.current.get("source","")=="escape": return false
	var transit=chapter.public.get("five_day",{}).get("world",{}).get("evacuation",{})
	if transit.get("boarded",false) and not transit.get("arrived",false): return false
	return chapter.Layout.active(chapter) and not chapter.game.pointer.blocked()
func _process(_delta):
	visible=available()
	bend=Vector2.INF
	contact=Vector2.INF
	paper_pin=Vector2.INF
	reading=""
	trail.clear()
	dash_top=INF
	marker_labels.clear()
	if not visible:
		if is_instance_valid(chapter) and chapter.active and chapter.handbook.markers==self and (chapter.Layout.active(chapter) or chapter.safe07.enabled()):
			chapter.instrument.clear_leg()
		return
	overlays.clear()
	update_guides(chapter.game.get_viewport().get_camera_3d())
	while marker_shapes.size()>marker_labels.size(): marker_shapes.pop_back().queue_free()
	queue_redraw()

func update_guides(camera: Camera3D):
	reserve_panel(chapter.objective_hud)
	var lanes=chapter.field_calm.lanes
	if is_instance_valid(lanes.hints): overlays=lanes.occupied(self,true,true)
	if chapter.safe07.enabled():
		reception(camera)
		return
	if camera and is_instance_valid(chapter.game.local_player):
		# Taking the rod means stepping off the pedal. Guide the free
		# partner to it without hiding explicit teammate pins.
		var busy=chapter.public.get("five_day",{}).get("event","")=="D5-06" and chapter.five_day.hatch_struggle.holding_for_crew()
		# Keep the torch beam clear. Looking away restores the route immediately.
		if chapter.five_day.enabled() and chapter.five_day.air.lost.watching(chapter): busy=true
		# The paired dots show both feet and the remaining span. Don't put
		# a second "support" target on the patient's own shoulder.
		var cue=chapter.interaction_indicator
		# A clue on the far side of the glass should not have a flag
		# printed on top. Teammates' explicit pins still paint below.
		if chapter.detail_focus>.5 or (is_instance_valid(cue) and cue.visible and cue.current.has("crossing")): busy=true
		# Same paint as a walking task, but follow the rideable street,
		# not a pedestrian shortcut. Both seats use the drawn chassis.
		var rider=chapter.rides.riders.get(chapter.game.local_player.peer_id)
		var here=chapter.game.local_player.global_position
		if rider!=null:
			here=rider.v.visuals.global_position
			var cabin=rider.get("cabin")
			trail.mode=trail.Mode.HELMET if rider.eye or (cabin!=null and cabin.active) else trail.Mode.CHASE
			if cabin!=null and cabin.active and is_instance_valid(cabin.cluster) and cabin.cluster.visible:
				# Follow the actual top of the binnacle while the driver looks
				# down. A turn prompt belongs on the road, not on the needles.
				var brow=cabin.cluster.to_global(cabin.cluster.brow)
				if not camera.is_position_behind(brow):
					var screen=camera.unproject_position(brow)
					if screen.x>=0. and screen.x<=size.x and screen.y<size.y:
						dash_top=maxf(size.y*.28,screen.y-12.)
						overlays.append(Rect2(0,dash_top,size.x,size.y-dash_top))
			if not busy and chapter.rides.Round.assignment(chapter.public,rider.v.key):
				busy=true
				if not chapter.rides.Round.at_stop(rider.v.key,rider.v.frame.origin-chapter.ORIGIN):
					var leg=chapter.rides.Round.guide(rider.v.key,here-chapter.ORIGIN)
					trail.trace(self,camera,rider.patrol,here,leg.index,leg.text)
					if leg.index==rider.patrol.path.size()-1:
						var stop=rider.patrol.goal+Vector3.UP*.48
						if chapter.game.clear_line(camera.global_position,stop):
							marker(stop,rider.patrol.title,AMBER,camera,Vector2.ZERO,"flag",false,Guide.BEYOND_TURN)
		var story=chapter.public.get("five_day",{})
		if not busy and (story.get("event","")=="D3-02" or not story.get("delivery",{}).get("orders",[]).is_empty()) and chapter.five_day.enabled():
			var aimed_key=chapter.presentation_aim()
			var paper=chapter.five_day.interaction.field_paper(aimed_key)
			if is_instance_valid(paper):
				paper_pin=Point.project(self,camera,paper,chapter.game.local_player)
				if paper_pin.is_finite(): reading=aimed_key
		# Her face owns the frame until the operator can actually move.
		if chapter.five_day.alley.locked(chapter.public,chapter.game.local_player.peer_id): busy=true
		var key="" if busy else chapter.handbook.destination()
		if key=="five_evac_support" and chapter.game.players.size()>1 and chapter.five_day.evacuation.route.pair.near(chapter.game.local_player):
			busy=true; key=""
		var route={} if busy else chapter.handbook.navigation_route()
		# Give the player a first look without pinning the exact evidence.
		# A dropped item, explicit route or teammate's pin always wins.
		if chapter.inquiry.searching() and chapter.inquiry.current(chapter.public) and chapter.handbook.tracked_place.is_empty() and not route.get("pin",false) and not route.has("recover"):
			key=""; route={}
		var detour: Dictionary=route.get("detour",{})
		if route.get("key","")!=key: detour={}
		var active=false
		var level_hint=""
		var station=Vector3.INF
		var manual=bool(route.get("pin",false))
		var ready=route.get("status")=="ready"
		if manual and ready: trail.trace(self,camera,route,here,next_leg(route.path,here))
		var lead=detour_marker(route,here,detour) if not detour.is_empty() else road_marker(route,here)
		if not lead.is_finite():
			var approach=staged_road_marker(route,here)
			if approach.is_finite() and chapter.handbook.wants_staged_approach(str(route.get("key",""))): lead=approach
		# The chevrons own steering. The diamond always identifies the
		# real prop, never the navigation mesh's closest walking position.
		if not manual and is_instance_valid(chapter.targets.get(key)):
			var target=chapter.targets[key]
			var action=str(target.get_meta("door_proxy",key))
			station=chapter.targets.get(action,target).global_position
			# The dial already measures walking distance to the socket.
			# A second distance to the ceiling is not a second route.
			var socket=key.begins_with("camera_") and chapter.public.get("five_day",{}).get("event")=="D4-02"
			var title="" if socket else chapter.handbook.marker_title(key)
			var bay=key=="five_fuel_bay"
			if bay:
				station=chapter.five_day.fuel.inspection_point(); title="三号位"; lead=Vector3.INF
			elif key=="five_alley_panel" and story.get("event","")=="D2-04":
				station=chapter.five_day.alley.panel_point()
			elif key=="five_shop_window" and story.get("event","")=="D1-05" and not story.done.has("bag"):
				var bag=chapter.five_day.visitors.shop_sequence.evidence_bag()
				if is_instance_valid(bag) and bag.is_visible_in_tree():
					station=bag.global_position; title="透明袋"
			var near=here.distance_squared_to(station)<21.16
			var aimed=(bay or near) and chapter.presentation_aim()==action
			if route.has("recover"):
				station=route.goal+Vector3.UP*.17
				title=route.title
				near=here.distance_squared_to(station)<21.16
				aimed=near and chapter.game.ground.target(chapter.game.local_player)==route.recover
			active=aimed and (bay or not chapter.prompt.text.is_empty() or (is_instance_valid(cue) and cue.visible))
			# At a story object the normal prompt replaces the destination ring.
			var clue=bay or (key=="five_shop_window" and story.get("event","")=="D1-05" and not story.done.has("bag"))
			var story_prompt=chapter.five_day.enabled() and not clue
			if aimed and story_prompt: active=true
			if active and not story_prompt and not camera.is_position_behind(station):
				var point=camera.unproject_position(station)
				if Rect2(Vector2.ZERO,size).grow(-18.).has_point(point) and not reserved.has_point(point):
					contact=point
			# Keep the mesh and rail in view. Their own lights take over from
			# the destination label, not from deliberate map pins.
			# Once we have seen her, the offered hands and her voice should
			# hold our gaze, not an offscreen arrow over the number on 101.
			if near and key=="five_aunt" and chapter.five_day.invitation.greeted: active=true
			if near and key in ["five_fuel_call","five_fuel_clock"]:
				# Don't cover the carbon copy while aiming at either line key.
				var to_paper=station-camera.global_position
				if to_paper.length_squared()<8.4 and -camera.global_basis.z.dot(to_paper.normalized())>.59 and chapter.Reach.accessible(chapter.game.local_player,target,3.):
					active=true; contact=Vector2.INF
			if key=="five_evac_steps" and (aimed or chapter.Reach.accessible(chapter.game.local_player,target,chapter.Reach.LOOK_RANGE)): active=true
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
			elif not active:
				if ready and not bay: trail.trace(self,camera,route,here,next_leg(route.path,here))
				var via_bend=lead.is_finite() or (ready and route.get("staged",false))
				var rise=endpoint.y-here.y
				if via_bend and absf(rise)>2.5: title=("楼上" if rise>0 else "楼下")+(" · "+title if not title.is_empty() else "")
				var guide=Guide.LOOK if bay else Guide.BEYOND_TURN if via_bend or trail.badge.is_finite() else Guide.DIRECT
				marker(station,title,AMBER,camera,Vector2.ZERO,Signs.symbol(key),not ready and not bay,guide)
			if bay: ready=false # this is a gaze, not a walk back to the window
		var dial=chapter.instrument
		if busy or not ready and not station.is_finite():
			dial.clear_leg(route.get("mobile",false))
		else:
			var via=level_hint
			var aim=Vector3.INF
			if ready and not active:
				if lead.is_finite():
					aim=lead
					guide_turn(camera,here,lead,route.path)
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
		trail.place(self)
		for id in chapter.map_pins:
			# A saved pin stays on the map. Only show its bearing when it
			# actually leads along our route. Other players keep their calls.
			var own=str(id)==str(chapter.game.multiplayer.get_unique_id())
			if own and (not manual or lead.is_finite() or trail.badge.is_finite()): continue
			var pin=chapter.map_pins[id]
			var point=chapter.handbook.map_pin_position(pin)
			if point.is_finite(): marker(point+Vector3.UP*.55,"我的标点" if own else str(pin.get("name","队友"))+" 标点",Color("8bc9ff"),camera,Vector2.ZERO,"pin")

func reception(camera: Camera3D):
	var route=chapter.handbook.navigation_route()
	var dial=chapter.instrument
	if not camera or route.status!="ready":
		dial.clear_leg()
		return
	var p=chapter.game.local_player
	var here: Vector3=p.global_position
	var focused=here.distance_squared_to(route.final_goal)<21.16 and chapter.presentation_aim()==route.key and not chapter.prompt.text.is_empty()
	var via="" if route.title in chapter.objective.text else route.title
	dial.lead(p,route.key,route.next,route.distance,via,false,focused)
	if focused: return
	trail.trace(self,camera,route,here,next_leg(route.path,here))
	marker(route.final_goal,route.title,AMBER,camera,Vector2.ZERO,Signs.symbol(route.key),false,Guide.BEYOND_TURN if trail.badge.is_finite() else Guide.DIRECT)
	trail.place(self)

func guide_turn(camera: Camera3D,here: Vector3,lead: Vector3,path: PackedVector3Array):
	if not lead.is_finite() or not here.is_finite(): return
	if not camera.is_position_behind(lead):
		var screen=camera.unproject_position(lead)
		if Rect2(size*Vector2(.1,.21),size*Vector2(.8,.57)).has_point(screen) and not reserved.has_point(screen):
			if trail.badge.is_finite():
				bend=screen
				return
			# A short final leg may have room for just the corner itself.
			var stroke=trail.floor_stroke(chapter,lead,leg_tangent(path,here,lead))
			if not stroke.is_empty() and trail.add_stroke(self,camera,stroke):
				bend=trail.strokes.back()[1]
			return
	# A corner behind us or at our feet still needs a cue. Until it's in
	# view point AT the corner, not along the leg beyond it.
	var facing=camera.global_basis.z
	bend_direction=Bearing.planar(lead-here,atan2(facing.x,facing.z))
	if bend_direction.is_zero_approx(): return
	bend=steering_edge(bend_direction)

func steering_edge(heading: Vector2) -> Vector2:
	# Keep small corrections in the lane below the reticle. Sliding all
	# the way to the edge at 13 degrees looked like a full side turn.
	if heading.y<0.:
		var scale=smoothstep(.2,.98,absf(heading.x))
		return clamp_marker(size*.5+Vector2(heading.x*(size.x*.5-64.),size.y*.22*(1.-scale)))
	# A clipped side street means turn, not climb. Behind the player
	# the marker sweeps around the lower edge all the way to "回头".
	var reach=minf((size.x*.5-64.)/maxf(.001,absf(heading.x)),size.y*.29/maxf(.001,heading.y))
	return clamp_marker(size*.5+heading*reach)

# A map query may be reused across .65 m of walking. Project onto
# its first legs before advancing; otherwise the arrow points backwards
# just past a bend. Do not skip a close corner beside a banister or jamb.
static func next_leg(path: PackedVector3Array,here: Vector3) -> int:
	if path.size()<2: return path.size()
	var nearest=INF; var index=1
	var left=here.distance_to(path[0])+.65
	for i in range(1,path.size()):
		var length=path[i].distance_to(path[i-1])
		if not is_finite(length): return path.size()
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

# The dial points to the corner; the paint faces along the outgoing leg.
static func leg_tangent(path: PackedVector3Array,here: Vector3,lead: Vector3) -> Vector3:
	var direction=lead-here
	var index=next_leg(path,here)
	if index<path.size() and path[index].distance_squared_to(lead)<.01:
		for i in range(index+1,path.size()):
			var after=path[i]-lead
			if not after.is_finite(): break
			if Vector2(after.x,after.z).length_squared()>.01:
				direction=after; break
	direction.y=0
	return direction.normalized()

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

func shape(index: int,pin: bool=false) -> Node2D:
	if index<marker_shapes.size():
		var cached=marker_shapes[index]
		if cached.get_meta("pin")!=pin:
			cached.set_meta("pin",pin)
			cached.queue_redraw()
		return cached
	# Keep these draw commands alive. Rebuilding a stroked arc every frame
	# forces expensive native canvas geometry updates even when it is unchanged.
	var ring=Node2D.new(); ring.show_behind_parent=true; add_child(ring)
	ring.set_meta("pin",pin)
	ring.draw.connect(func():
		if ring.get_meta("pin"):
			ring.draw_circle(Vector2.ZERO,16,INK,true,-1,true)
			ring.draw_arc(Vector2.ZERO,15,0,TAU,36,Color.WHITE,1.8,true)
		else:
			ring.draw_circle(Vector2.ZERO,14,Color("131419bd"),true,-1,true)
			ring.draw_arc(Vector2.ZERO,13,0,TAU,40,INK,4.,true)
			ring.draw_arc(Vector2.ZERO,13,0,TAU,40,Color.WHITE,1.8,true))
	var arrow=Node2D.new(); ring.add_child(arrow)
	arrow.draw.connect(func():
		var path=PackedVector2Array([Vector2(21,-9),Vector2(31,0),Vector2(21,9)])
		arrow.draw_polyline(path,INK,7,true)
		arrow.draw_polyline(path,Color.WHITE,3.5,true))
	var glyph=Sprite2D.new(); glyph.scale=Vector2.ONE*(17./96.)
	glyph.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ring.add_child(glyph)
	marker_shapes.append(ring)
	return ring
func label_layout(edge: Vector2,title: String,suffix: String,font: Font) -> Dictionary:
	var limit=maxf(1,size.x-140)
	var label=title+suffix
	if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x>limit:
		title=title.left(ceili(limit/(TEXT_SIZE*.5)))
		while not title.is_empty() and font.get_string_size(title+"…"+suffix,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x>limit:
			title=title.left(title.length()-1)
		label=title+"…"+suffix
	var width=minf(limit,ceilf(font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,TEXT_SIZE).x))
	var at=edge+Vector2(25,6)
	if at.x+width>size.x-32: at.x=edge.x-25-width
	at.x=clampf(at.x,32,maxf(32,size.x-32-width))
	return {"text":label,"origin":at,"width":width}
func clamp_marker(point: Vector2) -> Vector2:
	var edge=point.clamp(Vector2(60,90),size-Vector2(60,110))
	edge.y=minf(edge.y,dash_top-35.)
	if trail.mode!=trail.Mode.WALK: edge.y=minf(edge.y,size.y-174.)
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

func masked(area: Rect2) -> bool:
	for obstacle in overlays:
		if area.intersects(obstacle): return true
	return false

# Keep the bearing and the physical tip. Only the caption changes rows.
func place_label(edge: Vector2,label: Dictionary,arrow: bool) -> Vector2:
	var dx=34. if arrow else 23.
	var box=Rect2(edge-Vector2(dx,dx),Vector2.ONE*dx*2.)
	if not label.text.is_empty():
		box=box.merge(Rect2(label.origin-Vector2(9,21),Vector2(label.width+18,53 if label.get("second_line",false) else 31)))
	var obstacles=overlays.duplicate()
	if reserved.has_area(): obstacles.append(reserved)
	if trail.bounds.has_area(): obstacles.append(trail.bounds)
	for other in marker_labels: obstacles.append(other.bounds)
	var bottom=minf(dash_top,size.y-(144. if trail.mode!=trail.Mode.WALK else 95.))
	var row=Lanes.nearest(box,obstacles,bottom)
	var shift=row-box.position.y
	edge.y+=shift; label.origin.y+=shift; box.position.y=row
	label.bounds=box
	return edge

func marker(at: Vector3,text: String,color: Color,camera: Camera3D,screen_offset: Vector2=Vector2.ZERO,kind: String="flag",show_range: bool=true,guide: Guide=Guide.DIRECT):
	var font=chapter.game.hud.theme.default_font
	var here=chapter.game.local_player.global_position
	var delta=at-here
	if not delta.is_finite(): return
	var facing=camera.global_basis.z
	var heading=Bearing.planar(delta,atan2(facing.x,facing.z))
	var behind=camera.is_position_behind(at)
	var point=camera.unproject_position(at)+screen_offset if not behind else Vector2.INF
	if not behind and not point.is_finite(): return
	var edge=clamp_marker(point)
	var offscreen=behind or not Rect2(Vector2.ZERO,size).grow(-10.).has_point(point)
	# Only the next walkable leg gets an edge arrow. The final position
	# can coexist with it in view, including on a staged or detoured route.
	if offscreen and guide==Guide.BEYOND_TURN: return
	var direction_to_point=Vector2.DOWN if behind else (point-size*.5).normalized()
	var straight=false
	# Off-camera feet use the ground plane, never the reflected camera Y.
	# Keep true screen projection for a nearby high socket or low pickup.
	var walking=(guide!=Guide.LOOK and Vector2(delta.x,delta.z).length_squared()>4.84) or kind=="pin"
	if offscreen and not heading.is_zero_approx() and (walking or heading.y>=0. or behind):
		direction_to_point=heading
		straight=absf(Bearing.turn(heading))<=Bearing.FORWARD_CONE
		edge=steering_edge(heading)
		if straight: text="前方" if text.is_empty() else "前方  ·  "+text
		elif heading.y<0. and absf(heading.x)>.85: direction_to_point=Vector2(signf(heading.x),0)
		elif guide==Guide.LOOK and heading.y>.86: text="回头看 · "+text
	var anchored=not offscreen and kind!="pin"
	# When the path already names the goal, just stamp the actual object.
	# Do not float a second destination caption above it.
	if anchored and trail.badge.is_finite():
		# The route still names this goal. Do not stamp a second ring
		# through a keycap when the real object is behind that key.
		if masked(Rect2(point-Vector2.ONE*16,Vector2.ONE*32)): return
		var ring=shape(marker_labels.size())
		ring.position=point; ring.modulate=color
		ring.get_child(0).hide()
		ring.get_child(1).texture=Signs.icon(kind)
		marker_labels.append({"text":text,"anchor":point,"compact":true,"bounds":Rect2(point-Vector2.ONE*16,Vector2.ONE*32),"origin":edge,"width":0})
		return
	if anchored: edge.y=maxf(52.,edge.y-52.)
	# The instrument already gives walking metres. Only show a direct
	# range on free pins or when no route to this destination is ready.
	var suffix="" if not show_range or text.is_empty() else " · %s m"%maxi(1,roundi(delta.length()))
	var label=label_layout(edge,text,suffix,font)
	edge=place_label(edge,label,offscreen and not straight)
	if not edge.is_finite() or not label.origin.is_finite(): return
	var ring=shape(marker_labels.size(),kind=="pin"); ring.position=edge; ring.modulate=color
	if anchored:
		# Moving a caption around the HUD must never move its actual hit.
		label.anchor=point
		label.badge=edge
		if guide==Guide.BEYOND_TURN: ring.modulate.a=.9
	ring.get_child(1).texture=Signs.icon(kind)
	var arrow=ring.get_child(0); arrow.visible=offscreen and not straight
	if arrow.visible: arrow.rotation=direction_to_point.angle()
	label.color=color; marker_labels.append(label)
func _draw():
	if not is_instance_valid(chapter) or not is_instance_valid(chapter.game.local_player): return
	if not available(): return
	if paper_pin.is_finite():
		Point.paint(self,paper_pin,"看箱签" if reading=="five_medical_table" else "看面单",true)
	elif contact.is_finite() and not masked(Rect2(contact-Vector2.ONE*14,Vector2.ONE*28)):
		draw_arc(contact,11.,0,TAU,36,Color("0b1014be"),4.,true)
		draw_arc(contact,11.,0,TAU,36,AMBER,1.8,true)
	if trail.badge.is_finite() or not trail.strokes.is_empty():
		trail.paint(self)
	elif bend.is_finite() and not masked(Rect2(bend-Vector2.ONE*26,Vector2.ONE*52)):
		var wing=bend_direction.orthogonal()*14.
		for offset in [0,11]:
			var pos=bend-bend_direction*offset
			var base=pos-bend_direction*9.
			var path=PackedVector2Array([base-wing,pos,base+wing])
			draw_polyline(path,Color("090e13e8"),7.,true)
			var tint=trail.LIGHT
			draw_polyline(path,tint if offset==0 else Color(tint,.76),3.6,true)
	var font=chapter.game.hud.theme.default_font
	for label in marker_labels:
		if label.get("compact",false) or not label.origin.is_finite(): continue
		if label.has("anchor") and label.anchor.is_finite() and label.badge.is_finite() and not masked(Rect2(label.badge,Vector2.ZERO).expand(label.anchor).grow(5.)):
			var tip: Vector2=label.anchor
			if label.badge.distance_to(tip)>29.:
				var axis: Vector2=label.badge.direction_to(tip)
				var start=label.badge+axis*14.
				draw_line(start,tip-axis*6.,INK,3.5,true)
				draw_line(start,tip-axis*6.,label.color,1.5,true)
			draw_circle(tip,4.5,INK,true,-1,true)
			draw_circle(tip,3.,label.color,true,-1,true)
		if label.text.is_empty(): continue
		var at: Vector2=label.origin.round()
		Ink.shade(self,Rect2(at-Vector2(3,14),Vector2(label.width+6,17)))
		draw_string_outline(font,at,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,TEXT_SIZE,4,Color("080d12d8"))
		draw_string(font,at,label.text,HORIZONTAL_ALIGNMENT_LEFT,label.width,TEXT_SIZE,Color("fff4de") if label.color==AMBER else label.color)
