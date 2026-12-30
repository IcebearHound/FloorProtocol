extends "res://dev/qa_five_day_continuous.gd"
## D2-03 -> D2-04 with the actual controller, an E-only cart push and no
## forced player positions, actor states or completed observation timers.
var shots={}
var heard={}
var clips={}
var sounds={}
var choices=false
var popup=false
# Use this script with an actual D2-03 route save, realtime timing and
# FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP=forecourt_return for just the visit.
var road_only=false
var road_frames=0
var road_dots=0
var road_last_us=0
var road_peak_draws=0
var road_intervals={"solo":[],"rings":[],"horizon":[]}
var road_captures=0
var road_gaze=Vector2.INF
var first_printed=false
var wheel_side: Image

# Near-unit-weight skin samples in millimetres, in each joint's bind
# coordinates. Check both the curl around the tread and the opposed thumb,
# not the wrist socket alone. No coupling to the fitted finger rotations.
const WHEEL_PADS={
	"IndexMid":Vector3(-2.275,10.111,-9.250),
	"MiddleMid":Vector3(-1.602,11.734,-9.681),
	"RingMid":Vector3(-.167,10.545,-10.670),
	"LittleBase":Vector3(8.189,25.234,-8.437),
	"ThumbTip":Vector3(-4.400,9.478,7.870)
}

func inspect_push(bay):
	# Match capture_endpoint("wheels") without stalling the held input.
	await process_frame
	await RenderingServer.frame_post_draw
	var view=p.arm_motion
	var palm=view.hand
	var lens=view.view_camera
	var camera=p.camera
	var size=Vector2(view.viewport.size)/camera.get_viewport().get_visible_rect().size
	var origin=Vector3(.095,.85,.270)
	var hub=bay.crate.to_global(origin)
	var axis=bay.crate.global_basis.x
	var rim=hub+axis.cross(camera.global_position-hub).normalized()*.034
	var bore=palm.model.to_global(Vector3(0,.001,-.003))
	var depth=-lens.to_local(bore).z
	var center=lens.project_position(camera.unproject_position(hub)*size,depth)
	var end=lens.project_position(camera.unproject_position(hub+axis*.069)*size,depth)
	var across=(end-center).normalized()
	var edge=lens.project_position(camera.unproject_position(rim)*size,depth)
	var radius=(edge-center).slide(across).length()
	var gap=bore.distance_to(center)
	var aligned=across.dot(palm.model.global_basis.x)
	check(gap<.008 and aligned>.997 and palm.curl>.99,"rolling grip follows the actual knurled axle")
	var clearances={}
	var wrapped=true
	for key in WHEEL_PADS:
		var point=palm.bone_pose(palm.rig.find_bone(key))*(WHEEL_PADS[key]*.001)
		var radial=(point-center).slide(across)
		var clearance=radial.length()-radius
		clearances[key]=snappedf(clearance*1000.,.01)
		var oppose=radial.dot(palm.model.global_basis.y)*(-1. if key=="ThumbTip" else 1.)
		wrapped=wrapped and oppose>.006 and absf((point-center).dot(across))<.069 and clearance>-.0015 and clearance<.0035
	print("FORECOURT_GRIP axis=",aligned," center_mm=",gap*1000.," radius_mm=",radius*1000.," pads_mm=",clearances)
	check(wrapped,"thumb opposes all four pads at the rubber surface")
	if OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT").is_empty(): return
	# One diagnostic exposure of the live skinned arm. Only this camera
	# sees the original cart mesh reprojected into the close-up lens.
	var side=SubViewport.new()
	side.size=Vector2i(720,512)
	side.world_3d=lens.get_world_3d()
	side.render_target_update_mode=SubViewport.UPDATE_ONCE
	root.add_child(side)
	var up=(camera.global_basis.inverse()*bay.crate.global_basis.y).slide(across).normalized()
	var frame=Basis(across,up,across.cross(up))
	var shell=MeshInstance3D.new()
	shell.mesh=bay.crate.get_node("StandbyBattery").mesh
	shell.layers=1<<18
	shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.transform=Transform3D(frame.scaled(Vector3.ONE*radius/.034),center).translated_local(-origin)
	side.add_child(shell)
	var detail=Camera3D.new()
	detail.cull_mask=2|shell.layers
	detail.fov=37.; detail.near=.01
	side.add_child(detail)
	detail.global_position=center+frame*Vector3(-.17,-.045,-.16)
	detail.look_at(center,up)
	await RenderingServer.frame_post_draw
	wheel_side=side.get_texture().get_image()
	side.queue_free()

