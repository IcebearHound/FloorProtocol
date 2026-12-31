extends Node

# All operator actions run on the host. The schematic and its diagnostics use
# the same feed; a replay never borrows live entity positions for its overlays.
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const DECKS=[1,1,3,1,1,2,2,3]
const TITLES=["B1 · 观察厅 / 安保","B1 · 来访核验","B3 · 配电 / 调度","B1 · 交档 / 密集库","B1 · 人事内勤","B2 · 隔离单元","B2 · 医护 / 留观","B3 · 水务泵房"]
const SHORT=["观察厅","来访核验","配电调度","交档厅","人事内勤","隔离单元","医护留观","水务泵房"]
var AREAS: Array[Rect2]=[]
const ANCHORS=[Vector3(0,0,.5),Vector3(-4,0,14),Vector3(-30,-8.4,-7),Vector3(-26,0,2),Vector3(30,0,-13),Vector3(28.5,-4.2,-6),Vector3(-21,-4.2,-5.5),Vector3(30,-8.4,-11)]
var game: Node
var cache: Array=[]
var sample_clock=0.0
var round_seed=-1
var status_sound=""

func _ready():
	if is_instance_valid(game.world.layout): build_regions()

func build_regions():
	AREAS.clear()
	for ch in range(8):
		var bounds=Rect2()
		for z in game.world.layout.zones:
			if z.ch!=ch or z.level!=DECKS[ch] or z.title=="07-乙": continue
			bounds=bounds.merge(z.bounds) if bounds.has_area() else z.bounds
		AREAS.append(bounds)

func reset():
	game.state.merge({"monitor_probes":{},"monitor_clean":{},"monitor_reboots":{},"monitor_marks":{},"monitor_ping_next":{},"monitor_lure_next":0.0,"monitor_log":[],"replay_time":0.0},true)
	game.state.merge({"radar_scans":{},"radar_next":{},"radar_reveal_next":0.0,"mimic_reveal_until":0.0,"mimic_attack_after":0.0},true)
	reset_local()

func reset_local():
	cache.clear()
	sample_clock=0
	status_sound=""

const Levels=preload("res://scripts/campaign/safe07_levels.gd")
func region(pos: Vector3) -> int:
	if Levels.private_floor(pos) or pos.y>2.84: return -1
	return game.world.layout.at(pos).ch

func mimic_cloaked() -> bool:
	var s=game.state
	if not s.get("mimic_active",false): return false
	var age=float(s.get("elapsed",0))-float(s.get("mimic_started",0))
	return age>4 and fmod(age,14)<9 and float(s.get("elapsed",0))>=float(s.get("mimic_reveal_until",0))

func radar_contacts(ch: int) -> Array:
	var result: Array=[]
	for p in game.players.values():
		if p.captured or p.hidden or Passage.lane(game.state,p)>=0 or region(p.position)!=ch: continue
		result.append({"pos":p.position,"registered":true,"label":p.name_tag.left(5)})
	for monster in game.state.get("monsters",[]):
		if region(monster.pos)==ch: result.append({"pos":monster.pos,"registered":false,"label":"未登记"})
	if not game.state.get("reception_done",false) and region(game.world.reception_npc.position)==ch:
		result.append({"pos":game.world.reception_npc.position,"registered":false,"label":"未登记"})
	if game.state.get("mimic_active",false) and region(game.state.mimic)==ch:
		result.append({"pos":game.state.mimic,"registered":false,"label":"无影像回波" if mimic_cloaked() else "未登记"})
	return result

