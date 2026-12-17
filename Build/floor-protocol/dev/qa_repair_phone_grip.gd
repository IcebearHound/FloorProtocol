extends SceneTree
class LayoutFixture:
	static func home_point(_c,key,_house="HouseA"):
		return Vector3(3000,1.52,-1.40) if key=="Peephole" else Vector3(3000,0,0)
class DirectorFixture extends Node:
	const Layout=LayoutFixture
	const ORIGIN=Vector3(3000,0,0)
	var public={"five_day":{"event":"D1-01","done":{"ask":true},"codes":{"repair":"6283"},"world":{"actors":{"repair":{"phase":"waiting"}}}}}
	func door_pivot(_key): return null
class WorldFixture extends RefCounted:
	var c
	var actors={}
class ActorFixture extends Node3D:
	var avatar
var failures=[]
var world=WorldFixture.new()
var visitor=preload("res://scripts/campaign/five_day_visitors.gd").new()
var avatar
var camera: Camera3D
var sources=[]
var worst_intersections=0
var supported=0
var worst_error=0.0
var sampled=0
var baseline=false
func output(name: String) -> String:
	var directory=OS.get_environment("REPAIR_GRIP_OUTPUT")
	return "res://qa/"+name if directory.is_empty() else directory.path_join(name)
func _initialize(): call_deferred("run")
func overlaps_triangle(a: Vector3,b: Vector3,c: Vector3,box: AABB) -> bool:
	var center=box.get_center(); var half=box.size*.5
	a-=center; b-=center; c-=center
	var edges=[b-a,c-b,a-c]
	var axes=[Vector3.RIGHT,Vector3.UP,Vector3.BACK,(b-a).cross(c-a)]
	for edge in edges:
		for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]: axes.append(edge.cross(axis))
	for axis in axes:
		if axis.length_squared()<.000000001: continue
		var extent=half.dot(axis.abs()); var x=axis.dot(a); var y=axis.dot(b); var z=axis.dot(c)
		if minf(x,minf(y,z))>extent or maxf(x,maxf(y,z))< -extent: return false
	return true
func arm_intersections() -> int:
	var rig=avatar.skeleton; var inverse=visitor.repair_phone.global_transform.affine_inverse(); var hits=0
	var box=visitor.repair_grip.handset_bounds
	var top=false; var foot=false
	# Include even the rear bump. Blend in mesh space as the renderer does:
	# UNORM16 weights can total 0.99994, a 180 mm error if the 3 km world
	# translation is applied per bone before summing the weighted positions.
	for source in sources:
		if not source.skin or source.get_node_or_null(source.skeleton)!=rig: continue
		var binds=[]; var arm=[]; var into_phone=inverse*source.global_transform
		for slot in source.skin.get_bind_count():
			var bone=source.skin.get_bind_bone(slot)
			if bone<0: bone=rig.find_bone(source.skin.get_bind_name(slot))
			binds.append(rig.get_bone_global_pose(bone)*source.skin.get_bind_pose(slot))
			var ancestor=bone
			while ancestor>=0 and ancestor!=visitor.repair_grip.chains.right.arm: ancestor=rig.get_bone_parent(ancestor)
			arm.append(ancestor>=0)
		for surface in source.mesh.get_surface_count():
			var arrays=source.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]; var indices=arrays[Mesh.ARRAY_INDEX]
			if bones==null or weights==null or indices==null: continue
			var posed=[]; var selected=[]; var stride=int(bones.size()/vertices.size())
			for v in vertices.size():
				var point=Vector3.ZERO; var amount=0.0
				for j in stride:
					var slot=int(bones[v*stride+j]); var weight=float(weights[v*stride+j])
					point+=(binds[slot]*vertices[v])*weight
					if arm[slot]: amount+=weight
				var contact=into_phone*point
				posed.append(contact); selected.append(amount>.5)
				if amount>.5 and absf(contact.x)<box.size.x*.5 and absf(contact.y)<box.size.y*.5 and absf(contact.z-box.position.z)<.008:
					if contact.y>.028: top=true
					if contact.y<-.026: foot=true
			for triangle in int(indices.size()/3):
				var a=indices[triangle*3]; var b=indices[triangle*3+1]; var c=indices[triangle*3+2]
				if selected[a] and selected[b] and selected[c] and overlaps_triangle(posed[a],posed[b],posed[c],box): hits+=1
	if top and foot: supported+=1
	return hits
