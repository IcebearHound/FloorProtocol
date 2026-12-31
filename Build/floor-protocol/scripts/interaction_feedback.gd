extends RefCounted
const FieldInput=preload("res://scripts/field_mouse.gd")
const PadMotion=preload("res://scripts/pad_motion.gd")
## Campaign/night-shift adapters; only local attempt presentation may invalidate.
const HatchEscape=preload("res://scripts/campaign/five_day_hatch_escape.gd")
static func hold(id: String,title: String,seconds: float,progress: float,active: bool,source: String) -> Dictionary:
	return {"id":id,"source":source,"kind":"hold","key":"E","title":title,"seconds":seconds,"progress":clampf(progress/maxf(.001,seconds),0,1),"status":"active" if active else "paused" if progress>0 else "idle","tip":"松键暂停 · 保持对准操作位置"}

static func campaign(c,key: String) -> Dictionary:
	# A special owner can outlive its card (e.g. rescue cancellation in flight).
	# Invalidate local presentation before choosing any HUD; task truth is untouched.
	c.five_day.refresh_hold_attempt(key)
	var p=c.game.local_player; var id=p.peer_id
	if c.access.riders.has(id): return ladder(c,p,c.access.riders[id])
	if not c.five_day.enabled(): return {}
	var w=c.five_day; var f=c.public.five_day; var world=f.get("world",{}); var s=world.get("hatch_struggle",{}); var escape=s.get("escape",{})
	if f.event=="E-01":
		var crossing=w.evacuation.route.pair.guide(p)
		if not crossing.is_empty(): return crossing
	if f.event=="D5-06" and s.get("grabbed",false) and not escape.is_empty():
		if id==int(f.injury.get("actor",0)):
			var phase=mini(2,int(escape.phase)); var pressed=-1; var arrows=["←","↑","→"]
			var hold_mode=escape.mode=="hold"
			var progress=float(escape.progress)
			var data=hold("release","借力抽回手臂" if hold_mode else ["向左侧移肩","向上抬起前臂","向右抽回手臂"][phase],1.5,progress,false,"escape")
			data.event=str(f.event); data.kind="qte"; data.step=int(escape.phase); data.pressure=float(f.pressure)
			data.seconds=0 # Live assistance changes the rate; show measured segment progress.
			data.step_keys=["","",""] if hold_mode else arrows
			if not hold_mode:
				data.key=arrows[phase]
				pressed=HatchEscape.direction()
			data.support=escape.get("support","")
			data.guarded=preload("res://scripts/campaign/second_handle.gd").collected(c.public)
			data.conflict=pressed==-2
			var held=Input.is_physical_key_pressed(KEY_E) if hold_mode else pressed==phase
			var wrong=data.conflict or (pressed>=0 and pressed!=phase)
			data.status="wrong" if wrong else "active" if held else "paused" if progress>0 else "idle"
			if hold_mode: data.status_text="连续按住 E · 不用换键"
			elif data.conflict: data.status_text="只按一个方向"
			elif wrong: data.status_text="松开 %s · 按住 %s"%["↓" if pressed==3 else arrows[pressed],data.key]
			else: data.status_text="继续按住 %s"%data.key if held else "按住方向键 %s"%data.key
			data.tip=HatchEscape.mode_instruction(hold_mode,progress)
			if w.hatch_struggle.participants().size()>1: data.tip+=" · 同伴可拉扶加速"
			data.tip+=" · 压力满时失败"
			return data
		if key=="five_final_pin":
			var rescue=w.hatch_struggle.escape
			if not rescue.local_assist(): return {}
			var spacer=rescue.has_spacer()
			var button="左键" if spacer and rescue.aid_key==MOUSE_BUTTON_LEFT else "E" if rescue.aid_key==KEY_E else ""
			var data=hold("assist","协助同伴挣脱",4.5,int(escape.phase)*1.5+float(escape.progress),not button.is_empty(),"assist")
			data.event="D5-06"; data.key=button; data.spacer=spacer; data.seated=escape.tool_spent
			data.tip=""; data.seconds=0
			return data
	# In the manual cage the physical gauge shows height. The ordinary
	# traversal prompt owns direction, stops and the door release.
	if p.traversing: return {}
	if key=="five_lower_stock" and w.preparation.reserve.packing.active(): return w.preparation.reserve.packing.feedback()
	if f.event=="D5-06" and key in w.hatch_struggle.edges:
		if w.hatch_struggle.pad_taken(key): return {}
		var started=not f.done.has("press"); var held=f.holds.get("press",{})
		var solo=w.hatch_struggle.participants().size()==1
		var down=w.hatch_struggle.local_edge==key and Input.is_physical_key_pressed(KEY_E)
		var seconds=float(w.Rules.find_task(c.public,"press").seconds)
		var data=hold("press","踩下踏片" if solo else "压住这一侧",seconds,float(held.get("progress",0)),down,"five_day" if started else "pressure")
		data.event=str(f.event); data.tip=""
		if not started:
			data.seconds=0; data.progress=1-float(f.pressure)/100
			if s.get("stop",false) and w.hatch_struggle.required()==1:
				if not down and float(f.pressure)<12.: return {}
				data.title="踩住卸力" if not down else "压低盖板"
				data.status_text="按住" if not down else "可以松手" if f.pressure<1 else "别松手"
			else:
				if down and not solo:
					data.title="踩住踏片"; data.status_text="可以转头"
				else: data.status_text="别松手" if down else "按住 E"
		return data
	var task=w.interaction.primary(key)
	# E is always the handoff. Only show a demonstration progress strip while actually
	# watching the optional demonstration, never over the ordinary prompt.
	if key=="five_medical_nurse" and w.hold_event=="D3-02" and w.local_hold in ["surface","supplies","record"] and w.holding_task():
		task=w.Rules.find_task(c.public,w.local_hold)
		if not w.Rules.available(c.public,task): return {}
	if task.is_empty() or task.get("mode","")!="hold" or str(f.event)=="D5-07" and str(task.id)=="rest": return {}
	if f.event=="D5-07" and task.id=="record" and w.medical_care.bench_action().value!="record": return {}
	# Pressure edges and escape have their own physical input owners above.
	if str(f.event)=="D5-06" and str(task.id) in ["press","release"]: return {}
	var button=w.work_button(key,task.id)
	var secondary=button!=KEY_E
	if w.conversation(key): return {}
	if not w.charge_blocker_hint(task).is_empty(): return {}
	if preload("res://scripts/campaign/physical_items.gd").before_hold(c.public,p,task): return {}
	var fitting=f.event=="D3-05" and str(task.id).ends_with("_fit")
	var frame=str(task.id).get_slice("_",0)
	if fitting and not w.reinforcement.fitting_block(frame).is_empty(): return {}
	var held=f.holds.get(str(task.id),{}); var progress=float(held.get("progress",0))
	var requested=w.local_hold==str(task.id) and w.hold_event==str(f.event) and w.holding_task()
	# A paused job keeps its partial progress in the same shortcut.
	if secondary and not requested and held.is_empty(): return {}
	var attempt=w.hold_attempt
	var matching=requested and attempt.get("live",false) and int(attempt.get("actor",0))==id and str(attempt.get("event",""))==str(f.event) and str(attempt.get("task",""))==str(task.id)
	if str(f.event)=="D3-02" and str(task.id) in ["trolley","wheelchair"]:
		return w.clinic.push_feedback(str(task.id),id,attempt if matching else {})
	var accepted=matching and attempt.get("state","")=="accepted"
	var owns_hold=not held.is_empty() and int(held.get("actor",0))==id and not held.get("released",false)
	var data=hold(str(task.id),str(task.title),float(task.get("seconds",1)),progress,accepted and owns_hold,"five_day")
	data.event=str(f.event)
	data.key=FieldInput.caption(button)
	if f.event=="D3-06" and secondary:
		data.title="固定应急板" if task.id=="glass" else ("对准插销座" if data.progress<.4 else "推入插销" if data.progress<.83 else "压下把手")
	if f.event=="D3-02" and secondary: data.tip=""; data.seconds=0
	if f.event=="D5-06":
		data.title={"bar":"拔出横杆","pin":"压进销座","latch":"扳下锁扣"}.get(str(task.id),data.title)
		data.tip=""
	if f.event=="D2-04" and task.id in ["isolate","module","cover"]:
		if task.id=="isolate": data.title="打开检修盖" if data.progress>.8 else "验电"
		elif task.id=="module": data.title="取下旧件" if data.progress<.5 else "推入新件"
		else: data.title="扣紧盖板"
		data.tip=""
		data.seconds=0
	if f.event=="D2-01" and task.id=="glass":
		data.title=w.window.Setting.words(data.progress)
		data.tip=""
		data.seconds=0
	if f.event=="D5-03" and task.id in ["module","crank"]:
		data.title="压入模块" if task.id=="module" else "摇紧红轮"
	if f.event=="D2-03" and task.id in ["cart","isolate"]:
		w.fuel.travel_feedback(data,p)
	if fitting:
		var work=f.world.reinforcement.doors[frame].get("work",{})
		data.title=w.Rules.action_words(c.public,task)
		data.seconds=float(w.reinforcement.WORK_SECONDS[frame])
		data.progress=clampf(float(work.get("elapsed",0))/data.seconds,0,1)
		if int(work.get("stage",0))>=int(w.reinforcement.WORK_COUNTS[frame]): data.progress=1
		if requested and (p.inventory.equipped!="repair_stock" or p.inventory.busy(p)):
			data.status_text="取出配件"
	if w.Rules.SkillCheck.selected(str(f.event),str(task.id)):
		data.kind="skill_check"; data.tip="保持 "+data.key+" 操作 · 圆盘白区按空格成功，金区完美 · 松键暂停"
		var skill=w.skill_checks.view(task,held) if not FieldInput.held(button) or accepted and owns_hold else {}
		if not skill.is_empty():
			data.skill_check=skill
			if skill.phase in ["warning","active"]:
				data.status_text="检定中 · 操作进度暂停" if skill.running else "检定已暂停 · 按住 "+data.key+" 继续"
			elif skill.phase=="miss": data.status="retry"; data.status_text="检定失误 · 准备重试"
			elif skill.phase in ["good","great"]: data.status_text="完美检定 · 操作继续" if skill.phase=="great" else "检定成功 · 操作继续"
	if not held.is_empty() and int(held.actor)!=id and not held.get("released",false): data.status="waiting"; data.tip="等待同伴完成此处操作"
	elif data.progress>=1: data.status_text="工时已满 · 等待现场条件满足"; data.seconds=0
	if f.event=="D3-04" and task.id=="survivor":
		data.seconds=0; data.tip=""
		if data.status=="active":
			data.title="托住她" if progress<.35 else "拉她起来"
			data.status_text="别松手"
		if data.status=="waiting": data.status_text="同伴在扶她"
		return data
	if f.event=="D3-04" and task.id in ["track","close","lock"]:
		data.seconds=0; data.tip=""
		var title={"track":"推开小车","close":"转动绞盘","lock":"拉下插销"}[task.id]
		var out_of_reach=w.camp.reach_hint(p,task.station)
		if not out_of_reach.is_empty():
			data.status="blocked"; data.status_text=out_of_reach
			data.title=title
			return data
		elif task.id=="lock" and not w.camp.all_inner():
			data.status="blocked"; data.status_text="等同伴进门"
		elif held.get("jammed",false):
			data.status="blocked"; data.status_text="让开门轨" if task.id=="close" else "让开门扇"
		elif task.id=="close":
			var partner=w.camp.assisting(f)
			if accepted and not owns_hold:
				data.status="active"; data.status_text="合力收门"
			elif data.status=="waiting":
				data.status="idle"; data.status_text="按住帮忙"
			elif partner: title="一起收门"
		if data.status!="waiting" and (not matching or accepted):
			data.title=title
			return data
	# Input intent, accepted/rejected feedback and public progress are separate facts.
	if data.status=="waiting":
		data.erase("status_text"); data.erase("skill_check"); data.tip="等待同伴完成此处操作"
	elif matching and not accepted:
		data.erase("skill_check"); data.status="blocked" if matching and attempt.get("state","")=="rejected" else "pending"
		data.status_text="暂时无法操作" if data.status=="blocked" else "等待现场确认"
		data.tip=str(attempt.get("reason","")) if data.status=="blocked" else "保持 E · 等待现场接受操作"
	elif matching and not owns_hold:
		data.erase("skill_check"); data.status="pending"; data.status_text="操作已接受 · 等待进度同步"
		data.tip="保持 E · 进度以现场记录为准"
	if secondary: data.tip=str(data.tip).replace("保持 E","保持 "+data.key)
	if data.title!=task.title: data["stage_label"]=true
	if f.event=="D2-04" and task.id=="isolate" and data.status=="idle" and w.local_hold.is_empty():
		if c.phone_power.voice_online() and not c.phone_power.docked() and w.alley.offer():
			data.status_text="按住 E　·　Tab 回拨周师傅"
	if f.event=="D5-07" and task.id=="dress": w.medical_care.dress_feedback(data)
	return data

