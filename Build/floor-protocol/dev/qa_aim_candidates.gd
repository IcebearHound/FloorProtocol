extends SceneTree
## Exercise the HUD broad phase against a real physics space. No campaign save.
var checks=0
var failures=0

class Operator extends CharacterBody3D:
	var game
	var peer_id:=1
	var camera:=Camera3D.new()
	var yaw:=0.
	var pitch:=0.
	var crouching:=false
	var downed:=false
	var hidden:=false
	var traversing:=false
	var captured:=false
	var monitor:=false
	var lift_riding:=false

class Field extends Node:
	var campaign
	var world
	var authority=true
	var state={}
	func _near(p,key,reach):
		return campaign.Reach.accessible(p,world.targets[key].area,reach)

class FloorSpace extends Node3D:
	var targets:={}
	var reception_npc:=Node3D.new()

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func area(key: String,point: Vector3) -> Area3D:
	var node=Area3D.new()
	node.collision_layer=4; node.collision_mask=0
	node.set_meta("campaign_target",key)
	var shape=CollisionShape3D.new(); shape.shape=BoxShape3D.new()
	node.add_child(shape); node.position=point
	root.add_child(node)
	return node

func run():
	var chapter=preload("res://scripts/campaign/chapter_director.gd").new()
	var camera=Camera3D.new(); root.add_child(camera)
	var a=area("door",Vector3(12,0,0))
	var b=area("seat",Vector3.ZERO)
	var leaf=area("door",Vector3.ZERO)
	var hidden=area("hidden",Vector3.ZERO); hidden.collision_layer=0
	var far=area("shelf",Vector3(8,0,0))
	area("unregistered",Vector3.ZERO)
	area("seat",Vector3.ZERO)
	chapter.targets={"door":a,"seat":b,"shelf":far,"hidden":hidden}
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==["door","seat"],"a moving leaf contributes its key, duplicates and inactive areas do not")
	var resizes=[0]
	chapter.aim_near_shape.changed.connect(func(): resizes[0]+=1)
	chapter.nearby_aim_keys(camera,4.6)
	var changed=resizes[0]
	for draw in 8: chapter.nearby_aim_keys(camera,4.6)
	check(changed>0 and resizes[0]==changed,"identical fractional reach does not resize the physics shape every draw")
	a.set_meta("interaction_peers",[a.get_path_to(leaf)])
	var eye=Vector3(2,0,0)
	check(chapter.Reach.may_be_near(a,eye,2.) and chapter.Reach.nearest(a,eye)==Vector3(.5,0,0),"the nearby leaf beats its distant fixed frame")
	var focus=preload("res://scripts/interaction_focus.gd")
	check(is_finite(focus.surface(a,Vector3(.7,0,2),Vector3(.7,0,-2),.24)),"a glance just outside the moving leaf finds its real door")
	var extra=Node3D.new(); leaf.add_child(extra); leaf.move_child(extra,0)
	leaf.get_child(1).shape.size=Vector3(2,1,1)
	check(chapter.Reach.nearest(a,eye)==Vector3(1,0,0),"live box size and child order are not cached")
	chapter.targets.erase("door"); chapter.targets.door=a
	check(chapter.nearby_aim_keys(camera,2.)==["seat","door"],"coincident surfaces follow the live registration order")
	check(chapter.nearby_aim_keys(camera,9.)==["seat","shelf","door"],"growing the query includes the far shelf in order")
	camera.position=Vector3(8,0,0)
	check(chapter.nearby_aim_keys(camera,2.)==["shelf"],"both pose and radius update on the same frame")
	camera.position=Vector3(20,0,0)
	check(chapter.nearby_aim_keys(camera,2.).is_empty(),"empty results do not keep prior hits")
	leaf.position=Vector3(12,0,0); camera.position=Vector3.ZERO
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==["seat"],"a moving leaf leaves the selection without re-registration")
	check(not chapter.Reach.may_be_near(a,eye,2.) and chapter.Reach.nearest(a,eye)==Vector3(11,0,0),"the moved peer and its frame are both outside reach")
	for i in 132: area("extra",Vector3.ZERO)
	await physics_frame; await physics_frame
	check(chapter.nearby_aim_keys(camera,2.)==chapter.targets.keys(),"a saturated overlap query falls back to all targets")
	var knob=area("knob",Vector3(0.,1.3,-2.5))
	var cap=chapter.Reach.first_box(knob)
	cap.shape.size=Vector3(.8,.14,.2)
	knob.scale=Vector3(.5,1.,2.)
	knob.rotation.y=.76
	var left=-knob.global_basis.x.normalized()
	var along=knob.global_basis.z.normalized()
	var center=cap.global_position
	var axis=center+left*.275
	check(chapter.Reach.brushes(knob,axis+along*2.,axis-along,.078),"small miss is forgiven in real metres")
	check(not chapter.Reach.brushes(knob,axis+along*2.,axis-along,.059),"thin live box does not attract beyond its tolerance")
	check(not chapter.Reach.brushes(knob,center+along*2.,center+along*.46,.078),"a surface in front shortens the gesture")
	cap.shape.size.x=1.28
	check(chapter.Reach.brushes(knob,axis+along*2.,axis-along,.01),"a resized surface works without re-registration")
	cap.disabled=true
	check(not chapter.Reach.brushes(knob,axis+along*2.,axis-along,.078),"no invisible pull after pickup")
	await exercise_focus(chapter)
	chapter.free()
	print("AIM_CANDIDATES ",checks," checks ",failures," failures")
	quit(1 if failures else 0)

