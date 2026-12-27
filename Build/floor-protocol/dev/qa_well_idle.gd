extends SceneTree
## Observe real descendants, including the control that is hidden for most of the week.
const World=preload("res://scripts/campaign/five_day_world.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
var checks=0
var failures=0

class Probe extends Node3D:
	var changes=0
	func _ready(): set_notify_transform(true)
	func _notification(what):
		if what==NOTIFICATION_TRANSFORM_CHANGED: changes+=1

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func make_world():
	var w=World.new()
	w.root=Node3D.new(); root.add_child(w.root)
	w.root.position.x=3000.
	w.root.set_meta("layout_revision","huaiyin-v6")
	var model=State.new(); model.begin(261025); model.data.five_day.world={}
	w.c={"model":model,"map":w.root,"ORIGIN":w.root.position,"game":{"players":{}},"targets":{},"public":model.public_view()}
	w.underground.well.c=w.c
	w.underground.repair.setup(w)
	w.underground.tools_line.setup(w)
	return w

func run():
	var w=make_world()
	var c=w.c; var r=w.underground.repair; var line=w.underground.tools_line
	var probes=[]
	for node in r.module_visuals+[r.lever,r.wheel,r.fittings.pointer,line.body,line.trolley]:
		var probe=Probe.new(); node.add_child(probe); probes.append(probe)
	r.visuals(); line.visuals()
	check(not line.body.visible and not line.body.collision_layer and not c.targets[line.KEY].collision_layer,"no early toolbox or invisible blocker")
	check(c.targets.five_well_plate.collision_layer==0 and not r.paper.visible,"no early task or rubbing")
	settled(r,line,probes,"before maintenance")
	c.public.five_day.codes.section="M-12"
	r.visuals()
	check(r.plate.section.text=="M-12" and r.plate.bypass.text=="BP-1" and r.plate.count==1 and r.paper_text.text=="M-12","a new section refreshes the unpowered bench")
	w.Rules.enter(c.model,"D5-03"); r.initialize(); line.initialize()
	c.public=c.model.public_view()
	var f=c.public.five_day
	var s=f.world.well_repair; var tools=f.world.well_tools
	r.visuals(); line.visuals()
	check(not c.targets.five_well_plate.collision_layer,"the cage must be entered before reading the plate")
	f.done.cage=true; r.visuals()
	check(c.targets.five_well_plate.collision_layer==4 and line.body.visible and line.body.collision_layer==1,"live tasks and physical case appear")
	line.state().mode="outbound"
	await physics_frame
	line.tick(.1)
	var travelled=line.state().progress
	check(travelled>0 and line.body.position==line.START.lerp(line.END,travelled),"the carrier follows the cleared segment")
	var block=StaticBody3D.new(); w.root.add_child(block); block.position=line.body.position
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new(); block.add_child(shape)
	await physics_frame
	line.tick(.1)
	check(line.state().blocked and line.state().progress==travelled and line.body.position==line.START.lerp(line.END,travelled),"an obstructed case cannot advance")
	block.free()
	tools.progress=.375; tools.mode="outbound"; tools.blocked=true
	f.done.plate=true; s.selected=2; s.inserted=true; s.return_age=1.25
	r.visuals(); line.visuals()
	check(r.module_visuals[1].global_transform==r.module_socket.global_transform and not c.targets[r.slots[1]].collision_layer,"seated module replaces the tray pickup")
	check(r.lever.rotation.x!=0 and not r.fittings.home,"partial return")
	s.return_age=3.; s.turn=.375; r.visuals()
	check(r.wheel.rotation.z!=0 and r.fittings.home,"crank turns after the lever returns")
	check(line.body.position==line.START.lerp(line.END,.375) and line.badge.albedo_color==Color("ff875f"),"blocked carrier stays at actual progress")
	settled(r,line,probes,"with installed module and stalled guide")
	s.turn=1.; s.latched=true
	tools.mode="stored"
	r.visuals(); line.visuals()
	check(r.fittings.home and r.paper.visible and r.fittings.progress==8,"return, final tooth and print still fire")
	check(line.body.position==line.STORED and line.body.get_meta("campaign_target")=="five_lower_stock" and not c.targets[line.KEY].collision_layer,"stored case yields the ray to stock")
	tools.mode="taken"; line.visuals()
	check(not line.body.visible and not line.body.collision_layer and line.guide.visible,"only the empty guide remains when carrying the case")
	f.items.plate_rubbing=true; r.visuals()
	check(not r.paper.visible,"taking the print hides it")
	f.world.erase("well_repair"); f.world.erase("well_tools")
	r.visuals(); line.visuals()
	check(r.module_visuals[1].transform==r.module_rest[1] and not r.fittings.initialized and not line.body.visible and line.body.position==line.START,"reset restores the tray and guide")
	settled(r,line,probes,"after reset")
	w.root.free()
	preload("res://scripts/resource_cache_lifecycle.gd").release()
	await process_frame
	print("WELL_IDLE ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

func settled(r,line,probes,label: String):
	for probe in probes:
		probe.force_update_transform()
		probe.changes=0
	for i in 8:
		r.visuals(); line.visuals()
		for probe in probes: probe.force_update_transform()
	check(probes.all(func(probe): return not probe.changes),"no repeated transform notifications "+label)