static func ladder(c,p,rail: Dictionary) -> Dictionary:
	var total=float(rail.lengths[-1]); var distance=float(rail.distance)
	if not c.game.authority:
		# Clients receive the player's actual rail position, not host distance.
		var nearest=INF
		for i in range(1,rail.points.size()):
			var start=rail.points[i-1]; var segment=rail.points[i]-start
			var ratio=clampf((p.position-start).dot(segment)/maxf(.001,segment.length_squared()),0,1)
			var gap=p.position.distance_squared_to(start+segment*ratio)
			if gap<nearest: nearest=gap; distance=float(rail.lengths[i-1])+segment.length()*ratio
	var up=PadMotion.forward()>0
	var held=absf(PadMotion.forward())>.001 and rail.phase=="climbing"
	var initial_down=bool(c.targets[str(rail.key)].get_meta("descending",true)) if c.targets.has(str(rail.key)) else true
	if not held: up=not initial_down
	var travelled=distance if up else total-distance
	var data=hold(str(rail.key),"梯道 · "+("上行" if up else "下行"),total/c.access.SPEED,travelled/c.access.SPEED,held,"ladder")
	data.key="W" if up else "S"; data.phase=str(rail.phase); data.tip="按住 W 上行 · 按住 S 下行 · 松键停留，可反向返回"
	if rail.phase!="climbing": data.seconds=0; data.status_text="正在打开盖板" if rail.phase=="opening" else "已到出口 · 正在合盖"
	return data

