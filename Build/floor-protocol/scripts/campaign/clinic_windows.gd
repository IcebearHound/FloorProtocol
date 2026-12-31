extends RefCounted
## Civil counters, never the D3 cargo desk. Read-only questions use the
## visitor's own replicated account; only the existing till can take payment.
const Till=preload("res://scripts/campaign/counter_service.gd")
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Money=preload("res://scripts/campaign/phone_accounts.gd")
const Work=preload("res://scripts/campaign/clinic_desk_work.gd")
const Waiting=preload("res://scripts/campaign/clinic_waiting.gd")
const Handover=preload("res://scripts/campaign/clinic_handover.gd")
const Speaker=preload("res://scripts/dialogue/dialogue_actor.gd")
const FRONT="hospital_reception"
const FEE="hospital_billing"
const RX="hospital_pharmacy"
const DRAW="hospital_sampling"
const LAB="hospital_lab"
const INQUIRIES=[FEE,DRAW,LAB]
const QUERY="clinic_query"
const HOURS="上午八点到十二点，下午两点到五点"
const LOBBY="Buildings/B01/Clinic2013"
const HALL="Buildings/Hospital"
const TESTS="Buildings/B01/HospitalUpper/Floor2/Clinic2013"
const CASHIER="收费员小陶"
const TECH="采血员小孟"
const ANALYST="检验员小杜"
const TRIAGE_SEAT=Vector3(-7.44,.425,5.025)
# Anchor all the fittings, staff, listener and closure on the same deck.
const DESKS={
	FEE:{"room":HALL,"person":CASHIER,"skin":"37_Female","at":Vector3(-6.44,.425,5.025),"shutter":"ClosedFee"},
	DRAW:{"room":TESTS,"person":TECH,"skin":"25_Doctor","at":Vector3(-6.596,.26,-6.776),"shutter":"ClosedDraw"},
	LAB:{"room":TESTS,"person":ANALYST,"skin":"26_Doctor","at":Vector3(-5.25,.26,-6.776),"shutter":"ClosedLab"}
}

static func outpatient(view: Dictionary) -> bool:
	if not Till.trading(view): return false
	var minute=Clock.minutes(view)
	return (minute>=480 and minute<720) or (minute>=840 and minute<1020)

static func fit_window(hall: Node3D,key: String,x: float,title: String) -> Area3D:
	var window=hall.get_node_or_null("Interact_"+key) as Area3D
	if not window:
		window=Area3D.new()
		window.name="Interact_"+key
		window.set_meta("campaign_target",key)
		window.collision_layer=4
		window.collision_mask=0
		window.add_child(CollisionShape3D.new())
		hall.add_child(window)
	var upstairs=key in [DRAW,LAB]
	var shape=BoxShape3D.new()
	shape.size=Vector3(1.12,.84,.088) if upstairs else Vector3(.854,.87,.12)
	if key==FRONT:
		# Retain the free ray to the civic pickup at X=-7.80 beside 01.
		shape.size.x=.65
		window.get_child(0).position.x=.065
	window.get_child(0).shape=shape
	window.position=Vector3(x,1.41,-5.786) if upstairs else Vector3(x,1.56,5.95)
	window.set_meta("approach",Vector3(x,.04,-4.765) if upstairs else Vector3(x,.04,6.9))
	window.set_meta("title",title)
	window.set_meta("public_side",Vector3.BACK)
	return window

static func task_light(room: Node3D,at: Vector3,faces: Vector3):
	# One shielded strip per pair, aimed back into the booth. No independent
	# glow on the signs or the terminals when the street circuit goes out.
	var strip=SpotLight3D.new()
	strip.name="CounterStrip"
	strip.set_meta("circuit","shop")
	strip.light_color=Color("ffefdc")
	strip.light_energy=.89
	strip.light_specular=.16
	strip.light_bake_mode=Light3D.BAKE_DISABLED
	strip.spot_range=1.99
	strip.spot_angle=58.
	strip.spot_attenuation=.75
	strip.distance_fade_enabled=true
	strip.distance_fade_begin=8.
	strip.distance_fade_length=3.
	strip.transform=Transform3D(Basis.looking_at(faces-at),at)
	room.add_child(strip)

