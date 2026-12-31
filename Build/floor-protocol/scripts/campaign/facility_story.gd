extends Node
## Campaign-only facilities reuse the normal hold, storage and route UI.
var game
var chapter
var scene: Node3D
var landing: Node3D
var custody: Node3D
var medical: Node3D
var transfer_print: Node3D
var save_clock=0.0
var task_pending=false
var injury_pending=false
const Review=preload("res://scripts/campaign/review_book.gd")
var leaves={}
var cooldown=0.
var live_departures={}
const Hunt=preload("res://scripts/exposure_hunt.gd")
const Retry=preload("res://scripts/campaign/facility_retry.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const SlidingDoor=preload("res://scripts/sliding_door.gd")
const Counterfoil=preload("res://scripts/campaign/safe07_underprint.gd")
const Address=preload("res://scripts/campaign/section_relocation.gd")
const Print=preload("res://scripts/campaign/transfer_print.gd")
const Band=preload("res://scripts/campaign/replacement.gd")
# Each reach is authored relative to a surveyed fitting, not the floor origin.
const TARGETS={
	"supply_campaign":"deposit",
	"campaign_manifest":"manifest",
	"campaign_service":"fallback",
	"campaign_neighbor":"neighbor"
}

func setup(arriving_car=null):
	if DisplayServer.get_name()!="headless":
		preload("res://scripts/campaign/night_uniform.gd").prepare()
	scene=load("res://scenes/campaign_facilities.tscn").instantiate(); game.world.add_child(scene)
	for key in TARGETS:
		var prop=scene.get_node(key)
		prop.global_transform=game.world.layout.frames[TARGETS[key]].global_transform*prop.transform
	landing=preload("res://scripts/campaign/facility_dispatch.gd").new()
	scene.add_child(landing); landing.build(chapter,arriving_car)
	custody=preload("res://scripts/campaign/facility_custody.gd").new()
	scene.add_child(custody); custody.build(chapter,scene)
	medical=game.world.terminals.medical_station.cabinet
	medical.enter_shift()
	var desk=preload("res://scripts/campaign/transfer_desk.gd").new()
	scene.add_child(desk); desk.build(game)
	transfer_print=desk.photo
	for key in TARGETS:
		var area=scene.get_node(key)
		game.world.targets[key]={"area":area,"position":area.global_position,"title":area.get_meta("title")}
	game.world.targets.campaign_manifest["reach"]=2.15
	if game.authority:
		project_bands()
		for p in game.players.values(): chapter.vitals.bind(p,chapter.member_tokens.get(p.peer_id,""))
		game.state["campaign_mode"]=true
		game.state["campaign_manifest"]=false
		game.state["campaign_help"]=false
		game.state["campaign_route"]="elevator"
		preload("res://scripts/campaign/double_entry.gd").begin(game.state,chapter.public.code)
		var items={"battery":mini(10,int(chapter.public.custody.get("battery",0))),"aid":mini(8,int(chapter.public.custody.get("aid",0))),"lure":mini(3,chapter.public.cameras.size()),"tool":mini(3,int(chapter.public.custody.get("parts",0)))}
		game.state.containers.supply_campaign={"items":items,"revision":0}
		game.state.loot.supply_campaign="battery"
		game.state["campaign_neighbors"]=chapter.public.saved_neighbors.duplicate()
		game.state["campaign_evidence_count"]=chapter.public.evidence.size()

# Project the admission book onto current peers, never the reverse. In
# particular an absent patient's card stays on the negative and the reader.
func project_bands():
	if not game.authority: return
	var online={}
	for peer in chapter.member_tokens:
		if game.players.has(peer): online[peer]=chapter.member_tokens[peer]
	game.state.wristbands=Band.project(chapter.model.data,online,game.roster)
	game.state.replacement=Band.public_card(chapter.model.data)
	if game.subway.active() and not game.subway.frozen():
		game.subway.pulse.retain_online(game.state.metro,online)

# The archive and the phone share the local observer's frame. Looking at
# the photo, then letting go early, does not file the transfer sheet.
func manifest_frame() -> Texture2D:
	if not game.state.get("campaign_manifest",false) or not is_instance_valid(transfer_print): return null
	var tape=transfer_print.still
	return tape.get_texture() if is_instance_valid(tape) else null

func dispose():
	if is_instance_valid(landing): landing.detach()
	if is_instance_valid(medical): medical.detach()
	if is_instance_valid(chapter): chapter.phone_facility.leave_station()
	for key in TARGETS: game.world.targets.erase(key)
	if is_instance_valid(scene): scene.queue_free()
	queue_free()

func route_ready() -> bool:
	return game.state.get("power_done",false) and game.state.get("wing_relays",{}).get("relay_pump",false) and game.state.get("campaign_manifest",false)

func hold(p,key: String,delta: float) -> bool:
	if not key.begins_with("campaign_"): return false
	if (key=="campaign_manifest" and game.state.get("campaign_manifest",false)) or (key=="campaign_neighbor" and game.state.get("campaign_help",false)):
		p.hold_progress=0
		return true
	if not TARGETS.has(key) or not game._near(p,key): p.hold_progress=0; return true
	if key=="campaign_service" and route_ready() and Counterfoil.hold_departure(game,p):
		p.hold_progress=0.
		return true
	p.hold_progress+=delta
	if p.hold_progress<(Print.EXPOSURE if key=="campaign_manifest" else 3.): return true
	p.hold_progress=0
	if key=="campaign_manifest":
		if not game.state.get("campaign_manifest",false):
			game.state.campaign_manifest=true
			game.task_complete("核对转运原始名单",p.peer_id)
			var finding="转运名单核对完毕，%s 条证据已归档。"%chapter.public.evidence.size()
			if chapter.public.evidence.has("morning_bowl"): finding=Band.label(game.state)+"　08:20 的碗底已经有圈了。"
			elif chapter.public.evidence.has("morning_stub"): finding=Band.label(game.state)+"　另一半餐票，撕口对上了。"
			game.broadcast_sound("record",game.world.targets.campaign_manifest.position)
			game.broadcast(finding,3.8)
	elif key=="campaign_neighbor":
		if chapter.public.saved_neighbors.is_empty(): game.notify_player(p.peer_id,"这里没有你曾接纳的熟人。转运原件仍在 B1 交档厅的 02 复核窗。",5); return true
		var neighbors=chapter.public.saved_neighbors.size()
		var seconds=60+15*neighbors
		var drawer=game.state.containers.supply_campaign
		var kits=preload("res://scripts/campaign/facility_care.gd").support_kits(drawer.items,neighbors)
		if kits>0:
			drawer.items["aid"]=int(drawer.items.get("aid",0))+kits
			drawer["revision"]=int(drawer.get("revision",0))+1
		game.state.campaign_help=true; game.state.remaining+=seconds
		game.task_complete("联系邻居支援",p.peer_id)
		var delivery="B-07 补了 %d 包急救用品。"%kits if kits>0 else "B-07 没有新增药包。"
		game.broadcast("邻居接通了后方，接应会多等 %d 秒。"%seconds+delivery,8)
	elif key=="campaign_service":
		if not route_ready(): game.notify_player(p.peer_id,"维护路线需要：恢复主配电、完成泵房隔离与泄压并重启旁路、在 B1 的 02 复核窗核对转运名单。",8); return true
		for ally in game.players.values():
			if game.network_session.waiting_for_play(ally.peer_id):
				game.notify_player(p.peer_id,"等同伴进入设施后，再呼叫接应。",4)
				return true
			if ally.captured or ally.downed or ally.hidden or ally.death_until>game.state.elapsed or Passage.lane(game.state,ally)>=0 or game.world.layout.at(ally.position).id!="fallback":
				game.notify_player(p.peer_id,"接应已核实。请救回同伴，全员到 B3 备用出口的红电话旁集合。",6); return true
		game.state.campaign_route="maintenance"; chapter.model.data.route="maintenance"
		game.subway.begin()
		game.task_complete("从维护出口撤至站台",p.peer_id)
	checkpoint()
	return true

# Only durable, token-owned records survive a process restart. In-flight UI
# commands and input packets are intentionally never restored.
const PLAYER_FIELDS=Review.Facility.PLAYER_FIELDS
const VECTOR_FIELDS=Review.Facility.VECTORS

func can_record_rolling_party() -> bool:
	# The rolling world snapshot and its identity rows must stay coherent,
	# including when vitals remembers the final downed player immediately.
	return game.players.is_empty() or game.players.values().any(func(member): return not member.downed)

func player_record(p) -> Dictionary:
	var record={"counts":p.supplies.duplicate(true),"tape_ids":p.inventory.tape_ids.duplicate(),"equipped":p.inventory.equipped}
	record["section_revision"]=Address.V
	# Registration is durable for this transfer; a half-read carriage is not.
	if game.subway.active() and game.subway.Pulse.signed_in(game.state.metro,p):
		record["platform_signed"]=true
	Passage.remember_water(game.state,p.peer_id,record)
	var lane=Passage.lane(game.state,p)
	if lane>=0: record["walk"]=lane
	if lane==Passage.STAFF:
		var steps=game.state.imprints.sounding.readers.get(p.peer_id,{})
		if not steps.is_empty(): record["steps"]=steps.duplicate()
	if p.hidden: record["shelter"]=game.expedition.cabinets.save(p)
	# On disconnect the actor leaves with the peer, but the clock keeps
	# running. Only its owner can resume the unspent time on a new peer ID.
	var deadline=Hunt.find(game.state,p.peer_id).get("pursuit_end",p.exposure_resume_until)
	if deadline>game.state.elapsed and not p.downed and not p.captured: record["pursuit_end"]=deadline
	for key in PLAYER_FIELDS: record[key]=p.get(key)
	for key in VECTOR_FIELDS:
		var v=p.get(key); record[key]=[v.x,v.y,v.z]
	return record

func should_keep_departure_live(id: int) -> bool:
	# Removing the last standing guest leaves no one able to commit a new
	# rolling world. Never write their newer stock into the older world file.
	var player=game.players.get(id)
	return game.phase=="playing" and not game.subway.frozen() and is_instance_valid(player) and not player.downed and game.players.size()>1 and game.players.values().all(func(ally):return ally==player or ally.downed)

func keep_departure_live(id: int):
	if not chapter.member_tokens.has(id): return
	live_departures[chapter.member_tokens[id]]=player_record(game.players[id])

func remember_player(id: int):
	if not can_record_rolling_party(): return
	if not game.players.has(id) or not chapter.member_tokens.has(id): return
	var p=game.players[id]; var token=chapter.member_tokens[id]
	if not chapter.model.data.has("facility_players"): chapter.model.data.facility_players={}
	var record=player_record(p)
	chapter.model.data.facility_players[token]=record
	if not chapter.model.data.has("members"): chapter.model.data.members={}
	chapter.model.data.members[token]={"identity":game.roster[id].duplicate(true),"stage":"facility","position":record.position}

func can_write_rolling_checkpoint() -> bool:
	# Keep the last playable rolling snapshot. A single downed member still
	# belongs in the save if a teammate can continue or come to their aid.
	return game.authority and game.phase=="playing" and not game.subway.frozen() and can_record_rolling_party()

func task_completed():
	# A task may still owe the carrier, reward or timer part of its change.
	# Preserve event order now, commit the whole transaction before combat.
	Retry.record(game.state)
	task_pending=true

func retry_at_refuge():
	var title=Retry.regroup(game)
	# The muster ends the failed shift's alarms for absent identities too.
	# Otherwise a teammate's next hunt can wake a parked pursuit on rejoin.
	var online=chapter.member_tokens.values()
	for records in [chapter.model.data.get("facility_players",{}),live_departures]:
		for token in records:
			if token in online: continue
			var row=records[token]
			row.erase("pursuit_end")
			if row.get("exposure",0.)>=100.: row["exposure_spent"]=true
	if not checkpoint():
		game.broadcast("已在%s集合，但进度保存失败。请稍后再保存。"%title,6)
		return
	game.broadcast("安全点 · %s　保护 %d 秒"%[title,int(Retry.GRACE)],4)

func shelf_due(s: Dictionary,mark: String) -> bool:
	if mark.is_empty(): return false
	if not leaves.has(mark): return true
	# The glass can be reached before all three machines. Upgrade just once,
	# with the real ninth call and clock work, while still free to decide.
	return mark=="desk" and not leaves.desk and Counterfoil.solved(s)

# Until the breaker is live, a parked fuse blocks both ways out. Move only
# the offline share of the carried stock, never a fitted or dropped tube.
# Keep the searched flag: another player can already have the drawer open.
func return_parked_fuses(s: Dictionary) -> bool:
	var carried=int(s.get("team_fuses",0))
	if carried<=0 or s.get("fuses_installed",false) or s.get("power_done",false): return false
	var records=chapter.model.data.get("facility_players",{})
	var online=chapter.member_tokens.values()
	var missing=carried
	for token in online:
		missing-=int(records.get(token,{}).get("counts",{}).get("fuse",0))
	if missing<=0: return false
	# Prefer the two real racks. They double as storage after first use;
	# if both are full, any other supply drawer can hold the same item.
	var destinations=[]
	for key in ["supply_6","supply_9"]+s.containers.keys():
		if key in destinations or not s.containers.has(key): continue
		var stock=s.containers[key].items
		if stock.get("fuse",0)>0: continue
		var used=0
		for n in stock.values(): used+=int(n)
		if used<game.storage.CAPACITY: destinations.append(key)
		if destinations.size()>=missing: break
	for token in records:
		if online.has(token): continue
		var row=records[token]
		while row.get("counts",{}).get("fuse",0)>0 and not destinations.is_empty():
			var drawer=s.containers[destinations.pop_front()]
			drawer.items.fuse=1
			drawer.revision+=1
			row.counts.fuse-=1
			if row.counts.fuse==0 and row.get("equipped")=="fuse": row.equipped="none"
			s.team_fuses-=1
	return s.team_fuses!=carried

# The pre-jump backup needs the same live world, not the last autosave.
# Capturing it must not publish a review page or rotate the primary save.
func capture_snapshot() -> Dictionary:
	if game.state.get("metro",{}).get("stage","floor")=="floor": Retry.record(game.state)
	chapter.model.data["facility_peers"]={}
	for id in chapter.member_tokens:
		if not game.players.has(id): continue
		chapter.model.data.facility_peers[str(id)]=chapter.member_tokens[id]
		remember_player(id)
	chapter.model.data["facility_runtime"]=Marshalls.raw_to_base64(var_to_bytes({"metro_truth":game.subway.truth,"rng_state":game.rng.state,"director_automatic":game.director.automatic,"monsters_automatic":game.monsters.automatic}))
	# Once play becomes recordable again, world debits and parked bags can
	# move together. Before this gate only the live server sees these rows.
	if not live_departures.is_empty():
		if not chapter.model.data.has("facility_players"): chapter.model.data.facility_players={}
		for token in live_departures: chapter.model.data.facility_players[token]=live_departures[token]
	return_parked_fuses(game.state)
	var snapshot=game.state.duplicate(false)
	snapshot.erase("wristbands")
	snapshot.erase("replacement")
	chapter.model.data["facility_snapshot"]=Marshalls.raw_to_base64(var_to_bytes(snapshot))
	return snapshot

func checkpoint() -> bool:
	injury_pending=false
	if not can_write_rolling_checkpoint(): return false
	# A failed disk write must not become a synchronous retry every tick.
	var saving_task=task_pending
	task_pending=false
	var snapshot=capture_snapshot()
	if not chapter.model.save_game():
		if saving_task: game.hud.notify("任务已完成，但进度保存失败。请稍后再保存。",6)
		else: game.hud.notify("进度保存失败。"+chapter.model.error,7)
		return false
	live_departures.clear()
	var mark=Review.section(snapshot)
	if shelf_due(snapshot,mark):
		var improved=leaves.has(mark)
		leaves[mark]=mark!="desk" or Counterfoil.solved(snapshot)
		# Retract the spring-loaded proposal in the carbon copy, not on the
		# live desk. The public band and secret platform truth restore as usual.
		Counterfoil.reset_transient(snapshot)
		var sheet=chapter.model.data.duplicate(false)
		sheet.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(snapshot))
		if not Review.keep(chapter.model,mark,JSON.stringify(sheet,"",true,true).to_utf8_buffer(),improved):
			game.hud.notify("存档已留。复查页没印出来。",4.)
	return true

