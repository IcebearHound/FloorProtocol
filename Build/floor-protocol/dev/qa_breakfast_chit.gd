extends SceneTree
## The 1.8 m SAFE-07 leaf, receiver, flap and actual chapter rhythm only.
## Set FLOOR_PROTOCOL_QA_DIR in a graphical run for four inspection views.
const Slot=preload("res://scripts/campaign/safe07_slot.gd")
const Chit=preload("res://scripts/campaign/breakfast_chit.gd")
const Fit=preload("res://scripts/campaign/safe07_fittings.gd")
const Knock=Slot.Knock
const LEFT="safe_room_left"
const EYE=Vector3(.075,.333,1.096)
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var checks=0
var failures=0
var f=Fit.new()
var pivot=Node3D.new()
var slot=Slot.new()
var fixed=TriangleMesh.new()
var shutter=TriangleMesh.new()
var camera: Camera3D
var samples={}
var sounds=[]
var row={"taps":[.15,.45,.97],"opened":-1.,"slip":false}
var data={"code":827,"stage":"morning","total_time":0.,"evidence":{"morning_knock":{}},"safe07":{"knocks":{LEFT:row},"live":{"1":{"bed":0}}}}

func _initialize(): run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func spatial(key: String,_at: Vector3,_db: float): sounds.append(key)
func fact(key: String,_title: String,body: String): data.evidence[key]=body

func setup(c):
	root.add_child(f)
	f.add_child(pivot)
	pivot.position=Vector3(-8.9,0,-2.)
	var leaf=f.slab(pivot,Vector3(.9,1.225,0),Vector3(1.8,2.45,.085),"426562")
	var inside=f.group(leaf,Vector3(0,0,-.046),PI)
	inside.add_child(slot); slot.build(c,f,LEFT)
	var receiver=slot.get_node("Receiver")
	var faces=receiver.mesh.get_faces()
	faces.append_array((slot.global_transform.affine_inverse()*leaf.global_transform)*leaf.mesh.get_faces())
	fixed.create_from_faces(faces)
	shutter.create_from_faces(slot.flap.get_node("Shutter").mesh.get_faces())
	if DisplayServer.get_name()=="headless": output=""
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	f.slab(pivot,Vector3(.9,-.025,-2.05),Vector3(4.,.05,4.2),"362f24")
	var key=DirectionalLight3D.new()
	slot.add_child(key)
	key.rotation_degrees=Vector3(-35,-24,0); key.light_energy=.52
	camera=Camera3D.new(); slot.add_child(camera); camera.make_current()
	camera.environment=Environment.new()
	camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color=Color("afc6be")
	camera.environment.ambient_light_energy=.2

func snap(key: String,at: Vector3,target: Vector3,fov: float):
	if output.is_empty(): return
	camera.position=at; camera.look_at(slot.to_global(target)); camera.fov=fov
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join("chit-"+key+".webp"),true,.97)==OK,key)

func inspect_paper(c):
	var paper=slot.paper
	var mesh=paper.mesh
	var other=Slot.new(); f.add_child(other); other.build(c,f,"safe_room_right")
	check(other.paper.mesh==mesh and not other.paper.visible,"shared die, independent doors")
	var next=Chit.install(f,f.castings,"210")
	check(next.mesh.surface_get_name(Chit.INK_PASS)=="S-210" and mesh.surface_get_name(Chit.INK_PASS)=="S-827","counterfoil serial from this run")
	check(next.mesh.surface_get_arrays(Chit.INK_PASS)[Mesh.ARRAY_VERTEX]!=mesh.surface_get_arrays(Chit.INK_PASS)[Mesh.ARRAY_VERTEX],"number changes real typeset vertices")
	next.free(); other.free()
	check(not paper.visible and not slot.find_child("*Collision*",true,false),"hidden before knock, no extra target")
	var tri=mesh.get_faces().size()/3
	print("CHIT surfaces=",mesh.get_surface_count()," triangles=",tri," bounds=",mesh.get_aabb())
	check(mesh.get_surface_count()==3 and tri<3200 and mesh.surface_get_material(0).albedo_texture==Chit.STOCK,"one indexed ticket with physical stock")
	var solid=TriangleMesh.new()
	solid.create_from_faces(mesh.get_faces())
	var holes=0
	for i in 11:
		var p=Vector3(-.037+.022*i,-.201,0)
		if solid.intersect_segment(p+Vector3.BACK*.04,p-Vector3.BACK*.04).is_empty(): holes+=1
	check(holes==11,"open ovals between the feed bridges")
	var a=Vector3(.127,-.045,.04); var b=Vector3(.127,-.045,-.04)
	var face=solid.intersect_segment(a,b); var back=solid.intersect_segment(b,a)
	check(not face.is_empty() and not back.is_empty() and absf(face.position.distance_to(back.position)-.0011)<.00003,"closed 1.1 mm section")

