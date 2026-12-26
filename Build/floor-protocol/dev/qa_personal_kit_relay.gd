extends "res://dev/qa_crew_relay.gd"
## Three independent games. Stage the chapter and approach, not the inputs or
## transactions: every take, draw and loan goes through a guest's real E key.
const Items=preload("res://scripts/campaign/physical_items.gd")
var borrower=0
var collector=0

func stage_repair():
	var w=c.five_day
	var f=c.model.data.five_day
	for key_name in ["wifi_check","data_pack","repair_sms","ask","slip","callback","admit"]: f.done[key_name]=true
	var rig=c.wardrobe.cabinets.rig(w.repair_tool.CABINET)
	c.wardrobe.cabinets.write_state(rig.key,{"open":true})
	var at=rig.exit_position()-c.ORIGIN+rig.global_basis.x*.65
	w.spawn_actor("repair",2,at,"repairing")
	f.world.actors.repair.yaw=rig.view_yaw()
	w.actor_node("repair",f.world.actors.repair)
	w.commit()

func stage_counter():
	var w=c.five_day
	w.Rules.enter(c.model,"D2-02")
	w.initialize_event()
	w.commit()

func approach(person: int,key_name: String,label: String) -> bool:
	if not check(c.targets.has(key_name),"exists: "+key_name): write("abort"); return false
	var target=c.targets[key_name]
	if host:
		var pawn=game.players[person]
		var positions=[target.get_parent().to_global(target.get_meta("approach",target.position))]
		for offset in [Vector3(0,0,1.1),Vector3(.65,0,1),Vector3(-.65,0,1),Vector3(0,0,-1.1),Vector3(1.2,0,0),Vector3(-1.2,0,0)]:
			positions.append(target.global_position+offset-Vector3.UP*1.25)
		var found=false
		for spot in positions:
			pawn.position=spot; pawn.target_pos=spot
			var look_at=target.global_position-(spot+Vector3.UP*1.64)
			pawn.yaw=atan2(-look_at.x,-look_at.z)
			pawn.pitch=atan2(look_at.y,Vector2(look_at.x,look_at.z).length())
			if Items.aimed(pawn,target,2.2) and c.Reach.accessible(pawn,target,2.2):
				found=true; break
		if not check(found,"real unobstructed approach: "+label): write("abort"); return false
		print("KIT_APPROACH ",label," ",pawn.position-c.ORIGIN," target=",target.global_position-c.ORIGIN)
		c._restore_pose.rpc_id(person,pawn.position)
		write("stage-"+label)
	if not await wait_for(func():return marked("stage-"+label),"staged "+label,15.): return false
	if p.peer_id==person:
		if not await wait_for(func():return p.position.distance_to(target.global_position)<3.5,"arrived "+label,6.): return false
	await step(46)
	return await join_at(label)

func action(key_name: String,quick: bool=false) -> bool:
	var target=c.targets[key_name]
	if quick:
		# Reproduce a press that beats the next unreliable 10 Hz pose.
		await point_at(target)
		p.yaw+=PI
		await step(19)
		c.net_clock=-.45
		look(p,target)
		await step(3)
	else:
		await point_at(target)
	print("KIT_AIM ",side," ",key_name," actual=",c.aim()," hint=",c.prompt.text," pos=",p.position-c.ORIGIN," target=",target.global_position-c.ORIGIN," blocked=",game.ui_block)
	if not check(c.aim()==key_name,"the guest is aiming at "+key_name): write("abort"); return false
	await take()
	print("KIT_RESULT ",side," ",key_name," notice=",c.notice.text," equipped=",p.inventory.equipped)
	return true

func play_scene():
	p=game.local_player
	game.pointer.engaged=true
	for id in game.roster:
		if game.roster[id].name=="路遥": borrower=id
		if game.roster[id].name=="小满": collector=id
	if not check(borrower>1 and collector>1 and borrower!=collector,"independent guests"): return
	var w=c.five_day
	var tool=w.repair_tool
	await step(20)
	for body in game.players.values():
		check(body.inventory.amount("repair_pliers",body)==1,"one pair in each initial bag")
	check(c.campaign_inventory.contents().get("repair_pliers",0)==1 and not c.targets.has("five_repair_pliers") and not tool.visual.visible,"bag not shelf")
	if not await join_at("kit"): return
	if host: stage_repair()
	if not await wait_for(func():return c.targets[tool.WORKER].collision_layer==4,"repairer at the open cabinet",30.):
		print("KIT_STATUS ",c.public.five_day.world.repair_tool," phase=",c.public.five_day.world.actors.get("repair",{}).get("phase","")," door=",c.wardrobe.cabinets.rig(tool.CABINET).opening)
		return
	if not await join_at("open"): return
	if not await approach(borrower,tool.WORKER,"worker"): return
	if p.peer_id==borrower:
		if not await action(tool.WORKER): return
		if not await wait_for(func():return p.inventory.equipped=="repair_pliers" and not p.inventory.busy(p),"guest draws personal tool",4.): return
		if not await action(tool.WORKER): return
	if not await wait_for(func():return c.public.five_day.world.repair_tool.mode=="repairing","guest handoff",6.): return
	check(c.public.five_day.world.repair_tool.operator==borrower,"loan credited to guest")
	for body in game.players.values():
		check(body.inventory.amount("repair_pliers",body)==(0 if body.peer_id==borrower else 1),"only the operator lends a tool")
	if not await wait_for(func():return c.public.five_day.done.has("pliers"),"repair completes",35.): return
	check(p.inventory.amount("repair_pliers",p)==1 and not tool.visual.visible,"tool returned to bag")
	if not await join_at("repaired"): return
	if host: stage_counter()
	if not await wait_for(func():return c.public.five_day.event=="D2-02","arrived at the laundry",10.): return
	await step(18)
	if not await approach(collector,w.physical_key("laundry_counter"),"laundry"): return
	if p.peer_id==collector:
		if not await action(w.physical_key("laundry_counter"),true): return
	if not await wait_for(func():return c.public.five_day.done.has("ticket"),"guest takes the ticket in the turn frame",12.): return
	for body in game.players.values():
		for item in ["laundry_ticket","dirty_sheet"]:
			check(body.inventory.amount(item,body)==(1 if body.peer_id==collector else 0),"personal guest grant: "+item)
	if host:
		var saved=JSON.parse_string(FileAccess.get_file_as_string(c.model.save_path))
		check(Items.valid(saved) and Items.owned(saved,collector).get("laundry_ticket",0)==1 and Items.owned(saved,1).get("laundry_ticket",0)==0,"saved under the actual guest")
	await join_at("done")
