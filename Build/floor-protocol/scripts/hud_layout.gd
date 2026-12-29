extends RefCounted
const Frame=preload("res://scripts/field_frame.gd")
const Bearing=preload("res://scripts/travel_bearing.gd")

const ShiftLog=preload("res://scripts/shift_log.gd")
const Strip=preload("res://scripts/shift_strip.gd")
const Readout=preload("res://scripts/facility_readout.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Physical=preload("res://scripts/campaign/physical_items.gd")
const Icons=preload("res://scripts/item_icons.gd")
const PAPER=Color("f1ede6")
const FADED=Color("b7b2ad")
const AMBER=Color("e3c6a6")
const RED=Color("f07b62")

static func draw(h):
	h.pursuit_key=""
	var g=h.game
	var p=g.local_player
	if not is_instance_valid(p): return
	var s=g.state
	if p.death_until>s.get("elapsed",0):
		var timeline=preload("res://scripts/execution_timeline.gd")
		var t=s.get("elapsed",0)-p.death_started
		var hit=timeline.impact(t)
		h.rect(Rect2(0,0,1440,900),Color(.14,.018,.012,.08+hit*.16))
		var screen=Frame.screen(h.canvas)
		for i in range(6):
			var edge=18.0+i*11.0
			var color=Color(.06,.008,.005,(.14+hit*.13)*(1-float(i)/7))
			h.rect(Rect2(screen.position,Vector2(edge,screen.size.y)),color)
			h.rect(Rect2(screen.end.x-edge,screen.position.y,edge,screen.size.y),color)
		var blink=sin(clampf((t-1.43)/.13,0,1)*PI)*.7
		h.rect(Rect2(0,0,1440,900),Color(0,0,0,maxf(blink,timeline.blackout(t))))
		return
	if p.captured:
		g.spectator.draw(h)
		return
	if g.reception.talking or (g.ui_block and is_instance_valid(g.campaign) and g.campaign.enabled and g.campaign.panel.visible): return
	if p.downed and g.guidance.campaign_facility():
		preload("res://scripts/pursuit_cue.gd").down(h,g,p)
		return
	if p.hidden:
		preload("res://scripts/shelter_view.gd").draw(h,g,p)
		return
	if g.director.Car.called(s) and not g.subway.active():
		var age=g.director.Car.close_age(s)-g.director.Car.CLOSE
		if age>=0.:
			var fade=smoothstep(g.director.Car.AFTER-.34,g.director.Car.AFTER-.05,age)
			h.rect(Rect2(0,0,1440,900),Color(0,0,0,fade))
			return
	if h.backpack.visible and not h.backpack.container.is_empty(): return
	if g.field_devices.inspecting() or g.field_devices.pulling():
		preload("res://scripts/facility_dial.gd").clock(h,s.remaining)
		if g.field_devices.filing(): preload("res://scripts/campaign/dispatch_intake.gd").cue(h)
		elif g.field_devices.inspecting(): g.field_devices.cabinet.inspection.cue(h)
		else:
			var center=Vector2(720,809)
			h.canvas.draw_circle(center,28.,Color("090e11e6"))
			h.canvas.draw_arc(center,23.,-PI/2,-PI/2+TAU*clampf(p.hold_progress/2.,0.,1.),48,AMBER,3.,true)
			if not Pad.draw(h.canvas,Rect2(center-Vector2(15,13),Vector2(30,26)),"E",PAPER):
				h.canvas.draw_string(h.font,center+Vector2(-20,7),"E",HORIZONTAL_ALIGNMENT_CENTER,40,20,PAPER)
		if g.guidance.campaign_facility():
			# Keep the live corridor image and the slot unobstructed.
			if g.field_devices.filing(): h.canvas.draw_set_transform(Vector2(-441,130))
			preload("res://scripts/pursuit_cue.gd").draw(h,g,p)
			if g.field_devices.filing(): h.canvas.draw_set_transform(Vector2.ZERO)
			preload("res://scripts/facility_signals.gd").draw(h,g,p)
		return
	var shift=ShiftLog.standalone(g)
	if shift and h.rules_visible and h.modal=="" and not p.monitor:
		journal(h,g,p,s)
		return
	var aiming=not p.downed and not p.monitor and not g.ui_block and h.modal=="" and not h.rules_visible and s.get("grip",{}).get(p.peer_id,0.)<=0.
	var target=p.aim_target() if aiming else ""
	if shift: Strip.draw(h,objective(g,s),target)
	else: g.guidance.draw(h)
	if g.guidance.campaign_facility():
		preload("res://scripts/facility_dial.gd").draw(h,objective(g,s))
		if aiming and not h.backpack.visible:
			Frame.dock(h.canvas,Frame.NE)
			preload("res://scripts/campaign/ninth_notice.gd").tag(h,p,s)
			Frame.dock(h.canvas)
	elif not shift and not s.get("metro",{}).has("escort"):
		var time=int(s.get("remaining",720))
		var section="07   /   末班车站" if g.subway.active() else "07   /   NIGHT SHIFT"
		if g.subway.active() and s.metro.stage in ["arriving","docked"]:
			var brief=preload("res://scripts/boarding_pass.gd").brief(s.metro,g.guidance.current().get("key",""))
			h.text(Vector2(55,49),brief[0],19,AMBER)
			h.text(Vector2(206,49),section,14,FADED)
			h.text(Vector2(55,77),brief[1],17,PAPER)
			if s.metro.stage=="arriving": h.text(Vector2(55,162),"留在黄线内",19,PAPER)
		else:
			h.text(Vector2(55,56),section,14,FADED)
			h.line(Vector2(55,70),Vector2(78,70),AMBER,2)
			h.text(Vector2(88,77),objective(g,s),18,PAPER)
		h.text(Vector2(1310,60),"%02d:%02d" % [time/60,time%60],23,RED if time<90 else FADED)
		if p.exposure>=20:
			var title="身份暴露" if p.exposure>=65 else "正在被留意"
			var color=RED if p.exposure>=65 else AMBER
			h.text(Vector2(56,117),title,15,color)
			h.line(Vector2(56,130),Vector2(180,130),Color(0.479,0.468,0.476,.25),2)
			h.line(Vector2(56,130),Vector2(56+124*p.exposure/100,130),color,2)
	if aiming:
		h.canvas.draw_circle(Vector2(720,450),1.4,Color(0.876,0.855,0.87,.65))
		if g.pointer.gameplay() and not h.backpack.visible:
			var pickup=g.ground.hint(p)
			var to=Physical.facility_give_target(p,p.inventory.equipped) if pickup.is_empty() else 0
			if not pickup.is_empty(): Prompt.aim(h.canvas,"E",pickup.trim_prefix("[ E ] "),510.)
			elif to>0: handoff(h,p,g.players[to])
			elif target!="":
				if g.field_devices.handles(target): Readout.draw(h,target)
				elif not h.interaction_indicator.visible: Readout.aim(h,target)
	if not h.rules_visible and not p.monitor: team_marks(h,g,p,s)
	if not shift and not h.rules_visible and not p.monitor and not (is_instance_valid(g.campaign) and g.campaign.enabled):
		for i in range(3): slot(h,Vector2(55+i*65,807),i,int(p.supplies.get(["battery","aid","lure"][i],0)),["电池","H","X"][i])
		h.text(Vector2(330,842),"RB  背包" if Pad.active else "B  背包",15,FADED)
		h.text(Vector2(440,842),p.inventory.NAMES.get(p.inventory.equipped,"手电筒"),15,AMBER)
		h.text(Vector2(254,845),"工具",14,FADED)
		h.canvas.draw_circle(Vector2(294,839),3,AMBER if p.tool_charges>0 else Color(0.338,0.33,0.336,.5))
		if not g.subway.active(): h.text(Vector2(1267,842),Pad.label("R")+"  值班簿",15,FADED)
		if s.get("case_carrier",0)==p.peer_id:
			h.text(Vector2(1130,801),"携带档案   十字→ 放下" if Pad.active else "▱  携带档案   G 放下",16,AMBER)
	if p.stamina<p.max_stamina()-4 and not (is_instance_valid(g.campaign) and g.campaign.enabled):
		h.line(Vector2(650,840),Vector2(790,840),Color(0.423,0.413,0.42,.2),2)
		h.line(Vector2(650,840),Vector2(650+140*p.stamina/p.max_stamina(),840),Color(0.796,0.777,0.791,.65),2)
	if g.guidance.campaign_facility():
		preload("res://scripts/pursuit_cue.gd").draw(h,g,p)
	elif p.gaze>.2 and not p.monitor and h.modal=="" and not h.rules_visible:
		var color=RED if p.gaze>2.5 else AMBER
		h.text(Vector2(608,611),"移开视线" if p.gaze>2.5 else "它停下来了",19,color,true)
		h.line(Vector2(606,627),Vector2(834,627),Color(0.479,0.468,0.476,.22),2)
		h.line(Vector2(606,627),Vector2(606+228*minf(1,p.gaze/3),627),color,2)
	if not (p.downed or p.captured or p.monitor or p.badge or g.ui_block or h.modal!="" or h.rules_visible or h.backpack.visible):
		Frame.dock(h.canvas,Frame.NE)
		preload("res://scripts/pulse_readout.gd").draw(h,p,s)
		Frame.dock(h.canvas)
	var part=fmod(float(s.get("elapsed",0)),48)
	if shift:
		if not p.monitor and not h.backpack.visible and not g.ui_block: preload("res://scripts/facility_signals.gd").shift(h,g,p)
	elif g.guidance.campaign_facility() and not p.monitor:
		preload("res://scripts/facility_signals.gd").draw(h,g,p)
	elif s.get("rules",[]).has("bell") and part>=36 and part<44:
		h.text(Vector2(635,200),"准备静止" if part<40 else "保 持 静 止",23,AMBER,true)
	elif g.is_yellow(): h.text(Vector2(651,200),"关闭手电",20,AMBER,true)
	elif s.get("rules",[]).has("quiet") and fmod(s.get("elapsed",0),72)>=52:
		h.text(Vector2(658,200),"静默时段",17,FADED,true)
	if s.get("blackout",false) and not g.guidance.campaign_facility(): h.text(Vector2(1237,93),"应急供电",14,RED)
	if p.badge and not p.monitor:
		h.rect(Rect2(1102,586,258,153),Color("e7dcc7"),Color("545356"))
		h.text(Vector2(1120,620),"夜间临时工作证",19,Color("302924"))
		h.line(Vector2(1120,635),Vector2(1341,635),Color("94918e"))
		h.text(Vector2(1120,669),g.ROLES[p.role],24,Color("322d29"))
		h.text(Vector2(1120,704),p.name_tag,17,Color("605d5a"))
	if p.monitor: terminal(h,g,p,s)
	elif h.rules_visible and h.modal=="":
		if not g.subway.active(): journal(h,g,p,s)
	elif not shift and not g.pointer.blocked():
		var hint=controls_hint(g,s)
		if not hint.text.is_empty(): h.text(hint.position,hint.text,14,FADED)

static func handoff_verb(p,recipient) -> String:
	var item=p.inventory.equipped
	var title=p.inventory.NAMES[item]
	if item=="tapes":
		# Passing uses the first original, not the LCD playback cursor.
		title+=" %02d"%(int(str(p.inventory.tape_ids.front()).trim_prefix("tape_"))+1)
	var who=recipient.name_tag.strip_edges().replace("\n"," ").replace("\r"," ")
	return "把%s递给%s"%[title,"同事" if who.is_empty() else who]

static func handoff(h,p,recipient):
	var verb=handoff_verb(p,recipient)
	var icon=Icons.field_texture(p.inventory.equipped)
	var span=Prompt.width("E",verb)
	var at=Vector2(roundf(720.-(span+(42. if icon else 0.))*.5),510.)
	Prompt.paint(h.canvas,at,"E",verb)
	if icon:
		var edge=at+Vector2(span,0)
		var dims=icon.get_size()
		dims*=minf(36./dims.x,36./dims.y)
		h.canvas.draw_rect(Rect2(edge,Vector2(42,46)),Color("090c0fda"))
		h.canvas.draw_texture_rect(icon,Rect2((edge+Vector2(18,23)-dims*.5).round(),dims),false)

static func controls_hint(g,s: Dictionary) -> Dictionary:
	var intro=float(s.get("elapsed",0))<12
	if is_instance_valid(g.campaign) and g.campaign.enabled:
		# Players have already walked the five days. The field instruments
		# and equipment bar expose only the controls still needed here.
		return {"position":Vector2(52,890),"text":""}
	# Equipment controls and onboarding share one row instead of overlapping
	# two baselines. Backpack/journal keys remain beside their own HUD entries.
	if Pad.active and not Pad.cursor:
		return {"position":Vector2(440,878),"text":"LT 使用"+("   |   左摇杆移动 · A 跳跃 · RT 交互 · LB 监控" if intro else "")}
	return {"position":Vector2(440,878),"text":"左键交互 · 中键放大 · 右键使用 · 滚轮换手"+("   |   WASD 移动 · 空格跳跃 · Tab 监控" if intro else "")}

static func objective(g,s: Dictionary) -> String:
	if is_instance_valid(g.subway) and g.subway.active(): return g.subway.objective()
	if is_instance_valid(g.guidance) and g.guidance.campaign_facility():
		var job=g.guidance.current()
		if not job.is_empty():
			if job.key=="exit":
				match g.director.lift_step(g.local_player):
					"equip","file": return "送档案到电梯读卡器"
					"escort": return "护送持档人至电梯"
					"call": return "呼叫电梯"
					"wait": return "电梯上行"
					"gather": return "等待同伴"
					"enter": return "走进电梯"
					"riding": return "即将关门" if g.director.Car.close_age(s)<0 else "下行至站台"
			return str(job.label)
	if s.get("elevator_called",false):
		var wait=ceili(maxf(0,s.elevator_ready_at-s.elapsed))
		return "电梯抵达 · %02d" % wait if wait>0 else "全员进入电梯 · 长按 "+Pad.label("E")+" 核验"
	if s.get("case_ground",false): return "找回档案 · "+g.director.room_name(s.case_pos)
	if s.get("archive_done",false) and g.objectives_done(): return "护送档案至电梯"
	if not s.get("reception_done",false): return "核验访客 · %s / %s" % [s.get("visitor_index",0),s.get("visitor_required",2)]
	if not s.get("power_done",false): return "搜集保险丝 · %s / 2" % s.get("team_fuses",0) if not s.get("fuses_installed",false) else "校准备用回路"
	if s.get("orders_done",0)<s.get("orders_required",0): return "检修工单 · %s / %s" % [s.orders_done,s.orders_required]
	if not g.world.wing.complete(): return "封闭翼区 · 恢复三处中继 %s / 3" % s.get("wing_relays",{}).values().count(true)
	return "封存出楼档案"

static func slot(h,pos: Vector2,kind: int,count: int,key: String):
	var ink=PAPER if count>0 else Color(0.475,0.463,0.472,.6)
	if kind==0:
		h.rect(Rect2(pos+Vector2(5,4),Vector2(13,20)),Color.TRANSPARENT,ink)
		h.line(pos+Vector2(9,1),pos+Vector2(14,1),ink,2)
		h.line(pos+Vector2(9,11),pos+Vector2(14,11),ink,2)
	elif kind==1:
		h.line(pos+Vector2(4,13),pos+Vector2(23,13),ink,5)
		h.line(pos+Vector2(13,4),pos+Vector2(13,23),ink,5)
	else:
		h.rect(Rect2(pos+Vector2(1,5),Vector2(26,19)),Color.TRANSPARENT,ink)
		h.canvas.draw_circle(pos+Vector2(8,15),3,ink,false,1,true)
		h.canvas.draw_circle(pos+Vector2(20,15),3,ink,false,1,true)
	h.text(pos+Vector2(35,22),str(count),16,ink)
	if not Pad.draw(h.canvas,Rect2(pos+Vector2(1,29),Vector2(24,20)),key,FADED):
		h.text(pos+Vector2(8,45),key,12,FADED)

static func terminal(h,g,p,s):
	var screen=Frame.screen(h.canvas)
	h.rect(Rect2(screen.position.x,128,screen.size.x,738),Color(0.01,0.01,0.01,.48))

static func team_marks(h,g,p,s):
	var marks=s.get("monitor_marks",{}).values()
	marks.sort_custom(func(a,b): return a.danger if a.danger!=b.danger else a.until>b.until)
	for i in range(mini(2,marks.size())):
		var mark=marks[i]
		if s.get("elapsed",0)>=mark.until: continue
		var d=mark.pos-p.position
		var angle=Bearing.turn(Bearing.planar(d,p.yaw))
		var bearing="前方" if absf(angle)<.7 else "身后" if absf(angle)>2.4 else "← 左侧" if angle<0 else "→ 右侧"
		var y=644+i*37
		var color=RED if mark.danger else AMBER
		h.rect(Rect2(465,y,510,31),Color(0.021,0.02,0.02,.76))
		h.text(Vector2(476,y+22),bearing+" %02dm" % int(Vector2(d.x,d.z).length()),14,color)
		h.text(Vector2(588,y+22),str(mark.label).left(17),15,PAPER)
		h.text(Vector2(874,y+22),"CH-%02d" % (mark.ch+1),13,color)

static func journal(h,g,p,s):
	ShiftLog.draw(h,g,p,s)
