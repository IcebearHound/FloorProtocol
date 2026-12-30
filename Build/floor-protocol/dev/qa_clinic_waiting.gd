extends "res://dev/qa_clinic_windows.gd"
## Rendered single drill. Reuse the isolated D1 boot and picture helpers,
## not the counter visits or transaction tests.
## --script res://dev/qa_clinic_waiting.gd -- --development --five-day-dev
const ENTRY=Vector3(.12,.04,9.32)
const WEST=Vector3(-9.645,.04,6.07)
const EAST=Vector3(9.52,.04,4.63)
var lobby: Node3D
var seats=[]
var contacts={}
var takes={}

# Use player height, actual public floor and the normal look controls.
func face_bench(at: Vector3,look: Vector3):
	p.velocity=Vector3.ZERO
	p.global_position=lobby.to_global(at)
	await create_timer(.18).timeout
	var d=lobby.to_global(look)-p.camera.global_position
	var yaw=atan2(-d.x,-d.z)
	var pitch=atan2(d.y,Vector2(d.x,d.z).length())
	p.apply_mouse_look(Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/game.sensitivity)
	await create_timer(.34).timeout
	check(p.camera.current and p.global_position.distance_to(lobby.to_global(at))<.32,"public standing point "+str(at))

func skin_reader(seat,key: String):
	return hand_reader({"actor":seat.actor,"rig":seat.rig,"bones":seat.bones,"station":seat},["left","right"],key)

func skin_support(seat):
	# Actual MultiMesh triangle heights, in the fitted visitor's local
	# bench frame. Reject a floating boot even if the coat reaches steel.
	var bench: MultiMeshInstance3D=lobby.get_node("waiting_Body")
	var frame=seat.global_transform.affine_inverse()*bench.global_transform*bench.multimesh.get_instance_transform(0 if seat.index==0 else 2)
	var faces: PackedVector3Array=frame*bench.multimesh.mesh.get_faces()
	var seat_top=PackedVector3Array()
	for i in range(0,faces.size(),3):
		if absf(faces[i].x)<.294 and faces[i].y<.49 and faces[i+1].y<.49 and faces[i+2].y<.49:
			seat_top.append_array(faces.slice(i,i+3))
	var skin=skin_reader(seat,"_thigh")
	for side in ["left","right"]:
		var hip=seat.joint(seat.bones[side+"_thigh"]).origin
		var sole=INF
		var gap=INF
		for v in skin.palm_points(side,seat.global_basis):
			var point: Vector3=hip+v
			sole=minf(sole,point.y)
			if point.z<-.10 or point.z>.28 or point.y<.32 or point.y>.48: continue
			for i in range(0,seat_top.size(),3):
				var hit=Geometry3D.ray_intersects_triangle(Vector3(point.x,.54,point.z),Vector3.DOWN,seat_top[i],seat_top[i+1],seat_top[i+2])
				if hit!=null: gap=minf(gap,point.y-hit.y)
		var label=str(seat.name)+" "+side
		contacts[label]={"sole":sole,"seat":gap}
		check(sole>=-.002 and sole<.009,"grounded "+label)
		check(gap>=-.002 and gap<.009,"bearing on bench "+label)
	skin.free()