func restore_member(id: int,token: String,live_reconnect: bool=false) -> bool:
	if not game.authority or not game.players.has(id): return false
	if live_reconnect:
		project_bands()
		var mapping={0:0}
		for peer in game.players: mapping[peer]=peer
		for peer in chapter.member_tokens:
			if chapter.member_tokens[peer]==token: mapping[peer]=id
		remap_peers(game.state,mapping)
	var record=chapter.model.data.get("facility_players",{}).get(token,{})
	if live_reconnect and live_departures.has(token):
		record=live_departures[token]
		live_departures.erase(token)
	game.players[id].health=game.players[id].max_health(); game.players[id].hurt_until=0
	if record.is_empty():
		# A late joiner must arrive at the current region, including the platform.
		if game.subway.active():
			var p=game.players[id]; p.position=Vector3(-5,0,43); p.target_pos=p.position; p.last_safe=p.position; p.position_revision+=1
		return false
	var p=game.players[id]
	if game.subway.active() and record.get("platform_signed")==true:
		game.state.metro.verified["p"+str(id)]=true
	# Counts alone don't identify the originals: team evidence is shared
	# but only the recorded owner may hand over or replay a physical tape.
	var inventory=preload("res://scripts/inventory.gd").new().snapshot()
	inventory.counts.merge(record.counts,true)
	for tape in record.get("tape_ids",[]):
		if tape in game.state.get("tapes",[]) and not inventory.tape_ids.has(tape): inventory.tape_ids.append(tape)
	inventory.equipped=record.get("equipped",inventory.equipped)
	p.inventory.restore(inventory,float(game.state.elapsed))
	if not p.inventory.available(p.inventory.equipped,p): p.inventory.equipped="none"
	p.remove_meta("physical_container")
	p.storage_key=""
	p.rescue_left=chapter.vitals.Life.WINDOW; p.release_progress=0.
	for key in PLAYER_FIELDS:
		if record.has(key): p.set(key,record[key])
	p.exposure_retry_at=0.; p.exposure_resume_until=0.
	if game.state.get("night_phase")=="hunt" and Hunt.find(game.state,id).is_empty():
		p.exposure_resume_until=float(record.get("pursuit_end",0.))
	for key in VECTOR_FIELDS:
		var xyz=record.get(key,[])
		if xyz.size()==3: p.set(key,Vector3(xyz[0],xyz[1],xyz[2]))
	if not game.subway.active():
		Address.restore(game,p,record)
		var lane=Passage.lane(game.state,p)
		if lane==Passage.STAFF and record.has("steps"):
			game.state.imprints.sounding.readers[id]=record.steps.duplicate()
		if lane<0 and not p.hidden: landing.clear_threshold(p)
	# Disconnect releases a locker for other players. Do not put a reconnecting
	# player inside an occupied locker or in the obsolete region of a prior act.
	if p.hidden: game.expedition.cabinets.restore(p,record)
	if game.subway.active() and not game.subway.contains(Vector2(p.position.x,p.position.z)):
		p.position=Vector3(-5,0,43); p.hidden=false; p.hide_key=""; p.captured=false; p.death_until=0
	p.target_pos=p.position; p.last_safe=p.position; p.velocity=Vector3.ZERO; p.position_revision+=1
	p.target_yaw=p.yaw; p.face_yaw(p.yaw)
	if p.camera: p.camera.rotation.x=p.pitch
	p.reset_physics_interpolation()
	return true

