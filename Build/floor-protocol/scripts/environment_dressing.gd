extends Node3D

var world: Node3D
var library: RefCounted
var collected_nodes={}
var stock_plates={}
var lockers={}
var fittings={}

func fit_cabinets():
	for key in world.targets:
		if not key.begins_with("hide_"): continue
		var frame=world.layout.frames[key]
		var parts=frame.get_node("../../Details")
		var rig=load("res://scripts/cabinet_rig.gd").new()
		frame.add_child(rig)
		rig.name="QuietBay"
		rig.key=key
		rig.size=Vector3(1.113,2.204,.914)
		rig.inner=AABB(Vector3(-.495,.128,-.84),Vector3(.99,1.98,.818))
		rig.pocket=Vector3(0,.119,-.47)
		rig.approach=Vector3(0,.04,.85)
		rig.eye_height=1.49
		for side in [-1,1]:
			var pivot=Node3D.new()
			pivot.name="Hinge_L" if side<0 else "Hinge_R"
			rig.add_child(pivot)
			pivot.position=Vector3(side*.505,0,.001)
			var leaf=parts.get_node(key+("_left" if side<0 else "_right"))
			leaf.reparent(pivot,true)
			rig.leaves.append({"node":pivot,"side":side,"width":.492})
		lockers[key]=rig
		var signals=preload("res://scripts/shelter_fittings.gd").new()
		rig.add_child(signals)
		signals.build(rig)
		fittings[key]=signals
		world.targets[key]["inside"]=rig.inside_position()
		world.targets[key]["view_yaw"]=rig.view_yaw()

func fit_stores():
	for key in world.targets:
		var area=world.targets[key].area
		if key.begins_with("tape_"):
			collected_nodes[key]=area.get_node("../../Details/"+key+"_cassette")
		elif key.begins_with("supply_"):
			var mount=world.layout.frames[key]
			var index=int(key.trim_prefix("supply_"))
			collected_nodes[key]=mount
			if index in [6,9]:
				# A fuse is a mechanical pull-out, never a second chest.
				stock_plates[key]={"cell":index}
				continue
			var carrier=preload("res://scripts/campaign/safe07_dispatch_case.gd").new()
			mount.add_child(carrier)
			carrier.install(mount.get_node("../.."),index,area)
			stock_plates[key]={"carrier":carrier,"face":carrier.label,"cell":index}

func _process(_delta):
	if not world or world.game.state.is_empty(): return
	var s=world.game.state
	for key in lockers:
		var rig=lockers[key]; var goal=0.0; var occupant=0
		for p in world.game.players.values():
			if p.hidden and p.hide_key==key:
				occupant=p.peer_id; goal=1.0 if p.hide_cabinet.get("phase","") in ["enter_open","enter","exit_open","exit"] else rig.closed_gap()
		var check={}
		if occupant!=0 and is_instance_valid(world.game.lockers):
			check=world.game.lockers.check_for(world.game.players[occupant])
			if check.get("stage","")=="opening":
				var pull=world.game.lockers.FORCE-float(check.until)+s.elapsed
				goal+=smoothstep(0.,world.game.lockers.FORCE,pull)*.28+.016*sin(pull*31.)
		if fittings.has(key): fittings[key].sync(occupant!=0,check,s.get("elapsed",0.))
		rig.advance(goal,_delta,occupant)
	for key in collected_nodes:
		var opened=s.get("searched",{}).has(key) if key.begins_with("supply_") else s.get("tapes",[]).has(key)
		if key.begins_with("tape_"): collected_nodes[key].visible=not opened
		else:
			var items: Dictionary=s.get("containers",{}).get(key,{}).get("items",{})
			var count=0
			for value in items.values(): count+=int(value)
			var fuse=int(items.get("fuse",0))
			var box_name="保险丝箱" if key in ["supply_6","supply_9"] or fuse>0 else "物资箱"
			world.targets[key].title=(box_name+" · E 存取 · %s 份" % count) if opened else box_name+" · 按住 E 搜索"
			if stock_plates[key].has("carrier"):
				stock_plates[key].carrier.sync(world.game,_delta,opened,items)
	world.targets.valve.title="冷却阀 · 按住 E 排障" if s.get("overheat",false) else "冷却阀 · 温度正常"
	world.targets.medical_station.title="应急稳定站 · 剩余 %s 份" % s.get("medical_uses",0)
	for i in range(5):
		var key="tape_"+str(i)
		world.targets[key].title="交接录音 · 已封存" if s.get("tapes",[]).has(key) else "交接录音 · 按住 E 封存"