static func furnish(map: Node3D):
	var hall=map.get_node(HALL)
	# Keep the old desk's collision and the civic parcel intact. The new
	# station fills that footprint with two seats and a shallow worktop.
	hall.get_node("ReceptionTable").hide()
	hall.get_node("ReceptionChair").hide()
	var nurse=hall.get_node("接诊护士")
	# This existing seated scene includes a 16 cm cushion offset.
	nurse.position=TRIAGE_SEAT-Vector3.UP*.16
	hall.get_node("Nurse").position=nurse.position
	var reserve=map.get_node("Buildings/B01/HospitalUpper")
	for name in ["Med_1","Med_14","Med_3"]:
		var item=reserve.get_node(name)
		item.position.z-=2.25
	task_light(map.get_node(LOBBY),Vector3(-6.94,2.036,5.716),Vector3(-6.94,1.55,5.08))
	task_light(map.get_node(TESTS),Vector3(-5.93,1.972,-6.196),Vector3(-5.93,1.4,-6.73))

static func staff(map: Node3D,key: String):
	var row=DESKS[key]
	var hall=map.get_node(row.room)
	if hall.has_node(row.person): return
	var desk=Node3D.new()
	desk.name=row.person
	desk.set_meta("display_name",row.person)
	desk.position=row.at
	hall.add_child(desk)
	var clerk=preload("res://scripts/staff_avatar.gd").new()
	desk.add_child(clerk)
	clerk.build(false,3,"cast/psx/Character_"+row.skin)
	clerk.locomotion="seated"
	clerk.animation.play("motion/seated")
	clerk.animation.seek(0,true)
	var refits=map.get_meta("thermal_refits",[])
	refits.append_array(clerk.find_children("*","MeshInstance3D",true,false))
	map.set_meta("thermal_refits",refits)

static func install(c):
	var hall=c.map.get_node_or_null(HALL)
	if not hall or not c.map.has_node(LOBBY+"/ClosedFee"): return
	var lobby=c.map.get_node(LOBBY)
	preload("res://scripts/campaign/clinic_gallery.gd").fit_return(lobby)
	# Both a staged activation and a direct map can have bound the old broad
	# box already. Keep its identity; publish the two finished surfaces once.
	c.bind_target(fit_window(hall,FRONT,TRIAGE_SEAT.x,"01 · 挂号分诊"))
	c.bind_target(fit_window(hall,FEE,DESKS[FEE].at.x,"02 · 缴费查询"))
	var labs=c.map.get_node(TESTS)
	c.bind_target(fit_window(labs,DRAW,DESKS[DRAW].at.x,"04 · 采血问询"))
	c.bind_target(fit_window(labs,LAB,DESKS[LAB].at.x,"05 · 检验问询"))
	var pharmacy=hall.get_node("Interact_"+RX)
	pharmacy.set_meta("public_side",pharmacy.basis.inverse()*Vector3.LEFT)
	# Bind only after the live or cached map has fitted the staff costumes.
	# Conversation resolves these exact actors, not the nearest passer-by.
	var roles={FRONT:Work.TRIAGE,FEE:Work.BILLING,RX:Work.PHARMACY,DRAW:Work.DRAW,LAB:Work.LAB}
	for key in roles:
		var actor=Speaker.find_avatar(c.map.get_node(c.civic_view.SPEAKERS[key]))
		if not actor.has_node("ClinicDeskWork"):
			Work.new().bind(actor,c.targets[key],roles[key],c.map)
	if DisplayServer.get_name()!="headless":
		if preload("res://scripts/campaign/clinic_gallery.gd").install(c.map,lobby,labs):
			c.handbook.phone.camera_app.sync_refits(c.map)
		for i in Waiting.NAMES.size():
			if not lobby.has_node(Waiting.NAMES[i]): Waiting.new().install(lobby,i)
		var ward=c.map.get_node(Handover.ROOM)
		if not ward.has_node(Handover.POST): Handover.new().install(ward)

static func shift(c):
	if not c.targets.has(FEE): return
	var open=outpatient(c.public)
	var dispensing=Till.available(c.public,RX)
	var fee=c.targets[FEE]
	# A task can clear the public gallery without changing the window shift.
	var roster=Waiting.roster(c.public) if open else 0
	if fee.get_meta("bench_shift",-1)!=roster and DisplayServer.get_name()!="headless":
		fee.set_meta("bench_shift",roster)
		var lobby=c.map.get_node(LOBBY)
		for i in Waiting.NAMES.size():
			lobby.get_node(Waiting.NAMES[i]).shift(bool(roster&(1<<i)))
		c.map.get_node(Handover.ROOM+"/"+Handover.POST).shift(roster!=0)
	var shift_id=int(open)+2*int(dispensing)
	if fee.get_meta("window_shift",-1)==shift_id: return
	fee.set_meta("window_shift",shift_id)
	for key in INQUIRIES:
		var window=c.targets[key]
		window.collision_layer=4 if open else 0
		window.get_parent().get_node(DESKS[key].person).visible=open
		var floor_node=c.map.get_node(LOBBY if key==FEE else TESTS)
		floor_node.get_node(DESKS[key].shutter).visible=not open
	c.targets[FRONT].set_meta("title","01 · 挂号分诊" if open else "01 · 值班问询")
	c.targets[RX].collision_layer=4 if dispensing else 0
	c.targets[RX].set_meta("title","03 · 西药房取药" if dispensing else "03 · 暂停服务")
	c.map.get_node(LOBBY+"/ClosedRx").visible=not dispensing
	var issue=c.map.get_node_or_null(LOBBY+"/RxIssue")
	if issue: issue.visible=dispensing
	if (not open and c.actions.talking in INQUIRIES) or (not dispensing and c.actions.talking==RX):
		c.actions.finish()