static func facility(g,key: String) -> Dictionary:
	var p=g.local_player; var s=g.state; var duration=0.0; var status=""
	var stub=preload("res://scripts/campaign/safe07_underprint.gd")
	var bell=preload("res://scripts/campaign/safe07_circuit.gd")
	if key.begins_with("haul_"):
		var lift=preload("res://scripts/campaign/safe07_freight.gd")
		if p.station_latched or not lift.status(s,key).is_empty(): return {}
		duration=lift.HOLD
		if not g._near(p,key): status="靠近选层器" if key.begins_with(lift.STOP) else "靠近呼梯按钮"
	elif key in bell.KEYS:
		var logbook=s.get("imprints",{})
		if p.station_latched or not bell.inside(logbook,p.position) or logbook.ring.has("reply"): return {}
		duration=bell.HOLD[bell.KEYS.find(key)]
		if not g._near(p,key): status="靠近总机按键"
		elif logbook.ring.lines.contains("_"): status="看分机铜铃下的灯，抄齐四路"
		elif s.elapsed<logbook.ring.get("next_at",-INF): status="等待回铃键复位"
	elif key.begins_with("proof_"):
		var contact=preload("res://scripts/campaign/safe07_contact.gd")
		var book=s.get("imprints",{})
		var file=s.get("section_file",{})
		var master=key==contact.MASTER and file.has("entered") and not file.has("choice")
		if p.station_latched or not (master or contact.inside(book,p.position)): return {}
		if key.begins_with(contact.SHUNT) and book.get("negative",{}).has("dark"): return {}
		duration=contact.HOLD
		if not g._near(p,key): status="靠近复核窗" if key.begins_with(contact.RELEASE) else "走到总闸正面"
		elif key.begins_with(contact.RELEASE):
			if not book.negative.has("dark"): status="灯路接通  ·  投影未显"
			elif s.elapsed-book.negative.dark<contact.DEVELOP: status="正在显影"
	elif key.begins_with("bleed_"):
		var relief=preload("res://scripts/campaign/safe07_relief.gd")
		if p.station_latched or not relief.inside(s.get("imprints",{}),p.position): return {}
		duration=relief.HOLD
		if not g._near(p,key): status="走到手轮正面"
	elif key==stub.FOURTH:
		var feed=preload("res://scripts/campaign/safe07_paper_feed.gd")
		if not feed.offered(s) or p.station_latched: return {}
		duration=feed.HOLD
		if not g._near(p,key): status="靠近 04 窗"
	elif stub.October.index(key)>=0:
		var machine=stub.October.index(key)
		duration=stub.October.duration(s,machine)
		if not g._near(p,key): status="走到柜前"
		elif stub.October.reel(s,machine).has("finish"): status=stub.October.prompt(s,machine)
		elif p.station_latched: status="松开簧片"
	elif key in stub.KEYS or key==stub.PALM:
		if s.get("section_file",{}).has("choice"): return {}
		duration=stub.duration(s,key)
		if not g._near(p,key): status="靠近签收台"
		else: status=stub.reason(g,p,key)
		var offer=s.get("section_file",{}).get("offer",{})
		if offer.get("actor")==p.peer_id and offer.key==key and p.station_latched:
			status="等同伴按左窗 · 松手撤回" if offer.pair else "松手，去左窗落印"
		elif p.station_latched and status.is_empty(): status="松开后再按"
	elif g.facilities.JOBS.has(key):
		if s.get("facility_done",{}).get(key,false): return {}
		duration=float(g.facilities.JOBS[key].duration); status=g.facilities.blocked_reason(key)
	elif key.begins_with("relay_"):
		if s.get("wing_relays",{}).get(key,false): return {}
		duration=g.world.wing.throw_duration(key)
		if not s.get("power_done",false) or not g.facilities.ready_for(key): status="先完成供电与前置检修"
	elif key in ["archive","dossier","exit","rescue","charge"]:
		if key=="exit":
			if s.get("campaign_mode",false) and not g._near(p,key): return {}
			if g.director.lift_step(p) not in ["file","call","depart"]: return {}
		if key=="archive" and s.has("double_entry") and not preload("res://scripts/campaign/double_entry.gd").sealed(s): return {}
		if key=="archive" and s.get("archive_done",false) or key=="dossier" and not s.get("case_ground",false): return {}
		if key=="rescue" and g.expedition.detained()==0: return {}
		if key=="charge" and p.battery>=100.: return {}
		duration=g.expedition.rescue_time(p) if key=="rescue" else .8 if key=="dossier" else g.director.filing_time() if key=="exit" else preload("res://scripts/campaign/double_entry.gd").DRAW_TIME if key=="archive" and s.has("double_entry") else 3.0
	elif key in ["campaign_manifest","campaign_service","campaign_neighbor"]:
		if key=="campaign_manifest" and s.get("campaign_manifest",false): return {}
		if key=="campaign_neighbor" and (s.get("campaign_help",false) or s.get("campaign_neighbors",[]).is_empty()): return {}
		if key=="campaign_service":
			if not s.get("power_done",false): status="先恢复主配电"
			elif not s.get("campaign_manifest",false): status="先核对原始转运名单"
			elif not s.get("wing_relays",{}).get("relay_pump",false): status="先重启泵房旁路"
		duration=3.0
		if key=="campaign_manifest":
			duration=load("res://scripts/campaign/transfer_print.gd").EXPOSURE
	elif key.begins_with("supply_"):
		if s.get("searched",{}).has(key): return {}
		duration=2.0
	elif key=="medical_station" and g.guidance.campaign_facility():
		var care=preload("res://scripts/campaign/facility_care.gd")
		if not care.available(g,p) or p.station_latched or p.inventory.busy(p): return {}
		if not g._near(p,key): status="走到急救站前"
		duration=care.DRAW
	elif key.begins_with("tape_") or key in ["valve","medical_station"]:
		if key.begins_with("tape_") and key in s.get("tapes",[]): return {}
		if key=="valve" and not s.get("overheat",false): return {}
		if key=="medical_station" and (s.medical_uses<=0 or p.exposure<10): return {}
		duration=g.expedition.service_time(p,key)
	elif key.begins_with("person_p"):
		if not g.subway.active() or s.metro.stage!="docked" or g.subway.Pass.stamp_for(s.metro,key,p)!="": return {}
		duration=1.3
	if duration<=0 or not g.world.targets.has(key): return {}
	var progress=p.hold_progress if p.hold_key==key else 0.
	if key in g.facilities.VALVES:
		progress=maxf(progress,g.facilities.retained(s,key))
	if g.world.targets[key].has("reach") and status.is_empty() and not g._near(p,key):
		status="靠近档案夹" if key=="archive" else "走到手轮正面" if key in g.facilities.VALVES else "走到闸前" if key=="relay_pump" else "靠近台灯"
	var data=hold(key,str(g.world.targets[key].title).split(" · 按住")[0].split(" · 长按")[0],duration,progress,p.task_hold and p.task_target==key,"facility")
	if key.begins_with("person_p"): data.title="验活体签章"
	elif key.begins_with("supply_"):
		var fuse=g.storage.sealed_fuse(key)
		data.subject="保险丝" if fuse else "B-07" if key=="supply_campaign" else "物资"
		data.title=("拔出" if fuse else "打开 " if key=="supply_campaign" else "翻找")+data.subject
	elif key.begins_with("relay_"): data.title="重启"+g.world.wing.RELAY_NAMES[key]
	elif g.facilities.JOBS.has(key): data.title=g.facilities.JOBS[key].title.get_slice(" · ",1)
	else: data.title={"campaign_manifest":"抽出夹页","campaign_service":"呼叫接应","campaign_neighbor":"接通邻居","archive":"取出档案" if s.has("double_entry") else "封存档案","exit":"核验电梯","valve":"排除过热"}.get(key,data.title)
	data.tip=""
	data.show_progress=false
	if data.status=="active": data.status_text="按住不放"
	if key in bell.KEYS:
		data.show_progress=true
		data.tip="四路分机   ·   "+bell.legend(s.imprints.ring.lines)
	if key==stub.FOURTH:
		data.title="抽出退号存根"
		data.show_progress=true
	if stub.October.index(key)>=0:
		var machine=stub.October.index(key)
		data.title=stub.October.prompt(s,machine)
		data.tip=stub.October.CLUES[machine] if stub.October.reel(s,machine).is_empty() else ""
		data.show_progress=true
	if key in stub.KEYS or key==stub.PALM:
		var description=stub.instructions(g,p,key)
		data.title=description[0]
		data.tip=description[1]
		data.show_progress=true
	if key in g.facilities.VALVES:
		data.title="关进水阀" if key=="facility_inlet" else "开泄压阀"
		var teeth=g.facilities.notch(s,key)
		data.status_text="拧动手轮" if teeth==0 else "已卡住  %d / 4"%teeth
	elif key=="relay_pump":
		data.title="合上旁路"; data.status_text="向上推闸"
	if key=="exit" and s.get("campaign_mode",false):
		data.title="呼叫电梯" if s.case_delivered else "交档并呼梯"
		if not s.case_delivered and p.inventory.busy(p): return {}
	if key=="medical_station" and g.guidance.campaign_facility():
		data.title="包扎伤口" if p.health<p.max_health() else "稳定身份"
		data.status_text="取用中" if data.status=="active" else "公用  %d / 2"%int(s.medical_uses)
	if key=="rescue":
		data.title="复核并解封"
		data.status_text="收容中  %d 人"%g.expedition.detained()
	if key=="charge":
		data.progress=p.battery/100.0; data.seconds=0
		data.status_text="正在充电" if data.status=="active" else "按住充电"
		data.tip="电量 %d%% · 松键停止充电"%floori(p.battery)
	if not status.is_empty(): data.status="blocked"; data.status_text=status; data.tip=""; data.show_progress=false
	return data