func shoe_view(seat,label: String):
	var receiver: MultiMeshInstance3D=seat.actor.get_node("ShoeContact")
	check(receiver.is_visible_in_tree() and receiver.get_meta("optical_only",false) and receiver.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"optical contact only "+label)
	var floor_mesh: MeshInstance3D=lobby.get_parent().get_node("ClinicFloor")
	var floor_faces: PackedVector3Array=(receiver.global_transform.affine_inverse()*floor_mesh.global_transform)*floor_mesh.mesh.get_faces()
	var soles=0
	var batch=receiver.multimesh
	for i in batch.instance_count:
		if roundi(3.*batch.get_instance_custom_data(i).r)!=Desk.Waiting.Ground.Moving.SOLE: continue
		var sole=batch.get_instance_transform(i)
		var side="left" if sole.origin.x>0. else "right"
		var boot=seat.joint(seat.bones[side+"_foot"]).origin
		var on_floor=true
		for end in [-.093,.085]:
			var at=sole.origin+sole.basis.z.normalized()*end
			var height=INF
			for k in range(0,floor_faces.size(),3):
				var hit=Geometry3D.ray_intersects_triangle(at+Vector3.UP*.1,Vector3.DOWN,floor_faces[k],floor_faces[k+1],floor_faces[k+2])
				if hit!=null: height=minf(height,absf(at.y-hit.y))
			on_floor=on_floor and height<.002
		check(on_floor and absf(sole.origin.x-boot.x)<.025 and absf(sole.origin.z-boot.z-.074)<.004,"heel and toe over terrazzo "+label+" "+side)
		soles+=1
	check(soles==2,"pair of soles "+label)
	if label=="east":
		var bounce: SpotLight3D=seat.actor.get_node("PharmacyBounce")
		check(bounce.is_visible_in_tree() and not bounce.shadow_enabled and bounce.distance_fade_enabled,"near shadowless return")
	await vista(label+"-soles",Life.LOBBY,seat.transform*Vector3(.38,.32,1.073),seat.transform*Vector3(0,.057,.478),41.)

func corners(seat,label: String):
	# This copy is held at the corners, not halfway up each long edge.
	# Check both faces of the moving sheet, using the real skinned thumbs.
	var skin=skin_reader(seat,"_hand")
	var half: Vector2=seat.paper.mesh.size*.5
	for side in ["left","right"]:
		var origin=seat.paper.to_local(skin.world_pose(seat.bones[side+"_hand"]).origin)
		var points=skin.palm_points(side,seat.paper.global_basis)
		var thumb=INF
		var finger=INF
		for panel in skin.palms[side].panels:
			if panel[0].surface_get_name(panel[1])!="garment": continue
			var uv=panel[0].surface_get_arrays(panel[1])[Mesh.ARRAY_TEX_UV2]
			for v in panel[2]:
				var point: Vector3=origin+points[panel[2][v]]
				if absf(point.x)>half.x or absf(point.y)>half.y: continue
				var mark: Vector2=uv[v]
				if mark.x>49. and mark.y> -143. and mark.y<0.: thumb=minf(thumb,-point.z)
				elif mark.y< -155.: finger=minf(finger,point.z)
		contacts[label+" "+side]={"thumb":thumb,"finger":finger}
		check(minf(thumb,finger)>-.002 and maxf(thumb,finger)<.006,"paper corner between fingers "+side+" "+label)
	skin.free()

func moment(seat,raised: bool,label: String) -> Quaternion:
	var limit=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<limit and (seat.looking<.97 if raised else seat.looking>.03):
		await process_frame
	check(seat.observed.is_on_screen() and (seat.looking>.96 if raised else seat.looking<.04),"live gaze "+label)
	await capture(label)
	var head=seat.joint(seat.bones.head)
	takes[label]={"time":seat.elapsed,"head":head,"looking":seat.looking}
	if seat.paper:
		var page=seat.paper.transform
		takes[label].page=page
		check((page.affine_inverse()*head.origin).z<0.,"print facing reader "+label)
		check(page.origin.y+page.basis.y.y*seat.paper.mesh.size.y*.5<head.origin.y-.10,"copy below face "+label)
		corners(seat,label)
	return head.basis.orthonormalized().get_rotation_quaternion()

func inspect_bench(seat,at: Vector3,label: String):
	await face_bench(at,seat.position+Vector3.UP*.84)
	if not check(is_instance_valid(seat.actor) and seat.actor.is_visible_in_tree(),"occupied "+label): return
	check(not seat.actor.is_in_group("dialogue_actors") and seat.find_children("*","CollisionObject3D",true,false).is_empty(),"no speaker, reach or blocker "+label)
	check(not seat.actor.is_processing() and seat.actor.locomotion=="seated","no full mixer "+label)
	skin_support(seat)
	var thermal=c.handbook.phone.camera_app.thermal_scene
	if thermal.prepared:
		var row=thermal.entries.get(seat.actor.detailed_face.get_instance_id(),{})
		check(row.get("temperature",0.)==34. and row.dynamic and is_instance_valid(row.proxy) and row.proxy.mesh==seat.actor.detailed_face.mesh,"live warm mesh "+label)
	var low=await moment(seat,false,label+"-wait")
	var high=await moment(seat,true,label+"-look")
	check(low.angle_to(high)>.28,"turn to listen "+label)
	if seat.paper:
		check(takes[label+"-wait"].page.origin.y-takes[label+"-look"].page.origin.y>.055,"sheet lowered to listen")
		await vista("west-copy",Life.LOBBY,Vector3(-11.47,1.36,4.88),Vector3(-11.08,.865,5.47),46.)
	var eye=seat.transform*Vector3(.816,.632,.879)
	await vista(label+"-profile",Life.LOBBY,eye,seat.transform*Vector3(0,.60,.21),76.)
	await shoe_view(seat,label)

