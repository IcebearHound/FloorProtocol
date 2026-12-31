extends RefCounted
## Host-local only. Never accept a mission or a snapshot through the shared
## supply / motion RPC. Build the new story off-line before retiring the old one.
const Rules=preload("res://scripts/campaign/five_day_rules.gd")
const Safe=preload("res://scripts/campaign/developer_safe07.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const CHOICES={"invitation":"excuse","door":"refuse","courier":"reject","donation":"donate","visitors":"reject","broadcast_choice":"wait","power_priority":"power_light"}

static func current(c) -> String:
	var view=c.model.data if c.game.authority else c.public
	return view.five_day.event if Rules.active(view) else Safe.current(c,view)

static func title(key: String) -> String:
	if Rules.catalog().has(key): return Rules.catalog()[key].title
	return Safe.SECTIONS[Safe.group(key)][key]

static func chapter_label(data: Dictionary,key: String) -> String:
	if not Rules.catalog().has(key): return Safe.GROUPS[Safe.group(key)]
	return "第 %d 天 · %s"%[Rules.event_day(Rules.catalog()[key],data.five_day.codes),key]

static func following(c,key: String) -> String:
	return Rules.catalog()[key].next if Rules.catalog().has(key) else Safe.following(c,key)

static func jump(c,source: String,target: String,epoch: int) -> String:
	if not c.game.authority or not c.developer_tools.available(): return "只有房主可以调整主线。"
	if c.game.phase!="playing" or c.failure or c.receiving_boot or c.game.campaign_loading.busy or c.paused: return "当前不能调整主线。"
	if not c.active and (not is_instance_valid(c.facility_story) or not c.facility_story.can_write_rolling_checkpoint()): return "当前无法备份设施进度。"
	if source.is_empty() or epoch!=c.session_clock_epoch or current(c)!=source: return "任务已变化，请重新选择。"
	if not Rules.catalog().has(target) and not Safe.group(target): return "没有这个任务。"
	for id in c.game.players:
		if c.game.network_session.waiting_for_play(id) or not c.member_tokens.has(id): return "请等队员加载完成。"
		if c.developer_tools.teleport.busy(c,c.game.players[id]): return "请先让全队结束乘坐、躲藏或受困状态。"
	var model=c.model
	model.finish_hand()
	c.remember_members(false)
	if not c.active: c.facility_story.capture_snapshot()
	var next=build(c,target)
	if next.is_empty(): return "无法重建 %s 的前置任务，已保留原进度。"%target
	# Save validation is defined on decoded JSON: live stock dictionaries
	# can also contain StringName keys (e.g. the day-two flashlight).
	if not model.valid(JSON.parse_string(JSON.stringify(next,"",true,true))):
		if not model.valid(JSON.parse_string(JSON.stringify(model.data,"",true,true))):
			return "当前进度未通过存档校验，无法备份。未跳转，原存档和备份都保留。"
		return "%s 检查点未通过存档验证，已保留原进度。"%target
	if not model.save_game(model.save_path+".before-jump"): return "无法备份，未跳转。"+model.error
	var shared=c.developer_tools.shared
	var facility=next.stage=="facility"
	var pump=c.game.guidance.prefer_maintenance or source in Safe.PUMP or model.data.route=="maintenance"
	# A new floor needs fresh doors, containers, actors and RNG on every
	# peer. Use the normal round packet before the chapter boot packet.
	if facility or not c.active:
		c.game.start_round(int(next.seed),not facility,facility)
	model.data=next
	model.tv_lamps=[]
	model.watch_link={}
	for id in c.game.players:
		c.phone_power.ensure(id)
		var p=c.game.players[id]
		# Residential jumps reuse the actor nodes. Old action clocks and a
		# teammate's open bag belong to the outgoing session, not the target.
		var hand=p.inventory.snapshot()
		hand.equipped="none"
		p.inventory.restore(hand,float(c.game.state.get("elapsed",0)))
		p.velocity=Vector3.ZERO
	# Use the same scene reset, party clock and reliable arrival handshake as
	# retry. This clears active holds, cutscenes, actors and stale map targets.
	c._boot(model.public_view(),false)
	c.developer_tools.shared=shared
	c.developer_tools.section="任务"
	if Rules.catalog().has(target): place_party(c,target)
	c.public=model.public_view()
	c.remember_members(false)
	model._checkpoint()
	c._send_boot()
	if facility:
		# The platform's reliable arrival must follow the new round and boot.
		Safe.prepare_floor(c,target,pump)
		c.game.hud.notify("已跳转至 "+title(target) if c.facility_story.checkpoint() else "已跳转，但新进度未保存。"+model.error,6)
	elif model.save_game(): c.message("已跳转至 "+title(target))
	else: c.message("已跳转，但新进度未保存。"+model.error)
	return ""

static func build(c,target: String) -> Dictionary:
	if Rules.catalog().has(target): return build_home(c,target)
	if not Safe.group(target): return {}
	var data=build_home(c,"intake") if Rules.active(c.model.data) else c.model.data.duplicate(true)
	if data.is_empty(): return {}
	return Safe.prepare(c,data,target)

static func build_home(c,target: String) -> Dictionary:
	var previous=c.model.data
	var sim=c.State.new()
	sim.begin_five_day(int(previous.seed))
	var data=sim.data
	var f=data.five_day
	f.codes=previous.five_day.codes.duplicate()
	f.world={"actors":{},"cargo":{},"serial":0}
	var host=c.member_tokens[1]
	var online=c.game.players.keys()
	# Only plot effects are projected. No task-completed signals, achievement
	# receipts, hold inputs or personal wallet payments are replayed.
	while f.event!=target and not (target=="intake" and Rules.current(data).next=="intake"):
		if f.event in f.history or not Rules.catalog().has(Rules.current(data).next): return {}
		for task in Rules.current(data).tasks:
			if task.has("group"):
				if CHOICES.get(task.group)!=task.id: continue
				f.branches[task.group]=task.id
			elif not task.required or not Rules.applicable(data,task): continue
			var who={"id":1,"token":host,"online":online,"station":task.station}
			if not prepare_call(sim,task.id,who): return {}
			f.done[task.id]=true
			if f.event=="D4-02" and task.id in ["food","water"]: continue
			Rules.apply_effects(sim,f.event,task.id,who)
		if not Rules.complete(data): return {}
		Rules.advance_event(sim)
	prepare_world(c,data)
	# Retain independent progress (residents, wallets, side jobs, phone,
	# nutrition, home contents). Replace only the main story and its proofs.
	var result=previous.duplicate(false)
	result.erase("checkpoint")
	result=result.duplicate(true)
	result.checkpoint={}
	if previous.stage!="home":
		Safe.clear_later(result)
		result.erase("band_book")
		result.flags.erase("custody_receipt")
		result.custody={}
	result.erase("sleep_scene")
	for key in ["stage","day","clock","five_day","home_tasks","cameras","spiderbot","power"]:
		result[key]=data[key]
	for key in ["terminal_unlocked","five_bath_locked"]: result.flags.erase(key)
	# Close only the doors controlled by this story. A fridge or an unrelated
	# resident's apartment also uses the _open / _angle convention.
	var doors=Rules.OTHER_EXITS+["home_door","hall_door","bath_door","bath_window"]+c.five_day.intrusion.DOORS
	if target=="D4-03": doors.append("bedroom_door")
	for door in doors:
		result.flags.erase(door+"_open")
		result.flags.erase(door+"_angle")
	result.flags.merge(data.flags,true)
	for key in result.evidence.keys():
		if key.begins_with("five_"): result.evidence.erase(key)
	if not world_has_ferry(f): result.evidence.erase("ferry_return")
	result.evidence.merge(data.evidence,true)
	result.revision=int(previous.get("revision",0))+1
	prepare_items(result,host)
	if target=="intake":
		sim.data=result
		sim.connected_members=c.member_tokens
		Rules.advance_event(sim)
	return result

static func prepare_call(sim,task_id: String,who: Dictionary) -> bool:
	var f=sim.data.five_day
	match f.event+"/"+task_id:
		"D2-03/rollcall":
			who.extension=Rules.Forecourt.crew(f)
		"D3-02/visit_line":
			# Start before marking the task done. Advance only the simulated
			# clock to the end of both replies, then connect the original line.
			if not Rules.Visit.ring(sim.data,[0,320]): return false
			f.elapsed=(f.visit_line.start+Rules.Visit.duration(f.visit_line))/1000.0
			who.trial=f.visit_line.serial
			who.circuit=Rules.Visit.original(f)
		_: return true
	return Rules.special_guard(sim,f.event,task_id,who).ok

static func world_has_ferry(f: Dictionary) -> bool:
	return f.world.get("preparation",{}).get("boarding",{}).get("west_front",false)

static func prepare_items(data: Dictionary,owner: String):
	var f=data.five_day
	var ledger=data.physical_items
	# Let the usual one-time flag migration reissue exactly one copy of
	# each plot prop, excluding installed and stored gear.
	var props=Physical.STORY_CUSTODY+["paper_map","tester","strap","repair_pliers"]
	for bag in ledger.bags.values():
		for item in props: bag.erase(item)
	var dropped=ledger.get("ground",{})
	for key in dropped.keys():
		if dropped[key].item in props: dropped.erase(key)
	ledger.erase("migrated")
	if f.event=="D2-04": Physical.bag(data,owner).alley_module=1
	if f.event in ["E-01","E-02"]:
		for item in ["blueprint","plate_rubbing"]: Physical.bag(data,owner)[item]=1

static func prepare_world(c,data: Dictionary):
	var w=c.five_day
	var f=data.five_day
	var world=f.world
	if "D1-03" in f.history:
		var size=w.window.frame_bounds.size
		var measured=c.model.data.five_day.get("world",{}).get("window",{}).get("measurement",[])
		if size.z>0 and size.y>0: measured=[snappedf(size.z,.01),snappedf(size.y,.01)]
		world.window={"broken":true,"boarded":true,"measurement":measured.duplicate(),"clean":"D2-01" in f.history}
	if "D3-01" in f.history:
		world.hospital_visit={"verified":true,"placed":true,"collected":true,"donated":true}
	if "D4-02" not in f.history: return
	# A cold SAFE-07 resume has never mounted the residential adapters.
	var rooms=[]
	for id in c.game.players:
		var room=int(c.Layout.assignment(c,id).room)
		if room not in rooms: rooms.append(room)
	rooms.sort()
	var sites=w.preparation.surveillance.Posts.required(rooms,c.game.players.size())
	for key in sites:
		data.cameras[key]={"battery":120.0,"online":key!="garage" or f.event=="D4-03","installed_at":0.0}
	var screens={}
	for key in w.preparation.boarding.TASKS: screens[key]=true
	world.preparation={"stock_received":true,"ordered_cameras":sites.size(),"installed":sites,"viewed":sites,"boarding":screens,"board_kits":0,"alarm_tested":true,"alarm_energy":100.0,"alarm_seconds":3.0,"alarm_on":false,"backup_connected":true,"backup_seconds":1200.0,"fetch_returned":true,"lure_tested":true}
	data.flags.radio_location="bathroom"
	if c.game.players.size()>1: world.preparation.watch={"D4-02":c.game.players.size()}
	var portions=2*c.game.players.size()
	world.reserve={"gear":{"portable_power":true,"medical_kit":true},"goods":{"bread":portions,"water":portions,"parts":6,"battery":4},"radio_cell":true}
	if f.event in ["D4-03","D4-04"]:
		var dock=w.preparation.robot.DOCK
		data.spiderbot.merge({"owned":true,"paired":true,"packed":false,"position":[dock.x,dock.y,dock.z]},true)
		if f.event=="D4-04": prepare_intruders(c,data,rooms)
	if "D5-01" in f.history and f.event in ["D5-02","D5-03","D5-04"]: world.siege={"deployed":false,"observed":{}}
	if "D5-03" not in f.history: return
	f.items.well_tools=true
	world.well_tools={"mode":"stored","progress":1.0,"holder":0,"token":"","blocked":false}
	world.reserve.gear.well_tools=true
	world.underground={"metro_power":true,"metro_latched":true,"gates":{"metro":0.0,"municipal":0.0},"locks":[0,1,2],"route_read":{}}
	if "D5-04" in f.history:
		data.flags.five_bath_locked=f.event!="E-02"
		if "D5-07" in f.history:
			world.reserve.gear.erase("medical_kit")
			f.items.medical_card=false
		else: world.reserve.gear.merge({"blueprint":true,"plate_rubbing":true,"medical_card":true})
	if "D5-05" in f.history: f.correction_published=true

static func prepare_intruders(c,data: Dictionary,rooms: Array=[]):
	var w=c.five_day
	if rooms.is_empty(): rooms=w.preparation.rooms()
	var f=data.five_day
	var housing={}
	for id in c.game.players: housing[c.member_tokens[id]]=c.Layout.assignment(c,id).duplicate()
	f.world.intrusion={"phase":"bedrooms","rooms":rooms,"night_housing":housing,"frames":[],"captured":[],"shutter_broken":true,"inner_broken":true,"wake_ready":true,"tense":true,"viewed":[],"activated":[]}
	for key in ["shutter","inner"]:
		f.doors[key].damage="forced_frame"
		data.flags[w.reinforcement.DOORS[key]+"_open"]=true
	for room in rooms:
		var at=w.intrusion.POSTS[room]
		f.world.actors["intruder_"+str(room)]={"room":room,"skin":c.RESIDENT_SKINS[room],"position":[at.x,at.y,at.z],"yaw":PI,"phase":"pounding","moving":false,"chasing":false,"target":0,"hit_at":-100.0,"until":0.0}

static func place_party(c,target: String):
	var w=c.five_day
	if target in ["D4-03","D4-04"]: w.preparation.sleep.return_to_beds()
	if target!="E-02": return
	var route=w.evacuation.route.state()
	route.gate_secured=true
	route.erase("steady")
	route.erase("turns")
	var start=w.approach("station_receiver")+Vector3(-2.85,0,-1.37)
	var i=0
	for id in c.game.players:
		var token=c.member_tokens[id]
		route.crossings[token]=3
		route.gate_passed[token]=true
		c.rehouse_player(id,start+Vector3(i%4*.75,0,-floori(i/4.)*.85))
		i+=1
	var pos=start-c.ORIGIN+Vector3.UP*.65
	route.cargo={"mode":"held","holder":c.member_tokens[1],"position":[pos.x,pos.y,pos.z],"crossed":true}
	c.public=c.model.public_view()
	c.equip_owned_item(1,"evac_toolbox")
