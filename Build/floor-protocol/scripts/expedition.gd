extends Node
const Levels=preload("res://scripts/campaign/safe07_levels.gd")

var game: Node
const Care=preload("res://scripts/campaign/facility_care.gd")
var cabinets=preload("res://scripts/facility_cabinets.gd").new()
const LOOT_NAMES={"battery":"电池","aid":"急救包","lure":"诱饵录音机","fuse":"保险丝"}
const Tapes=preload("res://scripts/shift_tapes.gd")
const COFFEE_RESET=45.
const RADIO_RESET=30.
const SOUND_DELAY=3.
const SOUND_SPAN=11.
var RECORDS=Tapes.descriptions()

func reset():
	cabinets.sessions.clear()
	var loot={}
	var deck=["battery","aid","lure","battery","aid","lure","aid","battery"]
	for i in range(deck.size()-1,0,-1):
		var j=game.rng.randi_range(0,i)
		var tmp=deck[i]; deck[i]=deck[j]; deck[j]=tmp
	var cursor=0
	for i in range(10):
		loot["supply_"+str(i)]="fuse" if i in [6,9] else deck[cursor]
		if i not in [6,9]: cursor+=1
	game.state.merge({"loot":loot,"searched":{},"team_fuses":0,"fuses_installed":false,
		"tapes":[],"clean_until":0.0,"hide_spots":{},"noise_until":0.0,"noise_at":0.0,
		"noise_pos":Vector3.ZERO,"noise_active":false,"overheat":false,"next_overheat":110.0,
		"medical_uses":2,"coffee_next":0.0,"radio_next":0.0,"supplies_used":0,"rescued_tapes":false})

func tick(delta: float):
	cabinets.tick(delta)
	var s=game.state
	if s.elapsed>=s.next_overheat and not s.overheat:
		s.overheat=true
		game.broadcast("冷却回路过热。终端耗电加倍；到配电室长按冷却阀排障。",7)
		game.broadcast_sound("threat",Vector3(3,1,-2))
	if s.noise_at>0 and s.elapsed>=s.noise_at:
		s.noise_at=0.0
		s.noise_active=true
		s.noise_until=s.elapsed+SOUND_SPAN
		game.broadcast_sound("radio",s.noise_pos)
	if s.noise_active and s.elapsed>=s.noise_until:
		s.noise_active=false
		s.erase("noise_owner"); s.erase("noise_counted")
	for p in game.players.values():
		if p.captured: continue
		if s.overheat and p.monitor and not p.stationary_monitor:
			p.battery=maxf(0,p.battery-delta*.67)
		p.emf_until=maxf(0,p.emf_until-delta)
		# Hidden players skip the walking tick, not their own running radio.
		if p.hidden and not p.quiet_rule.playback(game,p,delta) and p.hide_pressure<20:
			p.exposure=maxf(0,p.exposure-delta*3.2)

func detained() -> int:
	var count=0
	for member in game.players.values():
		if member.captured: count+=1
	return count

static func rescue_time(p) -> float:
	return 2.5 if p.role==0 else 4.

static func service_time(p,key: String) -> float:
	return 1.6 if key=="valve" and p.role==2 else 2.6

