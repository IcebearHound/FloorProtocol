extends SceneTree
## A tiny copy of the close-up lens, without the level or a player save.
## With FLOOR_PROTOCOL_QA_DIR, render the underpass, bench and verso too.
const Docs=preload("res://scripts/story_document_model.gd")
const Hand=preload("res://scripts/field_hand.gd")
const Library=preload("res://scripts/asset_library.gd")
var library=Library.new()
var port=SubViewport.new()
var lens=Camera3D.new()
var light=DirectionalLight3D.new()
var arm=Sleeve.new()
var hand=Hand.new()
var checks=0
var failed=0

class Sleeve extends Node3D:
	var generation=1
	var held_arms=Node3D.new()
	func _ready(): add_child(held_arms)
	func prepare_viewmodel(node: Node):
		if node is GeometryInstance3D: node.layers=2
		for child in node.get_children(): prepare_viewmodel(child)

func _initialize():
	run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func setup():
	port.size=Vector2i(1440,900)
	port.own_world_3d=true
	port.render_target_update_mode=SubViewport.UPDATE_DISABLED
	root.add_child(port); port.add_child(lens); port.add_child(light); port.add_child(arm)
	hand.build(arm)
	lens.current=true; lens.environment=Environment.new()
	lens.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	light.rotation_degrees=Vector3(-32,-28,0)
	light.light_color=Color("ffe6c8")

func closeup():
	lens.position=Vector3(0,-.028,0)
	lens.projection=Camera3D.PROJECTION_PERSPECTIVE
	lens.fov=58.; lens.near=.02; lens.far=3.; lens.cull_mask=3
	lens.environment.ambient_light_color=Color("829aba")
	lens.environment.ambient_light_energy=.034
	light.light_energy=.05; arm.show()

func fields(key: String,model: Node3D):
	var story={"codes":{"section":"M-53"},"items":{"plate_rubbing":false},"world":{"medical_care":{"record":{}}}}
	var view={"five_day":story}
	var care=story.world.medical_care
	var current={"part":"前臂","time":32,"used":["密封敷料","包扎用品"],"treated":true}
	var medical=key=="medical_record"
	Docs.update(model,view)
	if medical:
		var provider=model.get_meta("medical_document_provider")
		var blank=provider.record_label.text
		care.record=current.duplicate(true)
		Docs.update(model,view)
		check(provider.record==current and provider.record_label.text=="受伤：00 : 32 · 前臂\n已用：密封敷料、包扎用品","actual injury and stock")
		care.record={}
		Docs.update(model,view)
		check(provider.record.is_empty() and provider.record_label.text==blank,"no stale notes on an earlier save")
		care.record=current.duplicate(true)
		care.record.used.push_front("撑握垫片")
		care.record.time=93
		Docs.update(model,view)
		check(provider.record==care.record and provider.record_label.text.contains("01 : 33") and provider.record_label.text.ends_with("撑握垫片、密封敷料、包扎用品"),"optional third item fits without truncation")
		check(provider.face.material_override.get_shader_parameter("print_ink")==Docs.Medical.diagram_texture and provider.labels[0].text==Docs.TYPES[key],"same hospital plate, completed title")
	else:
		var mark=model.get_node("SegmentMark")
		check(mark.text.is_empty(),"blank until a real rubbing")
		story.items.plate_rubbing=true
		for section in ["M-21","M-89","M-53"]:
			story.codes.section=section; Docs.update(model,view)
			check(mark.text==section,"print "+section)
		story.items.plate_rubbing=false
		Docs.update(model,view)
		check(mark.text.is_empty(),"rewind hides section")
		story.items.plate_rubbing=true
	var before=view.duplicate(true)
	Docs.update(model,view)
	check(before==view,"input is never edited")