func visible_point(p: Vector3,eye: Vector3) -> bool:
	var inv=slot.flap.transform.affine_inverse()
	return fixed.intersect_segment(eye,p).is_empty() and shutter.intersect_segment(inv*eye,inv*p).is_empty()

func run():
	var c={"public":data,"game":{"sound":self}}
	setup(c)
	inspect_paper(c)
	var extra=Knock.last(row.taps)
	slot.sync(c)
	check(slot.feet.visible and absf(slot.feet.global_position.y-.005)<.0001 and slot.feet.global_position.z< -2.04,"shadow on the room floor only")
	var frozen=slot.feet.material_override.get_shader_parameter("weight")
	slot.sync(c)
	check(frozen==slot.feet.material_override.get_shader_parameter("weight") and sounds.is_empty(),"no sound or movement while paused")
	for clip in ["room_knock","room_answer","room_extra","paper_throat"]:
		var voice=samples[clip]
		check(voice is AudioStreamWAV and not voice.stereo and voice.loop_mode==AudioStreamWAV.LOOP_DISABLED and voice.get_length()<.8,"short mono sample "+clip)
	await snap("threshold",Vector3(.19,.28,2.10),Vector3(0,-1.02,.12),58.)
	for tap in row.taps+[Knock.reply(row.taps),Knock.reply(row.taps)+.30,extra-Knock.EXTRA]:
		data.total_time=tap+.001
		slot.sync(c)
	check(slot.feet.visible and absf(slot.feet.material_override.get_shader_parameter("weight")-frozen)>.25,"weight moves with the repeated knock")
	await snap("answer",Vector3(.19,.28,2.10),Vector3(0,-1.02,.12),58.)
	check(not slot.paper.visible and slot.lit==[3,3],"matched answer gives no paper")
	var depths=[]
	var hall=0; var early=0; var detached=0
	var paper=slot.paper
	var ratios=true
	for i in 37:
		data.total_time=extra+i*.01
		Knock.deliver(self,row)
		slot.sync(c)
		var held=paper.transform
		slot.sync(c)
		ratios=ratios and held==paper.transform and paper.scale.is_equal_approx(Vector3.ONE)
		var issuing=0
		for j in range(1,57):
			var p=paper.transform*Chit.stock(Vector2(.12,j*.004),Chit.THICK*.5)
			if visible_point(p,EYE): issuing+=1
			if visible_point(p,Vector3(0,.33,-1.2)): hall+=1
			if p.y>-.018 and visible_point(p,EYE): early+=1
		depths.append(issuing)
		for x in [-.225,0.,.225]:
			if visible_point(paper.transform*Chit.stock(Vector2(x,0),0),EYE): detached+=1
		if i==0: check(paper.is_visible_in_tree() and slot.lit==[3,4],"unmatched knock starts feed")
		if i==17: await snap("feed",Vector3(.03,.16,.84),Vector3(0,-.10,.05),35.)
	print("CHIT visible 4 mm bands ",depths," hall ",hall," early ",early," detached ",detached)
	check(hall==0 and early==0 and detached==0,"no hall leak, no upper flash, header held behind flap")
	var increasing=true
	for i in range(1,depths.size()):
		if depths[i]<depths[i-1]: increasing=false
	check(increasing and depths[0]==0 and depths[18] in range(21,30) and depths.back()>=52,"progressive lower edge over 360 ms")
	check(ratios and absf(paper.get_aabb().size.x-.456)<.0001,"no shrinking or restart on paused frame")
	check(data.evidence.morning_echo.contains("S-827") and data.evidence.morning_echo.contains("13"),"original fact owns the same number")
	check(sounds.count("room_knock")==3 and sounds.count("room_answer")==3 and sounds.count("room_extra")==1,"single real reply sequence")
	check(not slot.feet.visible and sounds.count("paper_throat")==1,"the visitor leaves as the roller catches")
	await snap("door",EYE,Vector3(.075,-.157,-.054),79.)
	await snap("read",Vector3(.03,.16,.84),Vector3(0,-.10,.05),35.)
	await snap("tear",Vector3(.39,.006,.547),Vector3(.04,-.172,.077),38.)
	var pose=paper.transform
	data.total_time=extra+2.; slot.sync(c)
	var resumed=Slot.new(); f.add_child(resumed)
	resumed.build(c,f,LEFT); resumed.sync(c)
	check(pose==paper.transform and resumed.paper.visible and resumed.paper.transform==pose,"late join sees the same settled sheet")
	check(sounds.size()==8 and not resumed.feet.visible,"returning after collection does not replay the print or the knocks")
	var world=paper.global_transform
	pivot.rotation.y=PI*.5
	check(paper.global_transform!=world and paper.transform==pose and pivot.is_ancestor_of(paper),"inside face travels with hinge")
	f.free()
	print("BREAKFAST_CHIT ",checks," checks ",failures," failures")
	quit(1 if failures else 0)