func on_hold(p,key: String,delta: float) -> bool:
	var s=game.state
	if key=="rescue":
		# Empty-room queries are local. Never bank progress or award
		# a release (including its exposure benefit) without a detainee.
		if detained()==0:
			p.hold_progress=0.
			return true
		p.hold_progress+=delta
		if p.hold_progress>=rescue_time(p):
			for other in game.players.values():
				if other.captured: game.release_player(other)
			p.hold_progress=0.
			p.exposure=maxf(0,p.exposure-delta*20)
		return true
	if key=="charge":
		var low=p.battery<45
		p.hold_progress+=delta
		p.battery=minf(100,p.battery+delta*(24 if p.role==2 else 18))
		if low and p.battery>=45: game.task_complete("终端电量恢复至安全线",p.peer_id)
		return true
	if not (key.begins_with("supply_") or key.begins_with("tape_") or key in ["valve","medical_station"]): return false
	if key==Care.KEY and game.guidance.campaign_facility():
		Care.hold(game,p,delta)
		return true
	if s.get("campaign_mode",false) and key.begins_with("supply_") and s.searched.has(key):
		# An already opened box has a tap action. Holding after pickup must
		# not pop the bag back open or take anything else.
		p.hold_progress=0
		return true
	if (key=="valve" and not s.overheat) or (key==Care.KEY and (s.medical_uses<=0 or p.exposure<10)):
		p.hold_progress=0.
		return true
	p.hold_progress+=delta
	var duration=2.0 if key.begins_with("supply_") else service_time(p,key)
	if p.hold_progress<duration: return true
	p.hold_progress=0
	if key.begins_with("supply_"):
		if not game.storage.valid(p,key): return true
		var tube=game.storage.sealed_fuse(key)
		if tube and (p.inventory.busy(p) or p.inventory.bag_open or not preload("res://scripts/campaign/physical_items.gd").aimed(p,game.world.targets[key].area)): return true
		if not s.searched.has(key):
			s.searched[key]=p.peer_id
			game.broadcast_sound("bag_open",game.world.targets[key].position)
			game.log_event("搜索物资",p.name_tag+" / "+key)
		if tube and game.storage.transfer(p,key,"fuse",1,"take"): return true
		game.storage.open(p,key)
	elif key.begins_with("tape_"):
		if key not in Tapes.KEYS or s.tapes.has(key) or not preload("res://scripts/campaign/physical_items.gd").aimed(p,game.world.targets.get(key,{}).get("area")): return true
		s.tapes.append(key); p.inventory.tape_ids.append(key)
		var bonus=s.tapes.size()>=3 and not s.rescued_tapes
		game.broadcast_sound("record",game.world.targets[key].position)
		if bonus:
			s.rescued_tapes=true
			s.clean_until=s.elapsed+95
			s.remaining+=45
		game.tape_found(key,bonus)
		game.task_complete("封存录音  %d / %d"%[s.tapes.size(),Tapes.KEYS.size()],p.peer_id)
		game.log_event("封存录音",key)
	elif key=="valve":
		s.overheat=false
		game.task_complete("恢复冷却回路",p.peer_id)
		s.next_overheat=s.elapsed+game.rng.randf_range(110,150)
		game.broadcast("冷却恢复，终端耗电回到正常水平。",5)
		game.log_event("维修完成","冷却回路")
	elif key=="medical_station":
		s.medical_uses-=1
		game.task_complete("稳定身份",p.peer_id)
		p.exposure=maxf(0,p.exposure-50)
		game.notify_player(p.peer_id,"应急稳定完成。公共配给剩余 %s 份。" % s.medical_uses,4)
	return true