# Skin the real Paper animation. Check signed clearances to both sides in
# the sheet frame, not just the distance from a wrist to a socket.
func contact(key: String,model: Node3D,extent: Vector2,triangles: TriangleMesh):
	var error=hand.carry(key,model,0.)
	check(hand.visible() and hand.clip=="Paper" and error<.003,"actual Paper wrist")
	var mesh=hand.mesh
	var data=mesh.mesh.surface_get_arrays(0)
	var joints=[]
	var inverse=model.global_transform.affine_inverse()*mesh.global_transform
	for i in mesh.skin.get_bind_count():
		var bone=mesh.skin.get_bind_bone(i)
		if bone<0: bone=hand.rig.find_bone(mesh.skin.get_bind_name(i))
		joints.append(inverse*hand.rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(i))
	var vertices=data[Mesh.ARRAY_VERTEX]
	var bones=data[Mesh.ARRAY_BONES]
	var weights=data[Mesh.ARRAY_WEIGHTS]
	var stride=roundi(float(bones.size())/vertices.size())
	var gaps={"ThumbTip":INF,"IndexTip":INF,"MiddleTip":INF,"RingTip":INF}
	for i in vertices.size():
		var digit=str(mesh.skin.get_bind_name(bones[i*stride]))
		if not gaps.has(digit): continue
		var at=Vector3.ZERO
		for j in stride:
			var k=stride*i+j
			if weights[k]>.00001: at+=(joints[bones[k]]*vertices[i])*weights[k]
		if absf(at.x)>extent.x or absf(at.y)>extent.y or absf(at.z)>.004: continue
		var aim=Vector3(at.x,at.y,0)*1000.
		var side=1. if digit=="ThumbTip" else -1.
		var ray=Vector3.BACK*side*10.
		var hit=triangles.intersect_segment(aim+ray,aim-ray)
		if not hit.is_empty(): gaps[digit]=minf(gaps[digit],side*(1000.*at.z-hit.position.z))
	print("CONTACT ",key," wrist_mm=",error*1000.," skin_mm=",gaps)
	for digit in gaps:
		check(gaps[digit]>=-.05 and gaps[digit]<.55,digit+" meets the actual stock")

func project(model: Node3D,points: PackedVector3Array):
	for dims in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1440,900)]:
		port.size=dims
		var rect=Rect2(lens.unproject_position(model.global_position),Vector2.ZERO)
		for p in points: rect=rect.expand(lens.unproject_position(model.to_global(p)))
		check(Rect2(Vector2(8,8),Vector2(dims)-Vector2(16,16)).encloses(rect),"paper inside "+str(dims))
		var em=INF
		for line in model.find_children("*","Label3D",true,false):
			var height=line.pixel_size*line.font_size
			var px=lens.unproject_position(line.to_global(Vector3.UP*height)).distance_to(lens.unproject_position(line.global_position))
			em=minf(em,px)
		print("PRINT ",model.name," ",dims," rect=",rect," min_em_px=",em)
		check(em>10. and rect.position.x>dims.x*.59,"clear lettering and sightline")

