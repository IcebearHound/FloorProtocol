extends Node
const Reach=preload("res://scripts/interaction_reach.gd")
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const ShiftLog=preload("res://scripts/shift_log.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")

var game
var selected=""
var entries: Array=[]
var refresh_at=0.0
var last_stock=-1
var last_ground=-1
var last_dispatch=-1
var route_at=0.0
var turns=preload("res://scripts/route_compass.gd").new()
var waypoint=Vector3.ZERO
var route_points=PackedVector3Array()
var routed=false
var page=0
var had_rescue=false
var manual_target=""
var prefer_maintenance=false
var medical_detour=false
const Care=preload("res://scripts/campaign/facility_care.gd")

# Result and boot can arrive in the same network poll, before _process.
func reset_round():
	entries=[]
	manual_target=""
	medical_detour=false
	prefer_maintenance=false
	had_rescue=false
	page=0
	refresh_at=0.
	last_stock=-1
	last_ground=-1
	last_dispatch=-1
	point_at("")

func first_aid() -> bool:
	if not campaign_facility(): return false
	var p=game.local_player
	if p.monitor or p.hidden or p.captured or p.downed or p.inventory.bag_open or game.hud.rules_visible: return true
	if not Care.needed(p): return true
	if p.inventory.amount("aid",p)>0: return false
	if not Care.available(game,p): return true
	# Preserve a manually chosen stop as well as the preferred way out.
	if manual_target==Care.KEY:
		manual_target=""
		medical_detour=false
	else: medical_detour=not medical_detour
	game.sound.ui("tab")
	refresh()
	return true

func add_task(out: Array,key: String,label: String,optional: bool=false,hint: String="",cue: Dictionary={}):
	if not game.world.targets.has(key): return
	var job={"key":key,"label":label,"optional":optional,"pos":game.world.targets[key].position}
	if key=="exit" and game.director.Car.called(game.state):
		job.pos=game.director.Car.DEST
		job.label="走进轿厢" if game.state.elapsed>=game.state.elevator_ready_at else "等电梯到 B1"
	if not hint.is_empty(): job.hint=hint
	if not cue.is_empty(): job.cue=cue
	out.append(job)

func campaign_facility() -> bool:
	return game.phase=="playing" and game.state.get("campaign_mode",false) and is_instance_valid(game.campaign) and game.campaign.enabled and not game.campaign.active and not game.subway.active()

# A dropped stack has no target volume. It must remain a ground pickup
# (same owner, occlusion, aim and stock checks), not a second action.
func destination(key: String) -> Dictionary:
	if not key.begins_with("loose_"): return game.world.targets.get(key,{})
	var id=key.get_slice("_",2)
	var row=game.state.get("ground",{}).get(id,{})
	if row.get("region")!="facility" or row.get("item")!=key.get_slice("_",1): return {}
	# A private walk can overlap the public floor at the exact same XYZ.
	# Match Ground.target until lost property returns the parcel to a sill.
	if int(row.get("walk",-1))!=Passage.lane(game.state,game.local_player): return {}
	if not game.ground.owns(game.local_player,row): return {}
	return {"position":game.ground.position(row)+game.ground.PICKUP_OFFSET,"pickup":id}

func loose(out: Array,s: Dictionary,item: String,ready:=0):
	for id in s.get("ground",{}):
		var row=s.ground[id]
		if row.item!=item: continue
		var key="loose_"+item+"_"+id
		var mark=destination(key)
		if mark.is_empty(): continue
		var room=game.world.layout.at(mark.position).title
		var fuse=item=="fuse"
		var title="找回保险丝" if fuse else "拾回原带 %02d"%(1+int(str(row.tape).trim_prefix("tape_")))
		var job={"key":key,"pos":mark.position,"label":title+" · "+room,"optional":not fuse,"hint":"低头对准地上的实物，按 E 拾回。"}
		if fuse: job.cue={"fuses":true,"title":title,"area":room,"progress":"已备 %d/2"%ready}
		out.append(job)

