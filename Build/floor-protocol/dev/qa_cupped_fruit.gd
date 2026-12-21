extends "res://dev/qa_carton_grip.gd"
## Measure the rendered fingertips and the weight-bearing part of the palm
## separately. The four linked finger bones of a mitt also drive its heel.
const Cup=preload("res://scripts/campaign/cupped_fruit.gd")
func run():
	var keys=[]
	for spec in preload("res://scripts/cast.gd").employees():
		if "--sample" in OS.get_cmdline_user_args() and spec.key.get_file() not in ["Character_07","Character_20_Female_Police","Character_29_Female","Character_41_Female","Character_Male_34"]:continue
		keys.append(spec.key)
	var fruit=Node3D.new();root.add_child(fruit)
	for key in keys:
		var carrier=Carrier.new()
		root.add_child(carrier)
		carrier.position=Delivery.ORIGIN+Vector3(-7,.504,-22)
		carrier.inventory.equipped=""
		var actor=preload("res://scripts/staff_avatar.gd").new()
		carrier.add_child(actor); carrier.avatar=actor
		actor.build(false,3,key); actor.rotation.y=PI
		actor.set_process(false)
		var rig=actor.skeleton
		var e=preload("res://scripts/actor_equipment.gd").new()
		rig.add_child(e); e.build(carrier,rig)
		e.active=false; e.set_process(false)
		for index in 3:
			var grip=Cup.new()
			for t in [.23,.93,1.347]:
				actor.animation.play("motion/carry_idle")
				actor.animation.pause()
				actor.animation.seek(t,true); actor.animation.advance(0)
				grip.pose(e,carrier,{"time":t,"station":Cup.Fruit.TARGETS[index],"source":actor.to_global(Vector3(-.08,1.011,.58))})
				grip.attach(e,carrier,fruit)
				var shape=e.palm_points("right",e.world_pose(e.chains.right.hand).basis.orthonormalized()*e.palms.right.frame)
				var nearest=INF
				var near=0
				var touch=Vector3.ZERO
				for v in shape:
					var d=v.distance_to(grip.pad)-grip.radius*.925
					if d<nearest: nearest=d; touch=v
					if d<.005:near+=1
				var mouth=grip.center.distance_to(grip.lip)
				var row={"key":key,"t":t,"i":index,"nearest":nearest,"heel":grip.palm_gap,"lips":mouth,"near":near,"type":e.grip_pose.hand_type,"pad":grip.pad,"point":touch}
				rows.append(row)
				if absf(nearest)>.004 or grip.palm_gap>.016 or grip.palm_gap<-.01 or (t==.93 and absf(mouth-grip.radius)>.015):
					failures.append(row)
					if failures.size()<=4:print("CUP_MISS ",row)
		carrier.free()
	fruit.free()
	if not folder.is_empty():
		var file=FileAccess.open(folder.path_join("palms.json"),FileAccess.WRITE)
		file.store_string(JSON.stringify(rows)); file.close()
	print("CUP_TEST ",keys.size()," rigs ",rows.size()," grips ",failures.size()," misses")
	quit(0 if keys.size()>0 and failures.is_empty() and rows.size()==9*keys.size() else 1)
