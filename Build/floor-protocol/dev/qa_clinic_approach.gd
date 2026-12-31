extends "res://dev/qa_clinic_gallery.gd"
## Rendered D1 only. Keep the old blue-line shot as an independent repro,
## then walk both branches with the ordinary camera, focus and ads enabled.
## --script res://dev/qa_clinic_approach.gd -- --development --five-day-dev
const RX_PLATE=Vector3(9.654,2.285,7.15)
const AH_FEET=Vector3(5.82,.04,7.98)
const AH_LOOK=Vector3(9.68,1.33,7.15)
var lobby: Node3D
var poster: MeshInstance3D
var work
var frames={}
var steps=[]

func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

# Same mask and actual physics shapes as game.clear_line. Projection and
# physical obstruction are separate: a point can be on-screen behind a wall.
func trace_to(at: Vector3) -> Dictionary:
	var lens: Camera3D=p.camera
	var world=lobby.to_global(at)
	var ray=PhysicsRayQueryParameters3D.create(lens.global_position,world,9)
	var hit=lens.get_world_3d().direct_space_state.intersect_ray(ray)
	var row={"point":xyz(at),"frustum":lens.is_position_in_frustum(world),"blocker":"","distance_m":lens.global_position.distance_to(world),
		"angle_deg":rad_to_deg((-lens.global_basis.z).angle_to(world-lens.global_position))}
	if not lens.is_position_behind(world):
		var uv=lens.unproject_position(world)
		row.pixel=[uv.x,uv.y]
	if not hit.is_empty():
		var body: CollisionObject3D=hit.collider
		var owner=body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
		row.blocker=str(owner.name) if owner is Node else str(body.name)
		row.hit=xyz(lobby.to_local(hit.position))
	return row

func optic() -> Dictionary:
	var lens: Camera3D=p.camera
	var target=c.targets[Desk.RX]
	var front=poster.global_position+poster.global_basis.z*.035
	var head=lobby.to_local(work.pose(work.bones.head).origin)
	return {"feet":xyz(lobby.to_local(p.global_position)),"eye":xyz(lobby.to_local(lens.global_position)),
		"axis":xyz(lobby.global_basis.inverse()*-lens.global_basis.z),"fov":lens.fov,"walking_fov":game.walking_fov,
		"player_camera":lens.get_viewport().get_camera_3d()==lens,"study":p.study.phase,"advert":p.advert.sign_key,
		"advert_seen":p.advert.seen.keys(),"advert_eligible":p.advert.visible(p,poster),
		"poster":trace_to(lobby.to_local(front)),"aim":c.aim(),"rx":trace_to(lobby.to_local(target.global_position)),
		"plate":trace_to(RX_PLATE),"pharmacist":trace_to(head),"on_duty":work.actor.is_visible_in_tree() and bool(target.collision_layer&4),
		"green":trace_to(Vector3(-1.24,.005,7.855)),"green_tip":trace_to(Vector3(-6.94,.005,7.171)),
		"blue":trace_to(Vector3(1.24,.005,7.855)),"blue_tip":trace_to(Vector3(8.181,.005,7.15))}

func capture(label: String):
	await RenderingServer.frame_post_draw
	frames[label]=optic()
	save_shot(label)

func check_view(label: String,required: Array):
	var view=frames[label]
	check(view.player_camera and absf(view.fov-view.walking_fov)<.2 and view.study==0. and view.advert.is_empty(),"walking lens "+label)
	for key in required:
		var point=view[key]
		check(point.frustum and point.blocker.is_empty(),"in frame and clear "+label+" "+key)

func look_to(world: Vector3):
	var d=world-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)

func walk_to(at: Vector3):
	var goal=lobby.to_global(at)
	for i in 240:
		var delta=goal-p.global_position
		delta.y=0.
		if delta.length()<.16: break
		if p.advert.active:
			# An unobstructed advert on the waiting side may legitimately
			# take the lens. Record it at onset, never cancel it or mark it seen.
			Input.action_release("forward")
			var key="encounter-"+p.advert.sign_key
			if not frames.has(key):
				await capture(key)
				check(frames[key].poster.blocker.is_empty(),"visible print during "+key)
		else:
			look_to(p.camera.global_position+delta.normalized()-Vector3.UP*.17)
			Input.action_press("forward")
		await physics_frame
	Input.action_release("forward")
	for i in 8: await physics_frame
	var foot=lobby.to_local(p.global_position)
	steps.append({"goal":xyz(at),"landed":xyz(foot)})
	check(foot.distance_to(at)<.29,"walk to "+str(at))

func face(label: String,at: Vector3,required: Array):
	look_to(lobby.to_global(at))
	await physics_frame
	await physics_frame
	await capture(label)
	check_view(label,required)

func walk_to_window(key: String):
	var target=c.targets[key]
	await walk_to(lobby.to_local(target.get_parent().to_global(target.get_meta("approach"))))
	await face("at-"+key,lobby.to_local(target.global_position),[])
	check(c.aim()==key and c.Reach.accessible(p,target),"walked onto live service ray "+key)

func drill():
	if not check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered D1"): return
	lobby=c.map.get_node(Life.LOBBY)
	poster=c.map.get_node("StreetAds/Optician/Enamel")
	var actor=c.actions.DialogueActor.for_station(c,Desk.RX,false)
	work=actor.get_node("ClinicDeskWork")
	await on_route("blue-line",lobby,AH_FEET,AH_LOOK)
	var old=frames["blue-line"]
	check_view("blue-line",["plate","pharmacist","rx","blue_tip"])
	check(old.on_duty and absf(old.rx.distance_m-3.87)<.12 and old.rx.angle_deg<3. and not old.advert_seen.has("Optician"),"original point faces open 03, no forced crop")
	check(old.poster.blocker==Gallery.RETURN and not old.advert_eligible,"solid pharmacy cheek, not a hidden ad")
	var public_eye=poster.global_position+poster.global_basis.z*4.5
	check(game.clear_line(public_eye,poster.global_position+poster.global_basis.z*.035),"waiting side still open to the print")
	await on_route("entry-split",lobby,Vector3(.12,.04,9.32),Vector3(0.,.16,7.55))
	check_view("entry-split",["green","blue"])
	await walk_to(Vector3(0.,.04,7.855))
	await walk_to(Vector3(-3.59,.04,7.855))
	await face("green-end",Vector3(-6.94,1.,6.23),["green_tip"])
	await walk_to(Vector3(-6.94,.04,7.855))
	await walk_to_window(Desk.FRONT)
	await walk_to(Vector3(-4.66,.04,6.367))
	await face("turn-from-01",Vector3(7.5,1.53,7.2),["plate"])
	await walk_to(Vector3(1.24,.04,7.855))
	await face("blue-start",Vector3(6.,.58,7.48),["plate"])
	await walk_to(Vector3(5.641,.04,7.855))
	await face("blue-turn",Vector3(9.68,1.17,7.15),["plate","blue_tip","pharmacist"])
	await walk_to(Vector3(5.641,.04,7.15))
	await walk_to_window(Desk.RX)
	var report={"space":"B01/Clinic2013 metres","frames":frames,"landings":steps,"shots":shots,
		"failed":floor_test.failed,"checks":floor_test.checks}
	FileAccess.open(dir.path_join("clinic-approach.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_APPROACH_OK shots=",shots.size())
	else: print("CLINIC_APPROACH_FAILED ",floor_test.failed)
