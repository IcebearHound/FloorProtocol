extends SceneTree
## Real rig and fallen walker on a small stage. With a renderer and
## FLOOR_PROTOCOL_QA_DIR, save both 960x448 optical compositions and the side.
const Actor=preload("res://scripts/campaign/five_day_actor.gd")
const Bot=preload("res://scripts/campaign/spiderbot_actor.gd")
const Loss=preload("res://scripts/campaign/five_day_robot_loss.gd")
const ZERO=1743.933333
const AT=Vector3(-43.786133,.1451291,-5.025329)
const STOOD=Vector3(-43.97583,.1271758,-4.13104)
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var checks=0
var failed=0
var loss=Loss.new()
var body=Actor.new()
var view=SubViewport.new()
var camera=Camera3D.new()
var bot=Bot.new()
var saved={"packed":false,"position":[AT.x,AT.y,AT.z],"yaw":1.6403522,"destroyed_at":ZERO,"signal_lost_at":ZERO+Loss.CUT_TIME}
var state={"phase":"wreck_wait","moving":false,"chasing":false}
var story={"event":"D4-04","done":{},"world":{"actors":{"lure_flank_0":state}}}
var scene={"total_time":ZERO,"five_day":story}
var rig
var actor
var skin: MeshInstance3D
var previous={}
var posed=0
var eyes: Vector3
var hand: Vector3
var max_slide=0.
var max_step=0.
var safe=INF
var gap=0.
var gaze=0.
var measure=false
var sweeping=true
var stage=Node3D.new()

class Street extends RefCounted:
	var root
	const Assets=preload("res://scripts/campaign/five_day_assets.gd")
	var actors={}

class Receiver extends RefCounted:
	var actor
	var camera
	var viewport
	var console
	var online=true
	func viewing(): return online
	func ensure_optics(): pass

class Broken extends Control:
	var dead=true
	var echo
	var status=Label.new()
	func _init(): add_child(status)

var world=Street.new()
var receiver=Receiver.new()

func check(ok: bool,message: String):
	checks+=1
	if not ok:
		failed+=1; printerr("FAIL ",message)

func _initialize(): call_deferred("run")

