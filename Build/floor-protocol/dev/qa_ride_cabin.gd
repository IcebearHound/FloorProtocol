extends "res://dev/qa_watch_round.gd"
## The board uses the real E/Tab/C controls and an isolated preferences file.
## Then stage the mounted poses in the same street, with the real models,
## rigs, camera, HUD and seat transfer. No purchase of optional cars.
const Cars=Desk.Cars
const Rear=preload("res://scripts/campaign/shoulder_check.gd").ACTION
var eye_skin
var walk_near=0.
var walk_mask=0
var seen=0
var grip_only=false

func after_lens():
	# SceneTree flushes deferred calls between process_frame and _process.
	# At that point the physics boom still owns the camera. Inspect the
	# actual exposure, or the end of the idle pass on a headless server.
	await process_frame
	if DisplayServer.get_name()=="headless": await create_timer(0.).timeout
	else: await RenderingServer.frame_post_draw

func press_view(code: int):
	key(code); key(code,false)
	await step(5); await after_lens()

func capture_view(label: String):
	if not shots: return
	await photo(label)
	var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("ride-"+label+".png")
	var picture=FileAccess.open(path,FileAccess.READ)
	check(picture!=null and picture.get_length()>0,"saved "+label)

func skin_visible() -> bool:
	var group=p.get_node_or_null("RidingSkin")
	if not is_instance_valid(group) or not group.is_visible_in_tree() or group.pieces.is_empty(): return false
	if not eye_skin: eye_skin=group
	if group!=eye_skin or p.arm_motion.has_subject(): return false
	var shown=false
	for part in group.pieces:
		var node: MeshInstance3D=part.copy
		shown=shown or node.is_visible_in_tree()
		if node.layers!=2 or node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: return false
		if node.get_node_or_null(node.skeleton)!=p.equipment.rig or node.skin!=part.skin: return false
		if node.is_visible_in_tree() and not node.global_transform.is_equal_approx(part.source.get_ref().global_transform): return false
	return shown

func normal_near() -> bool:
	return is_equal_approx(p.camera.near,walk_near) and (not is_instance_valid(eye_skin) or not eye_skin.visible)

func instruments(rec: Dictionary,inside: bool,rear=false) -> bool:
	var dash=rides.gauge
	return dash.is_visible_in_tree() and dash.vehicle==rec.v and dash.place==rec.seat and dash.inside==inside and dash.rear==rear

