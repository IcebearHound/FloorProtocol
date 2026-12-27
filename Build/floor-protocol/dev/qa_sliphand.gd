extends SceneTree
## Isolate real local equipment, the two paper records and all four default
## hands. With a renderer set FLOOR_PROTOCOL_QA_DIR to collect the optics.
const Band=preload("res://scripts/campaign/intake_band.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const Solver=preload("res://scripts/campaign/linen_grip.gd")
class User extends Node3D:
	var camera=Camera3D.new()
	var avatar=Avatar.new()
	var equipment=Solver.new()
	var inventory={"bag_open":false}
	var peer_id=2
	var hidden=false
	var dev_third_person=false
	var downed=false
	var monitor=false
	func dress(code):
		add_child(camera); camera.current=true; camera.fov=79.; camera.near=.015; camera.position=Vector3(0.,1.68,0.)
		add_child(avatar); avatar.build(false,3,"cast/psx/Character_"+code); avatar.set_process(false); avatar.hide()
		avatar.animation.process_mode=Node.PROCESS_MODE_DISABLED
		if DisplayServer.get_name()=="headless":
			avatar.model.find_children("*","MeshInstance3D",true,false)[0].mesh=load("res://assets/cast_detail/"+code+".res")
		equipment.bind(avatar)
		equipment.active=false; equipment.cache_palms()

class Stand extends Node3D:
	var sounds=[]
	func sync(_c,_task,_row,_delta): pass
	func spatial(key,_where,_db): sounds.append(key)

var view={"stage":"intake","code":521,"total_time":0.,"custody":{"aid":2,"battery":3,"parts":2}}
var c={"public":view,"game":{},"panel":{"visible":false},"safe07":{"DURATIONS":{"register":2.4}}}
var p
var band
var port=SubViewport.new()
var row={"bed":-1,"register":false}
func _initialize(): call_deferred("run")

var checks=0
var failed=0
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var worst=0.
var gap=0.
var exposed=1.
var smallest=INF
var baseline=0.
var glyph=INF
var support_error=0.
var wrist_clearance=INF
var default_band=0.
var narrow_band=0.

func check(ok: bool,message: String):
	checks+=1
	if not ok:
		failed+=1; printerr("FAIL ",message)

func setup():
	root.add_child(port)
	port.size=Vector2i(1440,900)
	port.render_target_update_mode=SubViewport.UPDATE_DISABLED if DisplayServer.get_name()=="headless" else SubViewport.UPDATE_ALWAYS
	band=Band.new(); port.add_child(band)
	band.setup_hand(c); band.setup_stub(c)
	band.setting=Stand.new(); band.add_child(band.setting); c.game.sound=band.setting

func player(code: String):
	var user=User.new(); port.add_child(user)
	user.position=Vector3(3000.,.28,-2491.)
	user.rotation.y=1.19
	user.dress(code)
	user.camera.rotation.x=-.156
	var env=Environment.new(); user.camera.environment=env
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("454845")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy=.63
	return user

func photo(id: String):
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	await RenderingServer.frame_post_draw
	check(port.get_texture().get_image().save_webp(output.path_join("slip-"+id+".webp"),false,.99)==OK,id)

func sync(age: float,action: String,delta:=.016):
	view.total_time=age
	var before=row.duplicate(true)
	var snapshot=view.duplicate(true)
	var eye=p.camera.global_transform
	var wrist=p.equipment.world_pose(p.equipment.chains.right.hand)
	band.sync(c,{"action":action,"started":0.},row,null,true,delta)
	check(before==row and view==snapshot and eye==p.camera.global_transform and p.equipment.world_pose(p.equipment.chains.right.hand)==wrist,"presentation does not drive host, camera or original rig")

func support():
	var sheet=band.papers.copy
	var solver=band.arm.view_solver
	var at=sheet.to_local(solver.world_pose(solver.chains.right.hand).origin)
	var eye=sheet.to_local(p.camera.global_position)
	var points=solver.palm_points("right",sheet.global_basis)
	var visible=0; var highest=-INF; var closest=INF
	for v in points:
		var pt=at+v
		var projected=pt.lerp(eye,-pt.z/(eye.z-pt.z))
		if projected.x>.123 or projected.y<-.0775: visible+=1
		if pt.x<=.123 and absf(pt.y)<.0725: highest=maxf(highest,pt.z)
		closest=minf(closest,Vector2(pt.x-.123,pt.z+.0013).length())
	var fraction=float(visible)/points.size()
	exposed=minf(exposed,fraction)
	worst=maxf(worst,absf(highest+.0013))
	gap=maxf(gap,closest)
	check(fraction>.28 and closest<.012 and absf(highest+.0013)<.002,"visible heel, fingertips against paper "+str([fraction,closest,highest]))
	for edge in band.papers.links:
		var a=at+points[edge.x]; var b=at+points[edge.y]
		if (a.x<=.123)==(b.x<=.123): continue
		var cut=a.lerp(b,inverse_lerp(a.x,b.x,.123))
		if absf(cut.y)<.0725: highest=maxf(highest,cut.z)
	support_error=maxf(support_error,absf(highest+.0013))
	check(absf(highest+.0013)<.0009,"contact at paper edge or palm skin "+str(highest))
	check(band.arm.source_rig==p.equipment.rig and band.papers.contact_rig==band.arm.view_rig and band.arm.patient_arm.is_visible_in_tree(),"current local player's own skin")

func optical():
	var paper=band.papers
	var ink=paper.counts[1]
	for sample in [Vector3i(1024,768,60),Vector3i(1280,720,92),Vector3i(1440,900,79)]:
		port.size=Vector2i(sample.x,sample.y)
		p.camera.fov=sample.z
		var at=p.camera.unproject_position(ink.global_position)
		var end=p.camera.unproject_position(ink.to_global(Vector3.UP*ink.pixel_size*ink.font_size))
		glyph=minf(glyph,at.distance_to(end))
		var low=0.; var high=INF
		var far=-INF; var near=INF
		for x in [-.131,.123]:
			for y in [-.0775,.0725]:
				var pt=p.camera.unproject_position(paper.copy.to_global(Vector3(x,y,0)))
				low=maxf(low,pt.y); high=minf(high,pt.y)
				far=maxf(far,pt.x); near=minf(near,pt.x)
		baseline=maxf(baseline,low/sample.y)
		smallest=minf(smallest,far-near)
		var number=p.camera.unproject_position(band.number.global_position)
		# Compare with the actual wrist label footprint at every zoom. The
		# reception route also checks the center of the unmodified band at 79°.
		var left=INF
		for x in [-.038,.038]:
			for y in [-.016,.016]:
				left=minf(left,p.camera.unproject_position(band.number.to_global(Vector3(x,y,0))).x)
		wrist_clearance=minf(wrist_clearance,left-far)
		if sample.z==60: narrow_band=maxf(narrow_band,number.y/sample.y)
		if sample.z==79:
			default_band=maxf(default_band,number.y/sample.y)
			check(number.y<sample.y*.73,"default band center above captions")
		check(near>0. and far<left and high>sample.y*.22 and low<sample.y*.73,"clear card, unobscured wrist "+str([sample,low,far,left]))
		check(at.distance_to(end)>11. and far-near>117.,"item count scale "+str([sample,at.distance_to(end),far-near]))

func travel(code: String,slot: int):
	p=player(code); c.game.local_player=p
	row.register=false; row.bed=-1
	band.setting.sounds.clear()
	var paper=band.papers
	sync(.78,"register")
	check(paper.copy.is_visible_in_tree() and not paper.stamp.visible and paper.assigned.text=="待 核","no pre-stamp")
	check(paper.counts.map(func(label):return label.text)==["2","3","2"],"actual manifest")
	for part in paper.copy.find_children("*","GeometryInstance3D",true,false): check(part.layers==2,"local optics only")
	support(); optical()
	if slot==0: await photo("waiting")
	var held=p.camera.to_local(paper.copy.global_position)
	view.custody.parts=12
	sync(1.31,"register"); support()
	check(paper.counts[2].text=="12","live count")
	view.custody.parts=2
	sync(2.38,"register"); support(); optical()
	check(held.distance_to(p.camera.to_local(paper.copy.global_position))>.05,"extend the real copy")
	var out=paper.copy.global_basis
	row.register=true; row.bed=slot
	sync(2.44,"",.04); support(); optical()
	check(paper.stamp.is_visible_in_tree() and paper.assigned.text=="%02d  床"%(slot+1) and paper.stamp.get_children().any(func(n):return n is Label3D and n.text==band.number.text),"confirmed bed and same S-code")
	check(out.y.angle_to(paper.copy.global_basis.y)>.04,"short recoil on the existing cue")
	if slot==0: await photo("pressed")
	sync(2.99,"",.55); support(); optical()
	check(band.setting.sounds==["cloth","switch"],"same cues once")
	if slot==0: await photo("signed")
	sync(3.78,"",.79)
	check(not paper.copy.visible and not band.arm.patient_arm.visible,"return ends on original schedule")
	row.register=false; row.bed=-1
	sync(.81,"register")
	for field in ["hidden","monitor","downed","dev_third_person"]:
		p.set(field,true); sync(.84,"register")
		check(not paper.copy.visible and not band.cuff.visible,"hide on "+field)
		p.set(field,false)
	var remote=Camera3D.new(); port.add_child(remote); remote.current=true
	sync(.88,"register")
	check(not paper.copy.visible and not band.arm.patient_arm.visible,"no passing the hand to another lens")
	p.camera.current=true; remote.free()
	sync(.91,"register")
	check(paper.copy.visible and not paper.stamp.visible,"back on the local unconfirmed copy")
	sync(.94,"")
	check(not paper.copy.visible and not band.cuff.visible and not band.ticket.visible,"cancellation releases the hand")
	p.free()

func run():
	setup()
	var paper=band.papers
	var stock=paper.copy.get_node("Carbon").mesh
	check(stock.get_surface_count()==1 and absf(stock.get_aabb().position.z+.0013)<.00001 and stock.get_aabb().end.z>.009,"bound carbon, thickness and folded corner")
	for code in ["20_Female_Police","Male_37","17_Police","21_Female_Firefighter"]:
		await travel(code,0 if code=="20_Female_Police" else 7)
	print("SLIP metres vertex=",worst," surface=",support_error," edge=",gap," exposed=",exposed," pixels width=",smallest," glyph=",glyph," lowest=",baseline)
	print("BAND clearance=",wrist_clearance," default=",default_band," narrow=",narrow_band)
	port.free()
	print("SLIPHAND ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