func fuse_steps(out: Array,s: Dictionary,p):
	if s.get("power_done",false) or preload("res://scripts/campaign/safe07_fault.gd").on_grid(s): return
	if s.get("fuses_installed",false):
		add_task(out,"power","校准主配电",false,"从左到右看上排灯窗，拨下方同图案的开关。",{"area":"主配电面板"})
		return
	var inserted=clampi(int(s.get("fuses_inserted",0)),0,2)
	var held=int(p.inventory.amount("fuse",p))
	var ready=mini(2,inserted+int(s.get("team_fuses",0)))
	# Collect a pair on one trip when possible. A player can still go to
	# the panel first, or install a single piece while a teammate fetches one.
	var tubes=[]
	if ready<2:
		loose(out,s,"fuse",ready)
		for key in s.get("containers",{}):
			if game.world.targets.has(key) and int(s.containers[key].items.get("fuse",0))>0:
				tubes.append(key)
	tubes.sort_custom(func(a,b): return p.position.distance_squared_to(game.world.targets[a].position)<p.position.distance_squared_to(game.world.targets[b].position))
	for key in tubes:
		var room=game.world.layout.at(game.world.targets[key].position).title
		var detail="按住 E 拔出保险丝" if game.storage.sealed_fuse(key) else "按 E 开箱，选保险丝，再按 E 取出" if s.searched.has(key) else "按住 E 搜索"
		add_task(out,key,"取保险丝 · "+room,false,detail,{"fuses":true,"title":"取保险丝","area":room,"detail":detail,"progress":"已备 %d/2"%ready})
	if held>0:
		add_task(out,"power","安装保险丝 · 备用配电室",false,"对准插座按 E 取出，再按 E 装入。",{"fuses":true,"title":"安装保险丝","area":"备用配电室","progress":"已装 %d/2"%inserted})
	if held==0:
		var label="去配电面板与同伴会合" if ready==2 else "查看配电面板"
		var detail="保险丝在同伴身上，请带着保险丝的人来装。" if ready==2 else "已装 %d / 2。你没带保险丝，对准配电柜按 E 查找。"%inserted
		add_task(out,"power",label,false,detail)

# E at an empty cabinet is an explicit request for directions. Follow the
# real loose item or storage drawer, but never override an urgent rescue.
func locate_fuse() -> String:
	refresh()
	for job in entries:
		if job.key=="power" or not job.get("cue",{}).get("fuses",false): continue
		track(job.key)
		if selected=="rescue": return "先救回同伴，随后按指针找保险丝。"
		return job.label+"。"+job.hint
	return ""

func choose_route(maintenance: bool):
	# A compass preference, not a vote to move the team or a bypass of a relay.
	if not campaign_facility(): return
	medical_detour=false
	prefer_maintenance=maintenance
	manual_target=""
	refresh()

func maintenance_target(s: Dictionary) -> String:
	if not s.get("power_done",false): return "" # share the existing fuse sequence
	if not s.get("campaign_manifest",false): return "campaign_manifest"
	if not s.get("wing_relays",{}).get("relay_pump",false):
		for key in game.facilities.DEPENDENCIES.relay_pump:
			if not s.facility_done.get(key,false): return key
		return "relay_pump"
	return "campaign_service"

func campaign_alternatives(out: Array,s: Dictionary):
	if not s.get("campaign_manifest",false):
		add_task(out,"campaign_manifest","核对原始转运名单 · 备用路线",false,"备用维护道的第一步。")
	else:
		var needs=[]
		if not s.get("power_done",false): needs.append("供电")
		if not s.get("wing_relays",{}).get("relay_pump",false): needs.append("泵房旁路")
		var detail="沿备用维护道撤离。" if needs.is_empty() else "尚需"+"、".join(needs)+"。"
		add_task(out,"campaign_service","备用维护路线",false,detail)
	var stock=s.get("containers",{}).get("supply_campaign",{}).get("items",{})
	if not out.any(func(job): return job.key=="supply_campaign") and stock.values().any(func(amount): return int(amount)>0):
		add_task(out,"supply_campaign","B-07 · 取回寄存物资",true)
	if not s.get("campaign_help",false) and not s.get("campaign_neighbors",[]).is_empty():
		var kits=Care.support_kits(stock,s.campaign_neighbors.size())
		var help="延长接应时间，B-07 可补 %d 包急救用品。"%kits if kits>0 else "这次只能延长接应时间，B-07 不补药。"
		add_task(out,"campaign_neighbor","同车邻居 · 联系后方支援",true,help)


