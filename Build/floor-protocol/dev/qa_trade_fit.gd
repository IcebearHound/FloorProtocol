extends SceneTree
## Compare the actual skinned overshirt, pins and ward watch at ordinary
## conversation distance, in profile and mid-step. No importer needed.
const Staff=preload("res://scripts/staff_avatar.gd")
const Kit=preload("res://scripts/campaign/visiting_clothes.gd")
var camera: Camera3D
var failures=0
var graphics=DisplayServer.get_name()!="headless"

func _initialize(): run.call_deferred()

func expect(pass_: bool,label: String):
	print("PASS " if pass_ else "FAIL ",label)
	if not pass_: failures+=1

func camera_rig():
	camera=Camera3D.new()
	root.add_child(camera)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("2e3434")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d8e5fc"); env.ambient_light_energy=.59
	camera.environment=env; camera.fov=37.
	for i in 2:
		var lamp=DirectionalLight3D.new()
		lamp.rotation_degrees=[Vector3(-29,38,0),Vector3(-14,-134,0)][i]
		lamp.light_color=[Color("ffe1bc"),Color("cbe3ff")][i]
		lamp.light_energy=[1.01,1.47][i]
		lamp.shadow_enabled=true
		root.add_child(lamp)

func photo(label: String,from: Vector3,look: Vector3):
	if not graphics: return
	camera.position=from
	camera.look_at(look)
	for i in 5: await RenderingServer.frame_post_draw
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dir!="":
		expect(root.get_texture().get_image().save_webp(dir.path_join(label+".webp"),false,.95)==OK,label)

func verify(body: MeshInstance3D,kit: MeshInstance3D,role: String):
	expect(kit.skin==body.skin and kit.get_node(kit.skeleton)==body.get_node(body.skeleton),role+" shares body binds")
	var mesh=kit.mesh
	expect(mesh.get_surface_count()==1 and mesh.surface_get_name(0)=="trade_"+role and mesh.surface_get_array_index_len(0)<40000,role+" stays one draw")
	var arrays=mesh.surface_get_arrays(0)
	var w=arrays[Mesh.ARRAY_WEIGHTS]; var ids=arrays[Mesh.ARRAY_BONES]
	var complete=true
	for i in range(0,w.size(),4):
		if absf(w[i]+w[i+1]+w[i+2]+w[i+3]-1.)>.001: complete=false; break
		for k in 4:
			if ids[i+k]>=body.skin.get_bind_count(): complete=false
	expect(complete,role+" normalised influences")
	if role in ["gardenia","returning"]:
		var rig=kit.get_node(kit.skeleton)
		var b=kit.skin.get_bind_bone(0)
		if b<0: b=rig.find_bone(kit.skin.get_bind_name(0))
		var rest=rig.global_transform*rig.get_bone_global_rest(b)*kit.skin.get_bind_pose(0)
		var count=0
		for coord in rest*arrays[Mesh.ARRAY_VERTEX]:
			if coord.z>.14 and coord.y>1.36 and coord.y<1.44 and absf(coord.x)<.092:
				count+=1 if coord.x>0. else -1
		expect(count>110 if role=="returning" else count< -110,"brooch is on the intended side: "+role)

func resident(skin: String):
	var actor=Staff.new()
	root.add_child(actor)
	actor.set_meta("visitor_tell",true)
	actor.build(false,3,skin)
	if not graphics: actor.install_detail(true)
	actor.set_process(false)
	return actor

func joint(actor,part: String) -> Transform3D:
	var rig: Skeleton3D=actor.skeleton
	return Staff.Motion.local_transform(rig,actor)*rig.get_bone_global_pose(rig.find_bone("mixamorig_"+part))

