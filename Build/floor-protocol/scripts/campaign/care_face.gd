extends "res://scripts/campaign/field_face.gd"
## What the player sees comes from the replicated scene. The actual work
## (including a handoff mid-dressing) still runs at the original station.
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
const Supply=preload("res://scripts/campaign/five_day_care_supplies.gd")
var care
var key: String
var data: Dictionary
var switches=[]
var elapsed=0.0

static func read(owner,station: String) -> Dictionary:
	var chapter=owner.c
	var f=chapter.public.five_day
	var s=f.world.get("medical_care",{})
	var peer=chapter.game.local_player.peer_id
	var d={"title":"","rows":[],"controls":[]}
	var lamp=s.get("lamp_fixed",false)
	var seconds=ceili(float(s.get("light_seconds",0)))
	var low=lamp and seconds<300
	var record=s.get("record",{})
	if station=="bath":
		var r=s.get("rotation",{})
		var members=r.get("members",{})
		var ready=members.get(Identity.token(chapter,peer),{}).get("ready",false)
		var count=members.values().filter(func(m):return m.ready).size()
		var total=maxi(members.size(),chapter.game.players.size())
		d.title="轮班表"
		d.count=count; d.total=total; d.ready=ready; d.lamp=lamp and seconds>0; d.signed=not record.is_empty()
		d.rows=[["伤情卡","已填" if not record.is_empty() else "还没填"],["床边灯","已固定" if lamp and seconds>0 else "还没亮"],["同意轮班","%d  /  %d"%[count,total]]]
		d.controls.append(["起身继续值守","rest_cancel","bath"] if ready else ["准备休息","rest_ready","bath"])
	elif station=="five_medical_lamp":
		d.title="应急灯"
		d.seconds=seconds
		d.fixed=lamp
		if low: d.controls.append(["换电池","battery","medical_surface","用一节储备电池补充手电"])
	elif station=="five_patient":
		var hold=f.holds.get("dress",{})
		var treated=f.injury.get("treated",false)
		var status="已包扎" if treated else "等人接手" if hold.get("released",false) else "包扎中" if not hold.is_empty() else "待处理"
		d.title="伤情卡"
		d.progress=1. if treated else clampf(float(hold.get("progress",0))/6.,0.,1.)
		d.treated=treated; d.time=int(f.injury.get("time",0))
		d.rows=[["受伤部位",f.injury.get("part","前臂")],["处理",status]]
		if int(hold.get("actor",-1))==peer and owner.dressing_turn().handoff:
			d.controls.append(["交给同伴","handoff","injured_player","保留进度，将处理交给同伴"])
		if s.get("comfort",false):
			d.rows.append(["照料","喝过水了" if s.get("water_spent",false) else "已坐稳 · 没用水"])
		elif owner.comfort_ready(chapter.public):
			var bottles=Supply.water_count(chapter.public)
			d.rows.append(["饮水","还剩 %d 瓶"%bottles if bottles>0 else "已用完"])
			if not s.get("comfort_support",{}).is_empty(): d.rows[-1]=["照料","正在坐稳…"]
			else:
				if bottles>0 and owner.bottle_in_hand(): d.controls.append(["用一瓶水","give_water","injured_player"])
				d.controls.append(["靠墙坐稳" if int(f.injury.get("actor",0))==peer else "扶稳同伴","settle","injured_player"])
		else: d.rows.append(["伤情记录","已填" if not record.is_empty() else "待填"])
	elif station=="five_medical_card" and not record.is_empty():
		d.title="伤情记录"
		d.rows=[["受伤时间","%02d:%02d"%[int(record.time)/60,int(record.time)%60]],["部位",record.part],["已用","、".join(record.used)]]
	else:
		var nurse=s.get("guidance","")=="nurse"
		d.title="林护士  /  通话中" if nurse else "医院图示卡"
		d.steps=[s.get("dirty_separated",false),s.get("opened",false),not record.is_empty()]
		d.rows=[["洁净一侧","医疗包　密封敷料　饮水"],["隔离一侧","污染帆布"],["手电","还未固定" if not lamp else "电量不足" if low else "照明稳定"]]
		if nurse: d.controls.append(["翻开图示卡","guidance_card","medical_surface","通话中断，改用已带回的图示卡"])
		if low and station=="five_medical_surface": d.controls.append(["换电池","battery","medical_surface","用一节储备电池补充手电"])
	return d