func radar_action(p,action_name: String,ch: int,external: bool):
	var s=game.state; var t=float(s.elapsed)
	if not available(ch): return
	if action_name=="monitor_scan":
		if t<float(s.radar_next.get(ch,0)) or (not external and p.battery<10): return
		if not external: p.battery-=10
		s.radar_next[ch]=t+18
		s.radar_scans[ch]={"pending":true,"until":t+2.5,"sampled":0.0,"expires":0.0,"contacts":[]}
		append_log(ch,"低频扫描启动 · 2.5 秒采样")
	elif action_name=="monitor_reveal":
		var scan=s.radar_scans.get(ch,{})
		if scan.is_empty() or scan.pending or t>scan.expires or t<s.radar_reveal_next: return
		if not s.power_done or (not external and p.battery<12): return
		if not external: p.battery-=12
		s.radar_reveal_next=t+28; s.lamp_tests[ch]=t+6
		var hit=false
		if s.mimic_active and region(s.mimic)==ch:
			for echo in scan.contacts:
				if not echo.registered and echo.pos.distance_to(s.mimic)<3.2: hit=true
		if hit:
			s.mimic_reveal_until=t+6; s.mimic_attack_after=maxf(s.get("mimic_attack_after",0),t+1)
			s.monitor_marks[p.peer_id]={"ch":ch,"pos":s.mimic,"label":"伪人显形 · 仅 6 秒","target":"","danger":true,"until":t+6,"by":p.name_tag}
			game.broadcast_sound("record",s.mimic)
		append_log(ch,"隐身实体已显形 · 6 秒" if hit else "脉冲落空 · 回波可能已移动")
		game.broadcast("CH-%02d / " % (ch+1)+("发现隐身伪人，已强制显形 6 秒。" if hit else "显形脉冲未命中。重新扫描后再判断。"),5)

func corrupted(ch: int) -> bool:
	return game.state.get("pollution",false) and game.state.get("polluted_channel",-1)==ch and float(game.state.get("monitor_clean",{}).get(ch,0))<=float(game.state.get("elapsed",0))

func reboot_left(ch: int) -> float:
	return maxf(0,float(game.state.get("monitor_reboots",{}).get(ch,0))-float(game.state.get("elapsed",0)))

func available(ch: int) -> bool:
	return ch>=0 and ch<8 and reboot_left(ch)<=0

func collect(ch: int) -> Dictionary:
	var s=game.state
	var t=float(s.get("elapsed",0))
	var bad=corrupted(ch)
	var source=game._live_entities()
	if bad: source=s.get("replay_entities",[])
	var entities: Array=[]
	if available(ch):
		for item in source:
			if region(item.pos)!=ch: continue
			# Only an actively raised badge gives an employee identity.
			var entry={"pos":item.pos,"moving":item.get("moving",false),"crouch":item.get("crouch",false),"badge":item.get("badge",false),"label":"未举证","odd":item.get("type","")=="monster"}
			if item.get("type","")=="player" and entry.badge:
				entry.label=game.roster.get(item.get("peer",0),{}).get("name","员工").left(8)
			entities.append(entry)
		if bad:
			var creep=clampf((fmod(t,64)-20)/28.0,0,1)
			entities.append({"pos":ANCHORS[ch]+Vector3(0,0,-2+creep*3),"moving":false,"crouch":false,"badge":false,"label":"未举证","odd":false,"intrusion":creep})
	var odd=0
	var badged=0
	for e in entities:
		if e.odd: odd+=1
		if e.badge: badged+=1
	return {"entities":entities,"time":float(s.get("replay_time",maxf(0,t-7))) if bad else t,"count":entities.size(),"odd":odd,"badged":badged,"offline":not available(ch),"sampled_at":t}

func feed(ch: int) -> Dictionary:
	if ch<0 or ch>=8: return {"entities":[],"time":0.0,"count":0,"odd":0,"badged":0,"offline":true,"sampled_at":0.0}
	return cache[ch] if cache.size()==8 else collect(ch)

func probe_status(ch: int) -> String:
	if reboot_left(ch)>0: return "重接中 %02d" % ceili(reboot_left(ch))
	var probe=game.state.get("monitor_probes",{}).get(ch,{})
	if probe.is_empty(): return "未核验"
	var t=float(game.state.get("elapsed",0))
	if t<float(probe.until): return "核验中 %02d" % ceili(probe.until-t)
	if t>float(probe.get("expires",0)): return "核验已过期"
	return "回灯一致" if probe.get("result","")=="live" else "回灯失配"