func board_view():
	var v=rides.vehicles.board
	c.five_day.set_door("garage_front",true); c.sync_state(); await step(90)
	await approach(p,v,-1.)
	var item=p.inventory.equipped
	var torch=p.flashlight
	tap_e(); await step(36); await after_lens()
	var rec=rides.riders.get(1)
	if not check(rec!=null and rec.get("cabin")!=null,"real board mount creates a local camera owner"): return
	var view=rec.cabin
	check(not view.active and not game.ride_first_person and normal_near(),"new profile keeps the chase lens")
	await press_view(KEY_C)
	var switched=check(view.active and game.ride_first_person,"C activates the mounted eye")
	var fitted=check(skin_visible(),"original live rig without walking props")
	var layers=check((p.camera.cull_mask&6)==2,"eye shows sleeves and boots, not head; mask="+str(p.camera.cull_mask))
	if not (switched and fitted and layers):
		if shots: root.get_texture().get_image().save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("ride-eye-board-failed.png"))
		return
	check(is_equal_approx(p.camera.fov,game.walking_fov) and p.camera.near<walk_near,"eye FOV and cockpit near plane")
	var prefs=ConfigFile.new()
	check(prefs.load(game.qa_settings_path)==OK and prefs.get_value("control","ride_first_person",false),"seat preference persisted outside chapter save")
	var repeat=InputEventKey.new(); repeat.physical_keycode=KEY_C; repeat.pressed=true; repeat.echo=true
	game._input(repeat)
	check(game.ride_first_person,"key repeat cannot flip the lens")
	var yaw=p.yaw; var orbit=rec.orbit
	var inversion=game.invert_y
	game.invert_y=false
	rides.Rider.look(p,rec,Vector2(190,132))
	var normal=view.gaze
	game.invert_y=true
	rides.Rider.look(p,rec,Vector2(0,132))
	check(normal.y<0. and is_zero_approx(view.gaze.y) and view.gaze.x<0. and p.yaw==yaw and rec.orbit==orbit,"invert pitch once and turn the eye only")
	game.invert_y=inversion
	var prior=view.gaze
	Input.action_press(Rear); await step(4); await after_lens()
	check(view.rear and p.camera.global_basis.z.dot(v.frame.basis.z)<-.9 and not eye_skin.visible,"hold rear without a 180 degree spin")
	await step(2)
	check(instruments(rec,true,true) and rides.gauge.view_tip.is_empty() and rides.gauge.controls().begins_with("松开") and c.notice_kind!="ride_view","board rear label replaces the one-time hold hint in the HUD")
	rides.Rider.look(p,rec,Vector2(-150,33))
	Input.action_release(Rear); await step(4); await after_lens()
	check(not view.rear and view.gaze==prior and skin_visible(),"release restores the exact prior gaze")
	rides.Rider.look(p,rec,Vector2(0,-1800 if game.invert_y else 1800))
	await after_lens()
	check(p.camera.global_basis.z.y>.98,"look down to both footpads")
	await capture_view("eye-board-pads")
	await press_view(KEY_G); await step(36); await after_lens()
	check(view.gaze.length()<.012,"G recentres while stationary")
	await press_view(KEY_C)
	check(not view.active and normal_near() and p.camera.cull_mask==rec.mask and is_equal_approx(p.camera.fov,rec.fov),"restore the live chase state, not the walking camera")
	await press_view(KEY_C)
	var lane=rides.road.candidate(false,c.ORIGIN+Vector3(-27.1,.159,-20.5),0.,rides.road.except(v))
	if not check(lane.origin.is_finite(),"board on northbound pavement"): return
	v.relocate(lane)
	await settle_trail()
	var trail=c.handbook.markers.trail
	check(trail.mode==trail.Mode.HELMET and not rec.eye,"explicit eye projection does not require a wall")
	check(instruments(rec,true),"board uses the split cockpit instruments")
	await capture_view("eye-board")
	rides.Rider.look(p,rec,Vector2(335,0))
	Input.action_press("forward"); await step(168)
	Input.action_release("forward")
	check(absf(v.motion.speed)>2. and absf(view.gaze.x)<.1,"moving driver eases back to the road after idle")
	c.services.notifications.clear_toast(); c.services.notifications.pending.clear()
	Input.action_press(Rear); await after_lens()
	await press_view(KEY_TAB)
	if not await ready_phone(): return
	await step(40)
	check(not view.rear and not rides.gauge.visible and absf(v.motion.speed)<.01,"phone hides instruments, interrupts rear check and brakes without unseating")
	var phone=c.handbook.phone
	phone.open("camera"); await step(10)
	if not check(phone.camera_app.live and c.modal_key=="handbook","mounted phone lens is live"): return
	var app=phone.camera_app
	await press_view(KEY_C)
	check(app.front and game.ride_first_person and view.active and (app.camera.cull_mask&6)==4,"phone C selects selfie, with one complete resident")
	await capture_view("eye-board-selfie")
	await press_view(KEY_C)
	check(not app.front and (app.camera.cull_mask&6)==2,"phone rear follows the eye, not the chase boom")
	await press_view(KEY_TAB)
	check(not game.ui_block and not app.live and not view.rear and skin_visible(),"closing the phone while Alt is held does not rearm the rear lens")
	Input.action_release(Rear)
	tap_e(); await step(10); await after_lens()
	check(not p.traversing and normal_near() and p.camera.cull_mask==walk_mask and p.inventory.equipped==item and p.flashlight==torch,"E restores walking lens, equipment and lamp state")
	check(trail.mode==trail.Mode.WALK,"walk projection on dismount")

# Test real opaque triangles. A conventional physics ray would see none
# of the interior because the single chassis collider is excluded.
func sight_clear(model: Node3D,eye: Vector3,forward: Vector3,limit=INF) -> bool:
	for piece in model.get_node("Hull").find_children("*","MeshInstance3D",true,false):
		if piece.name=="Glass" or not piece.mesh or not piece.is_visible_in_tree(): continue
		var local=piece.global_transform.affine_inverse()
		var start=local*eye
		var direction=local.basis*forward
		if piece.get_aabb().intersects_ray(start,direction)==null: continue
		var triangles: PackedVector3Array=piece.mesh.get_faces()
		for i in range(0,triangles.size(),3):
			var hit=Geometry3D.ray_intersects_triangle(start,direction,triangles[i],triangles[i+1],triangles[i+2])
			if hit!=null and start.distance_to(hit)>.025 and start.distance_to(hit)<limit:
				print("CABIN_OCCLUDER ",piece.name," at ",hit)
				return false
	return true

