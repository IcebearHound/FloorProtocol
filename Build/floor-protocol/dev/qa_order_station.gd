extends SceneTree
## The editable room itself, without main.gd, a player, HUD or saved game.
## A display and FLOOR_PROTOCOL_QA_DIR add close-ups to the same run.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Orders=preload("res://scripts/work_orders.gd")
const Devices=preload("res://scripts/field_devices.gd")
const Slide=preload("res://scripts/sliding_door.gd")
const COLD="order_console_3"
const NEGATIVE="order_console_5"
var tests=0
var bad=0
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var camera=Camera3D.new()

class Bench extends Node3D:
	var orders=Orders.new()
	var field_devices=Devices.new()
	var phase="playing"
	var campaign
	var world:
		get: return self
	var subway:
		get: return self
	var font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	var doors={}
	var targets={}
	var order_labels={}
	var rng=RandomNumberGenerator.new()
	var selected_difficulty=2
	var roster=[1]
	var state={"elapsed":0.,"sequence":[1,2,3]}
	func active(): return false
	func sync(_game,_delta): pass
	func bind(layout):
		add_child(layout)
		for sheet in layout.get_node("Areas").get_children():
			sheet.finish_step()
			for area in sheet.get_node("Targets").get_children():
				var key=String(area.get_meta("interaction"))
				if key.begins_with("order_"): targets[key]={"area":area,"position":area.global_position}
		rng.seed=817
		orders.game=self
		orders.reset()
		field_devices.game=self
		field_devices.power_display=Label3D.new()
		add_child(field_devices.power_display)
		field_devices.cabinet=self
		field_devices.seal=self
		field_devices.spare=Node3D.new()
		add_child(field_devices.spare)
	func switches():
		for i in 6:
			var key="order_console_"+str(i)
			var panel=order_labels[key]
			panel.position.y+=.10
			field_devices.build_switches(key,panel.global_position-Vector3.UP*.10,panel.global_rotation.y)
	func refresh():
		orders._process(0.)
		field_devices._process(0.)
	func release_drivers():
		field_devices.free()
		orders.free()

var g=Bench.new()

func _initialize(): call_deferred("test")

func check(ok: bool,msg: String):
	tests+=1
	if not ok:
		bad+=1
		print("MISS ",msg)

func ray(a: Vector3,b: Vector3,mask: int):
	var q=PhysicsRayQueryParameters3D.create(a,b,mask)
	q.collide_with_areas=true
	return g.get_world_3d().direct_space_state.intersect_ray(q).get("collider")

func passage(layout):
	var gate=layout.get_node("Areas/B2/Doors/door_medical_north")
	var door=Slide.register(g,gate)
	for away in [false,true,false]:
		door.opened=away
		Slide.tick(door,1.)
		await physics_frame
		await physics_frame
		for side in [-1,1]:
			for fraction in [-.25,0.,.25]:
				var p=gate.to_global(Vector3(door.opening_width*fraction,1.46,0))
				var offset=gate.global_basis.z*.64*side
				check((ray(p-offset,p+offset,9)==null)==away,"travel through medical doorway "+str(away))
		for key in [COLD,"order_note_3"]:
			var t=g.targets[key]
			var eye=t.area.to_global(Vector3(0,.03,1.28))
			check(ray(eye,t.position,13)==t.area,"medical aim "+key)
			var mount=g.order_labels[key].get_child(0)
			check((mount.global_transform*mount.get_aabb()).get_center().distance_to(gate.global_position)>door.opening_width,"fixture outside passage")

func capture(key: String,target: Vector3,offset: Vector3,fov=53.):
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	camera.global_position=target+offset
	camera.look_at(target)
	camera.fov=fov
	for frame in 5: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(folder.path_join(key+".webp"),true,.96)==OK,"frame "+key)