static func options(c,key: String):
	if key==FRONT:
		c.paragraph("一号窗挂号分诊。您是来看病，还是来找人？" if outpatient(c.public) else "门诊歇了，我留在一号窗值班。您要去哪儿？")
		c.option("我想挂全科，检查也在这层吗？",QUERY,"route",key)
		c.option("在哪儿缴费、取药？",QUERY,"cost",key)
	elif key==FEE:
		c.paragraph("我帮您核价，取药时在三号窗一起结。")
		c.option("查一下我的余额和药价",QUERY,"quote",key)
		c.option("挂号和取药在哪边？",QUERY,"cost",key)
	elif key in [DRAW,LAB]:
		if key==DRAW:
			c.paragraph("四号窗，采血在这边排队。等叫号的话，后面有座。")
			c.option("我来做检查，应该排哪边？",QUERY,"sample",key)
		else:
			c.paragraph("这里是五号检验问询。您找检验科，还是来查档案？")
			c.option("检验科和建档窗口在哪儿？",QUERY,"results",key)
		c.option("能在这儿缴费取药吗？",QUERY,"cost",key)
	elif key==RX:
		c.option("挂号、查费用该找谁？",QUERY,"cost",key)
	if c.public.get("five_day",{}).get("event","")=="D3-02":
		c.option("林护士那边，我该去哪儿？",QUERY,"duty",key)

static func answer(c,window: String,question: String) -> String:
	if question=="duty" and c.public.get("five_day",{}).get("event","")=="D3-02":
		for task in Till.FiveDay.tasks(c.public):
			if task.station=="community_crate": return "物资车还在医院门口，先把箱上的绑带扣紧，再推到一楼棕色牌子的收货处。"
			if task.station=="nurse": return "找棕色收货牌下的林护士。"+task.title
			if task.station=="hospital_phone": return "一号窗旁边，沿墙走到院内电话，拨留观区内线。"
			if task.station=="hospital_relay": return "三楼护士站旁，找红椅子边的病房电话。"
			if task.station=="hospital_archive": return "去二楼正对楼梯的 204 建档窗口，看看窗台上的托盘。"
			if task.station.begins_with("hospital_"): return task.title
		return "收货处在大厅另一边，认准棕色的牌子。"
	if question=="route":
		if not Till.trading(c.public): return "普通门诊已经停了。急诊跟红线走，过收货处进侧门。"
		if not outpatient(c.public): return "普通门诊"+HOURS+"接诊。急诊跟红线走，过收货处进侧门。"
		return "看全科，顺绿色地贴走到 101、102。抽血上二楼 205，四号窗等候、五号窗问检验。病房在三楼。"
	if question=="sample":
		return "采血就在四号窗，检验问隔壁五号窗。做 B 超或心电图，不必排这队，回楼梯口沿地贴去另一边的 207、208。"
	if question=="results":
		return "检验科是旁边的 206，采血排四号窗。查档案就去楼梯正对面的 204，认准建档牌。"
	if question=="quote" and window==FEE and outpatient(c.public):
		var prices=PackedStringArray()
		for item in Till.goods(c.public,RX):
			prices.append("%s %d 元"%[Till.Catalog.title(item),Till.Catalog.DEFINITIONS[item].price])
		return "您的余额是%s。%s。到三号窗选药结算。"%[Money.money(c.social.cents()),"、".join(prices)]
	if not Till.available(c.public,RX): return "一号窗只留人值班，二号和三号都已停办。急诊走红线。"
	var desks="进门左手，一号挂号，二号查费用。" if outpatient(c.public) else "一号窗值班，二号暂停。普通门诊"+HOURS+"开放。"
	return ("请下一楼。" if window in [DRAW,LAB] else "")+desks+"买药走蓝线，到右边三号西药房付款取药。"