# In the staged shots the physics loop is paused. Sample the cockpit
# after the new eye has rendered, just as the next live tick would.
func staged_frame(rec: Dictionary):
	await after_lens()
	rides.gauge.present(rec)
	await after_lens()

func clear_dials(v,cluster) -> bool:
	if not is_instance_valid(cluster) or not cluster.is_visible_in_tree() or cluster.get_parent()!=v.hull: return false
	if not (cluster.get_node("Instruments").layers&p.camera.cull_mask): return false
	var eye=p.camera.global_position
	# Cast to the glass, not through it, at the speed and both dial hubs.
	for x in [-.201,0.,.201]:
		var target=cluster.to_global(Vector3(cluster.aperture.x*x,0.,0.))
		if not root.get_visible_rect().has_point(p.camera.unproject_position(target)): return false
		if not sight_clear(v.model,eye,eye.direction_to(target),eye.distance_to(target)-.001): return false
	return true

func sample_clocks(rec: Dictionary):
	var v=rec.v
	var cluster=rec.cabin.cluster
	var m=v.motion
	var saved=[m.speed,m.gear,m.rpm,v.steering.basis]
	var fixed=cluster.transform
	var face=cluster.face
	m.speed=128./3.6; m.gear=4; m.rpm=5050.
	v.steering.basis=Basis(v.wheel_axis,.84)
	await staged_frame(rec)
	check(not v.steering.basis.is_equal_approx(saved[3]) and cluster.transform.is_equal_approx(fixed) and cluster.get_parent()==v.hull,v.code+" clocks stay on the dash during steering")
	check(face.speed==128 and face.gear=="4" and face.rpm==5050 and face.fuel==Desk.Power.percent(rides.service.level(c,v)),v.code+" three-digit speed, gear, tach and tank")
	var markers=c.handbook.markers
	if markers.is_visible_in_tree():
		var bounds=markers.trail.bounds
		check(is_finite(markers.dash_top) and (not bounds.has_area() or bounds.end.y<=markers.dash_top+6.1),v.code+" route caption above the instrument hood")
	if shots:
		var texture=cluster.panel.get_texture().get_image()
		var brightest=0.; var darkest=1.
		for y in range(20,texture.get_height()-20,5):
			for x in range(448,576,5):
				var value=texture.get_pixel(x,y).get_luminance()
				brightest=maxf(value,brightest); darkest=minf(value,darkest)
		check(brightest-darkest>.4,v.code+" live instrument texture has lit numerals")
	await capture_view("eye-clocks-"+v.code)
	m.speed=-2.5; m.gear=1; m.rpm=1700.
	await staged_frame(rec)
	check(face.speed==9 and face.gear=="R" and face.rpm==1700,v.code+" live reverse readout")
	m.speed=saved[0]; m.gear=saved[1]; m.rpm=saved[2]; v.steering.basis=saved[3]
	await staged_frame(rec)

