extends "res://scripts/campaign/field_hardware.gd"
## A receipt you can recognise without opening the case book. The number,
## dressing and dish all follow the existing intake record, never a local flag.
const Arm=preload("res://scripts/campaign/intake_diner.gd")
const Layers=preload("res://scripts/render_layers.gd")
var arm
var cuff: Node3D
var number: Label3D
var papers
var pulse=[]
var seal: Node3D
var reader: Node3D
var settled_action=""
var ticket: Node3D
var serial: Label3D
var place: Node3D
var setting: Node3D
var lamps=[]
var settle:=0.0
var lift:=0.0
var last_action:=""
var previous_dish: Node3D
var fitted:=false
var inspecting=false
var comparing:=0.

func setup(c):
	name="IntakeBand"
	setup_hand(c)
	var table=c.map.get_node("Safe07MealTable")
	for x in [-.61,.61]:
		for z in [-.46,.46]:
			plate(table,Vector3(x,-.46,z),Vector3(.081,.82,.081),CAST)
			plate(table,Vector3(x,-.815,z),Vector3(.086,.069,.086),INK)
		plate(table,Vector3(x,-.112,0),Vector3(.052,.13,.98),CAST)
		plate(table,Vector3(x,-.623,0),Vector3(.047,.049,.92),TRIM)
	for z in [-.46,.46]: plate(table,Vector3(0,-.112,z),Vector3(1.21,.13,.049),CAST)
	place=mount(self,table.position+Vector3(-.4,.064,0),-PI*.5)
	plate(place,Vector3.ZERO,Vector3(.72,.008,.487),TEAL)
	for side in [-1,1]:
		plate(place,Vector3(0,.005,.223*side),Vector3(.70,.002,.006),PAPER)
	setting=preload("res://scripts/campaign/opposite_setting.gd").new()
	place.add_child(setting)
	setting.install(c)
	var edge=mount(place,Vector3(0,-.072,.306))
	plate(edge,Vector3.ZERO,Vector3(.421,.105,.008),TEAL)
	print_on(edge,Vector3(0,0,.005),"用  餐",.061)
	for i in range(3):
		var at=[Vector3(-7.46,1.93,3.18),Vector3(6.57,1.93,3.18),Vector3(-.45,2.1,-4.83)][i]
		lamps.append(light(self,at,Color("b7fff5") if i==1 else Color("ffdaa1"),.255,2.13))
	setup_stub(c)

func setup_hand(c):
	arm=Arm.new(); arm.setup_arm(self); arm.first_person_layers(true)
	cuff=mount(self,Vector3.ZERO)
	var ring=MeshInstance3D.new()
	var mesh=CylinderMesh.new(); mesh.top_radius=.044; mesh.bottom_radius=.048; mesh.height=.042
	var vinyl=StandardMaterial3D.new(); vinyl.albedo_color=TEAL; mesh.material=vinyl
	ring.mesh=mesh; cuff.add_child(ring)
	plate(cuff,Vector3(0,0,.048),Vector3(.094,.042,.009),PAPER)
	plate(cuff,Vector3(-.04,0,.053),Vector3(.011,.042,.002),PAINT)
	number=print_on(cuff,Vector3(.005,.001,.054),"S-"+str(c.public.code),.024,INK)
	for side in [-1,1]:
		var rivet=MeshInstance3D.new(); cuff.add_child(rivet)
		var pin=CylinderMesh.new()
		pin.top_radius=.0025; pin.bottom_radius=.0029; pin.height=.0025
		rivet.mesh=pin; rivet.rotation.x=PI*.5; rivet.position=Vector3(-.04,.014*side,.055)
	reader=mount(cuff,Vector3(0,-.024,.045))
	plate(reader,Vector3.ZERO,Vector3(.083,.014,.014),INK)
	for i in 6:
		pulse.append(lit(plate(reader,Vector3(-.0325+i*.013,0,.007),Vector3(.010,.008,.002),CAST),GREEN))
	seal=mount(cuff,Vector3(.047,0,.049))
	plate(seal,Vector3.ZERO,Vector3(.02,.027,.009),PAPER)
	for size in [Vector3(.015,.005,.002),Vector3(.005,.015,.002)]:
		plate(seal,Vector3(0,0,.005),size,WIRE)
	reader.hide(); seal.hide()
	on_hand(cuff)