func test():
	root.add_child(g)
	var layout=load("res://scenes/floor_07.tscn").instantiate()
	g.bind(layout)
	g.add_child(camera)
	camera.current=true
	var plate=g.targets[COLD].area
	check(plate.get_parent().get_parent()==layout.get_node("Areas/B2") and Levels.number(plate.global_position)==2,"authored cold chain on B2")
	# A room editor may move the Area before initial binding. Use its live
	# wall normal and position for the physical knob train AND its readout.
	var negative=g.targets[NEGATIVE].position
	var station=plate.to_global(Vector3(.04,0,0))
	plate.global_position=station
	g.targets[COLD].position=station
	g.orders.build()
	g.orders.build()
	check(g.orders.CONSOLES.size()==6 and g.orders.CONSOLES[3].is_equal_approx(station),"single binding respects a moved mount")
	check(g.order_labels[COLD].get_parent()==plate and g.targets[COLD].position.is_equal_approx(plate.global_position),"actual ray and target agree")
	g.switches()
	var cold=g.field_devices.switches[COLD].root
	check(cold.position.is_equal_approx(plate.to_global(Vector3.BACK*.034)) and cold.basis.z.is_equal_approx(plate.global_basis.z),"switches follow the same move")
	g.state["double_entry"]={}
	var hidden=g.order_labels.order_note_4
	hidden.hide()
	g.refresh()
	check(g.orders.stations.dies.is_empty(),"no service geometry in story mode")
	g.state.erase("double_entry")
	for i in 6:
		var job=g.state.orders[i]
		job.code=[2,3,1] if i%2==0 else [1,2,3]
	g.refresh()
	check(not hidden.visible,"do not reopen a hidden placard")
	hidden.show()
	await passage(layout)
	var screen=g.order_labels.order_note_1
	await capture("slip-blank",screen.global_position,screen.global_basis*Vector3(.19,.085,.87))
	for i in 6:
		var job=g.state.orders[i]
		var note=g.order_labels["order_note_"+str(i)]
		var meter=g.order_labels["order_console_"+str(i)]
		var key="order_console_"+str(i)
		check(not note.text.contains("→") and not note.text.contains("A+B") and meter.text.contains("缺少"),"blind "+str(i))
		job.seen=true
		job.step=2 if i%2==0 else 0
		job.values=[0,1,3]
		g.refresh()
		check(note.text.contains("2 → 3 → 1" if i%2==0 else "A+B = 3") and not meter.text.contains("→") and not meter.text.contains("A+B"),"record only "+str(i))
		var size=note.font.get_multiline_string_size(note.text,HORIZONTAL_ALIGNMENT_CENTER,-1,note.font_size)*note.pixel_size
		check(size.x<.397 and size.y<.42,"printed field "+str(i))
		for panel in [note,meter]:
			var skin=panel.get_child(0)
			var test_mesh=TriangleMesh.new()
			test_mesh.create_from_faces(skin.mesh.get_faces())
			var clear=true
			for y in [-.098,0.,.098]:
				for x in [-.16,0.,.16]:
					var p=Vector3(x,y+(.1 if panel==meter else 0.),0.)
					if not test_mesh.intersect_segment(p+Vector3.BACK*.6,p).is_empty(): clear=false
			check(clear and skin.mesh.get_surface_count()<=4 and skin.visibility_range_end<=16.,"label sightline and batch budget")
		if i%2==0:
			check(meter.text.contains("2 / 3") and meter.get_child(0).get_node("Witness").mesh.get_aabb().size.x>.23,"two engaged contacts")
		else:
			var knob=g.field_devices.switches[key].knobs[0]
			for value in 4:
				job.values[0]=value
				g.refresh()
				var radial=knob.basis*knob.get_child(0).basis*Vector3.BACK
				check(radial.dot(Vector3.UP.rotated(Vector3.FORWARD,value*PI/2))>.999 and meter.text.contains("A "+str(value)),"quarter turns "+str(value))
		job.next=1.
		g.refresh()
		check(meter.text.contains("复位中"),"reset")
		job.next=0.
		g.refresh()
		check(not meter.text.contains("复位中"),"recovered")
	await capture("slip-read",screen.global_position,screen.global_basis*Vector3(-.14,.082,.87))
	var pulse=g.field_devices.switches.order_console_0.root
	await capture("pulse-02",pulse.position,pulse.basis*Vector3(.28,.102,.89))
	await capture("rotary",cold.position,cold.basis*Vector3(-.23,.11,.91))
	var door=g.doors.door_medical_north.root
	await capture("north-door",door.to_global(Vector3(0,1.53,0)),door.global_basis*Vector3(-.28,.09,2.33),66.)
	var original=cold.transform
	g.state.orders[3].done=true
	g.refresh()
	check(g.order_labels[COLD].text.contains("检修完成"),"completion")
	g.state["double_entry"]={}
	g.refresh()
	check(g.order_labels.values().all(func(label): return not label.visible) and not cold.visible and screen.text.is_empty() and g.targets[NEGATIVE].position==negative,"film station intact, service skins hidden")
	g.state={"elapsed":0.,"sequence":[1,2,3]}
	g.orders.reset()
	g.orders.build()
	g.refresh()
	check(not screen.text.contains("A+B") and cold.transform==original and screen.get_child_count()==1 and screen.visible,"re-entry, no duplicate fit or stale clue")
	print("ORDER_STATION checks=",tests," failures=",bad," cached_meshes=",g.orders.stations.dies.size())
	g.release_drivers()
	g.free()
	quit(1 if bad else 0)
