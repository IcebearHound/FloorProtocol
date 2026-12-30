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
		if person==1: c._restore_pose(pawn.position)
		else: c._restore_pose.rpc_id(person,pawn.position)
		write("stage-"+label)
	if not await wait_for(func():return marked("stage-"+label),"staged "+label,15.): return false
	if p.peer_id==person:
		if not await wait_for(func():return p.position.distance_to(target.global_position)<3.5,"arrived "+label,6.): return false
	await step(46)
	return await join_at(label)

func action(key_name: String,quick: bool=false) -> bool:
	var target=c.targets[key_name]
	if quick:
		# Reproduce a press that beats the next periodic pose.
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
	if OS.get_environment("FLOOR_PROTOCOL_KIT_LAUNDRY")=="1":
		if not await join_at("ticket-in-hand") or not await laundry_round(): write("abort"); return
	await join_at("done")

# Opt into the full three-resident path on all three processes. No grants,
# direct room starts, host-side choice injection or accelerated cycle.
func laundry_round() -> bool:
	var w=c.five_day
	var air=w.air
	var washer=w.physical_key("laundry_washer")
	var dryer=w.physical_key("laundry_dryer")
	if not await approach(collector,washer,"wash"): return false
	if p.peer_id==collector:
		if p.inventory.equipped!="dirty_sheet" and not await action(washer): return false
		if not await wait_for(func():return p.inventory.equipped=="dirty_sheet" and not p.inventory.busy(p),"collector drew the deposit",6.): return false
		if not await action(washer): return false
	if not await wait_for(func():return c.public.five_day.done.has("load"),"one deposit",10.): return false
	if not await approach(collector,dryer,"canvas"): return false
	if not await wait_for(func():return not w.laundry.Rhythm.running(c.public),"real cycle stopped",20.): return false
	if p.peer_id==collector and not await action(dryer): return false
	if not await wait_for(func():return c.public.five_day.done.has("cloth"),"one shared canvas",10.): return false
	# Keep a rendered witness in the aisle: the host watches both guests,
	# then the second guest takes that place for the host's turn.
	if not await approach(1,dryer,"witness-beside-dryer"): return false
	var seen=[]
	for resident in [collector,borrower,1]:
		var witness=borrower if resident==1 else 1
		if not await approach(resident,washer,"intake-"+str(resident)): return false
		if p.peer_id==witness: await point_at(c.targets[washer])
		if not await join_at("watching-"+str(resident)): return false
		if p.peer_id==resident and not await action(washer): return false
		if not await wait_for(func():return air.drums.has(resident),"04 pulled "+str(resident),10.): return false
		if not check(p.submerged==(p.peer_id==resident) and (air.occupant==p)==p.submerged,"only the reader has the private lens"): return false
		if p.peer_id==resident:
			if not await wait_for(func():return not air.dip.is_empty() and air.dip.t>=air.Stage.FALL,"door controls live",12.): return false
			if air.dip.dry!=1: await take(KEY_A if air.dip.dry==0 else KEY_D)
			await take()
		else:
			if p.peer_id==witness:
				if not await wait_for(func():return air.poses.has(resident) and air.poses[resident].age>=.76,"witness at the porthole",7.): return false
				check(not is_instance_valid(air.stage),"witness keeps the street camera")
				await shot("laundry-witness-"+str(seen.size()+1))
			if not await wait_for(func():return air.poses.has(resident) and air.poses[resident].age>=1.25,"witness sees the body taken",8.): return false
			check(game.players[resident].avatar.global_basis.x.length()<.05,"no standing double in the aisle")
			if p.peer_id==witness:
				var toward=game.players[resident].global_position+Vector3.UP*1.23-p.camera.global_position
				p.yaw=atan2(-toward.x,-toward.z)
				p.pitch=atan2(toward.y,Vector2(toward.x,toward.z).length())
				await step(3)
				check(Items.peer_target(c,p)!=resident,"cannot hand an item to the invisible resident")
		if not await wait_for(func():return not air.drums.has(resident) and Items.owned(c.public,resident).get("returned_coat",0)==1,"personal return",20.): return false
		seen.append(resident)
		if not check(c.public.five_day.world.laundry.taken.size()==seen.size(),"one claim per identity"): return false
		for id in game.players:
			var kit=Items.owned(c.public,id)
			check(kit.get("returned_coat",0)==(1 if id in seen else 0) and kit.get("cloth",0)==(1 if id==collector else 0) and kit.get("wedge",0)==0,"personal coats, one canvas, no wedges")
		if seen.size()<3:
			if not check(not c.public.five_day.done.has("coat") and w.interaction.primary(washer).is_empty()==(p.peer_id in seen),"the next resident must use their own E"): return false
			if not await approach(resident,dryer if resident==borrower else w.physical_key("laundry_counter"),"aside-"+str(resident)): return false
	if not await wait_for(func():return c.public.five_day.done.has("coat") and c.public.five_day.world.get("backwash")=="dry","all three returns unlock the counter",8.): return false
	print("LAUNDRY_RETURNS side=",side," count=",seen.size())
	return true