static func outcome(g,previous: Dictionary) -> String:
	if previous.is_empty() or previous.get("status","") in ["complete","failed"]: return ""
	var source=str(previous.get("source","")); var id=str(previous.get("id","")); var c=g.campaign
	if source=="revive":
		var patient=g.players.get(int(id)); return "complete" if is_instance_valid(patient) and not patient.downed else ""
	if source=="ladder" and previous.get("phase","")=="closing" and not c.access.riders.has(g.local_player.peer_id): return "complete"
	if source in ["five_day","escape"]:
		var f=c.public.get("five_day",{})
		if f.get("failed",false): return "failed"
		if f.get("done",{}).has(id) or str(previous.get("event","")) in f.get("history",[]): return "complete"
	if source=="facility":
		var s=g.state
		if id==preload("res://scripts/campaign/safe07_underprint.gd").PALM and s.get("section_file",{}).has("choice"): return "complete"
		if id==preload("res://scripts/campaign/safe07_underprint.gd").FOURTH and s.get("imprints",{}).get("refund",{}).has("claimed"): return "complete"
		if s.get("facility_done",{}).get(id,false) or s.get("wing_relays",{}).get(id,false) or id in s.get("tapes",[]): return "complete"
		if id=="archive" and s.get("archive_done",false) or id=="dossier" and not s.get("case_ground",false): return "complete"
		if id=="rescue" and g.expedition.detained()==0: return "complete"
		if id=="charge" and g.local_player.battery>=100.: return "complete"
		if id=="valve" and not s.get("overheat",false): return "complete"
		if id=="campaign_manifest" and s.get("campaign_manifest",false) or id=="campaign_neighbor" and s.get("campaign_help",false): return "complete"
		if id.begins_with("supply_") and (g.local_player.storage_key==id or s.get("searched",{}).get(id,0)==g.local_player.peer_id): return "complete"
	return ""