func driver_lenses(rec: Dictionary):
	var v=rec.v
	var fov=game.walking_fov
	await sample_clocks(rec)
	for angle in [game.VIEW_MIN,game.VIEW_MAX]:
		game.walking_fov=angle; await after_lens()
		check(is_equal_approx(p.camera.fov,angle) and sight_clear(v.model,p.camera.global_position,-p.camera.global_basis.z),v.code+" clear driving line at "+str(angle))
		check(clear_dials(v,rec.cabin.cluster),v.code+" dial centres at "+str(angle))
	game.walking_fov=fov
	Input.action_press(Rear)
	rides.Rider.place(p,rec,.016); await staged_frame(rec)
	var at=v.frame.affine_inverse()*p.camera.global_position
	check(p.camera.global_basis.z.dot(v.frame.basis.z)<-.9 and at.z<v.spec.hull.y+v.spec.size.z*.5-.1 and is_instance_valid(eye_skin) and not eye_skin.visible,v.code+" rear check inside the swept vehicle")
	check(instruments(rec,true,true) and not rec.glance,v.code+" first-person rear label without spinning the chase boom")
	check(not rec.cabin.cluster.visible,v.code+" no local instrument in the rear lens")
	await capture_view("eye-rear-"+v.code)
	if v.code=="elva":
		# Alt belongs to the mode where it started. Switching either way
		# while it is still held must not start another half turn.
		key(KEY_C); key(KEY_C,false)
		rides.Rider.place(p,rec,.016); await staged_frame(rec)
		check(instruments(rec,false) and not rec.glance and normal_near(),"held rear does not bleed into chase")
		key(KEY_C); key(KEY_C,false)
		rides.Rider.place(p,rec,.016); await staged_frame(rec)
		check(instruments(rec,true) and not rec.cabin.rear and skin_visible(),"switch back to forward before releasing Alt")
	Input.action_release(Rear)
	rides.Rider.place(p,rec,.016); await staged_frame(rec)
	check(instruments(rec,true) and skin_visible() and is_equal_approx(p.camera.fov,fov),v.code+" return from rear to grips")

# Inspect what the renderer skinned, not the wrist target or the pose track
# that Skeleton3D has already restored. The eye mesh retains unused vertices:
# only count hand vertices referenced by a visible triangle on this layer.
func grip_pixels(rec: Dictionary,label: String):
	if DisplayServer.get_name()=="headless" or rec.v.code not in ["elva","spagattialfresco"] or rec.seat!=0: return
	var e=p.equipment
	var bounds=root.get_visible_rect()
	var hands={"left":PackedVector3Array(),"right":PackedVector3Array()}
	if not check(is_instance_valid(eye_skin) and eye_skin.is_visible_in_tree(),label+" local eye mesh present"): return
	for piece in eye_skin.pieces:
		var node: MeshInstance3D=piece.copy
		if not node.is_visible_in_tree() or not (node.layers&p.camera.cull_mask): continue
		var baked=node.bake_mesh_from_current_skeleton_pose()
		if not check(baked!=null,label+" submitted skeleton pose"): return
		for surface in baked.get_surface_count():
			var arrays=node.mesh.surface_get_arrays(surface)
			var points=baked.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			var used=PackedByteArray(); used.resize(points.size())
			for index in arrays[Mesh.ARRAY_INDEX]: used[index]=1
			var bones=arrays[Mesh.ARRAY_BONES]
			var stride=int(bones.size()/points.size())
			for side in hands:
				var members=PackedByteArray()
				for bind in node.skin.get_bind_count():
					var bone=node.skin.get_bind_bone(bind)
					if bone<0: bone=e.rig.find_bone(node.skin.get_bind_name(bind))
					members.append(int(e.belongs_to(bone,e.chains[side].hand)))
				for vertex in e.contact_vertices(bones,arrays[Mesh.ARRAY_WEIGHTS],stride,members):
					if used[vertex]: hands[side].append(node.global_transform*points[vertex])
	# Require both proximity in 3D and in the frame at the actual grip.
	var radius=Cars.COCKPITS[rec.v.code][1].w*.001
	var wheel=rec.v.steering.global_transform.orthonormalized()
	var axis=rec.v.wheel_axis
	var rim=wheel.basis*Basis(Vector3.RIGHT,-atan2(axis.y,axis.z))
	for side in hands:
		var target=wheel.origin+rim*Vector3(-radius if side=="left" else radius,.027,0.)
		var pixel=p.camera.unproject_position(target)
		var gap=INF; var distance=INF; var low=INF; var high=-INF; var count=0
		for point in hands[side]:
			if p.camera.is_position_behind(point): continue
			var screen=p.camera.unproject_position(point)
			if not bounds.has_point(screen): continue
			count+=1
			low=minf(low,screen.y); high=maxf(high,screen.y)
			gap=minf(gap,screen.distance_to(pixel))
			distance=minf(distance,point.distance_to(target))
		var dy=(low+high)*.5-pixel.y if count else INF
		print("CABIN_GRIP ",label," ",side," n=",count," rim_px=",pixel," gap_px=",gap," dy_px=",dy," distance_m=",distance)
		check(count>0 and bounds.has_point(pixel) and distance<.048 and gap<bounds.size.y*.045 and absf(dy)<bounds.size.y*.085,label+" "+side+" visible hand on steering rim")