# Left to right: same skin and idle frame, original / fourth day / fifth day.
func compare(actor):
	var original=resident(actor.appearance)
	var porch=resident(actor.appearance)
	original.position.x=-.8
	actor.position.x=.8
	Kit.silhouette(porch,Kit.PORCH)
	for model in [original,porch,actor]:
		model.animation.play("motion/idle",0.)
		model.animation.seek(.17,true)
		model.animation.pause()
	var part="Head" if actor.appearance==Kit.RESIDENTS[0] else "LeftHand"
	var reference=joint(original,part)
	var first=joint(porch,part).origin-reference.origin
	var last=joint(actor,part)
	var shift=last.origin-reference.origin
	expect(first.length()>.035 and first.length()<shift.length(),part+" develops across visits")
	if part=="Head":
		expect(shift.x>.035 and shift.y>.055 and last.basis.is_equal_approx(reference.basis),"neck slips sideways without turning the face")
	else:
		expect(shift.y<-.065 and last.basis.y.length()>reference.basis.y.length()*1.2,"one low wrist and long palm")
	for fixed in ["RightHand","LeftFoot","RightFoot"]:
		expect(joint(original,fixed).is_equal_approx(joint(actor,fixed)),part+" preserves "+fixed)
	var hooks=actor.skeleton.skeleton_updated.get_connections().size()
	Kit.imitation(actor)
	expect(last.is_equal_approx(joint(actor,part)) and reference.is_equal_approx(joint(original,part)),part+" refit neither stacks nor changes the original")
	expect(hooks>0 and actor.skeleton.skeleton_updated.get_connections().size()==hooks,"only one gaze binding after refit")
	await photo("copies-"+part,Vector3(0,1.32,2.65),Vector3(0,1.14,0))
	if graphics:
		var sign_x=1. if part=="Head" else -1.
		expect(original.detailed_face.get_instance_shader_parameter(&"crooked_smile")==0.,"same skin without the stare")
		expect(is_equal_approx(porch.detailed_face.get_instance_shader_parameter(&"crooked_smile"),sign_x*Kit.PORCH),"porch smile is weaker")
		await closeups(actor,part,sign_x)
	original.free()
	porch.free()

func closeups(actor,part: String,sign_x: float):
	var face=actor.detailed_face
	expect(face.get_instance_shader_parameter(&"crooked_smile")==sign_x,"opposite high corners")
	# Try to break the stare with an ordinary blink and a random glance.
	# The same paused nod must still look into both successive lenses.
	actor.animation.play("motion/windup",0.)
	actor.animation.seek(.38,true)
	actor.animation.pause()
	face.set_instance_shader_parameter(&"blink",1.)
	face.set_instance_shader_parameter(&"glance",Vector2(.65,-.3))
	var socket=actor.global_transform*joint(actor,"Head")*face.mesh.get_meta(&"lip_socket")
	var aim=socket*Vector3(0,.034,-.012)
	for side in [-1.,1.]:
		var eye=aim+socket.basis*Vector3(.17*side,.036,.54)
		await photo("stare-"+part+("-left" if side<0. else "-right"),eye,aim)
	var right=face.global_basis*face.get_instance_shader_parameter(&"stare_right")
	var up=face.global_basis*face.get_instance_shader_parameter(&"stare_up")
	expect(right.normalized().dot(socket.basis.x.normalized())>.999 and up.normalized().dot(socket.basis.y.normalized())>.999,"stare follows tilted skull")

func run():
	if graphics: camera_rig()
	for row in [["07",[Kit.VEST]],["29_Female",[Kit.FIRST,Kit.RETURN]],["24_Female_Doctor",[Kit.FOB]],["23_Female_Doctor",[Kit.LISTENER]]]:
		var actor=resident("cast/psx/Character_"+row[0])
		var face=actor.detailed_face
		var first=face.mesh
		expect(not face.has_node("Trade"),"no clue on a regular "+row[0])
		for path in row[1]:
			var role=path.get_file().get_basename()
			actor.animation.play("motion/idle"); actor.animation.seek(.17,true); actor.animation.pause()
			Kit.dress(actor,path)
			var worn=face.get_node_or_null("Trade")
			if not worn: expect(false,role+" worn"); continue
			verify(face,worn,role)
			Kit.dress(actor,path)
			Kit.dress(actor,Kit.FIRST if path==Kit.VEST else Kit.VEST)
			expect(face.mesh==first and face.get_node("Trade")==worn and worn.mesh.resource_path==path,role+" repeat or wrong fit leaves original intact")
			await photo(role,Vector3(0,1.6,1.51),Vector3(0,1.39,.04))
			await photo(role+"-detail",Vector3(.05,1.46,.758),Vector3(0,1.334,.08))
			actor.animation.play("motion/walk"); actor.animation.seek(.23,true); actor.animation.pause()
			await photo(role+"-step",Vector3(1.51,1.5,.91),Vector3(0,1.195,0))
		Kit.imitation(actor)
		if row[0]=="24_Female_Doctor":
			expect(face.get_node("Trade").mesh.resource_path==Kit.FOB,"a real nurse keeps the watch, not two bells")
		else:
			expect(face.get_node("Trade").mesh.resource_path==row[1].back(),"recognisable when copied: "+row[0])
		if actor.appearance in [Kit.RESIDENTS[0],Kit.RESIDENTS[1]]: await compare(actor)
		actor.free()
	print("TRADE_RESULT failures=",failures)
	quit(1 if failures else 0)