func catalogue() -> Array:
	var out=[]; var s=game.state; var p=game.local_player
	if s.is_empty() or not is_instance_valid(p): return out
	if game.subway.active():
		var m=s.metro
		if m.stage!="docked": return out
		# An observed mismatch is enough to reject this service. Never send
		# the player to inspect a third window just to earn the same answer.
		var wrong=game.subway.Pass.mismatch(m)
		if not game.subway.Pulse.signed_in(m,p): add_task(out,"metro_register","在电梯旁登记脉搏")
		if wrong: add_task(out,"metro_skip","票面不符 · 去调度台换车")
		for key in ["metro_destination","metro_window","metro_lights"]:
			if not m.inspected.has(key): add_task(out,key,{"metro_destination":"核对列车目的地","metro_lights":"检查列车指示灯","metro_window":"检查窗内倒影"}[key])
		for ally in game.players.values():
			if ally!=p and not ally.captured and not m.verified.get("p"+str(ally.peer_id),false): add_task(out,"person_p"+str(ally.peer_id),"核验同行者 · "+ally.name_tag)
		if game.subway.Pulse.signed_in(m,p): game.subway.Pulse.jobs(self,out,m)
		if m.inspected.size()>=3:
			if m.escort>=0: add_task(out,"metro_depart","全员登车 · 确认发车")
			if not wrong: add_task(out,"metro_skip","调度台 · 放弃本班",true)
		return out
	if game.players.values().any(func(ally): return ally.captured): add_task(out,"rescue","紧急 · 解救收容同事")
	var expedition=campaign_facility()
	var desk_first=not s.get("campaign_mode",false) and not s.has("double_entry")
	if desk_first and not s.reception_done: add_task(out,"reception","访客双重核验 · %s/%s" % [s.visitor_index,s.visitor_required])
	if expedition: fuse_steps(out,s,p)
	else:
		if s.get("campaign_mode",false): campaign_alternatives(out,s)
		if not s.power_done:
			var ready=s.team_fuses+int(s.get("fuses_inserted",0))
			if not s.fuses_installed and ready<2:
				loose(out,s,"fuse",ready)
				for key in s.get("containers",{}):
					if game.world.targets.has(key) and s.containers[key].items.get("fuse",0)>0:
						add_task(out,key,"保险丝 · "+game.world.layout.at(game.world.targets[key].position).title)
			else: add_task(out,"power","安装保险丝 / 校准主配电")
	if s.has("double_entry"):
		return handover(out,s)
	if not desk_first and not s.reception_done: add_task(out,"reception","访客双重核验 · %s/%s" % [s.visitor_index,s.visitor_required])
	for i in range(s.get("orders",[]).size()):
		var job=s.orders[i]
		if job.active and not job.done: add_task(out,("order_console_" if job.seen else "order_note_")+str(i),("检修 · " if job.seen else "查阅记录 · ")+game.orders.NAMES[i])
	for relay in game.facilities.DEPENDENCIES:
		if s.get("wing_relays",{}).get(relay,false): continue
		if game.facilities.ready_for(relay): add_task(out,relay,game.world.wing.RELAY_NAMES[relay]+" · 重启中继")
		else:
			for key in game.facilities.DEPENDENCIES[relay]:
				if not s.facility_done.get(key,false): add_task(out,key,game.facilities.JOBS[key].title+(" · 需供电" if not s.power_done else "")); break
	if not s.archive_done: add_task(out,"archive","封存出楼档案")
	elif s.case_ground: add_task(out,"dossier","找回遗落档案")
	elif game.objectives_done(): add_task(out,"exit","护送档案 / 全员进入电梯")
	if expedition: campaign_alternatives(out,s)
	return extras(out,s,p)