# Inspect the FIRST exposure, not the settled screenshot a few ticks later.
func first_eye(rec: Dictionary,label: String):
	if rec.v.car: rec.measure=[]
	for frame in 30:
		await after_lens()
		if rec.cabin.active: break
	var solved=rec.bones.get("rig")==p.equipment.rig.get_instance_id()
	if rec.v.car:
		solved=solved and rec.measure.size()==4
		if solved:
			var delta_hip=rec.measure[0]-rec.hip
			# Closed roofs allow at most the solver's 118 mm downward fit.
			var drop=.005 if rec.v.code in ["elva","spagattialfresco"] else .123
			solved=absf(delta_hip.x)<.025 and absf(delta_hip.z)<.025 and delta_hip.y>=-drop and delta_hip.y<.005
	check(rec.cabin.active and solved and skin_visible(),label+" first eye frame uses this seat's solved body and animated root")
	if shots and label in ["elva-0","spagattialfresco-0","take-wheel"]:
		check(root.get_texture().get_image().save_png(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join("ride-eye-first-"+label+".png"))==OK,label+" first exposure saved")
	grip_pixels(rec,"first-"+label)
	rides.gauge.present(rec)

func seat_sample(v,seat: int):
	var label=v.code+"-"+str(seat)
	var old=p.global_position
	var original_light=v.reflection.light_cull_mask if is_instance_valid(v.reflection) else 0
	var glass={}
	for pane in v.model.find_children("Glass","MeshInstance3D",true,false):
		glass[pane]=pane.get_surface_override_material(0)
	v.seats[seat]=1
	if v.car: v.begin(seat,p.global_position)
	rides.attach(p,v,seat)
	var rec=rides.riders[1]; var view=rec.cabin
	await after_lens()
	check(not view.active and normal_near(),label+" mount keeps the exterior lens until seated")
	if v.car: v.door_tick(v.clearance_for(seat)+.1)
	v.display(false)
	rides.Rider.place(p,rec,1.6)
	await first_eye(rec,label)
	check(rec.boarded and view.active and skin_visible(),label+" remembered across vehicles; one local body")
	check(instruments(rec,true),label+" split cockpit and correct place")
	var eye=p.camera.global_position
	var forward=-p.camera.global_basis.z
	var local=view.drawn.affine_inverse()*eye
	if v.car:
		check((local-rec.hip).length()<.76 and local.y-rec.hip.y>.47 and absf(local.x-rec.hip.x)<.24,label+" eye anchored at actual hip")
		for pane in glass:
			check(pane.get_surface_override_material(0)!=glass[pane] and pane.visible,label+" inside glass "+str(pane.get_parent().name))
		if seat==0:
			check(sight_clear(v.model,eye,forward) and sight_clear(v.model,eye,-v.frame.basis.z),label+" road and horizon clear of shell and steering rim")
			check(clear_dials(v,view.cluster),label+" speed and dial hubs visible through the wheel")
			var rack=p.camera.unproject_position(v.steering.global_position)/root.get_visible_rect().size
			check(absf(rack.x-.5)<.075 and rack.y>.6,label+" driver aligned with wheel")
	else:
		check(local.y>1.4 and (local.z<.2 if seat==0 else local.z>.54 and absf(local.x)>.16),label+" pilot or over-shoulder pillion")
	await capture_view("eye-"+label)
	if seat==0:
		if shots: grip_pixels(rec,label)
		if not grip_only and v.code in ["elva","spagattialfresco","spagattishu","frackwarden","bwcklomp","frackcruiser91baero"]: await driver_lenses(rec)
		rides.Rider.look(p,rec,Vector2(0,280 if not game.invert_y else -280))
		await capture_view("eye-controls-"+label)
	if v.code=="elva" and seat==1:
		check(rides.local_manager(v.key),"passenger eligible for the driving prompt")
		key(KEY_F); key(KEY_F,false); await staged_frame(rec)
		check(rec.seat==0 and not view.active and normal_near() and instruments(rec,false),"handing over the wheel releases passenger lens")
		v.door_tick(1.6); rides.Rider.place(p,rec,1.6); await first_eye(rec,"take-wheel")
		var driver=view.drawn.affine_inverse()*p.camera.global_position
		check(view.active and driver.x<0. and instruments(rec,true),"eye and instruments follow the same record to the driver's side")
		await capture_view("eye-take-wheel")
	if v.car:
		v.passages[rec.seat].out=true
		rides.Rider.place(p,rec,.016); await after_lens()
		check(not view.active and normal_near() and game.ride_first_person,label+" leaving never changes preference")
	rides.riders.erase(1)
	rides.Rider.restore(p,rec,old)
	if v.car: check(not is_instance_valid(view.cluster) or view.cluster.is_queued_for_deletion(),label+" release the local dial texture on dismount")
	v.seats[rec.seat]=0
	if v.car: v.remove_rider(rec.seat)
	check(normal_near() and p.camera.cull_mask==walk_mask and (not is_instance_valid(v.reflection) or v.reflection.light_cull_mask==original_light),label+" restore mask, near, hand light and visibility")
	for pane in glass: check(pane.get_surface_override_material(0)==glass[pane],label+" restore original glazing")
	seen+=1