func remap_peers(saved: Dictionary,explicit_mapping: Dictionary={}):
	var mapping=explicit_mapping.duplicate()
	mapping[0]=0
	var old=chapter.model.data.get("facility_peers",{})
	# 0.8.0 saves had no peer table. Only the stable host id is safe to retain.
	if explicit_mapping.is_empty():
		if old.is_empty(): mapping[1]=1
		for old_id in old:
			for id in chapter.member_tokens:
				if chapter.member_tokens[id]==old[old_id] and game.players.has(id): mapping[int(old_id)]=id
	var carrier=int(saved.get("case_carrier",0))
	var lane=-1
	var water={}
	if carrier!=0 and not mapping.has(carrier):
		saved.case_ground=true
		var token=old.get(str(carrier),"")
		var carrier_record=chapter.model.data.get("facility_players",{}).get(token,{})
		lane=int(carrier_record.get("walk",-1))
		water=carrier_record.get("riser",{})
		var xyz=carrier_record.get("position",[])
		if xyz.size()==3:
			saved.case_pos=Vector3(xyz[0],xyz[1],xyz[2])
			if saved.get("metro",{}).get("stage","floor")=="floor":
				saved.case_pos=Address.missing_carrier(game,carrier_record,saved.case_pos)
	# Remapping may have just turned a missing carrier into a ground
	# dossier. Resolve its stop after, not before, restoring that position.
	if saved.get("case_ground",false) and saved.get("case_pos") is Vector3 and saved.get("metro",{}).get("stage","floor")=="floor":
		saved.case_pos=preload("res://scripts/campaign/safe07_lost_property.gd").case_stop(saved.case_pos,lane,water)
		saved.case_pos=Address.outside_locker(game,saved.case_pos)
	for key in ["case_carrier","case_last_owner","mimic_target","mimic_execution_target","noise_owner"]:
		if saved.has(key): saved[key]=mapping.get(int(saved[key]),0)
	for key in ["monitor_marks","monitor_ping_next","grip"]:
		if not saved.get(key) is Dictionary: continue
		var mapped={}
		for id in saved[key]:
			if mapping.has(int(id)): mapped[mapping[int(id)]]=saved[key][id]
		saved[key]=mapped
	for key in ["hide_spots","searched"]:
		if not saved.get(key) is Dictionary: continue
		for entry in saved[key].keys():
			var id=int(saved[key][entry])
			if mapping.has(id): saved[key][entry]=mapping[id]
			elif key=="hide_spots": saved[key].erase(entry)
			else: saved[key][entry]=0
	for m in saved.get("monsters",[]):
		for key in ["target","copied_peer","disguise_target","pursuing"]:
			if m.has(key): m[key]=mapping.get(int(m[key]),0)
	# A live inspector belongs to a specific actor and occupied locker.
	# Neither a stale peer nor an absent actor can keep a door hostage.
	for actor in saved.get("locker_checks",{}).keys():
		var check=saved.locker_checks[actor]
		var owner=mapping.get(int(check.peer),0)
		if owner==0 or saved.get("hide_spots",{}).get(check.key,0)!=owner or not saved.monsters.any(func(m):return "monster_"+str(m.serial)==actor):
			saved.locker_checks.erase(actor)
		else: check.peer=owner
	for probe in saved.get("monitor_probes",{}).values():
		if probe.has("by"): probe.by=mapping.get(int(probe.by),0)
	var metro=saved.get("metro",{})
	if metro.has("verified"):
		var verified={}
		for key in metro.verified:
			if str(key).begins_with("p"):
				var id=int(str(key).substr(1))
				if mapping.has(id): verified["p"+str(mapping[id])]=metro.verified[key]
				elif explicit_mapping.is_empty() and old.has(str(id)) and metro.verified[key]==true:
					# Earlier saves kept the stamp only on the live peer. Bind it
					# before the first autosave drops the absent peer's slot.
					var parked=chapter.model.data.get("facility_players",{}).get(old[str(id)],{})
					if not parked.is_empty(): parked["platform_signed"]=true
			else: verified[key]=metro.verified[key]
		metro.verified=verified
	for actor in metro.get("actors",[]): actor.claim=mapping.get(int(actor.get("claim",0)),0)