func action(p,action_name: String,key: String) -> bool:
	var s=game.state
	if action_name=="use_supply":
		if key not in ["battery","aid","lure"] or p.hidden: return true
		if p.inventory.busy(p) and p.inventory.action!="bag": return true
		if key=="aid" and game.guidance.campaign_facility():
			Care.use_pack(game,p)
			return true
		if p.supplies.get(key,0)<=0:
			game.notify_player(p.peer_id,"没有"+LOOT_NAMES[key]+"，搜查标有物资的箱柜。",4)
			return true
		if key=="battery":
			if p.battery>85:
				game.notify_player(p.peer_id,"电量充足，暂时不用更换。",3)
				return true
			p.battery=minf(100,p.battery+45)
		elif key=="aid":
			var injured=is_instance_valid(game.campaign) and game.campaign.enabled and p.health<p.max_health()
			if p.exposure<10 and not injured:
				game.notify_player(p.peer_id,"身份尚稳定，保留急救包。",3)
				return true
			p.exposure=maxf(0,p.exposure-40)
			if injured: p.health=minf(p.max_health(),p.health+40)
		elif key=="lure":
			if s.noise_at>0 or s.noise_active:
				game.notify_player(p.peer_id,"已有广播在播放，等待结束。",3)
				return true
			var direction=Vector3(-sin(p.yaw if p.local else p.target_yaw),0,-cos(p.yaw if p.local else p.target_yaw))
			var destination=p.position+direction*3
			if not game.clear_line(p.position+Vector3(0,.5,0),destination+Vector3(0,.5,0)): destination=p.position
			noise(p,destination)
		p.inventory.begin(p,key)
		p.supplies[key]-=1
		if p.supplies[key]==0 and p.inventory.equipped==key: p.inventory.equipped="none"
		s.supplies_used+=1
		var flow={"battery":"charge","aid":"treat","lure":"arm"}[key]
		game.campaign.introduce_items(p.peer_id,[{"key":key,"flow":flow,"n":roundi(p.battery) if key=="battery" else ceili(p.exposure),"deadline":s.noise_at}])
		return true
	if action_name=="scan":
		if p.hidden: return true
		if not p.detector:
			game.notify_player(p.peer_id,"B1 来访前厅东侧，B-07 寄存间可领取感应仪。",4)
			return true
		if p.emf_until>0 or p.battery<5 or (p.inventory.busy(p) and p.inventory.action!="bag"): return true
		p.inventory.begin(p,"scan")
		p.battery-=5
		p.emf_until=6
		if not game.monsters.on_patrol_floor(p):
			p.emf_signal=0
			return true
		var distance=game.monsters.nearest_distance(p.position)
		if s.mimic_active: distance=minf(distance,p.position.distance_to(s.mimic))
		p.emf_signal=3 if distance<4 else 2 if distance<9 else 1 if distance<15 else 0
		# Both can be in range. Their field clocks are independent
		# of the six-second meter sample and of each other.
		game.director.repel(p)
		game.monsters.repel(p)
		return true
	if action_name!="extra": return false
	if p.hidden:
		cabinets.leave(p)
		return true
	if key in ["coffee","radio"]:
		if not game._near(p,key): return true
	elif not game._near(p,key,3): return true
	if key.begins_with("hide_"):
		if not cabinets.available(p,key): return true
		# A witness has to come to the actual door. The gaze-only mimic
		# already loses its victim when direct sight breaks.
		var witness=game.lockers.witness(p,key)
		if not witness.is_empty():
			p.exposure=maxf(70,p.exposure)
			game.chase_peer=p.peer_id
			game.last_seen=s.elapsed
		p.hide_return=p.position
		p.hidden=true
		p.hide_key=key
		cabinets.begin(p,key)
		p.target_pos=p.position
		p.hide_yaw=game.world.targets[key].view_yaw
		p.target_yaw=p.yaw
		p.collision_mask=0
		p.monitor=false
		p.flashlight=false
		p.velocity=Vector3.ZERO
		p.last_safe=p.position
		s.hide_spots[key]=p.peer_id
		if not witness.is_empty(): game.lockers.start_check(witness,p,true)
		game.broadcast_sound("cloth",game.world.targets[key].position)
	elif key=="emf":
		if p.detector: return true
		p.detector=true
		game.task_complete("领取感应仪",p.peer_id)
		p.inventory.begin(p,"interact")
		game.campaign.introduce_items(p.peer_id,[{"key":"detector","flow":"issue"}])
	elif key=="coffee":
		if s.elapsed<s.coffee_next:
			game.notify_player(p.peer_id,"咖啡机正在复位。",3)
			return true
		p.inventory.begin(p,"interact")
		s.coffee_next=s.elapsed+COFFEE_RESET
		p.stamina=100
		p.coffee_until=s.elapsed+25
		p.exposure=maxf(0,p.exposure-8)
		noise(p,game.world.targets.coffee.position)
		game.notify_player(p.peer_id,"咖啡恢复体力，并提供 25 秒体力恢复加速。机器开始运转了。",6)
	elif key=="radio":
		if s.elapsed<s.radio_next or s.noise_at>0: return true
		s.radio_next=s.elapsed+RADIO_RESET
		noise(p,game.world.targets.radio.position)
		game.notify_player(p.peer_id,"收音机将在 3 秒后开播。趁它检查房间时离开。",5)
	return true

func noise(p,where: Vector3):
	game.director.add_pressure(4)
	game.state.noise_pos=Levels.seated(where)
	game.state.noise_at=game.state.elapsed+SOUND_DELAY
	game.state.noise_active=false
	game.state["noise_owner"]=p.peer_id
	game.state["noise_counted"]=p.quiet_rule.burst(game,p,"设备")

func exit_hiding(p):
	if not p.hidden: return
	cabinets.sessions.erase(p.peer_id)
	p.position=p.hide_return
	p.target_pos=p.position
	p.last_safe=p.position
	p.velocity=Vector3.ZERO
	p.collision_mask=9
	if game.state.get("hide_spots",{}).get(p.hide_key,0)==p.peer_id: game.state.hide_spots.erase(p.hide_key)
	game.lockers.cancel_player(p.peer_id)
	p.hidden=false
	p.hide_key=""
	p.hide_cabinet={}; p.hide_look=Vector2.ZERO
	p.hide_witnessed=false