func open(owner,station: String):
	care=owner; key=station
	mount(care.c,336 if key=="five_medical_power" else 266 if key=="five_medical_lamp" else 320)
	if key=="five_medical_power":
		for i in 2:
			var b=Button.new()
			b.flat=true
			b.accessibility_name=["操作面照明","门外监控"][i]
			b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
			for state in ["normal","hover","focus","disabled","pressed"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
			b.pressed.connect(operate.bind("five_act","D5-07/"+["power_light","power_camera"][i],"bath_power"))
			for sig in [b.mouse_entered,b.mouse_exited,b.focus_entered,b.focus_exited,b.button_down,b.button_up]: sig.connect(queue_redraw)
			add_child(b); switches.append(b)
			c.field_panel.keys[KEY_1+i]=b
		resized.connect(fit_switches)
		fit_switches()
	refresh()

func fit_switches():
	for i in 2:
		switches[i].position=Vector2(38+i*size.x*.5,83)
		switches[i].size=Vector2(size.x*.5-76,174)

func refresh():
	if key=="five_medical_power":
		var f=c.public.five_day
		var tasks=care.w.Rules.tasks(c.public,"bath_power")
		var powered=float(f.world.get("preparation",{}).get("backup_seconds",0))>0
		data={"priority":f.world.get("medical_care",{}).get("priority",""),"powered":powered}
		for i in 2:
			var id=["power_light","power_camera"][i]
			switches[i].disabled=(i==1 and not powered) or not tasks.any(func(t):return t.id==id)
	else:
		var next=read(care,key)
		if data.get("controls",null)!=next.controls:
			for b in c.field_panel.keys.values():
				dock.remove_child(b); b.queue_free()
			c.field_panel.keys.clear()
			for i in next.controls.size():
				var spec=next.controls[i]
				action(KEY_1+i,spec[0],use.bind(spec),spec[3] if spec.size()>3 else "")
		data=next
	queue_redraw()

func use(spec: Array):
	if spec[1] in ["guidance_card","battery"]:
		c.request("five_medical",spec[1],spec[2])
		return
	operate("five_medical",spec[1],spec[2])

func _process(delta: float):
	if not is_visible_in_tree(): return
	elapsed+=delta
	if elapsed<.2: return
	elapsed=0
	if c.public.five_day.event!="D5-07": c.close_panel(); return
	refresh()

func _draw():
	if data.is_empty(): return
	if key=="five_medical_power":
		plate("备用电源   /   单路切换","A-02     DC")
		for i in 2:
			var b=switches[i]
			var on=data.priority==["light","camera"][i]
			var hot=not b.disabled and (b.is_hovered() or b.has_focus())
			var col=AMBER if i==0 else MINT
			var ink=col if on or hot else Color("727b75") if b.disabled else PAPER
			var r=b.get_rect()
			var x=r.position.x; var cx=r.get_center().x
			draw_rect(r.grow(5),Color("121716"))
			draw_rect(r,Color("444d48") if hot else Color("313a39"))
			draw_rect(r,ink if hot else STEEL,false,2)
			rule(x+1,84,r.size.x-2,Color("646e64"),4)
			rule(x+1,245,r.size.x-2,Color("1b201d"),11)
			draw_rect(Rect2(x+13,97,30,32),ink,false)
			word(x+13,121,str(i+1),20,ink,30,HORIZONTAL_ALIGNMENT_CENTER,Ink.INDEX)
			draw_circle(Vector2(r.end.x-25,111),8,Color("121716"))
			draw_circle(Vector2(r.end.x-25,111),5,col if on else STEEL)
			if i==0:
				draw_arc(Vector2(cx,146),20,2.24,7.18,32,ink,3,true)
				for j in 3: rule(cx-10,163+6*j,20,ink,3)
				for j in 5:
					var axis=Vector2.LEFT.rotated(j*PI*.25)
					draw_line(Vector2(cx,146)+axis*27,Vector2(cx,146)+axis*34,ink,2,true)
			else:
				draw_rect(Rect2(cx-34,126,68,44),ink,false,3)
				draw_circle(Vector2(cx,148),10,ink,false,2,true)
				draw_circle(Vector2(cx,148),4,ink)
				rule(cx-2,170,4,ink,7)
				rule(cx-18,178,36,ink,2)
			word(x,214,b.accessibility_name,23,ink,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			word(x,237,("已接通" if on else "备用电量耗尽" if i==1 and not data.powered else ["关监控 · 照亮床边","留监控 · 靠手电"][i]),16,ink,r.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		var caption="只能接一路　 /　 收音机自带电池"
		if switches[0].disabled and switches[1].disabled: caption="先填伤情卡" if data.priority.is_empty() else "已锁定　 /　 收音机独立供电"
		word(0,302,caption,18,PAPER,size.x,HORIZONTAL_ALIGNMENT_CENTER)
	elif key=="five_medical_lamp":
		plate("应急灯","A-02     DC")
		rule(38,89,size.x-76,Color("141b19"),126)
		var col=AMBER if data.fixed and data.seconds<300 else MINT
		word(62,148,"还未固定" if not data.fixed else "%02d:%02d"%[data.seconds/60,data.seconds%60],38,col)
		word(0,146,"未接入" if not data.fixed else "换电池" if data.seconds<300 else "照明稳定",20,col,size.x-62,HORIZONTAL_ALIGNMENT_RIGHT)
		meter(62,174,size.x-124,float(data.seconds)/1200 if data.fixed else 0.0,col)
	elif key=="bath":
		draw_watch()
	elif key=="five_patient" or data.title=="伤情记录":
		draw_wrist()
	else:
		draw_guide()

func draw_guide():
	# Same symbols as the original sheet collected from the nurse.
	tag(data.title,"A - 02")
	var at=Vector2(78,87); var width=size.x-at.x-25
	var source=preload("res://scripts/campaign/five_day_medical_card.gd").prepare_diagram()
	draw_texture_rect_region(source,Rect2(at,Vector2(width,144)),Rect2(0,101,900,278))
	var span=width/3.
	for i in 3:
		var x=at.x+span*i; var done=data.steps[i]
		var cur=not done and (i==0 or data.steps[i-1])
		rule(x+2,229,span-4,Color("267165") if done else SEAL if cur else Color("958c77"),5)
		word(x,266,["脏布进红筐","拆开密封袋","填好记录卡"][i],20,SEAL if cur else PEN,span,HORIZONTAL_ALIGNMENT_CENTER)
		if done:
			var mark=Vector2(x+span-29,108)
			draw_circle(mark,16,Color("286155"),true,-1,true)
			draw_polyline(PackedVector2Array([mark+Vector2(-8,0),mark+Vector2(-2,6),mark+Vector2(9,-6)]),Color.WHITE,3,true)
	word(at.x,300,"绿灯下放医疗包和敷料   /   "+str(data.rows[2][1]),17,Color("534937"))

func draw_wrist():
	var record=key=="five_medical_card"
	var stamp=data.rows[0][1] if record else "%02d:%02d"%[int(data.time)/60,int(data.time)%60]
	var fixed=record or data.treated
	var ratio=1. if record else data.progress
	tag("伤情记录" if record else "前臂  /  "+data.rows[1][1],stamp)
	var at=Vector2(88,158)
	draw_set_transform(at)
	var skin=Color("c3a47a")
	var contour=PackedVector2Array([Vector2(0,-38),Vector2(193,-22),Vector2(235,-38),Vector2(293,-31),Vector2(318,-21),Vector2(314,13),Vector2(265,32),Vector2(235,34),Vector2(194,20),Vector2(0,38)])
	draw_colored_polygon(contour,skin)
	draw_polyline(contour,PEN,2.4,true)
	draw_polyline(PackedVector2Array([Vector2(226,-23),Vector2(255,-54),Vector2(276,-52),Vector2(260,-24)]),PEN,2.5,true)
	for i in 3: draw_line(Vector2(275,-10+12*i),Vector2(316,-12+12*i),PEN,1.8,true)
	for i in 8:
		var angle=TAU*i/8.
		draw_circle(Vector2(113,1)+Vector2(cos(angle)*19,sin(angle)*13),3.,SEAL,true,-1,true)
	for i in 6:
		if i>=ratio*6.: break
		var x=60+16*i
		var wrap=PackedVector2Array([Vector2(x-8,-35),Vector2(x+13,-33),Vector2(x+27,30),Vector2(x+3,33)])
		draw_colored_polygon(wrap,Color("fff1cf"))
		draw_polyline(wrap,Color("97876a"),1.5,true)
	draw_set_transform(Vector2.ZERO)
	var col=Color("2c695f") if fixed else SEAL
	draw_set_transform(Vector2(size.x-100,155),-.13)
	draw_rect(Rect2(-62,-29,124,58),col,false,3)
	word(-62,9,"已记录" if record else "已包扎" if fixed else "%d%%"%roundi(ratio*100) if ratio>0 else "待处理",23,col,124,HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	rule(80,233,size.x-111,Color("938769"))
	word(80,278,data.rows[2][0]+"    "+data.rows[2][1],20,PEN,size.x-105)

func draw_watch():
	plate("守夜交接","A - 02")
	var center=Vector2(140,183); var due=PI
	draw_circle(center,95,Color("131a1b"),true,-1,true)
	for i in 60:
		var offset=Vector2.UP.rotated(TAU*i/60.)
		draw_line(center+offset*85,center+offset*(74 if i%5==0 else 81),PAPER if i%5==0 else STEEL,2.3,true)
	draw_arc(center,67,-PI/3,due-PI/2,48,MINT,4,true)
	draw_line(center,center+Vector2.UP*54,PAPER,3,true)
	draw_line(center,center+Vector2.DOWN*39,AMBER,6,true)
	draw_circle(center,6,AMBER)
	word(266,121,"06:00",32,MINT,-1,HORIZONTAL_ALIGNMENT_LEFT,Ink.INDEX)
	word(378,120,"天亮交班",19,PAPER)
	var caption="先填伤情卡" if not data.signed else "先固定手电" if not data.lamp else "你已准备好" if data.ready else "还没轮到你"
	if data.signed and data.lamp and not data.ready: caption="准备好就靠墙坐下"
	word(266,174,caption,21,PAPER)
	for i in mini(8,data.total):
		draw_circle(Vector2(275+i*32,215),9,MINT if i<data.count else STEEL,true,-1,true)
	word(266,267,"已准备    %d / %d"%[data.count,data.total],20,MINT)