const File=preload("res://scripts/campaign/safe07_underprint.gd")

# An annotation, never a second target beyond an unopened wall.
func west_signal() -> bool:
	var s=game.state
	var mark=s.get("section_file",{})
	return mark.has("matched") and not mark.has("choice") and not s.get("elevator_called",false)

func handover(out: Array,s: Dictionary) -> Array:
	var pair=preload("res://scripts/campaign/double_entry.gd")
	if not s.reception_done: add_task(out,"reception",pair.label(s))
	elif File.active(s) and not File.witness(s,File.SECOND):
		add_task(out,"facility_office","B1 · 听人事科内线",false,"按住 E 听内线，核对签收时间。也可查 04 窗存根或 B2 医务冷柜。")
		add_task(out,"facility_cold","B2 · 改查冷链留存",true,"按住 E 校准温控。查到手环记录就不用再听内线。")
	elif File.active(s) and not File.witness(s,File.THIRD):
		add_task(out,"facility_dense","B1 · 查密集库目录",false,"按住 E 翻目录，查西干管标高。也可在交换室回铃，或去 B3 泄压。")
	elif not s.orders[pair.LOCK].done: add_task(out,pair.STATION,"B1 · 拼合 06 号底片")
	elif not s.archive_done: add_task(out,"archive","取走出楼档案")
	elif s.case_ground: add_task(out,"dossier","找回遗落档案")
	elif game.objectives_done(): add_task(out,"exit","送档案到电梯")
	campaign_alternatives(out,s)
	var pump=maintenance_target(s)
	if pump=="relay_pump": add_task(out,pump,"泵房 · 合上旁路")
	elif pump in game.facilities.VALVES: add_task(out,pump,game.facilities.JOBS[pump].title)
	var clock=preload("res://scripts/campaign/ninth_shift.gd").nearest(game,game.local_player,manual_target)
	if not clock.is_empty():
		add_task(out,clock,"给九号打卡 · "+game.world.layout.at(game.world.targets[clock].position).title,true,"九号灯亮时松手。它能替全队挡一次凝视客。")
	return extras(out,s,game.local_player)

func extras(out: Array,s: Dictionary,p) -> Array:
	if s.overheat: add_task(out,"valve","故障 · 冷却回路过热")
	for key in game.facilities.JOBS:
		if game.facilities.JOBS[key].required or s.facility_done.get(key,false): continue
		if not out.any(func(job): return job.key==key): add_task(out,key,game.facilities.JOBS[key].title,true)
	for i in range(5):
		var key="tape_"+str(i)
		if not s.tapes.has(key): add_task(out,key,"可选 · 封存原始录音 %02d" % (i+1),true)
	if p.battery<45: add_task(out,"charge","补给 · 终端充电",true)
	if campaign_facility():
		loose(out,s,"tapes")
		if Care.available(game,p): add_task(out,Care.KEY,"B2 · 诊疗室急救站",true)
	elif p.exposure>=10 and s.medical_uses>0: add_task(out,"medical_station","补给 · 稳定身份",true)
	if not p.detector: add_task(out,"emf","装备 · 领取感应仪",true)
	return out

# Only the selected task has a measured walking trace. When two rooms
# share XZ but differ in level, the vertical gap is not a walking distance.
func walking_distance(job: Dictionary) -> int:
	var feet=game.local_player.position
	if Passage.lane(game.state,game.local_player)>=0 or Levels.private_floor(feet) or Levels.private_floor(job.pos): return -1
	if job.key==selected and routed and route_at>0. and turns.start<turns.remaining.size():
		return roundi(feet.distance_to(turns.steps[turns.start])+turns.remaining[turns.start])
	if Levels.number(feet)!=Levels.number(job.pos): return -1
	return roundi(feet.distance_to(job.pos))