func sample():
	if baseline:
		var hand=visitor.repair_grip.world_pose(visitor.repair_grip.chains.right.hand).origin+Vector3.UP*.055
		var outward=(camera.global_position-hand).normalized()
		visitor.repair_phone.global_transform=Transform3D(Basis.looking_at(-outward,Vector3.UP),hand+outward*.025)
	elif not visitor.repair_grip.presenting or visitor.repair_grip.snapshot.is_empty(): return
	sampled+=1
	if not baseline: worst_error=maxf(worst_error,float(visitor.repair_grip.snapshot.hand_error))
	var hits=arm_intersections()
	if not baseline and hits>0: print("ARM_HIT sample=",sampled," yaw=",avatar.get_parent().rotation.y," triangles=",hits)
	worst_intersections=maxi(worst_intersections,hits)
func run():
	baseline=OS.get_environment("REPAIR_GRIP_BASELINE")=="1"
	root.unfocusable=true
	var scene=Node3D.new(); root.add_child(scene); scene.position=DirectorFixture.ORIGIN
	var director=DirectorFixture.new(); scene.add_child(director); world.c=director; visitor.w=world; visitor.c=director; visitor.peek.setup(visitor)
	var actor=ActorFixture.new(); scene.add_child(actor); actor.rotation.y=PI
	avatar=preload("res://scripts/staff_avatar.gd").new(); actor.add_child(avatar); avatar.build(false,3,"cast/psx/Character_07"); actor.avatar=avatar; world.actors.repair=actor
	avatar.Motion.collect_meshes(avatar.model,sources)
	camera=Camera3D.new(); scene.add_child(camera); camera.global_position=LayoutFixture.home_point(director,"Peephole"); camera.look_at(DirectorFixture.ORIGIN+Vector3(0,1.35,0)); camera.fov=75; camera.near=.04; camera.current=true
	var environment=WorldEnvironment.new(); var settings=Environment.new(); settings.background_mode=Environment.BG_COLOR; settings.background_color=Color("25333a"); settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; settings.ambient_light_color=Color.WHITE; settings.ambient_light_energy=.7; environment.environment=settings; scene.add_child(environment)
	var light=DirectionalLight3D.new(); scene.add_child(light); light.rotation_degrees=Vector3(-35,-35,0)
	visitor.repair_display(); avatar.skeleton.skeleton_updated.connect(sample)
	print("HAND_BOUNDS ",visitor.repair_grip.handset_bounds," FINGERS ",visitor.repair_grip.palms.right.fingers)
	for bone in avatar.skeleton.get_bone_count():
		if "righthand" in avatar.skeleton.get_bone_name(bone).to_lower(): print("DIGIT ",bone," ",avatar.skeleton.get_bone_name(bone)," rest=",avatar.skeleton.get_bone_rest(bone))
	for i in 90:
		visitor.repair_display()
		if baseline: visitor.repair_grip.presenting=false
		await process_frame
	print("GRIP_SAMPLES ",sampled," intersections=",worst_intersections," wrist_error=",worst_error," phone=",visitor.repair_phone.global_transform)
	if not baseline and worst_intersections>0: failures.append("original skinned arm intersects handset")
	if visitor.repair_phone.global_position.distance_to(actor.global_position)>2: failures.append("handset is detached from actual world-space actor")
	if not camera.is_position_in_frustum(visitor.repair_label.global_position): failures.append("work order is outside viewing frustum")
	if baseline and worst_intersections==0: failures.append("baseline fails to reproduce screenshot clipping")
	if worst_error>.015: failures.append("wrist target exceeds natural arm reach")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp(output("repair-phone-grip-baseline.webp" if baseline else "repair-phone-grip.webp"))
	if not baseline:
		for yaw in [-.55,.55,PI]:
			actor.rotation.y=yaw
			for i in 12: visitor.repair_display(); await process_frame
		if worst_intersections>0: failures.append("turned actor clips handset")
		if sampled<125 or supported!=sampled: failures.append("handset loses two-point support: %d / %d"%[supported,sampled])
		if not is_equal_approx(snappedf(visitor.repair_grip.handset_bounds.size.y,.001),.148): failures.append("not the work-order handset")
	director.public.five_day.done.admit=true; visitor.repair_display(); await process_frame
	if visitor.repair_phone.visible or visitor.repair_grip.presenting or avatar.locomotion=="offer": failures.append("admission does not release phone pose")
	print("REPAIR_PHONE_GRIP ",failures)
	FileAccess.open(output("repair-phone-grip-baseline.json" if baseline else "repair-phone-grip.json"),FileAccess.WRITE).store_string(JSON.stringify({"baseline":baseline,"samples":sampled,"two_point_support":supported,"arm_triangle_intersections":worst_intersections,"max_wrist_error":worst_error,"failures":failures,"scope":"Production visitor display, original Character_07 skin triangles against full handset bounds including camera, offer transition and actor turns; isolated fixture, no full story certification."},"  "))
	visitor.w=null; visitor.c=null; world.c=null; world.actors.clear(); scene.queue_free(); await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
