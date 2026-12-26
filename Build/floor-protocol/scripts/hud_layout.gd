extends RefCounted

const Readout=preload("res://scripts/facility_readout.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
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
		for i in range(6):
			var edge=18.0+i*11.0
			var color=Color(.06,.008,.005,(.14+hit*.13)*(1-float(i)/7))
			h.rect(Rect2(0,0,edge,900),color); h.rect(Rect2(1440-edge,0,edge,900),color)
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
			h.canvas.draw_string(h.font,center+Vector2(-20,7),"E",HORIZONTAL_ALIGNMENT_CENTER,40,20,PAPER)
		if g.guidance.campaign_facility():
			# Keep the live corridor image and the slot unobstructed.
			if g.field_devices.filing(): h.canvas.draw_set_transform(Vector2(-441,130))
			preload("res://scripts/pursuit_cue.gd").draw(h,g,p)
			if g.field_devices.filing(): h.canvas.draw_set_transform(Vector2.ZERO)
			preload("res://scripts/facility_signals.gd").draw(h,g,p)
		return
	g.guidance.draw(h)
	if g.guidance.campaign_facility():
		preload("res://scripts/facility_dial.gd").draw(h,objective(g,s))
	elif not s.get("metro",{}).has("escort"):
		var time=int(s.get("remaining",720))
		var section="07   /   末班车站" if g.subway.active() else "07   /   NIGHT SHIFT"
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
	if not p.downed and not p.monitor and not g.ui_block and h.modal=="" and not h.rules_visible and s.get("grip",{}).get(p.peer_id,0.)<=0.:
		var target=p.aim_target()
		h.canvas.draw_circle(Vector2(720,450),1.4,Color(0.876,0.855,0.87,.65))
		if target!="" and g.pointer.gameplay():
			if g.field_devices.handles(target): Readout.draw(h,target)
			elif not h.interaction_indicator.visible: Readout.aim(h,target)
	if not h.rules_visible and not p.monitor: team_marks(h,g,p,s)
	if not h.rules_visible and not p.monitor and not (is_instance_valid(g.campaign) and g.campaign.enabled):
		for i in range(3): slot(h,Vector2(55+i*65,807),i,int(p.supplies.get(["battery","aid","lure"][i],0)),["B","H","X"][i])
		h.text(Vector2(330,842),"I  背包",15,FADED)
		h.text(Vector2(440,842),p.inventory.NAMES.get(p.inventory.equipped,"手电筒"),15,AMBER)
		h.text(Vector2(269,845),"G",14,FADED)
		h.canvas.draw_circle(Vector2(294,839),3,AMBER if p.tool_charges>0 else Color(0.338,0.33,0.336,.5))
		if not g.subway.active(): h.text(Vector2(1267,842),"R  值班簿",15,FADED)
		if s.get("case_carrier",0)==p.peer_id:
			h.text(Vector2(1130,801),"▱  携带档案   J 放下",16,AMBER)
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
	if p.detector and not (p.monitor or p.badge or g.ui_block or h.rules_visible or h.backpack.visible):
		if p.emf_until>0 or p.inventory.equipped=="detector": draw_receiver(h,p)
	var part=fmod(float(s.get("elapsed",0)),48)
	if g.guidance.campaign_facility() and not p.monitor:
		preload("res://scripts/facility_signals.gd").draw(h,g,p)
	elif s.get("rules",[]).has("bell") and part>=36 and part<44:
		h.text(Vector2(635,200),"准备静止" if part<40 else "保 持 静 止",23,AMBER,true)
	elif g.is_yellow(): h.text(Vector2(651,200),"关闭手电",20,AMBER,true)
	elif s.get("rules",[]).has("quiet") and fmod(s.get("elapsed",0),72)>=52:
		h.text(Vector2(658,200),"静默时段",17,FADED,true)
	if s.get("blackout",false): h.text(Vector2(1237,93),"应急供电",14,RED)
	if p.badge and not p.monitor:
		h.rect(Rect2(1102,586,258,153),Color("e7dcc7"),Color("545356"))
		h.text(Vector2(1120,620),"夜间临时工作证",19,Color("302924"))
		h.line(Vector2(1120,635),Vector2(1341,635),Color("94918e"))
		h.text(Vector2(1120,669),g.ROLES[p.role],24,Color("322d29"))
		h.text(Vector2(1120,704),p.name_tag,17,Color("605d5a"))
	if p.monitor: terminal(h,g,p,s)
	elif h.rules_visible and h.modal=="":
		if not g.subway.active(): journal(h,g,p,s)
	elif not g.pointer.blocked():
		var hint=controls_hint(g,s)
		if not hint.text.is_empty(): h.text(hint.position,hint.text,14,FADED)

# A scan is one sampled result, not a live range finder. The three
# signal lamps expire with the replicated cooldown, even if the player
# switched away. It spends terminal power, never the phone's battery.
static func draw_receiver(h,p):
	var field=preload("res://scripts/campaign/field_ink.gd")
	var typeface=preload("res://scripts/registry_skin.gd").INDEX
	var live=p.emf_until>0.
	var level=clampi(p.emf_signal,0,3) if live else 0
	var ink=RED if level==3 else Color("ffd18d") if level else Color("91e7ce")
	var charge=RED if p.battery<5. else PAPER
	var row=Rect2(1153,116,235,23)
	field.shade(h.canvas,row)
	h.canvas.draw_string(typeface,row.position+Vector2(0,18),"EMF",HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
	for i in 3:
		var height=8+i*6
		h.rect(Rect2(row.position+Vector2(43+i*10,21-height),Vector2(6,height)),ink if i<level else Color("666c6d"))
	var status="冷却 %d s"%ceili(p.emf_until) if live else "电量不足" if p.battery<5. else "就绪"
	h.text(row.position+Vector2(82,17),status,16,RED if not live and p.battery<5. else PAPER)
	h.rect(Rect2(row.position+Vector2(161,5),Vector2(23,13)),Color.TRANSPARENT,charge)
	h.rect(Rect2(row.position+Vector2(185,9),Vector2(2,5)),charge)
	if p.battery>0.: h.rect(Rect2(row.position+Vector2(164,8),Vector2(maxf(1.,.17*p.battery),7)),charge)
	h.canvas.draw_string(typeface,row.position+Vector2(192,18),"%d%%"%floori(p.battery),HORIZONTAL_ALIGNMENT_RIGHT,43,17,charge)

static func controls_hint(g,s: Dictionary) -> Dictionary:
	var intro=float(s.get("elapsed",0))<12
	if is_instance_valid(g.campaign) and g.campaign.enabled:
		# Players have already walked the five days. The field instruments
		# and equipment bar expose only the controls still needed here.
		return {"position":Vector2(52,890),"text":""}
	# Equipment controls and onboarding share one row instead of overlapping
	# two baselines. Backpack/journal keys remain beside their own HUD entries.
	return {"position":Vector2(440,878),"text":"滚轮切换 · 左键使用"+("   |   WASD 移动 · 空格跳跃 · E 交互 · Tab 监控" if intro else "")}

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
		return "电梯抵达 · %02d" % wait if wait>0 else "全员进入电梯 · 长按 E 核验"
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
	h.text(pos+Vector2(8,45),key,12,FADED)

static func terminal(h,g,p,s):
	h.rect(Rect2(0,128,1440,738),Color(0.01,0.01,0.01,.48))

static func team_marks(h,g,p,s):
	var marks=s.get("monitor_marks",{}).values()
	marks.sort_custom(func(a,b): return a.danger if a.danger!=b.danger else a.until>b.until)
	for i in range(mini(2,marks.size())):
		var mark=marks[i]
		if s.get("elapsed",0)>=mark.until: continue
		var d=mark.pos-p.position
		var angle=wrapf(atan2(-d.x,-d.z)-p.yaw,-PI,PI)
		var bearing="↑ 前方" if absf(angle)<.7 else "↓ 身后" if absf(angle)>2.4 else "← 左侧" if angle>0 else "→ 右侧"
		var y=644+i*37
		var color=RED if mark.danger else AMBER
		h.rect(Rect2(465,y,510,31),Color(0.021,0.02,0.02,.76))
		h.text(Vector2(476,y+22),bearing+" %02dm" % int(Vector2(d.x,d.z).length()),14,color)
		h.text(Vector2(588,y+22),str(mark.label).left(17),15,PAPER)
		h.text(Vector2(874,y+22),"CH-%02d" % (mark.ch+1),13,color)

static func journal(h,g,p,s):
	h.rect(Rect2(0,0,1440,900),Color(0.014,0.014,0.014,.72))
	h.rect(Rect2(290,155,860,620),Color("1f1e21"),Color("74716e"))
	h.text(Vector2(327,204),"夜 班 值 班 簿",28,AMBER,true)
	h.text(Vector2(1055,199),"R 收起",15,FADED)
	h.line(Vector2(327,224),Vector2(1115,224),FADED)
	if h.journal_page==2:
		g.guidance.journal(h)
		return
	if h.journal_page==1:
		orders_page(h,g,s)
		return
	h.text(Vector2(327,262),"本层须知",17,AMBER,true)
	var row=0
	for rule in s.get("rules",[]):
		h.text(Vector2(327,302+row*91),"0%s  %s" % [row+1,g.RULES[rule][0]],18,PAPER,true)
		h.paragraph(Vector2(327,318+row*91),g.RULES[rule][1],448,15,FADED,true)
		row+=1
	h.line(Vector2(814,257),Vector2(814,711),Color(0.475,0.463,0.471,.35))
	h.text(Vector2(843,262),"交接清单",17,AMBER)
	var items=[["reception_done","双重核验 %s 位访客" % s.get("visitor_required",2)],["power_done","收集保险丝并校准"],["case_delivered","档案送入电梯保管柜"]]
	for i in range(items.size()):
		var done=s.get(items[i][0],false)
		h.rect(Rect2(844,291+i*44,10,10),FADED if done else Color.TRANSPARENT,FADED)
		h.text(Vector2(866,301+i*44),items[i][1],16,FADED if done else PAPER)
	h.text(Vector2(843,421),"检修工单 %s / %s" % [s.get("orders_done",0),s.get("orders_required",0)],16,AMBER)
	h.paragraph(Vector2(843,451),g.director.case_status(),260,16,FADED)
	h.text(Vector2(843,520),"保险丝  %s / 2" % (2 if s.get("fuses_installed",false) else s.get("team_fuses",0)),16,PAPER)
	h.text(Vector2(843,554),"翼区中继  %s / 3" % s.get("wing_relays",{}).values().count(true),16,PAPER)
	h.text(Vector2(843,605),g.ROLES[p.role]+" · "+p.name_tag,16,PAPER)
	h.text(Vector2(843,638),"G  "+["补签","警戒闪光","备用电池","备用电池"][p.role]+" ×%s" % p.tool_charges,16,FADED)
	h.text(Vector2(327,509),"遇到凝视客",17,AMBER,true)
	h.paragraph(Vector2(327,530),"短暂直视使显形的凝视客停步。隐身时用监控雷达扫描，再发显形脉冲。久躲储物柜会引来查看，门把手转动时立即离开。",445,17,PAPER)
	h.text(Vector2(327,650),"B 电池     H 急救     X 诱饵",16,FADED)
	h.text(Vector2(327,685),"空格跳跃   F 手电   Ctrl 低姿   J 放下档案",16,FADED)
	h.text(Vector2(327,742),"1 本层须知     2 检修工单     3 任务导向     /     查阅时夜班继续。",14,AMBER)

static func orders_page(h,g,s):
	h.text(Vector2(327,263),"本班检修  %s / %s" % [s.get("orders_done",0),s.get("orders_required",0)],18,AMBER)
	var row=0
	for i in range(6):
		var job=s.orders[i]
		if not job.active: continue
		var y=301+row*66
		h.text(Vector2(327,y),"%02d / %s" % [i+1,"档案冲印" if s.has("double_entry") else g.orders.NAMES[i]],18,FADED if job.done else PAPER)
		h.text(Vector2(327,y+25),"接待台回执 → 档案室" if s.has("double_entry") else "记录："+g.orders.NOTE_ROOMS[i]+" → 操作："+g.orders.ROOMS[i],14,FADED)
		h.text(Vector2(741,y+6),"已完成" if job.done else g.orders.clue(i) if job.seen else "等待交档回执" if s.has("double_entry") else "尚未找到检修记录",17,FADED if job.done else AMBER)
		h.line(Vector2(327,y+38),Vector2(1114,y+38),Color(0.475,0.463,0.471,.22))
		row+=1
	h.text(Vector2(327,742),"1 本层须知     2 检修工单     3 任务导向     /     队友可查记录并协助读数。",14,AMBER)
