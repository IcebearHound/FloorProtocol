extends SceneTree
## Standalone print, before/after state and local illumination. For the
## authorized evidence timer and the full shop use dev/qa_till_ribbon.gd.
const Ribbon=preload("res://scripts/campaign/till_ribbon.gd")
const Parts=preload("res://scripts/campaign/route_objects.gd")
const SHIFT=Vector3(8.,0.,11.)
const LIGHT=Vector3(3.52,4.12,-77.86)
const QA="FLOOR_PROTOCOL_QA_DIR"
var checks=0
var failures=0
var c={}
var w={}
var shop_sequence=Ribbon.Sequence.new()
var story={"event":"D1-05","done":{}}
var customer={"shop_line":0}
var till=Ribbon.new()
var fittings: MeshInstance3D
var eye: Camera3D
var overlay=Control.new()
var world=Node3D.new()
var inspecting=false

class Buyer extends Node3D:
	var camera: Camera3D

func looking(_p,target):
	return inspecting and target==c.targets.five_shop_register

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func _initialize():
	run.call_deferred()

func setup():
	root.add_child(world)
	world.set_meta("layout_revision",Ribbon.Space.REVISION)
	world.set_meta("v8_offsets",{"B05":SHIFT})
	root.add_child(overlay); overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var prompt=Control.new(); overlay.add_child(prompt)
	var buyer=Buyer.new(); world.add_child(buyer)
	buyer.position=Vector3(5.92,.66,-77.47)+SHIFT
	eye=Camera3D.new(); buyer.add_child(eye); buyer.camera=eye; eye.position.y=1.57
	eye.current=true; eye.fov=35.
	var target=Node3D.new(); world.add_child(target); target.position=Ribbon.EYE+SHIFT
	c={"map":world,"ORIGIN":Vector3.ZERO,"prompt":prompt,"public":{"total_time":8.},"active":true,"paused":false,"failure":false,"panel":{"visible":false},"actions":{"talking":[]},"targets":{"five_shop_register":target},"game":{"local_player":buyer,"ui_block":false}}
	w.interaction=self
	shop_sequence.setup(self)
	till.install(c,world)
	var b=Parts.new()
	b.locate(Ribbon.COUNTER,PI/2)
	var pose=b.pose
	Ribbon.fit_press(b)
	check(b.pose==pose,"press left the till transform changed")
	fittings=b.mount(world,"Printer")
	fittings.position=SHIFT
	b.task_light(world,LIGHT+SHIFT,4.45,4.8,false)
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("235750"); mat.roughness=.60
	var table=MeshInstance3D.new(); world.add_child(table)
	table.mesh=BoxMesh.new(); table.mesh.size=Vector3(1.12,.045,3.)
	table.material_override=mat; table.position=Vector3(4.295,1.888-.0225,-77.972)+SHIFT
	var env=Environment.new(); eye.environment=env
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a0b3c7"); env.ambient_light_energy=.12
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("34312d")
	eye.look_at(till.global_position)

func inspect():
	check(till.position.distance_to(c.targets.five_shop_register.position)<.135,"till sight anchor changed")
	check(till.stand.get_active_material(0).albedo_texture==till.display.texture,"loupe differs from till")
	var mat=till.stand.get_active_material(0)
	check(mat.emission_texture==till.display.texture and mat.emission_operator==BaseMaterial3D.EMISSION_OP_MULTIPLY and mat.emission_energy_multiplier<.4,"unmasked return")
	check(fittings.mesh.get_surface_count()<=3 and fittings.get_child_count()==0,"hardware not batched")
	check(till.find_children("*","CollisionObject3D",true,false).is_empty(),"optical slip must not intercept the till")
	var body=till.global_transform.affine_inverse()*fittings.global_transform
	var bounds=body*fittings.get_aabb()
	check(absf(bounds.position.y+.196)<.0002 and bounds.size.x<.23 and bounds.size.z<.26,"machine contact or footprint")
	# In millimetres so the cutter and platen clearances exceed collision epsilon.
	var shell=TriangleMesh.new()
	# Read the original vertex stream: Mesh.get_faces() welds vertices
	# on its own 0.1 mm grid before the local transform is applied.
	var faces_mm=PackedVector3Array()
	for surface in fittings.mesh.get_surface_count():
		var data=fittings.mesh.surface_get_arrays(surface)
		var verts=body*data[Mesh.ARRAY_VERTEX]
		for ix in data[Mesh.ARRAY_INDEX]: faces_mm.append(verts[ix]*1000.)
	shell.create_from_faces(faces_mm)
	var printed=till.stand.mesh.surface_get_arrays(0)
	var pos=printed[Mesh.ARRAY_VERTEX]
	var normals=printed[Mesh.ARRAY_NORMAL]
	var uv=printed[Mesh.ARRAY_TEX_UV]
	var indices=printed[Mesh.ARRAY_INDEX]
	var lamp=till.to_local(LIGHT+SHIFT)
	var old_lit=0
	var lit=0
	var arc=0.
	var last=Vector3.ZERO
	var faces=true
	var direction=true
	var registered=true
	var reverse=true
	var clear_path=true
	for j in range(0,indices.size(),3):
		var a=indices[j]; var b=indices[j+1]; var d=indices[j+2]
		var n=(pos[d]-pos[a]).cross(pos[b]-pos[a]).normalized()
		if n.dot(normals[a])<.99: faces=false
	for j in pos.size():
		if normals[j].z<0:
			if uv[j].x>=.03: reverse=false
			continue
		var t=1.-uv[j].y
		if pos[j].distance_to(Ribbon.stock_point(uv[j].x,t))>.0001: registered=false
		if normals[j].y<=0. or normals[j].z<.54: direction=false
	for i in 101:
		var t=i*.01
		var p=Ribbon.stock_point(.5,t)
		var n=Vector3(0,sin(lerpf(Ribbon.ENTRY,Ribbon.EXIT,t)),cos(lerpf(Ribbon.ENTRY,Ribbon.EXIT,t)))
		var old=Vector3(0,.157*t,.048*t*t)
		if Vector3(0,-.61*t,1).dot(lamp-old)>0: old_lit+=1
		if n.dot(lamp-p)>0: lit+=1
		arc+=p.distance_to(last); last=p
	var contact=0.
	for u in [0.,.25,.5,.75,1.]:
		var bottom=Ribbon.stock_point(u,0.)*1000.
		var roller=shell.intersect_segment(bottom+Vector3.BACK*.28,bottom+Vector3.FORWARD*1.1)
		contact=maxf(contact,roller.position.distance_to(bottom) if roller else INF)
		for fraction in [.035,.25,.5,1.]:
			var prev=Ribbon.stock_point(u,.004)*Vector3(1000.,1000.*fraction,1000.*fraction)
			for i in range(1,14):
				var next=Ribbon.stock_point(u,i/13.)*Vector3(1000.,1000.*fraction,1000.*fraction)
				if shell.intersect_segment(prev,next): clear_path=false
				prev=next
	check(registered and faces and reverse and direction,"print pitch, winding, blank back or normal")
	check(absf(arc-Ribbon.ARC)<.0001 and last.y>.125 and last.z<-.07,"curl and arc length")
	check(lit>=70 and old_lit==0,"overhead incidence")
	check(clear_path and contact<.1,"sheet to roller fit")
	print("PRESS fit_mm=%.3f arc_mm=%.2f top_mm=%s front_lit=%d/101 was=%d batches=%d" % [contact,arc*1000.,last*1000.,lit,old_lit,fittings.mesh.get_surface_count()])