func lamp_visible(ch: int) -> bool:
	var s=game.state
	if not available(ch) or corrupted(ch): return false
	return float(s.get("lamp_tests",{}).get(ch,0))>float(s.get("elapsed",0))

func fixed(p) -> bool:
	return p.stationary_monitor and game._near(p,"security",preload("res://scripts/interaction_reach.gd").RANGE)

# A delayed desk request must never fall through to a portable, paid action.
# Recheck the same link on pose receipt, before an action and after a snapshot.
func can_operate(p) -> bool:
	if p.downed or p.captured or p.hidden or p.revive_target!=0 or p.restrained() or p.death_until>game.state.elapsed: return false
	if not p.local and Time.get_ticks_msec()/1000.0-p.last_packet>.5: return false
	var c=game.campaign
	if is_instance_valid(c) and c.active: return false
	if p.stationary_monitor: return fixed(p)
	if not p.inventory.mobile_monitor_available(p): return false
	return not is_instance_valid(c) or not c.enabled or (c.phone_power.carried(p.peer_id) and c.phone_power.level_for(p.peer_id)>0.)

func append_log(ch: int,message: String):
	game.state.monitor_log.push_front({"time":game.state.elapsed,"ch":ch,"message":message})
	while game.state.monitor_log.size()>4: game.state.monitor_log.pop_back()

func action(p,action_name: String,value: String) -> bool:
	if action_name not in ["verify","monitor_purge","monitor_alert","monitor_task","monitor_lure","monitor_scan","monitor_reveal"]: return false
	var parts=value.split(":",true,1)
	if parts.is_empty() or not parts[0].is_valid_int(): return true
	var ch=int(parts[0])
	if ch<0 or ch>7 or not p.monitor: return true
	if not can_operate(p):
		p.monitor=false
		return true
	var s=game.state
	var t=float(s.elapsed)
	var is_fixed=p.stationary_monitor
	if action_name in ["monitor_scan","monitor_reveal"]:
		radar_action(p,action_name,ch,is_fixed)
	elif action_name=="verify":
		if not available(ch): return true
		var prior=s.monitor_probes.get(ch,{})
		if not prior.is_empty() and t<float(prior.until)+2: return true
		if not is_fixed and p.battery<8:
			game.notify_player(p.peer_id,"核验需要 8% 电量。安保室接入免费。",3); return true
		if not is_fixed: p.battery-=8
		s.lamp_tests[ch]=t+4
		s.monitor_probes[ch]={"until":t+3,"expires":t+23,"good":not corrupted(ch),"result":"pending","by":p.peer_id}
		s.verified+=1
		game.notify_player(p.peer_id,"核验脉冲已发出。观察白色回灯；3 秒后比较结果。",4)
	elif action_name=="monitor_purge":
		var probe=s.monitor_probes.get(ch,{})
		if probe.get("result","")!="replay" or t>float(probe.get("expires",0)) or not available(ch):
			game.notify_player(p.peer_id,"先用 V 核验；回灯失配后才能重接线路。",3); return true
		if not is_fixed and p.battery<6: return true
		if not is_fixed: p.battery-=6
		s.monitor_reboots[ch]=t+6
		s.monitor_clean[ch]=t+41
		s.monitor_probes.erase(ch)
		append_log(ch,"旧片隔离 · 线路重接 6 秒")
		game.broadcast("CH-%02d 重接中：6 秒无画面，随后恢复可靠信号 35 秒。" % (ch+1),4)
	elif action_name in ["monitor_alert","monitor_task"]:
		if t<float(s.monitor_ping_next.get(p.peer_id,0)): return true
		var pos=ANCHORS[ch]
		var label="危险区域 · 待现场核验"
		var target=""
		var mark_until=t+35
		if action_name=="monitor_task":
			var jobs=tasks(ch)
			if jobs.is_empty(): return true
			var chosen=jobs[0]
			if parts.size()>1:
				var matches=jobs.filter(func(job): return job.key==parts[1])
				if matches.is_empty(): return true
				chosen=matches[0]
			pos=game.world.targets[chosen.key].position
			label=chosen.label
			target=chosen.key
		elif parts.size()>1 and parts[1]=="radar":
			var scan=s.radar_scans.get(ch,{})
			if scan.is_empty() or scan.pending or t>scan.expires: return true
			var echoes=scan.contacts.filter(func(e): return not e.registered)
			if echoes.is_empty(): return true
			var no_image=echoes.filter(func(e): return e.label=="无影像回波")
			pos=(no_image[0] if not no_image.is_empty() else echoes[0]).pos
			label="未登记回波 · 采样位置"; mark_until=scan.expires
		elif not available(ch):
			game.notify_player(p.peer_id,"线路离线，无法截取危险位置。",3); return true
		else:
			var seen=collect(ch).entities
			var suspicious=seen.filter(func(e): return e.odd)
			if suspicious.is_empty(): suspicious=seen.filter(func(e): return not e.badge)
			if not suspicious.is_empty(): pos=suspicious[0].pos
		s.monitor_marks[p.peer_id]={"ch":ch,"pos":pos,"label":label,"target":target,"danger":action_name=="monitor_alert","until":mark_until,"by":p.name_tag.left(8)}
		s.monitor_ping_next[p.peer_id]=t+3
		append_log(ch,"警戒标记" if action_name=="monitor_alert" else "派发："+label)
		game.broadcast(p.name_tag+" 标记 CH-%02d · " % (ch+1)+label,3)
	elif action_name=="monitor_lure":
		if not is_fixed:
			game.notify_player(p.peer_id,"远程扬声器仅由安保室固定终端控制。",3); return true
		if not s.power_done:
			game.notify_player(p.peer_id,"先恢复主配电，再启用远程扬声器。",3); return true
		if t<s.monitor_lure_next or s.noise_active or s.noise_at>0: return true
		s.monitor_lure_next=t+45
		game.expedition.noise(p,ANCHORS[ch])
		append_log(ch,"扬声器将在 3 秒后播放")
		game.broadcast("CH-%02d 扬声器将在 3 秒后播放。听声实体会被吸引，立即离开该区域。" % (ch+1),5)
	if not is_fixed and p.battery<=0: p.monitor=false
	cache.clear()
	return true