func exercise_focus(chapter):
	var physical=preload("res://scripts/campaign/physical_items.gd")
	var p=Operator.new(); root.add_child(p); p.position=Vector3(40,0,0)
	p.add_child(p.camera); p.camera.position.y=1.64
	var field=Field.new(); root.add_child(field); field.campaign=chapter; p.game=field
	var eye=p.camera.global_position
	# Put the front face just inside/outside each limit. Even a centred
	# reticle and an overlapping assist halo must not extend the reach.
	var distances={"water_HouseA_0":1.6,"phone":2.5,"access_H_down":2.3,"access_A02_Bathroom_up":2.3}
	for key in distances:
		var depth: float=distances[key]
		var prop=area(key,eye+Vector3.FORWARD*(depth+.08))
		prop.get_child(0).shape.size=Vector3(.4,.6,.2)
		chapter.targets={key:prop}
		await physics_frame; await physics_frame
		check(chapter.Reach.accessible(p,prop) and physical.aimed(p,prop),key+" reachable by surface, not centre")
		prop.position.z-=.04
		await physics_frame; await physics_frame
		check(not chapter.Reach.accessible(p,prop) and not physical.aimed(p,prop),key+" out of hand reach")
		check(chapter.assisted_aim(p,eye,Vector3.FORWARD,{},chapter.Reach.RANGE).is_empty(),key+" no reach bonus from aim assist")
		prop.free()
	# The Q zone is closer than the door under the crosshair. The R tool
	# must still touch this household's actual handle or moving leaf.
	var door=area("home_door",eye+Vector3.FORWARD*2.)
	var peek=area("visitor",eye+Vector3.FORWARD*.8)
	chapter.targets={"home_door":door,"visitor":peek}
	await physics_frame; await physics_frame
	check(physical.aimed(p,door),"the peephole does not eat front-door work")
	check(not physical.aimed(p,door,1.2),"the peephole does not extend hand reach")
	peek.set_meta("campaign_target","HouseB:visitor")
	check(not physical.aimed(p,door),"a neighbour's peephole cannot expose this door")
	peek.set_meta("campaign_target","visitor")
	var block=StaticBody3D.new(); root.add_child(block); block.position=eye+Vector3.FORWARD*1.4
	var panel_shape=CollisionShape3D.new(); panel_shape.shape=BoxShape3D.new()
	panel_shape.shape.size=Vector3(1.,1.,.08); block.add_child(panel_shape)
	await physics_frame; await physics_frame
	check(not physical.aimed(p,door),"a solid between the peephole and door still blocks work")
	block.set_meta("door_target","home_door")
	check(physical.aimed(p,door),"the matching moving leaf counts as its door")
	block.set_meta("door_target","hall_door")
	check(not physical.aimed(p,door),"a different leaf cannot lend its surface")
	block.free(); peek.free(); door.free()
	var face=area("five_repair_worker",eye+Vector3(.01,-.4,-2.))
	face.get_child(0).shape.size=Vector3(.41,.62,.39)
	var worker=Node3D.new(); root.add_child(worker); worker.position=Vector3(40,0,-2)
	chapter.five_day.actors.repair=worker
	var tray=area("tray",eye+Vector3(.21,0,-1.))
	tray.get_child(0).shape.size=Vector3(.2,.2,.2)
	chapter.targets={"tray":tray,"five_repair_worker":face}
	await physics_frame; await physics_frame
	check(chapter.assisted_aim(p,eye,Vector3.FORWARD,{},chapter.Reach.RANGE)=="five_repair_worker","looking at the worker's face beats a nearer off-axis tray")
	check(physical.aimed(p,face,2.5) and not physical.aimed(p,tray,2.5),"host accepts only the same handoff recipient")
	check(not physical.aimed(p,face,1.5),"a head is not extra reach")
	tray.position.x=40
	await physics_frame
	check(physical.aimed(p,tray,2.5) and not physical.aimed(p,face,2.5),"a direct hit beats the person")
	face.position.x=41.
	worker.position.x=40.56
	tray.position.x=40.75
	await physics_frame; await physics_frame
	check(physical.aimed(p,face,2.5),"a near miss beyond the attendant's shoulder finds the workstation")
	worker.position.x=40.9
	check(not physical.aimed(p,face,2.5),"an unrelated glance cannot reach the attendant")
	worker.position.x=40
	tray.position.x=40.21
	worker.hide()
	face.collision_layer=0
	await physics_frame
	check(physical.aimed(p,tray,2.5) and not physical.aimed(p,face,2.5),"11 cm past the edge selects the tray after the handoff closes")
	tray.position.x=40.39
	await physics_frame; await physics_frame
	check(physical.aimed(p,tray,2.5),"a 29 cm miss at arm's length works for the host too")
	var phone=area("phone",eye+Vector3(-.32,0,-1.5))
	phone.get_child(0).shape.size=Vector3(.2,.2,.2)
	chapter.targets.phone=phone
	await physics_frame; await physics_frame
	check(chapter.assisted_aim(p,eye,Vector3.FORWARD,{},chapter.Reach.RANGE)=="phone" and physical.aimed(p,phone,2.5),"the closer edge wins when two expanded margins overlap")
	phone.position.x=39.40
	await physics_frame; await physics_frame
	check(physical.aimed(p,tray,2.5) and not physical.aimed(p,phone,2.5),"compact objects stop attracting beyond their own margin")
	chapter.targets.erase("phone"); phone.free()
	p.yaw=PI
	check(not physical.aimed(p,tray,2.5),"no assistance behind the operator")
	p.yaw=0.
	var floor_space=FloorSpace.new(); root.add_child(floor_space); field.world=floor_space
	floor_space.add_child(floor_space.reception_npc); floor_space.reception_npc.position=worker.position
	tray.remove_meta("campaign_target"); tray.set_meta("interaction","reception")
	floor_space.targets.reception={"area":tray}
	floor_space.reception_npc.hide()
	check(physical.aimed(p,tray),"a near miss works on an unstaffed facility counter too")
	floor_space.reception_npc.show()
	tray.position.x=40.8
	await physics_frame
	check(physical.aimed(p,tray),"the night shift visitor also represents the counter")
	var wall=StaticBody3D.new(); root.add_child(wall); wall.position=eye+Vector3.FORWARD*1.5
	var slab=CollisionShape3D.new(); slab.shape=BoxShape3D.new(); slab.shape.size=Vector3(3,3,.1); wall.add_child(slab)
	await physics_frame; await physics_frame
	check(not physical.aimed(p,tray),"a visible desk cannot borrow the body of a visitor behind a wall")
	wall.free(); worker.free(); face.free(); tray.free()
	var panel=area("panel",eye+Vector3.FORWARD*3.5)
	await physics_frame; await physics_frame
	var end=eye+Vector3.FORWARD*chapter.Reach.LOOK_RANGE
	floor_space.targets={"metro_depart":{"area":panel}}
	check(chapter.Focus.facility(p,eye,end,chapter.Reach.RANGE,true).is_empty(),"reading distance does not extend to the departure control")
	floor_space.targets={"metro_lights":{"area":panel}}
	check(chapter.Focus.facility(p,eye,end,chapter.Reach.RANGE,true)=="metro_lights","train lights are still readable from the platform")
	panel.free()
	var ground=preload("res://scripts/ground_items.gd").new()
	ground.game=field
	p.pitch=-PI*.25
	field.state.ground={"cell":{"at":[40.35,0,-1.55],"region":"facility","item":"battery"}}
	await physics_frame; await physics_frame
	check(ground.target(p)=="cell","a small loose cell can be picked up from a 35 cm miss")
	field.state.ground.case={"at":[40.,0,-1.55],"region":"facility","item":"case"}
	check(ground.target(p)=="case","a directly aimed case beats a nearby cell")
	field.state.ground.erase("case")
	var button=area("terminal",eye+Vector3(0,-.7,-.7))
	await physics_frame; await physics_frame
	check(ground.target(p).is_empty(),"the cell's margin cannot steal a direct terminal click")
	button.free(); p.free(); floor_space.free(); field.free()