func change_event(key: String):
	c.State.FiveDay.enter(c.model,key)
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.update_stage()
	c.civic_view.update(c)

func turn_away():
	await face_bench(ENTRY,Vector3(0,1.55,13.))
	await create_timer(.61).timeout

func empty_benches(label: String):
	for seat in seats:
		check(not seat.occupied and not seat.is_processing() and not seat.actor.is_visible_in_tree() and (not seat.paper or not seat.paper.visible),"cleared "+label+" "+str(seat.name))
		check(not seat.actor.get_node("ShoeContact").is_visible_in_tree(),"no residual shoe patches "+label+" "+str(seat.name))
	check(not seats[1].actor.get_node("PharmacyBounce").is_visible_in_tree(),"no residual fill "+label)
	await vista(label+"-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await face_bench(WEST,seats[0].position+Vector3.UP*.84)
	await capture(label+"-west")
	await face_bench(EAST,seats[1].position+Vector3.UP*.84)
	await capture(label+"-east")

func waiting_room():
	lobby=c.map.get_node(Desk.LOBBY)
	for key in Desk.Waiting.NAMES: seats.append(lobby.get_node(key))
	var saved=c.model.data.duplicate(true)
	for seat in seats:
		await face_bench(ENTRY,seat.position+Vector3.UP*1.1)
		if not check(is_instance_valid(seat.actor) and seat.actor.is_visible_in_tree(),"arrival "+str(seat.name)): return
		var face=Desk.Speaker.eye(seat.actor)
		check(p.camera.is_position_in_frustum(face) and game.clear_line(p.camera.global_position,face,1),"entrance sightline "+str(seat.name))
		await capture("entry-"+str(seat.name))
	check(seats[0].actor.appearance!=seats[1].actor.appearance,"different visitors")
	await vista("open-hall",Life.LOBBY,Vector3(.42,1.58,9.79),Vector3(.84,1.59,3.17),130.)
	await inspect_bench(seats[0],WEST,"west")
	await inspect_bench(seats[1],EAST,"east")
	# At 17:00 someone in frame finishes looking up. No hard cut even
	# when the player remains close enough to read expressions.
	await face_bench(EAST,seats[1].position+Vector3.UP*.84)
	change_event("D1-04")
	await create_timer(.66).timeout
	check(not Desk.outpatient(c.public) and not seats[1].scheduled and seats[1].actor.is_visible_in_tree() and seats[1].leaving>.1,"hold visible guest at close")
	await capture("close-in-view")
	await turn_away()
	await empty_benches("closed")
	await turn_away()
	c.model.data=saved
	c.public=c.model.public_view()
	c.update_stage()
	c.civic_view.update(c)
	await create_timer(.55).timeout
	check(seats.all(func(seat): return seat.occupied and seat.actor.visible),"morning resumes out of view")
	change_event("D3-02")
	await create_timer(.56).timeout
	check(Desk.outpatient(c.public) and c.public.five_day.world.has("clinic"),"transfer during normal counter hours")
	await empty_benches("transfer")

func drill():
	if check(DisplayServer.get_name()!="headless" and Desk.outpatient(c.public),"rendered first morning"):
		await waiting_room()
	var report={"shots":shots,"contacts":contacts,"poses":takes,"checks":floor_test.checks,"failed":floor_test.failed}
	FileAccess.open(dir.path_join("clinic-waiting.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
	if floor_test.failed==0: print("CLINIC_WAITING_OK shots=",shots.size())
	else: print("CLINIC_WAITING_FAILED ",floor_test.failed)