func _restore_door_poses():
	# Restore the chosen side as well as the open command before placing bodies.
	# Saves without a side use the orientation authored in the survey.
	SlidingDoor.set_locks(game.world,game.state)
	var saved_flags: Variant=game.state.get("doors")
	var live_flags={}
	for key in game.world.doors:
		var door: Dictionary=game.world.doors[key]
		var opened: Variant=saved_flags.get(key) if saved_flags is Dictionary else null
		live_flags[key]=opened is bool and opened and not door.locked
	game.state["doors"]=live_flags
	var lock=preload("res://scripts/campaign/safe07_airlock.gd")
	lock.resume(game.state)
	for door in game.world.doors.values(): SlidingDoor.sync(door,game.state,true)

func restore() -> bool:
	if not game.authority: return false
	var record=Review.Facility.read(chapter.model.data)
	if record.is_empty(): return false
	var saved=record.world
	# A saved carrier may not have joined this session. Keep the recovered
	# drawer and parked bag together even if a member save precedes a tick.
	if return_parked_fuses(saved):
		chapter.model.data.facility_snapshot=Marshalls.raw_to_base64(var_to_bytes(saved))
	# Reloading the whole scene interrupts contact, not the chase. Otherwise
	# a late autosave can knock the player down before the first input tick.
	# A single peer rejoining a running shift must not reset anyone's grip.
	saved["grip"]={}
	preload("res://scripts/campaign/safe07_vertical.gd").resume(saved)
	Address.split_water(saved,chapter.model.data.get("facility_players",{}))
	remap_peers(saved)
	game.state=saved
	project_bands()
	saved.erase("lift_full_at")
	landing.sync_car(saved)
	preload("res://scripts/campaign/double_entry.gd").begin(saved,chapter.public.code)
	_restore_door_poses()
	var runtime=record.runtime
	game.subway.truth=runtime.get("metro_truth",{}).duplicate(true)
	if runtime.has("rng_state"): game.rng.state=runtime.rng_state
	game.director.automatic=runtime.get("director_automatic",not game.subway.active())
	game.monsters.automatic=runtime.get("monsters_automatic",not game.subway.active())
	var metro=saved.get("metro",{})
	if metro.get("stage","floor")!="floor" and not metro.has("escort"):
		# Upgrade an in-progress campaign transfer in place. Train observations
		# and employee stamps remain valid; nurse samples must be taken here.
		for key in metro.verified.keys():
			if not str(key).begins_with("p"): metro.verified.erase(key)
		game.subway.Pulse.create(game.subway,game.players.keys())
		game.director.automatic=false
		game.monsters.automatic=false
	for id in game.players:
		var token=chapter.member_tokens.get(id,game.reconnect_token.sha256_text() if id==1 else "")
		restore_member(id,token)
	game.director.update_case_target()
	if game.subway.active(): game.subway.set_enabled(true); game._build_navigation()
	elif game.world.depth: game.world.depth.spans.sync(game)
	# Loading a review point is not a fresh discovery on the new branch.
	var origin=Review.section(game.state)
	if not origin.is_empty() and chapter.model.save_path.ends_with(Review.Files.COPY):
		leaves[origin]=origin!="desk" or Counterfoil.solved(game.state)
	return true

func _process(delta: float):
	if game.phase!="playing" or not chapter.enabled or chapter.active: return
	chapter.phone_facility.tick(delta)
	if game.world.targets.has("campaign_service"): game.world.targets.campaign_service.title=str(game.world.targets.campaign_service.area.get_meta("title"))+(" · 可集合撤离" if route_ready() else " · 需供电、泵房旁路和转运名单")
	if game.authority and not chapter.paused and not game.solo_clock_held():
		save_clock+=delta
		cooldown=maxf(0.,cooldown-delta)
		var mark=Review.section(game.state)
		var fresh=shelf_due(game.state,mark) and can_write_rolling_checkpoint()
		if injury_pending or save_clock>=45 or (fresh and cooldown<=0.):
			save_clock=0
			cooldown=0. if checkpoint() else 5.