func surface(model: Node3D,key: String,face: MeshInstance3D):
	var size=Docs.Medical.SIZE if key=="medical_record" else Vector2(.22,.28)
	var box=library.bounds(model,model.transform.affine_inverse())
	check(Vector2(box.size.x,box.size.y).distance_to(size)<.0001 and box.size.z<.009 and box.size.z>.003,"same dimensions with a lifted edge")
	check(model.global_basis.z.dot((lens.global_position-model.global_position).normalized())>.9,"ink faces the reading eye")
	var all=PackedVector3Array()
	var original=0
	for part in model.find_children("*","MeshInstance3D",true,false):
		var points=model.global_transform.affine_inverse()*part.global_transform*part.mesh.get_faces()
		all.append_array(points)
		if part!=face:
			original+=points.size()/3
			check(part.material_override.get_shader_parameter("stock_size")==part.mesh.get_aabb().size,"backing uses physical source axes")
	check(original==12 and all.size()/3<320 and all.size()/3>100,"active source plus bounded crease geometry")
	var hull=TriangleMesh.new()
	check(hull.create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE*1000.),Vector3.ZERO)*all),"measurable sheet")
	var front=hull.intersect_segment(Vector3(10,10,10),Vector3(10,10,-10))
	var back=hull.intersect_segment(Vector3(10,10,-10),Vector3(10,10,10))
	var mm=front.position.z-back.position.z
	check(front.normal.z>.98 and back.normal.z<-.98 and mm>1.45 and mm<2.1,"front and verso")
	var mat=face.material_override
	check(mat.shader.get_shader_uniform_list().size()==7 and mat.get_shader_parameter("paper")==Docs.Stock.PAPER,"parsed tactile print material")
	var art=mat.get_shader_parameter("print_ink").get_image()
	var point=Vector2(.546,.1) if key=="blueprint" else Vector2(.058,.78)
	var stock=art.get_pixelv(Vector2i(point*Vector2(art.get_size())))
	var lift=mat.get_shader_parameter("close_exposure")
	var light=Color(stock.r*lift,stock.g*lift,stock.b*lift).srgb_to_linear().get_luminance()
	var ink=model.get_node("DocumentTitle") if key=="blueprint" else model.get_meta("medical_document_provider").record_label
	var ratio=(light+.05)/(ink.modulate.srgb_to_linear().get_luminance()+.05)
	print("STOCK ",key," total_mm=",box.size*1000.," section_mm=",mm," tris=",all.size()/3," ink_ratio=",ratio)
	check(stock.a>.98 and ratio>5.,"dark close-up ink budget before grain")
	var closest=INF
	var farthest=-INF
	for line in model.find_children("*","Label3D",true,false):
		check(not line.double_sided and not line.no_depth_test and line.font.has_char(line.text.unicode_at(0)),"front only, depth tested type")
		var text_size=line.font.get_multiline_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,line.font_size)*line.pixel_size
		check(absf(line.position.x)+text_size.x*.5<size.x*.49,"printing inside trim")
		for j in 17:
			for k in [-.4,0.,.4]:
				var probe=Vector3(text_size.x*(j/16.-.5),text_size.y*k,0.)
				var at=model.to_local(line.to_global(probe))*1000.
				var hit=hull.intersect_segment(at+Vector3.BACK*9.,at-Vector3.BACK*9.)
				closest=minf(closest,at.z-hit.position.z)
				farthest=maxf(farthest,at.z-hit.position.z)
	print("TYPE ",key," offset_mm=",[closest,farthest])
	check(closest>.04 and farthest<1.2,"no crease covers the type or separates it from the paper")
	contact(key,model,size*.5,hull)
	project(model,all)

func photos(model: Node3D,key: String):
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if out.is_empty() or DisplayServer.get_name()=="headless": return
	for pose in ["held","face","edge","back"]:
		if pose!="held":
			arm.hide()
			lens.cull_mask=1048575; lens.projection=Camera3D.PROJECTION_ORTHOGONAL
			lens.position=Vector3(0,0,3); lens.size=.335; lens.far=8.
			lens.environment.ambient_light_color=Color("d6dcdf")
			lens.environment.ambient_light_energy=.64; light.light_energy=1.65
			model.transform=Transform3D(Basis(Vector3.UP,{"face":0.,"edge":1.21,"back":PI}[pose]),Vector3.ZERO)
		port.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image=port.get_texture().get_image()
		check(image.save_webp(out.path_join(key+"-"+pose+".webp"),false)==OK,"save "+pose)
		if pose=="held":
			var point=Vector3(.011,.111,.001) if key=="blueprint" else Vector3(-.111,-.043,.001)
			var at=lens.unproject_position(model.to_global(point))
			var sample=image.get_pixelv(Vector2i(at)).get_luminance()
			print("FRAME ",key," substrate=",sample)
			check(sample>.42 and sample<.95,"dim station stock has detail")

func run():
	setup()
	await Docs.prepare(arm,1)
	check(Docs.textures.size()==4 and Docs.Medical.diagram_texture!=null,"same prepared texture inventory")
	for key in ["blueprint","medical_record"]:
		closeup()
		var model=Docs.create(key,library)
		port.add_child(model); arm.prepare_viewmodel(model)
		model.transform=Docs.first_person_pose()
		fields(key,model)
		var face=model.get_node("PrintedFace") if key=="blueprint" else model.get_meta("medical_document_provider").face
		surface(model,key,face)
		await photos(model,key)
		model.free()
	port.free()
	await process_frame
	print("STATION_PAPERS ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