# This route opened the real map before the trolley. The slot stays
# occupied on every leg; inspect the composite and both actual sleeves.
func check_phone_pose(tag: String,raised: bool,working: bool=false):
	var view=p.arm_motion
	var model=view.item_models.get("phone")
	var screen=is_instance_valid(model) and model.is_visible_in_tree() and view.surface.is_visible_in_tree()
	var arm=p.held_arms.is_visible_in_tree() and view.hand.visible() and view.surface.is_visible_in_tree()
	var kept=p.inventory.equipped=="phone" and p.held_item.current=="phone"
	var pose=screen==raised and arm==(raised or working) and not view.driver_hand.visible()
	if not raised and not working: pose=pose and not view.has_subject()
	print("FORECOURT_HAND ",tag," slot=",p.inventory.equipped," screen=",screen," arm=",arm," lowered=",view.forecourt_lower)
	check(kept and pose,"handset stays assigned; visible phone and working hand match "+tag)

# Measure the actual phone after its navigation button has framed the
# walked leg. A close-up must separate the approach from the player;
# on the way home the whole long route must still fit on one sheet.
func capture_endpoint(tag: String="endpoint"):
	if tag in ["fuel-cart","fuel-alone","fuel-crest","fuel-horizon","fuel-order","fuel-wrong-line","fuel-one-card","fuel-receipt","fuel-rollcall"]:
		check_phone_pose(tag,false)
	elif tag=="wheels": check_phone_pose(tag,false,true)
	elif tag in ["released","reply","fuel-look-away"] or tag.begins_with("fuel-leg-") and tag.ends_with("-world"):
		check_phone_pose(tag,true)
	road_captures+=1
	await super.capture_endpoint(tag)
	if tag=="first-cab": inspect_first_cab()
	road_captures-=1
	if not (tag.begins_with("fuel-leg-") and tag.ends_with("-map") or tag in ["fuel-map-cart","fuel-map-rollcall","fuel-map-cards","fuel-map-line","fuel-map-charge"]): return
	var view
	for child in c.panel_body.find_children("*","Control",true,false):
		if child.get_script()==preload("res://scripts/campaign/phone_map.gd"): view=child; break
	if not check(is_instance_valid(view) and view.is_visible_in_tree() and not view.route_points.is_empty(),"live forecourt map: "+tag): return
	var feet=c.map.to_local(p.global_position)
	var goal=view.route_points[-1]
	var here=view.screen_point(Vector2(feet.x,feet.z))
	var there=view.screen_point(Vector2(goal.x,goal.z))
	var area=Rect2(Vector2(14,view.HEADER+14),view.size-Vector2(28,view.HEADER+28))
	print("FOREFRAME ",tag," zoom=",view.zoom," start=",here," goal=",there," separation=",here.distance_to(there))
	check(area.has_point(here) and area.has_point(there),"both ends visible: "+tag)
	if tag in ["fuel-map-rollcall","fuel-map-cards","fuel-map-line"]:
		for point_on_plan in [view.Forecourt.CLOCK,view.Forecourt.CALL,view.Forecourt.BAY,view.Forecourt.Sheet.LOUNGE.get_center()]:
			check(area.has_point(view.screen_point(point_on_plan+view.station_offset)),"waiting area, both islands and the lane fit together: "+tag)
	if tag=="fuel-map-charge":
		check(view.zoom<=3.25,"return trip uses the street sheet")
	else:
		check(view.fuel_visit() and view.zoom>3.25 and view.factor()>=10.,"local plan is drawn: "+tag)
		check(here.distance_to(there)>32.,"two leg symbols have clearance: "+tag)

func snap(tag: String):
	if not shots.has(tag):
		shots[tag]=true; capture_endpoint(tag)

# Project two disjoint patches of the inverted taxi. A subtitle, the
# cones on the road, or a lit 101 plate alone cannot satisfy both.
func taxi_patch(frame: Image,roof: Node3D,at: Vector3,extent: Vector2) -> float:
	var eye=p.camera
	var centre=roof.to_global(at)
	if eye.is_position_behind(centre): return 0.
	var scale=Vector2(frame.get_size())/eye.get_viewport().get_visible_rect().size
	var projected=eye.unproject_position(centre)
	var uv=projected*scale
	var half=Vector2(eye.unproject_position(roof.to_global(at+Vector3.RIGHT*extent.x)).distance_to(projected),
		eye.unproject_position(roof.to_global(at+Vector3.UP*extent.y)).distance_to(projected))*scale
	var area=Rect2i(Vector2i(uv-half),Vector2i(half*2.))
	if area.get_area()<12 or not Rect2i(Vector2i.ZERO,frame.get_size()).encloses(area): return 0.
	var warm=0
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var pixel=frame.get_pixel(x,y)
			if pixel.r>.28 and pixel.r>pixel.b*1.45 and pixel.g>pixel.b*1.12: warm+=1
	return float(warm)/area.get_area()