func setup_stub(c):
	papers=preload("res://scripts/campaign/intake_papers.gd").new()
	add_child(papers)
	papers.setup("S-"+str(c.public.code))
	ticket=papers.ticket
	serial=papers.serial

func on_hand(piece: Node3D):
	piece.hide()
	for mesh_node in piece.find_children("*","GeometryInstance3D",true,false):
		mesh_node.layers=2; mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func hide_view():
	cuff.hide()
	if is_instance_valid(papers): papers.hide_all()
	if is_instance_valid(arm.patient_arm): arm.patient_arm.hide()
	arm.dressing.hide(); arm.view_light.hide()

func set_dish(dish: Node3D):
	if previous_dish==dish: return
	if is_instance_valid(previous_dish):
		for mesh in previous_dish.find_children("*","MeshInstance3D",true,false): Layers.set_mask(mesh,1)
	previous_dish=dish
	if is_instance_valid(dish):
		for mesh in dish.find_children("*","MeshInstance3D",true,false): Layers.set_mask(mesh,2)

func prepare_arm(p) -> bool:
	if arm.source_rig!=p.equipment.rig or not is_instance_valid(arm.patient_arm):
		fitted=arm.build_patient_arm(p)
	return fitted

func raise_evidence(c,lens: Camera3D,amount: float,slip: bool) -> Transform3D:
	var p=c.game.local_player
	if not prepare_arm(p):
		# The choice also works during avatar reconstruction on reconnect.
		return lens.global_transform*Transform3D(Basis(Vector3.RIGHT,.37),Vector3(.09,-.13,-.68))
	var reach=Vector3(-.032 if slip else -.077,.129 if slip else .076,-.146)
	if comparing>0.: reach+=Vector3(.198,-.118,.042)
	reach.y-=.39*(1.-amount)
	var pose=arm.patient_arm_pose(p,0.,true,false,null,reach,true,lens)
	arm.view_light.global_position=lens.to_global(Vector3(.052,.016,-.31))
	arm.view_light.light_energy=.10 if comparing>0. else .17; arm.view_light.show()
	var patient=preload("res://scripts/campaign/five_day_care_identity.gd").token(c,p.peer_id)
	if not c.safe07.CounterService.record_for(c.public,patient).is_empty():
		arm.local_dressing(pose,"cradle",1.,true)
	cuff.global_transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,.079,0))
	cuff.show()
	return arm.palm_pose

func at_slot(c,p,row: Dictionary) -> bool:
	if c.public.stage!="morning" or not is_instance_valid(p) or not p.camera.current or p.dev_third_person: return false
	if p.downed or p.hidden or p.monitor or p.inventory.bag_open or c.game.ui_block or c.panel.visible: return false
	var bed=int(row.get("bed",-1)); var door=c.safe07.room_for(bed)
	var echo=c.public.safe07.get("knocks",{}).get(door,{})
	if not echo.get("slip",false) or float(echo.opened)>=0: return false
	return c.safe07.Knock.waiting(c.public,bed,c.safe07.inside_room(p,bed),door) and c.aim()==door and c.Reach.accessible(p,c.targets[door],2.)