func entry_for(key: String) -> Dictionary:
	if not key.is_empty():
		for job in entries:
			if job.key==key: return job
	return {}

func current() -> Dictionary:
	return entry_for(selected)

func presentation_signature() -> int:
	# Moving rescue targets and elapsed time do not rebuild the phone page.
	return hash([selected,prefer_maintenance,entries.map(func(job):return [job.key,job.label,job.optional,job.get("hint",""),job.get("cue",{})])])

func point_at(key: String):
	var target=Vector3.ZERO if key.is_empty() else destination(key).get("position",Vector3.ZERO)
	if selected==key and not key.is_empty():
		if key!="dossier" and not key.begins_with("loose_"): return
		if target==(turns.focus if routed else waypoint): return
	selected=key; route_at=0; routed=false; route_points.clear(); turns.clear()
	waypoint=target

func track(key: String):
	if campaign_facility() or game.subway.active():
		if entry_for(key).is_empty(): return
		if key!="rescue":
			medical_detour=false
			manual_target=key
		refresh()
	else:
		# The row that was clicked may have been completed since it was drawn.
		# Resolve that key, never a replacement that slipped into the same row.
		refresh()
		if not entry_for(key).is_empty(): point_at(key)

func refresh():
	# B-07 serves two different tasks. A remaining dressing is not a reason
	# to keep following a fuse that somebody else has already collected.
	var fuse_pin=manual_target=="supply_campaign" and entry_for(manual_target).get("cue",{}).get("fuses",false)
	entries=catalogue()
	var rescue=not entries.is_empty() and entries[0].key=="rescue"
	if campaign_facility() or game.subway.active():
		var pin=entry_for(manual_target)
		if pin.is_empty() or (fuse_pin and pin.optional): manual_target=""
		if manual_target=="supply_campaign" and game.local_player.storage_key==manual_target: manual_target=""
		if medical_detour and (entry_for(Care.KEY).is_empty() or game.local_player.inventory.amount("aid",game.local_player)>0):
			medical_detour=false
		var target=Care.KEY if medical_detour else manual_target
		if target.is_empty() and prefer_maintenance and campaign_facility():
			var next=maintenance_target(game.state)
			if not entry_for(next).is_empty(): target=next
		if target.is_empty() and not entries.is_empty(): target=str(entries[0].key)
		point_at("rescue" if rescue else target)
	else:
		# The rescue desk interrupts only once. Respect an explicit switch
		# during the rescue, otherwise resume the interrupted stop if still live.
		if rescue and not had_rescue:
			manual_target=selected
			point_at("rescue")
		elif not rescue:
			if had_rescue and selected=="rescue": point_at(manual_target)
			manual_target=""
		# If a teammate reads our paper, follow its controls rather than
		# sending the whole group back to the first unrelated pickup.
		if selected.begins_with("order_note_"):
			var station="order_console_"+selected.trim_prefix("order_note_")
			if not entry_for(station).is_empty(): point_at(station)
		if current().is_empty():
			point_at(entries[0].key if not entries.is_empty() else "")
	had_rescue=rescue
	page=clampi(page,0,ShiftLog.pages(self)-1)


func cycle(direction: int):
	refresh()
	if entries.is_empty(): return
	var keys=entries.map(func(job): return job.key)
	track(keys[posmod(keys.find(selected)+direction,keys.size())])

func input(event: InputEvent) -> bool:
	if game.phase!="playing" or not is_instance_valid(game.local_player) or game.local_player.captured or game.ui_block or game.local_player.monitor: return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key=event.physical_keycode if event.physical_keycode else event.keycode
		if key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
			cycle(-1 if key==KEY_BRACKETLEFT else 1)
			if game.hud.rules_visible and ShiftLog.standalone(game): ShiftLog.follow(self)
			return true
	if game.hud.rules_visible and ShiftLog.shown(game): return ShiftLog.input(game,event)
	return false