func tasks(ch: int) -> Array:
	var result: Array=[]
	var s=game.state
	if s.is_empty(): return result
	if not s.get("reception_done",false): add_task(result,ch,"reception","核验来访者","现场核验证件与原始预约")
	if not s.get("power_done",false) and not preload("res://scripts/campaign/safe07_fault.gd").on_grid(s):
		for key in s.get("containers",{}):
			if s.containers[key].items.get("fuse",0)>0:
				var verb="按 E 开箱，选保险丝" if s.get("searched",{}).has(key) else "按住 E 拔出保险丝" if s.get("campaign_mode",false) and game.storage.sealed_fuse(key) else "按住 E 搜索"
				add_task(result,ch,key,"取回保险丝",verb)
		var fitted=int(s.get("fuses_inserted",0))
		var missing=2-fitted-int(s.get("team_fuses",0))
		var detail="还缺 %d 枚保险丝"%missing if missing>0 else "带保险丝的人装进 B 槽" if fitted else "带保险丝的人先装 A 再装 B"
		add_task(result,ch,"power","恢复主配电","按灯窗图案拨开关" if s.get("fuses_installed",false) else detail)
	if s.get("overheat",false): add_task(result,ch,"valve","排除回路过热","修复后终端耗电恢复正常")
	for i in range(s.get("orders",[]).size()):
		var job=s.orders[i]
		if not job.active or job.done: continue
		if s.has("double_entry"):
			if job.seen: add_task(result,ch,"order_console_"+str(i),"冲印 06 号底片",game.orders.clue(i))
			continue
		var key="order_console_" if job.seen else "order_note_"
		add_task(result,ch,key+str(i),("校准 " if job.seen else "查记录 ")+game.orders.NAMES[i],game.orders.clue(i) if job.seen else "编号 %02d · 记录尚未抄入值班簿" % (i+1))
	for key in game.world.wing.RELAY_POS:
		if not s.get("wing_relays",{}).get(key,false): add_task(result,ch,key,"恢复 "+game.world.wing.RELAY_NAMES[key],"按住 E 4 秒" if s.get("power_done",false) else "需先恢复主配电")
	if is_instance_valid(game.facilities):
		for key in game.facilities.JOBS:
			if not s.get("facility_done",{}).get(key,false): add_task(result,ch,key,game.facilities.JOBS[key].title,"先恢复主配电" if not s.power_done else "现场长按 E 完成检修")
	if not s.get("archive_done",false):
		var trace=preload("res://scripts/campaign/safe07_underprint.gd").unaccounted(s)
		add_task(result,ch,"archive","取出出楼档案" if s.has("double_entry") else "封存出楼档案",trace if trace!="" else "携带者不能奔跑 · G 放下交接")
	if s.get("case_ground",false): add_task(result,ch,"dossier","回收遗落档案","按住 E 取回")
	if game.players.values().any(func(p): return p.captured): add_task(result,ch,"rescue","营救被收容同事","到门外长按 E 复核")
	if game.objectives_done() and not s.get("case_ground",false):
		if game.director.Car.called(s):
			add_task(result,ch,"exit","正门电梯","全员进入轿厢" if s.elapsed>=s.elevator_ready_at else "上行至 07 层")
		elif not s.case_delivered:
			add_task(result,ch,"exit","护送档案撤离","持档人对准读卡器，按住 E 交档")
		elif not s.elevator_called:
			add_task(result,ch,"exit","呼叫电梯","按住 E 呼叫电梯")
		else:
			add_task(result,ch,"exit","全员到电梯集合","电梯抵达后，全员进入并长按 E 核验")
	return result