func parked_fleet():
	# Pause only the external driver of the physics clock. Sample each
	# production pose at explicit phases while real rendering continues.
	var was_running=game.is_physics_processing()
	var was_native=native_route_scheduler
	game.set_physics_process(false); native_route_scheduler=true
	var stage=Transform3D(Basis.IDENTITY,c.ORIGIN+Vector3(-27.1,.16,-25.))
	var models=Cars.keys()
	check("elva" in models,"installed open two-seater")
	# A public checkout can inspect just its installed models. For a
	# complete candidate an omitted car must not silently drop its seats.
	if "--full-fleet" in OS.get_cmdline_user_args():
		for model in Cars.MODELS:
			check(model in models,"full fleet includes "+model)
	var expected=0
	var samples=["elva"] if grip_only else ["motorcycle"]+models
	for model in samples:
		var number=Cars.seat_count(model) if model!="motorcycle" else 2
		expected+=number
		var key_name=Desk.next_key(c.model.data.watch_round,model)
		c.model.data.watch_round[key_name]=Desk.registered(key_name,Desk.parking(stage.origin-c.ORIGIN,0.))
		c.sync_state()
		var v=rides.create(key_name,stage)
		for seat in number:
			await seat_sample(v,seat)
		rides.retire(key_name)
		c.model.data.watch_round.erase(key_name)
	if grip_only:
		check(seen==2,"Elva direct entry and passenger handover")
		print("CABIN_FIRST_GRIP sampled=",seen)
	else:
		check(seen==expected,"all installed seats including both motorcycle positions")
		print("CABIN_SEATS cars=",models.size()," sampled=",seen+1," including board; optional models absent=",Cars.MODELS.size()-models.size())
	native_route_scheduler=was_native
	game.set_physics_process(was_running)

func route():
	game.set_process(true); game.pointer.engaged=true
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	rides=c.rides; origin=p.global_position; baseline=c.model.data.duplicate(true)
	shots="--photos" in OS.get_cmdline_user_args()
	grip_only="--first-grip" in OS.get_cmdline_user_args()
	if grip_only and not check(DisplayServer.get_name()!="headless" and "--full-fleet" not in OS.get_cmdline_user_args(),"--first-grip requires graphics and excludes --full-fleet"): return
	if shots and not check(DisplayServer.get_name()!="headless","seat photos require a renderer"): return
	walk_near=p.camera.near; walk_mask=p.camera.cull_mask
	# Same open northbound job as qa_watch_round; restore D1-01 below.
	var story=c.model.data.five_day
	story.branches.network_repaired=true
	story.order={"number":story.codes.order,"camera":2,"glass":false,"due_day":2,"delivery":"door","status":"paid"}
	story.history=["D1-01","D1-02","D1-03","D1-04"]
	Events.enter(c.model,"D1-05"); c.sync_state()
	if grip_only: game.ride_first_person=true
	elif check(rides.vehicles.has("board"),"fresh board available"): await board_view()
	Input.action_release(Rear); Input.action_release("forward")
	if failures.is_empty(): await parked_fleet()
	rides.reset(); c.model.data=baseline; c.sync_state()
	p.global_position=origin; p.last_safe=origin; p.target_pos=origin
	c.close_panel(); c.actions.finish(true); game.ui_block=false; c.paused=false
	await step(9)