func _process(_delta):
	if game.phase!="playing": manual_target=""; medical_detour=false; return
	var now=Time.get_ticks_msec()/1000.0
	# Catch the replicated change while the cabinet is still open. Closing
	# the bag inside one polling interval used to leave the compass on B-07.
	if (campaign_facility() or ShiftLog.standalone(game)) and is_instance_valid(game.local_player):
		var stock=int(game.state.get("team_fuses",0))
		var drawer=manual_target=="supply_campaign" and game.local_player.storage_key==manual_target
		var lift=0
		if game.director.Car.called(game.state):
			lift=1 if game.state.elapsed<game.state.elevator_ready_at else 2
		var serial=int(game.state.get("ground_serial",0))
		var collected=selected=="dossier" and not game.state.get("case_ground",false)
		if collected or drawer or stock!=last_stock or lift!=last_dispatch or serial!=last_ground:
			last_ground=serial
			refresh_at=0.
			route_at=0.
			last_stock=stock
			last_dispatch=lift
	# The player can be injured even after taking a dose. Consume the
	# replicated treatment edge now, not at the next periodic path query.
	if (medical_detour or manual_target==Care.KEY) and is_instance_valid(game.local_player):
		var p=game.local_player
		if p.inventory.action=="aid" and p.inventory.busy(p):
			medical_detour=false
			if manual_target==Care.KEY: manual_target=""
			refresh_at=0.
	if now>=refresh_at: refresh(); refresh_at=now+.3
	if selected=="" or not is_instance_valid(game.local_player) or game.local_player.captured: return
	if Passage.lane(game.state,game.local_player)>=0:
		if routed or not route_points.is_empty(): update_route()
		return
	if now>=route_at: update_route()
	elif routed:
		var mark=destination(selected)
		if mark.is_empty(): update_route()
		elif turns.due(now,mark.position,game.local_player):
			if mark.position.distance_squared_to(turns.focus)>.04 or in_reach(game.local_player,selected,3.) or not turns.steer(self,game.local_player,now):
				update_route()

func in_reach(p,key: String,distance: float) -> bool:
	var mark=destination(key)
	if mark.is_empty(): return false
	var target=mark.position
	if mark.has("pickup"):
		var eye=game.ground.pickup_eye(p)
		return eye.distance_to(target)<=minf(game.ground.REACH,distance) and game.ground.line(p,eye,target).is_empty()
	if key=="power" and p.position.x>target.x-.6: return false
	return game._near(p,key,minf(distance,Reach.RANGE)) and can_aim(p.position,key)

func can_aim(pos: Vector3,key: String) -> bool:
	# An unobstructed sightline to the far side of a tap, locker or
	# intercom can still hit the wrong device first.
	var target=destination(key)
	if target.is_empty(): return false
	if target.has("pickup"): return game.ground.line(game.local_player,pos+Vector3.UP*1.64,target.position).is_empty()
	var query=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*1.64,target.position,13)
	query.collide_with_areas=true
	query.exclude=[game.local_player.get_rid()]
	var hit=game.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider==target.area