func add_task(result: Array,ch: int,key: String,label: String,detail: String):
	if game.world.targets.has(key) and region(game.world.targets[key].position)==ch:
		result.append({"key":key,"label":label,"detail":detail})

func tick(_delta: float):
	var s=game.state
	for ch in s.get("radar_scans",{}):
		var scan=s.radar_scans[ch]
		if scan.pending and s.elapsed>=scan.until:
			scan.pending=false; scan.sampled=s.elapsed; scan.expires=s.elapsed+10
			scan.contacts=radar_contacts(ch)
			append_log(ch,"收到 %s 个实体回波" % scan.contacts.size())
		elif not scan.pending and s.elapsed>scan.expires: scan.contacts.clear()
	for ch in s.get("monitor_probes",{}):
		var probe=s.monitor_probes[ch]
		if probe.result!="pending": continue
		if corrupted(ch): probe.good=false
		if s.elapsed>=probe.until:
			probe.result="live" if probe.good else "replay"
			append_log(ch,"回灯一致 · 结果有效 20 秒" if probe.good else "回灯失配 · 请重接线路")
	for id in s.get("monitor_marks",{}).keys():
		var mark=s.monitor_marks[id]
		if s.elapsed>mark.until or not game.players.has(id): s.monitor_marks.erase(id)
		elif mark.target!="" and not tasks(mark.ch).any(func(job): return job.key==mark.target): s.monitor_marks.erase(id)

func _process(delta):
	if game.phase!="playing" or not game.facility_ready: return
	if round_seed!=game.state.get("seed",-1):
		round_seed=game.state.get("seed",-1); cache.clear(); status_sound=""
	sample_clock+=delta
	if sample_clock<.25: return
	sample_clock=0
	cache.clear()
	for ch in range(8): cache.append(collect(ch))
	var p=game.local_player
	if is_instance_valid(p) and p.monitor:
		var status=probe_status(p.channel)
		if status!=status_sound and status in ["回灯一致","回灯失配"]:
			game.sound.effect("click" if status=="回灯一致" else "alien_021",-25,.8)
		status_sound=status