func shot(tag: String):
	var dir=OS.get_environment(QA)
	if DisplayServer.get_name()=="headless" or dir.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_webp(dir.path_join("thermal-"+tag+".webp"),false,.98)==OK,"capture "+tag)

func step(seconds: float):
	c.public.total_time+=seconds
	till.update(self,story,customer)

func run():
	setup()
	await process_frame
	inspecting=true
	customer.shop_line=Ribbon.Sequence.LINES.size()-1
	step(.1)
	check(not till.visible and not till.stand and not till.display,"answer before final reply")
	inspecting=false
	await shot("empty")
	customer.shop_line+=1
	step(.1)
	check(till.visible and not till.display.visible and till.stand.scale.y<.04,"initial feed")
	step(.2)
	var coverage=till.stand.scale.y
	check(absf(coverage-.5175)<.002 and absf(till.stand.get_active_material(0).uv1_scale.y-coverage)<.001,"stock advances without squashing the logo")
	await shot("feeding")
	step(.3)
	inspect()
	check(is_equal_approx(till.stand.scale.y,1.) and not till.display.visible and story.done.is_empty(),"no free evidence")
	await shot("printed")
	var original=eye.global_transform
	eye.global_position=till.to_global(Vector3(.33,.16,.52))
	eye.look_at(till.global_position)
	await shot("nip")
	eye.global_transform=original
	inspecting=true
	step(.1); step(.2)
	check(till.display.visible and is_equal_approx(till.display.modulate.a,1.) and story.done.is_empty(),"loupe awards evidence or missing")
	await shot("loupe")
	var light=SpotLight3D.new(); eye.add_child(light)
	light.light_energy=3.; light.spot_angle=38.; light.spot_range=19.
	await shot("beam")
	light.free()
	inspecting=false; step(.03)
	check(not till.display.visible,"lingering close-up")
	inspecting=true
	c.game.ui_block=true; step(.1)
	check(not till.display.visible,"overlay blocked")
	c.game.ui_block=false; c.actions.talking=["voice"]; step(.1)
	check(not till.display.visible,"customer still speaking")
	c.actions.talking=[]; c.game.local_player.position.y=4.; step(.1)
	check(not till.display.visible,"outside shop")
	c.game.local_player.position.y=.66; step(.2); step(.18)
	check(till.display.visible and story.done.is_empty(),"inspect after return")
	story.done.receipt=true; customer.clear(); c.public.total_time=2.
	step(.1); step(.2)
	check(till.visible and till.stand.scale.y>.999 and till.display.visible and till.display.modulate.a==1.,"rewind cannot stall press or magnifier")
	story.event="D2-01"; step(.1)
	check(not till.visible and not till.stand and not till.display and not till.roll,"release day one visuals")
	await process_frame
	story.event="D1-05"; step(.1)
	check(till.visible and till.stand.scale.y>.999,"legacy completed observation")
	story.done.clear(); step(.1)
	check(not till.visible and not till.display,"rewound before exchange")
	story.done.bag=true; step(.2); step(.5)
	check(till.visible and till.display.visible and not story.done.has("receipt"),"bag-first reload")
	world.free(); overlay.free()
	print("THERMAL_PRESS checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)