func update_route():
	var now=Time.get_ticks_msec()*.001
	route_at=now+turns.REPLAN
	turns.clear()
	route_points.clear()
	routed=false
	var mark=destination(selected)
	if mark.is_empty(): return
	var target=mark.position; waypoint=target
	if game.subway.active() or not game.nav_ready: return
	var p=game.local_player
	if Passage.lane(game.state,p)>=0 or Levels.private_floor(p.position) or Levels.private_floor(target): return
	if selected=="exit" and game.director.Car.called(game.state) and game.world.layout.at(p.position).id=="elevator":
		waypoint=game.director.Car.DEST
		return
	# A fuse tube is behind the cabinet. Close in a straight line is not
	# necessarily reachable: keep guiding around the back of the panel.
	if in_reach(p,selected,3.): return
	var from=game.reachable_cell(p.position)
	var candidates=[]
	for x in range(-4,5):
		for z in range(-4,5):
			var cell=Levels.cell(target)+Vector2i(x,z)
			if not game.nav.is_in_boundsv(cell) or game.nav.is_point_solid(cell): continue
			var pos=Levels.point(cell)
			if game.world.layout.at(pos).id=="holding": continue
			# Use the same range and side as the eventual interaction, including
			# stations without a custom range. A ground item uses eye distance.
			if mark.has("pickup"):
				if (pos+Vector3.UP*1.64).distance_to(target)>game.ground.REACH: continue
			else:
				if selected=="power" and pos.x>target.x-.6: continue
				if not game.within_reach(pos,selected): continue
				var eye=pos+Vector3.UP*1.45
				if not game.clear_line(eye,Reach.nearest(mark.area,eye)): continue
			var gap=Vector2(pos.x-target.x,pos.z-target.z).length()
			var score=absf(gap-1.55)+pos.distance_to(p.position)*.12
			if selected=="power": score+=absf(pos.z-target.z)
			candidates.append({"cell":cell,"score":score})
	candidates.sort_custom(func(a,b): return a.score<b.score)
	# A row of blocked sight lines must not consume the pathfinding budget.
	var tries=0
	for candidate in candidates:
		if tries>=8: break
		if not can_aim(Levels.point(candidate.cell),selected): continue
		tries+=1
		var path=preload("res://scripts/campaign/safe07_airlock.gd").route(game,from,candidate.cell)
		if path.is_empty(): continue
		turns.build(game,path,target)
		route_points=turns.steps
		if path.size()>1: turns.steer(self,p,now)
		return

func draw(h):
	var p=game.local_player
	if game.ui_block or p.monitor or p.hidden or p.captured or h.modal!="" or h.rules_visible or h.backpack.visible: return
	if selected=="" or not game.world.targets.has(selected) or Passage.lane(game.state,p)>=0: return
	# The field instrument owns both public bearings and loss of signal.
	if campaign_facility(): return
	if Levels.private_floor(p.position):
		if Levels.off_hook(p.position): return
		h.text(Vector2(55,172),"定位中断  ·  沿回程廊找 07-乙",17,Color("efc398"))
		return
	var job={}
	for entry in entries:
		if entry.key==selected: job=entry; break
	if job.is_empty(): return
	if selected=="exit" and game.director.Car.called(game.state) and game.world.layout.at(p.position).id=="elevator": return
	var ink=Color("f07b62") if selected=="rescue" else Color("e3c6a6")
	var delta=waypoint-p.position
	var direction=Bearing.planar(delta,p.yaw)
	var bearing=Bearing.instruction(Bearing.turn(direction)) if direction!=Vector2.ZERO else "已到达"
	if not campaign_facility() and not game.state.get("metro",{}).has("escort"):
		h.text(Vector2(55,172),bearing+"  B%d · "%Levels.number(Levels.public_pin(job.pos))+job.label.left(27),17,ink)
		h.text(Vector2(55,197),"%dm  ·  %s  ·  [ / ] 切换目标" % [int(p.position.distance_to(job.pos)),"沿通道" if routed else "目标方向"],13,Color("b7b2ad"))
	var camera=p.camera
	if p.hold_key!="campaign_manifest" and not camera.is_position_behind(waypoint):
		var screen=h.local_point(camera.unproject_position(waypoint))
		if Rect2(180,240,1080,370).has_point(screen) and p.aim_target()!=selected:
			h.line(screen+Vector2(0,-7),screen+Vector2(7,0),ink)
			h.line(screen+Vector2(7,0),screen+Vector2(0,7),ink)
			h.line(screen+Vector2(0,7),screen+Vector2(-7,0),ink)
			h.line(screen+Vector2(-7,0),screen+Vector2(0,-7),ink)
			if not campaign_facility() and not game.state.get("metro",{}).has("escort"): h.text(screen+Vector2(13,5),"路线" if routed else "任务",12,ink)