func inspect_first_cab():
	var stage=c.five_day.air.other.stage
	var path=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	var frame: Image
	if path.is_empty():
		frame=root.get_texture().get_image()
	else:
		frame=Image.load_from_file(path.get_basename()+"-first-cab-detail.webp")
	if not check(frame!=null and not frame.is_empty(),"first cab has a rendered frame"): return
	var roof=stage.traffic[0].roof
	var bonnet=taxi_patch(frame,roof,Vector3(0,-.69,1.54),Vector2(.59,.17))
	var meter=taxi_patch(frame,roof,Vector3(0,-1.35,-.002),Vector2(.21,.071))
	print("FORECOURT_FIRST bonnet=",bonnet," meter=",meter," veil=",stage.wrap.visible," rings=",stage.procession.revealed)
	first_printed=check(bonnet>.14 and meter>.16 and not stage.wrap.visible and stage.procession.revealed==0,
		"the single cab's amber bonnet and printed roof light both survive the actual composite")

# Only the short visit looks to the side. Turn in place through normal
# free look, then restore the approach bearing before the horizon shot.
func inspect_flank(stage,age: float):
	if age<3.45: return
	if not road_gaze.is_finite() and not shots.has("fuel-lantern"):
		road_gaze=Vector2(p.yaw,p.pitch)
		var fleet=stage.procession.get_node("NearFleet")
		var closest=Vector3.INF
		for i in range(0,12,2): # six paired cabs in ring one, two reserved hero slots
			var pose=fleet.global_transform*fleet.multimesh.get_instance_transform(i)
			var lamp=pose*Vector3(0,1.35,-.14)
			if lamp.distance_squared_to(p.camera.global_position)<closest.distance_squared_to(p.camera.global_position): closest=lamp
		var d=closest-p.camera.global_position
		var target=Vector2(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
		p.apply_mouse_look(Vector2(wrapf(p.yaw-target.x,-PI,PI),p.pitch-target.y)/(game.sensitivity*p.study.scale))
	elif road_gaze.is_finite() and age>=4.12:
		snap("fuel-lantern")
		if age>=5.06:
			p.apply_mouse_look(Vector2(wrapf(p.yaw-road_gaze.x,-PI,PI),p.pitch-road_gaze.y)/(game.sensitivity*p.study.scale))
			road_gaze=Vector2.INF

# Evaluate both edges of each fitted tread in the two near rings. The
# road is sampled at PlaneMesh columns, not the smooth curve between them.
# Bound the displacement over every ripple phase after the last rebound.
func measure_seating(stage,badges):
	var field=badges.multimesh
	var shell=stage.procession.get_node("NearFleet").multimesh
	var plane=stage.asphalt.mesh
	var half_width=plane.size.y*.5
	var pitch=plane.size.x/(plane.subdivide_width+1)
	var profile=stage.mirror.get_shader_parameter("profile")
	var grade=badges.material_override.get_shader_parameter("grade")
	var stamp=badges.material_override.get_shader_parameter("elapsed")
	var road_offset=badges.global_position.x-stage.asphalt.global_position.x
	var grade_offset=badges.global_position.x-grade.x
	var toes=PackedVector3Array()
	var wheels={}
	for v in field.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(v.y)>.00001 or absf(v.z)<1. or absf(v.x)<.5: continue
		if not toes.has(v): toes.append(v)
		wheels[Vector2(signf(v.x),signf(v.z))]=true
	if not check(wheels.size()==4,"four tread contacts on the actual near casting"): return
	var low=INF; var high=-INF
	var tested=0
	var floating=0
	var stable=true
	for i in field.instance_count:
		var frame=field.get_instance_transform(i)
		var cue=field.get_instance_custom_data(i)
		var seated=absf(cue.a-.5)<.375
		if not seated: floating+=1
		if not frame.is_equal_approx(shell.get_instance_transform(i)) or not cue.is_equal_approx(shell.get_instance_custom_data(i)): stable=false
		for toe in toes:
			var foot=frame*(toe if cue.a>.5 else Vector3(-toe.x,toe.y,toe.z))
			if absf(foot.z)>half_width: continue
			if not seated or stamp-cue.r*10.<.52: stable=false
			var x=absf(foot.x+road_offset)
			var col=floorf(x/pitch)*pitch
			var u=maxf(0.,col-profile.x)
			var v=maxf(0.,col+pitch-profile.x)
			var bed=stage.asphalt.position.y+profile.y*lerpf(u*u,v*v,(x-col)/pitch)
			var bend=maxf(0.,absf(foot.x+grade_offset)-grade.y)
			var gap=bed-absf(foot.y)-grade.z*bend*bend
			low=minf(low,gap-1.47*profile.z)
			high=maxf(high,gap+1.47*profile.z)
			tested+=1
	print("FORECOURT_SEAT tread_samples=",tested," width=",half_width*2.," min_mm=",low*1000.," max_mm=",high*1000.," floating=",floating)
	check(stable and tested>0 and floating>0 and low>=0. and high<.002,
		"settled near tyres on both sides of the water clear asphalt by less than 2 mm; outer cars remain afloat")

func observe_road():
	var f=c.public.five_day
	if f.event!="D2-03" or not f.world.fuel.has("road"): return
	var stage=c.five_day.air.other.stage
	if not is_instance_valid(stage) or not stage.mounted or not stage.highway.is_visible_in_tree(): return
	road_frames+=1
	if c.crosshair.is_visible_in_tree() and c.crosshair.modulate.a>.01: road_dots+=1
	var rings=stage.procession.revealed
	var wave=f.world.fuel.road.wave
	if wave<0. and stage.visible_car and rings==0:
		if stage.wrap.visible:
			var density=stage.smoke.get_shader_parameter("breath").x
			if density>=.98: snap("first-cab-crossing")
			elif density<.55 and density>.14: snap("first-cab-lift")
		elif stage.traffic[0].roof.is_visible_in_tree(): snap("first-cab")
	if rings>=20: snap("all-cabs")
	if not road_only: return
	if rings==24 and stage.time-wave>=8.68 and not shots.has("fuel-rings24"):
		var crowd=stage.procession
		var badges=crowd.get_node("CabLamps" if crowd.has_node("CabLamps") else "NearFleet")
		check(badges.material_override.get_shader_parameter("car_atlas")==crowd.Stamp.Print.BAYS,
			"the first ring uses the same printed taxi stock as 101")
		check(crowd.get_child_count()<=4 and stage.chorus.fields.size()==8 and crowd.get_children().all(
			func(batch):return batch.multimesh.visible_instance_count==batch.multimesh.instance_count),
			"all 24 rings and reflections on the eight-voice clock, at most four batches")
		snap("fuel-rings24")
		measure_seating(stage,badges)
	# Actual display intervals include the frame cap. Omit readback and
	# encoding windows, not slow frames in the live animation.
	if road_captures>0 or stage.wrap.visible:
		road_last_us=0
		return
	var now=Time.get_ticks_usec()
	if road_last_us:
		var band="solo" if wave<0. else "horizon" if rings==24 else "rings"
		road_intervals[band].append(now-road_last_us)
		road_peak_draws=maxi(road_peak_draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	road_last_us=now

func road_report():
	print("FORECOURT_RETICLE auto_watch=",game.auto_watch," frames=",road_frames," dot_frames=",road_dots," street=",c.crosshair.is_visible_in_tree())
	check(road_frames>0 and road_dots==0,"no aiming dot on any displayed frame inside the inverted road")
	check(shots.has("first-cab-crossing") and first_printed,"separate crossing veil and unobscured first cab")
	if not road_only: return
	check(shots.has("fuel-lantern") and not road_gaze.is_finite(),"a real close view of the first ring before facing the road again")
	check(shots.has("fuel-rings24"),"last ring caught after the final syllable")
	for band in road_intervals:
		var spans=road_intervals[band]
		spans.sort()
		var n=spans.size()
		if not check(n>0,"rendered intervals: "+band): continue
		print("FORECOURT_FRAMES ",band," viewport=",root.size," n=",n," median_ms=",spans[n>>1]*.001,
			" p95_ms=",spans[ceili(n*.95)-1]*.001," max_ms=",spans[-1]*.001," visit_peak_draws=",road_peak_draws)

func watch():
	var f=c.public.five_day; var store=c.five_day.fuel
	if f.event!="D2-03": return
	var stage=store.stage
	var box=c.actions.textbox
	if c.modal_key=="item_intro": popup=true
	if not c.actions.talking.is_empty(): choices=true
	if stage.casters.playing: sounds.rollers=true
	if stage.mesh_motor.playing: sounds.grid=true
	if store.charge_panel.contact.playing: sounds.socket=true
	var audio=c.dialogue_audio
	var src=audio.current.get("source_key","")
	if src==store.Shift.DESK and not heard.has(src) and is_instance_valid(audio.current_voice) and audio.current_voice.player.playing:
		var voice=audio.current_voice.player
		check(voice is AudioStreamPlayer3D and voice.global_position.distance_to(c.targets[src].global_position)<.12,"101 comes through the 02 speaker, not the house or window")
		heard[src]=str(audio.current.text)
	var desk=audio.current.get("station","")
	if (src=="fuel_inspection" or desk in ["five_fuel_wake","five_fuel_counter"]) and is_instance_valid(audio.current_voice) and audio.current_voice.player.playing:
		var emitter=audio.current_voice.player
		var line=str(audio.current.text)
		if not heard.has(line):
			check(emitter is AudioStreamPlayer3D,"world voice: "+line)
			if src=="fuel_inspection":
				var expected=store.passage.centre+Vector3.UP*1.8 if store.passage.inside(p.global_position) else c.ORIGIN+store.Space.point(c,"B02",store.Shift.BAY)
				check(emitter.global_position.distance_to(expected)<.12 and box.speaker.text=="三号位","the first cry follows the actual cab")
			if desk=="five_fuel_wake":
				check(emitter.global_position.distance_to(p.camera.global_position)<2.4,"the clerk cuts through the water right beside the listener")
			clips[line]=emitter.stream.resource_path.get_file()
			heard[line]=src
	if road_only and f.world.fuel.has("road") and f.world.fuel.road.wave>=0.:
		var apparition=c.five_day.air.other.stage
		if is_instance_valid(apparition) and apparition.mounted and apparition.highway.is_visible_in_tree():
			inspect_flank(apparition,f.event_seconds-f.world.fuel.road.wave)
	if f.world.fuel.gate>.36 and f.world.fuel.gate<.8 and not shots.has("lever"):
		if store.Shift.attendant(f):
			check(p.arm_motion.work_grip(c)!=stage.slide_grip and not f.holds.has("isolate"),"the player never grabs the shop-operated lever")
		else:
			check(p.arm_motion.work_grip(c)==stage.slide_grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"the moving yoke is in the operator's hand")
		snap("lever")
	if store.charge_panel.plug.visible and store.charge_panel.last_level>.47: snap("current")

func take_out_owned(key_name: String) -> bool:
	if key_name!="portable_power": return await super.take_out_owned(key_name)
	await aim(c.targets.five_kitchen_charge)
	if not check(c.aim()=="five_kitchen_charge" and p.inventory.equipped!="portable_power","map put the pack away before reaching the real socket"): return false
	if not check(c.five_day.hint(c.aim()).begins_with("[ E ]"),"wall offers direct retrieval instead of requiring another menu"): return false
	key(KEY_E); key(KEY_E,false); await step(45)
	if not check(p.inventory.equipped=="portable_power" and not p.inventory.bag_open and not c.public.five_day.holds.has("charge"),"first tap takes out only the operator's own pack"): return false
	await capture_endpoint("outlet")
	return true

func push():
	if not await fuel_guidance("cart"): return false
	var store=c.five_day.fuel
	if not await walk("public side of the cart",store.cart.global_position+Vector3(1.35,0,1.3)): return false
	if not await walk("yellow handle",point("fuel_cart")): return false
	await aim(c.targets.five_fuel_cart)
	if not check(c.aim()=="five_fuel_cart" and Input.get_vector("left","right","forward","back").is_zero_approx(),"stationary start at actual handle"): return false
	var origin=p.global_position
	var distance=store.remaining(c.public.five_day.world.fuel)
	if not check(distance>10. and store.stage.dispatch.digits.is_visible_in_tree(),"returns start under the canopy beside the damaged price board"): return false
	key(KEY_E,true,true)
	for i in 86:
		held_poll(KEY_E); await step()
		if i==57:
			if not check(p.arm_motion.work_grip(c)==store.stage.cart_grip and p.held_arms.is_visible_in_tree() and p.arm_motion.grip_error<.003,"a hand on the rolling trolley instead of the phone"): return false
			snap("wheels")
			if DisplayServer.get_name()!="headless": inspect_push(store.stage)
	key(KEY_E,false,true); await step(14)
	var stopped=store.cart.global_position; var feet=p.global_position
	var before=store.remaining(c.public.five_day.world.fuel)
	await step(24)
	if not check(origin.z-feet.z>.7 and before>1. and distance-before>.7,"E alone moves both feet and the crate"): return false
	if not check(stopped.distance_to(store.cart.global_position)<.02 and feet.distance_to(p.global_position)<.02 and not c.public.five_day.holds.has("cart"),"release stops both, retaining the crate position"): return false
	if not check(p.arm_motion.shown_item==p.held_item.current and p.arm_motion.work_reach==0.,"let go to recover the original equipment"): return false
	await capture_endpoint("released")
	key(KEY_E,true,true)
	for i in 900:
		if c.public.five_day.done.has("cart"): break
		held_poll(KEY_E); await step()
	key(KEY_E,false,true); await step(6)
	return check(c.public.five_day.done.has("cart") and store.cart_arrived(c.public.five_day.world.fuel) and origin.z-p.global_position.z>distance-1.,"same stationary view, no W or camera tracking, physical docking completes")

func fuel_dial() -> bool:
	var store=c.five_day.fuel
	var sheet=store.Shift
	var f=c.public.five_day
	await aim(c.targets[sheet.DESK])
	if not check(c.aim()==sheet.DESK and sheet.crew(f) in c.five_day.hint(c.aim()),"work order exposes the accessible number"): return false
	var dispatch=store.stage.dispatch
	check(sheet.crew(f) in dispatch.extension.text and dispatch.keys[0].number.text==sheet.dial(f,0) and dispatch.keys[1].number.text==sheet.dial(f,1),"both manufactured keys and work sheet carry the saved extensions")
	await step(12)
	await capture_endpoint("fuel-order")
	# Same location, same story state: only the reader's gaze changed.
	p.yaw+=PI*.5
	await step(22)
	await capture_endpoint("fuel-look-away")
	await aim(c.targets[sheet.DESK])
	await step(12)
	if not check(c.aim()==sheet.DESK,"return to the same physical order without an inventory switch"): return false
	check_phone_pose("fuel-order-again",false)
	key(KEY_E); key(KEY_E,false); await step(6)
	if not check(not c.public.five_day.done.has("rollcall") and not c.public.five_day.world.fuel.has("echo_at"),"paper does not auto-select a line"): return false
	var wrong=sheet.KEYS[1-sheet.crew_key(f)]
	await aim(c.targets[wrong])
	if not check(c.aim()==wrong and "101" in c.five_day.hint(c.aim()),"one physical paddle offers the price number"): return false
	key(KEY_E); key(KEY_E,false); await step(12)
	check(dispatch.status.is_visible_in_tree(),"101 error indicator illuminated")
	await capture_endpoint("fuel-wrong-line")
	if not check(c.public.evidence.has("five_line_101") and sheet.calling(c.public.five_day) and not store.stage.dispatch.slip.visible and is_zero_approx(c.public.five_day.world.fuel.gate),"101 answers, but issues no clearance"): return false
	var stamp=c.public.five_day.world.fuel.echo_at
	key(KEY_E); key(KEY_E,false); await step(10)
	if not check(c.public.five_day.world.fuel.echo_at==stamp and not c.public.evidence.has("five_crew_return"),"second 101 press cannot replay the clue or unlock the shutter"): return false
	for frame in 360:
		if heard.has(sheet.DESK): break
		await step()
	var expected=store.Story.door_reply(f.branches) if "D1-03" in f.history else store.Story.SPOKEN["D2-03/cart"][0]
	if not check(heard.has(sheet.DESK) and heard[sheet.DESK]==expected[1],"the actual saved voice branch answers"): return false
	return await super.fuel_dial()

# Personal directions follow the chosen pin, without committing the team.
func pin_island(cards: bool) -> bool:
	var sheet=c.five_day.fuel.Shift
	if not await fuel_guidance("rollcall"): return false
	key(KEY_TAB); key(KEY_TAB,false); await step(4)
	if not await ready_phone() or not await phone_back_home(): return false
	if not await actual_button("邻里互助"): return false
	if not await actual_button("01 岛 · 签退卡" if cards else "02 岛 · 值守内线"): return false
	var selected=sheet.CLOCK_FACE if cards else sheet.DESK
	if not check(c.handbook.destination()==selected and sheet.checked(c.public.five_day).is_empty() and sheet.calling(c.public.five_day),"pinning an island does not check a card or report the lane clear"): return false
	await capture_endpoint("fuel-map-cards" if cards else "fuel-map-line")
	key(KEY_ESCAPE); key(KEY_ESCAPE,false); await step(4)
	return check(("01 岛" if cards else "02 岛") in c.goal_text(),"heading and local route agree on the selected island")

# Pull the right shutter first, try to double count it, then open the left.
func read_cards() -> bool:
	var store=c.five_day.fuel
	var sheet=store.Shift
	if not await pin_island(true): return false
	if not await walk_target("clock",sheet.CLOCK_FACE,point("fuel_clock")): return false
	await aim(c.targets[sheet.CLOCK_FACE])
	key(KEY_E); key(KEY_E,false); await step(5)
	if not check(sheet.checked(c.public.five_day).is_empty(),"the header is not a shortcut"): return false
	for index in [1,1,0]:
		var target=sheet.CARDS[index]
		await aim(c.targets[target])
		if not check(c.aim()==target and sheet.BADGES[index] in c.five_day.hint(target),"ray selects "+target): return false
		key(KEY_E); key(KEY_E,false); await step(36)
		if not check(store.stage.clock.pockets[index].cover.position.y<.91,"shutter opens to reveal the stamped card"): return false
		if index==1:
			if not check(sheet.calling(c.public.five_day) and sheet.checked(c.public.five_day).size()==1 and not c.public.evidence.has("five_crew_return"),"one worker cannot be counted twice"): return false
			await capture_endpoint("fuel-one-card")
	var state=c.public.five_day.world.fuel
	return check(sheet.counted(c.public.five_day) and c.public.five_day.done.has("rollcall") and not state.has("receipt_at") and not state.has("echo_at") and not store.stage.dispatch.slip.visible and c.public.evidence.get("five_crew_return",{}).get("source")=="加油站 · 01 岛工卡" and c.handbook.destination()=="five_fuel_gate","the cards alone clear the lane and retire the alternative pin")

func ask_driver() -> bool:
	var store=c.five_day.fuel
	var sheet=store.Shift
	if not await fuel_guidance("rollcall"): return false
	if not check(c.handbook.destination()==sheet.CLAIM,"the short walk to the driver is the default"): return false
	if not await walk_target("driver",sheet.CLAIM,point("fuel_owner")): return false
	await aim(c.targets[sheet.CLAIM])
	if not check(c.aim()==sheet.CLAIM and "司机" in c.five_day.hint(c.aim()),"the ticket is addressable through normal aim"): return false
	var life=store.stage.life
	if not check(life.ticket.is_visible_in_tree() and life.fleet.cab.is_visible_in_tree() and not life.splash.visible,"cab, witness and unspilled cup"): return false
	var cab=life.fleet.cab
	check(cab.get_node("FrontPlate").get_meta("registration")==sheet.PLATE and cab.get_node("RearPlate").get_meta("registration")==sheet.PLATE,"both plates match the driver's receipt")
	if life.fleet.line.scene:
		var model=cab.get_node("Saloon")
		check(model.has_node("FR") and model.has_node("RL") and model.has_node("RR") and not model.has_node("FL"),"cab has only the three intact tyres")
		check(not model.has_node("Distant") and model.get_node("Hull/Shell").visibility_parent.is_empty(),"no fourth wheel on the surveillance camera")
	await step(12)
	await capture_endpoint("fuel-receipt")
	key(KEY_E); key(KEY_E,false)
	for frame in 120:
		if sheet.attendant(c.public.five_day): break
		await step()
	if not check(sheet.attendant(c.public.five_day) and not c.public.five_day.done.has("isolate") and c.public.evidence.get("five_crew_return",{}).get("source")=="加油站 · 司机的取车联","statement precedes the powered stroke"): return false
	if not check(not c.State.FiveDay.available(c.public,c.State.FiveDay.find_task(c.public,"power")) and c.handbook.destination()=="five_fuel_counter","return to the window, no early pickup"): return false
	return true

func physical(task_id: String,move_to_station: bool=true) -> bool:
	if task_id=="cart": return await push()
	if task_id=="rollcall" and OS.get_environment("FLOOR_PROTOCOL_FORECOURT_PROOF")=="cards": return await read_cards()
	if task_id=="rollcall" and OS.get_environment("FLOOR_PROTOCOL_FORECOURT_PROOF")=="driver": return await ask_driver()
	if task_id=="rollcall":
		if not await pin_island(false): return false
		if move_to_station and not await walk_target("call",c.five_day.fuel.Shift.DESK,point("fuel_call")): return false
		return await fuel_dial()
	if task_id=="isolate" and c.five_day.fuel.Shift.attendant(c.public.five_day):
		for frame in 640:
			if c.public.five_day.done.has("isolate"): break
			await step()
		if not check(c.public.five_day.done.has("isolate") and c.five_day.fuel.stage.life.splash.visible,"cup tipped and gate shut without E"): return false
	elif not await super.physical(task_id,move_to_station): return false
	print("FORECOURT ",task_id," ",c.public.total_time," at ",p.global_position-c.ORIGIN)
	match task_id:
		"register":
			await step(16); await capture_endpoint("counter")
		"manager":
			for frame in 1600:
				if clips.has("刚才喊「来个人」的……是你啊。"): break
				await step()
			await capture_endpoint("last-answer")
		"empty":
			if not check(c.aim()!="service_GasStation_Door_03" and not c.prompt.text.contains("开关门"),"no phantom door prompt over the bay"): return false
			await step(36); await capture_endpoint("reply")
			if DisplayServer.get_name()!="headless":
				check(c.crosshair.is_visible_in_tree() and c.crosshair.modulate.a>.01,"the aiming dot is back on the street")
				road_report()
		"isolate":
			if not check(not c.five_day.fuel.stage.dispatch.digits.visible and is_zero_approx(c.five_day.fuel.stage.mast.light_energy),"price and amber inspection light die together"): return false
			if not check(c.public.five_day.world.fuel.gate>.99 and c.five_day.fuel.stage.handle.position.y<1.04,"the lever follows the actual closing gate"): return false
			if not check(c.five_day.fuel.stage.limit.emission==c.five_day.fuel.stage.GREEN and c.five_day.fuel.stage.slide_grip.global_position.y<c.five_day.fuel.gate.global_position.y,"the stop lamp and grip reach the bottom with the gate"): return false
			await capture_endpoint("seated")
		"power":
			await step(38)
			if not check(c.five_day.fuel.cart.is_visible_in_tree() and c.five_day.fuel.stage.crate.visible and not c.five_day.fuel.cart.has_meta("campaign_target"),"spent crate stays at the dock, separate from the pack"): return false
			if not check(p.inventory.equipped=="portable_power" and p.held_arms.is_visible_in_tree() and not game.ui_block,"the received pack is already on the player's hand"): return false
			await capture_endpoint("kit")
	return true

func visit_road():
	if not check(qa_timing=="realtime" and DisplayServer.get_name()!="headless","road sampling needs the real scheduler and viewport"): return
	if not await drink_water(): return
	for task in ["register","cart","empty"]:
		if not await physical(task): return
		if task!="register": await capture_endpoint("fuel-"+task)
	var f=c.public.five_day
	check(f.done.has("empty") and not f.done.has("manager") and not f.world.fuel.has("road") and not c.five_day.fuel.passage.inside(p.global_position),
		"short visit ends on the street before reporting back")
	check(heard.get("这儿漏了！来个人！")=="fuel_inspection" and clips.get(c.five_day.fuel.Shift.WAKE_LINE)=="bay00.wav","original call and distinct manager wake-up")

func route():
	if not check(current_endpoint()=="D2-03" and c.public.five_day.done.is_empty(),"actual post-laundry route save"): return
	road_only=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_TASK_STOP")=="forecourt_return"
	process_frame.connect(watch)
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.connect(observe_road)
	if road_only: await visit_road()
	else: await super.route()
	if DisplayServer.get_name()!="headless": RenderingServer.frame_post_draw.disconnect(observe_road)
	process_frame.disconnect(watch)
	var output=OS.get_environment("FLOOR_PROTOCOL_CONTINUOUS_RESULT")
	if shots.has("wheels") and not output.is_empty() and DisplayServer.get_name()!="headless":
		check(wheel_side!=null and not wheel_side.is_empty() and wheel_side.save_webp(output.get_basename()+"-wheels-side-detail.webp",true,.92)==OK,"write the thumb-side exposure")
	if not failures.is_empty(): return
	if DisplayServer.get_name()!="headless":
		check(shots.has("first-cab") and shots.has("all-cabs"),"saw the first cab and outward wave")
	if road_only: return
	check(shots.has("current"),"live socket before completion")
	check(not choices and not popup,"no conversation selector or blocking equipment receipt")
	check(heard.get("这儿漏了！来个人！")=="fuel_inspection" and clips.get(c.five_day.fuel.Shift.WAKE_LINE)=="bay00.wav","original call and distinct manager wake-up")
	var dialogue=c.five_day.fuel.Story.SPOKEN["D2-03/manager"]
	for i in dialogue.size():
		check(clips.get(dialogue[i][1],"")=="bay%02d.wav"%(i+1),"actual world playback: "+dialogue[i][1])
	check(sounds.size()==3,"actual rolling, shutter and contact audio: "+str(sounds))
	check(current_endpoint()=="D2-04" and c.public.five_day.branches.backup_charged and c.five_day.fuel.charge_panel.last_level==1.0,"charged pack and meter reach full together")