func setup():
	root.add_child(stage)
	stage.position=Vector3(3037.,0.,-2611.)
	stage.add_child(body); body.build("cast/psx/Character_03")
	body.position=STOOD; body.rotation.y=2.9325702
	actor=body.avatar; rig=actor.skeleton
	actor.set_process(false); actor.animation.process_mode=Node.PROCESS_MODE_DISABLED
	skin=actor.model.find_children("*","MeshInstance3D",true,false)[0]
	if DisplayServer.get_name()=="headless":
		# staff_avatar skips wardrobe detail with a dummy renderer.
		skin.mesh=load("res://assets/cast_detail/03.res")
	stage.add_child(bot); bot.build()
	root.add_child(view); view.size=Vector2i(960,448); view.world_3d=root.world_3d
	view.add_child(camera); camera.fov=85.; camera.near=.025; camera.far=140.; camera.cull_mask=5
	receiver.actor=bot; receiver.camera=camera; receiver.viewport=view
	receiver.console=Broken.new(); root.add_child(receiver.console)
	world.root=stage; world.actors.lure_flank_0=body
	loss.w=world; loss.c={"spiderbot":receiver,"public":scene}
	loss.heard=ZERO # No audio on this stage.
	rig.skeleton_updated.connect(capture)
	if DisplayServer.get_name()=="headless": return
	var pavement=MeshInstance3D.new(); pavement.mesh=PlaneMesh.new(); stage.add_child(pavement)
	pavement.position=Vector3(AT.x,.155,AT.z); pavement.scale=Vector3(4.,1.,4.)
	var stone=StandardMaterial3D.new(); stone.albedo_color=Color("505862"); pavement.material_override=stone
	var key=DirectionalLight3D.new(); stage.add_child(key)
	key.rotation_degrees=Vector3(-37,143,0); key.light_energy=.82
	var env=Environment.new(); camera.environment=env
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("24353d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("b9d3c9"); env.ambient_light_energy=.48

func photo(id: String):
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	await RenderingServer.frame_post_draw
	check(view.get_texture().get_image().save_webp(output.path_join("flank-"+id+".webp"),false,.98)==OK,"photo "+id)

# Sample the actual deformed garment, not the wrist pivot. Cast down
# through the trouser triangles with the palm's vertices as probes.
func contacts(m):
	var arrays=skin.mesh.surface_get_arrays(0)
	var verts=arrays[Mesh.ARRAY_VERTEX]; var index=arrays[Mesh.ARRAY_INDEX]
	var weights=arrays[Mesh.ARRAY_WEIGHTS]; var bones=arrays[Mesh.ARRAY_BONES]
	var stride=int(bones.size()/verts.size()); var poses=[]; var ids=[]
	for n in skin.skin.get_bind_count():
		var bone=skin.skin.get_bind_bone(n)
		if bone<0: bone=rig.find_bone(skin.skin.get_bind_name(n))
		ids.append(bone)
		poses.append(body.global_transform.affine_inverse()*m.world_pose(bone)*skin.skin.get_bind_pose(n))
	var chain=m.chains.right; var knee=body.to_local(m.world_pose(chain.shin).origin)
	var palm=[]; var pts=PackedVector3Array(); var leg=[]; var low=INF
	for i in verts.size():
		var p=Vector3.ZERO; var total=0.; var primary=-1; var weight=0.
		for j in stride:
			var slot=bones[i*stride+j]; var w=weights[i*stride+j]
			if w<=0.: continue
			if w>weight: primary=ids[slot]; weight=w
			p+=poses[slot]*verts[i]*w; total+=w
		p/=total; pts.append(p); low=minf(low,p.y)
		leg.append(primary in [chain.thigh,chain.shin])
		while primary>=0 and primary!=chain.hand: primary=rig.get_bone_parent(primary)
		if primary==chain.hand: palm.append(p)
	var distance=INF
	for i in range(0,index.size(),3):
		if not leg[index[i]]: continue
		var a=pts[index[i]]; var b=pts[index[i+1]]; var c=pts[index[i+2]]
		if a.distance_to(knee)>.19 or maxf(a.y,maxf(b.y,c.y))>knee.y+.14: continue
		for point in palm:
			var hit=Geometry3D.ray_intersects_triangle(point+Vector3.UP*.075,Vector3.DOWN,a,b,c)
			if hit!=null: distance=minf(distance,point.y-hit.y)
	gap=maxf(gap,absf(distance))
	check(absf(low-m.floor_y)<.003,"sole vs capsule support "+str(low))
	check(absf(distance)<.005,"palm on trouser knee "+str(distance))

func capture():
	var m=loss.inspector
	if not is_instance_valid(m) or not m.active: return
	posed+=1
	var face=m.world_pose(m.joints.head)
	eyes=face.origin+face.basis.orthonormalized()*Vector3(.123,.088,0)
	hand=m.world_pose(m.chains.left.hand).origin
	if measure:
		contacts(m)
		measure=false
		gaze=maxf(gaze,rad_to_deg(face.basis.x.angle_to(m.lens-eyes)))
	for arm in m.chains.values():
		if m.elapsed>=.28 and m.elapsed<=3.:
			var ankle=body.to_local(m.world_pose(arm.foot).origin)
			max_slide=maxf(max_slide,ankle.distance_to(m.rest[arm.foot].origin+Vector3.UP*m.floor_y))
		for joint in [arm.arm,arm.forearm,arm.hand,arm.thigh,arm.shin,m.joints.head]:
			var at=m.world_pose(joint)
			var q=at.basis.orthonormalized().get_rotation_quaternion()
			if sweeping and previous.has(joint): max_step=maxf(max_step,rad_to_deg(q.angle_to(previous[joint])))
			previous[joint]=q
			safe=minf(safe,at.origin.distance_to(camera.global_position))

func beat(age: float,detail=false):
	var root_pose=body.global_transform
	scene.total_time=ZERO+age
	var record=scene.duplicate(true)
	var anim="motion/attack" if age<.8 else "motion/idle"
	if actor.animation.current_animation!=anim: actor.animation.play(anim)
	actor.animation.seek(age*.65/.8 if age<.8 else fposmod(age-.8,2.8),true)
	measure=detail
	var serial=posed
	loss.wreck_tick(.016,saved)
	rig.advance(.016)
	await process_frame
	check(loss.heard==ZERO and scene==record and root_pose==body.global_transform and actor.animation.current_animation==anim,"authority/clip untouched "+str(age))
	check(posed>serial and not measure,"real skeleton update "+str(age))

func framed():
	var center=camera.unproject_position(eyes)
	check(Rect2(70,40,820,320).has_point(center) and not camera.is_position_behind(eyes),"eyes inside sensor "+str(center))
	return Vector2i(center)

func run():
	setup()
	var settled: Transform3D
	var look: Vector3
	var reach: Vector3
	for i in 95:
		await beat(float(i)*.04,i in [40,55])
		match i:
			20: await photo("hit")
			25: settled=camera.global_transform
			40:
				look=eyes; reach=hand
				print("LENS full ",framed()," eyes ",body.to_local(eyes))
				check(body.to_local(look).y<1. and loss.inspector.shadow.visible,"bent, planted and peering down")
				await photo("recognition")
			55:
				check(hand.distance_to(reach)>.05 and eyes.distance_to(look)>.018,"hand follows the delayed head tilt")
				await photo("cant")
				if DisplayServer.get_name()!="headless" and not output.is_empty():
					camera.global_position=body.to_global(Vector3(1.88,.68,.55))
					camera.look_at(body.to_global(Vector3(0,.55,.27)))
					await photo("profile")
			74: check(settled.is_equal_approx(camera.global_transform),"no camera tracking after impact")
	check(max_step<30.,"continuous joints at 25 Hz: "+str(max_step))
	sweeping=false
	loss.reduced=true
	await beat(.7)
	var reduced=camera.global_transform
	check(is_equal_approx(camera.rotation.z,.28),"static roll")
	await beat(1.6)
	print("LENS reduced ",framed())
	check(eyes.distance_to(look)<.002,"same performance on both optics")
	await photo("reduced")
	var fit=actor.scale
	actor.scale=fit*1.00018
	# Sample while the modifier is applied. The rig has already returned
	# to its unmodified clip by the next process_frame.
	await beat(1.6,true)
	print("LENS fitted gaze=",gaze," eye displacement=",eyes.distance_to(look))
	check(gaze<5. and eyes.distance_to(look)<.002,"fractional avatar scale retains gaze and fitted head")
	actor.scale=fit
	await beat(2.2)
	check(reduced.is_equal_approx(camera.global_transform),"static reduced lens")
	receiver.online=false
	await beat(1.6)
	check(is_instance_valid(loss.transmission) and loss.shared_picture.texture==view.get_texture() and view.render_target_update_mode==SubViewport.UPDATE_ALWAYS and eyes.distance_to(look)<.002,"same live pose for a teammate without the phone")
	state.phase="lure_chase"
	loss.wreck_tick(.016,saved)
	await process_frame
	check(not is_instance_valid(loss.inspector) and not actor.has_node("SoleWeight"),"interrupt cleanly for a nearby human")
	state.phase="wreck_wait"; receiver.online=true; loss.reduced=false
	await beat(1.6)
	check(eyes.distance_to(look)<.002,"a late join goes straight to elapsed time")
	for radius in [.75,1.35]:
		body.global_position=bot.global_position-body.global_basis.z*radius-Vector3.UP*.018
		for reduced_mode in [false,true]:
			loss.reduced=reduced_mode
			await beat(1.6,not reduced_mode)
			framed()
			await beat(2.2)
			framed()
	state.moving=true
	loss.wreck_tick(.016,saved)
	check(not loss.inspector.active and not loss.inspector.shadow.visible,"no anchors on a walking clip")
	state.moving=false
	loss.restore()
	await process_frame
	check(not is_instance_valid(loss.inspector) and actor.skeleton==rig and not actor.has_node("SoleWeight"),"restore leaves only source rig")
	loss.heard=ZERO
	scene.total_time=ZERO+5.
	loss.wreck_tick(.016,saved)
	check(not is_instance_valid(loss.inspector) and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"never replay a cut signal")
	print("FLANK metres slide=",max_slide," palm=",gap," joint_lens=",safe," degrees gaze=",gaze," step=",max_step)
	check(max_slide<.002 and safe>.23 and gaze<5.,"support, optical clearance and sightline")
	loss.restore()
	stage.free(); receiver.console.free(); view.free()
	print("UNDER_WATCH ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