func sync(c,task: Dictionary,row: Dictionary,dish: Node3D,injured: bool,delta: float):
	var p=c.game.local_player
	var action=str(task.get("action",""))
	var held=is_instance_valid(dish) and action!="eat"
	var age=float(c.public.total_time)-float(task.get("started",0))
	var t=clampf(age/float(c.safe07.DURATIONS.get(action,1)),0.,1.)
	for lamp in lamps: lamp.visible=c.public.stage=="intake"
	if is_instance_valid(p): papers.cues(c,p,action,t,row)
	if last_action!=action:
		if held and last_action=="take": lift=.26
		if action=="eat": c.game.sound.spatial("switch",place.global_position,-24)
		settled_action=last_action if last_action in ["register","medical"] and row.get(last_action,false) else ""
		settle=1.34 if settled_action=="register" else .88 if settled_action=="medical" else 0.
		last_action=action
	settle=maxf(0.,settle-delta)
	lift=maxf(0.,lift-delta)
	var view=is_instance_valid(p) and p.camera.current and c.public.stage=="intake" and not (p.dev_third_person or p.hidden or p.downed or p.monitor or p.inventory.bag_open or c.panel.visible)
	set_dish(dish if held and view else null)
	setting.sync(c,task,row,delta)
	if inspecting: return # The counter close-up owns this arm until release.
	hide_view()
	if at_slot(c,p,row):
		comparing=minf(1.,comparing+delta*2.6)
		raise_evidence(c,p.camera,smoothstep(0.,1.,comparing),false)
		if cuff.visible and row.get("meal",false): papers.compare(arm)
		return
	comparing=0.
	if not view: return
	if action=="eat":
		papers.lay(place,t)
		if prepare_arm(p) and setting.dining:
			var grip=arm.eat(p,setting.pair[1])
			if injured:
				arm.local_dressing(grip,"dinner",1.,true)
				if is_instance_valid(arm.local_cloth):
					arm.local_cloth.material_override.set_shader_parameter("tint",Color("dbd9c9"))
			cuff.global_transform=grip.translated_local(Vector3(0,.079,0))
			seal.visible=row.get("medical",false)
			reader.hide()
			cuff.show()
		return
	if not held and action not in ["register","medical","take"] and settle<=0.: return
	if not prepare_arm(p): return
	var serve=action=="take"
	var signing=action=="register" or (action=="" and settle>0. and settled_action=="register")
	var up=held or serve or signing
	var extension=smoothstep(.0,.23,age) if not action.is_empty() else smoothstep(0.,.44,settle)
	var reach=Vector3(-.312,.103-.32*(1.-extension),-.044)
	if signing:
		# Turn the carbon copy towards the clerk and pull it back when
		# the host returns the signed number. Keep the eyes free to look.
		var offer=smoothstep(.39,.80,t) if action=="register" else smoothstep(.84,1.34,settle)
		reach=Vector3(.012,.042,-.023)+Vector3(-.158,.065,-.159)*offer
		reach.y-=.409*(1.-extension)
	elif up:
		reach=Vector3(.007,.053,-.047)
		if serve:
			reach+=Vector3(-.14,-.175*(1.-smoothstep(.0,.52,t))-.084*smoothstep(.48,1.,t),-.106)
		elif lift>0.:
			reach+=Vector3(-.14,-.084,-.106)*smoothstep(0.,.26,lift)
	elif action=="medical":
		var turn=sin(smoothstep(.11,.90,t)*PI)
		reach+=Vector3(.095,.087,-.079)*turn
		reach.y+=.008*sin(t*PI*5.)*turn
	reach.y+=.003*sin(float(c.public.total_time)*3.5)
	var pose=arm.patient_arm_pose(p,0.,true,false,null,reach,up)
	arm.view_light.global_position=p.camera.to_global(Vector3(.023,.019,-.25))
	arm.view_light.light_energy=.10 if comparing>0. else .17; arm.view_light.show()
	if injured:
		arm.local_dressing(pose,"cradle" if up else "exam",1.,true)
		if is_instance_valid(arm.local_cloth):
			var fresh=1. if row.get("medical",false) else smoothstep(.47,.77,t) if action=="medical" else 0.
			arm.local_cloth.material_override.set_shader_parameter("tint",Color("ac8565").lerp(Color("dbd9c9"),fresh))
	if signing: papers.registration(c,arm,row)
	if row.get("register",false) or action=="register" and t>.27:
		seal.visible=row.get("medical",false)
		reader.visible=action=="medical"
		if reader.visible:
			for i in pulse.size():
				pulse[i].emission_energy_multiplier=.06+1.55*clampf(t*pulse.size()-i+.35,0.,1.)
		cuff.global_transform=pose*Transform3D(Basis.IDENTITY,Vector3(0,.079,0))
		cuff.show()
	if held:
		# Contact comes from the animated palm, not a second camera-only bowl.
		dish.global_transform=arm.palm_pose*Transform3D(Basis.IDENTITY,Vector3(0,.036,0))
		papers.on_rim(dish)
	elif serve:
		var pending=c.safe07.pending_serving
		if int(pending.get("peer",-1))==p.peer_id:
			papers.on_rim(c.safe07.serving_bowls[int(pending.slot)])
