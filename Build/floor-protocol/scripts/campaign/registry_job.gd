extends RefCounted
## The old house in the five-day campaign. The courier parcel and its
## unique owner must remain available, even while moving this archive.
const FILE="sealed_file"
const KEEP="civic_abandoned"
const ROOM="civic_work_abandoned_0"
const DESK="civic_work_abandoned_1"
const ACTION="civic_expose"
const PROOF="civic_second_plate"
const MODAL="archive_loupe"
const NAME="abandoned"
const BLURB="门里有箱旧底片，替我端到廊下那张桌子上。蜡封别碰。出来时回头看一眼，架子上得是空的。"
const MESSAGE="第一张，我家门外站着旧屋的看护人。后一张只晚了一秒。他还站在原处，可客厅里也有一个他。"
# Brow centers from the registered exposures. Check the resident's two
# crop centers in plate coordinates; never accept an "I solved it" flag.
const EYES=[Vector2(.236985,.435467),Vector2(.840797,.428288)]
const PLATE=Vector2(864,540)
const Shift=preload("res://scripts/campaign/physical_items.gd")

static func state(view: Dictionary) -> Dictionary:
	return view.get("civic_jobs",{}).get(NAME,{})

static func proven(view: Dictionary) -> bool:
	return view.get("evidence",{}).has(PROOF)

static func handles(action: String,value: String) -> bool:
	match action:
		"civic_visit": return value==NAME
		"civic_work": return value in [ROOM,DESK]
		ACTION: return true
	return false

static func open(view: Dictionary) -> bool:
	return not str(view.get("five_day",{}).get("event","")).is_empty() and view.get("stage","")=="home" and int(view.get("day",8))<=5

static func face_at(point: Vector2) -> int:
	for i in 2:
		var aim=(point-PLATE*EYES[i])/Vector2(46,58)
		if aim.length_squared()<=1.: return i
	return -1

static func request_ok(value: String,station: String) -> bool:
	if station!=ROOM or value.length()>15: return false
	var fields=value.split(",")
	if fields.size()!=4: return false
	for part in fields:
		if not part.is_valid_int() or part.length()>3: return false
	var first=face_at(Vector2(int(fields[0]),int(fields[1])))
	var second=face_at(Vector2(int(fields[2]),int(fields[3])))
	return first>=0 and second>=0 and first!=second

static func act(s,action: String,value: String,who: Dictionary,spec: Dictionary) -> String:
	var data=s.data
	var place=str(who.get("station",""))
	var actor=int(who.get("id",0))
	var token=str(who.get("token",""))
	if not open(data) or actor<1 or token.is_empty() or data.get("physical_items",{}).get("members",{}).get(str(actor))!=token: return ""
	var job=state(data)
	if action=="civic_visit":
		if place!=KEEP: return ""
		if job.is_empty():
			if not data.has("civic_jobs"): data.civic_jobs={}
			data.civic_jobs[NAME]={"step":0,"paid":false,"accepted_day":data.day}
			return preload("res://scripts/campaign/narrative_voice.gd").offer(spec)
		if job.paid: return final_line(data)
		if job.step<2: return direction(data,actor)
		if not s.Jobs.pay(s,job,spec,token): return s.Jobs.PAY_PENDING
		s.fact("civic_"+NAME,spec.speaker+" / "+spec.title,"送回了 07 号底片箱。蜡封完好。交接款 ¥%d，恢复药一份。"%spec.reward)
		var voice=preload("res://scripts/campaign/narrative_voice.gd")
		return voice.receipt(voice.CIVIC[NAME].done,spec,"恢复药")
	if job.is_empty() or not who.get("job_room_valid",false): return ""
	if action==ACTION:
		if not request_ok(value,place) or job.step!=2 or proven(data): return ""
		s.fact(PROOF,"07 号底片  /  两次曝光",MESSAGE)
		return "已留存两张底片。"+("把照片拿给看护人。" if not job.paid else "")
	if action!="civic_work" or place!=value or job.paid: return ""
	if (place==ROOM and job.step!=0) or (place==DESK and job.step!=1): return ""
	# The host has checked the active station against the actual aircraft.
	# The same job step owns both hand and flight receipts, never both bags.
	var flight=who.get("airlift",false)
	var craft=data.physical_items.get("airlift",{}).get(token,{})
	if flight and craft.get("phase")!="manual": return ""
	var bag=Shift.bag(data,token)
	if place==ROOM:
		if flight:
			if craft.load!="": return ""
			craft.load=FILE
		else: bag[FILE]=1
		job.step=1
	elif place==DESK:
		if flight:
			if craft.load!=FILE: return ""
			craft.load=""
		else:
			if int(bag.get(FILE,0))!=1: return "箱子还没送到。"
			bag.erase(FILE)
		job.step=2
	else: return ""
	job.actor=0 if flight else actor # Only a hand delivery plays the resident's reach animation.
	return "回头看看。里头好像又有动静。" if job.step==2 else "出门往左看。交接桌在壁灯下面。"

static func retire_box(data: Dictionary):
	var ledger=data.get("physical_items",{})
	var bags=ledger.get("bags",{})
	for owner in bags:
		bags[owner].erase(FILE)
		Shift._clear_saved_hand(data,owner,FILE)
	for craft in ledger.get("airlift",{}).values():
		if craft.get("load","")==FILE: craft.load=""
	var ground=ledger.get("ground",{})
	for id in ground.keys():
		if ground[id].item==FILE:
			ground.erase(id)
			ledger.ground_serial=int(ledger.get("ground_serial",0))+1

static func final_line(view: Dictionary) -> String:
	if proven(view): return "我还没敲门，里头就有人说了声“请进”。用的是我的嗓子。"
	return "我数过了。少了这一箱，本该一箱都不剩。"

static func _piloting(view: Dictionary,peer: int) -> bool:
	var ledger=view.get("physical_items",{})
	var token=ledger.get("members",{}).get(str(peer),"")
	var craft=ledger.get("airlift",{}).get(token,{})
	return not token.is_empty() and craft.get("load")==FILE and craft.get("phase")=="manual"

static func direction(view: Dictionary,peer: int) -> String:
	if int(state(view).get("step",0))==0: return "进门往左看，红灯底下的绿箱子。上头还系着红绳。"
	if int(Shift.owned(view,peer).get(FILE,0))>0: return "廊下的木桌，放那儿就行。"
	if _piloting(view,peer): return "档案箱在无人机上。飞到廊下木桌上方，按 F 交接。"
	for craft in view.get("physical_items",{}).get("airlift",{}).values():
		if craft.get("load")!=FILE: continue
		if craft.get("phase") in ["return","emergency"]: return "档案箱还在无人机上。等它停稳，靠近机身按 E 取回。"
		return Shift.custody_hint(view,peer,FILE,"档案箱")
	for item in view.get("physical_items",{}).get("ground",{}).values():
		if item.item==FILE: return "箱子掉了。捡起来，放到廊下那张木桌上。"
	return "箱子在同伴手里。让他放在门外那张木桌上。"

# The extra case is deliberately not a required fifth-day objective. Its
# card appears only after a real conversation. It earns no day progress.
const PLACES=[KEEP,ROOM,DESK]
const TITLE="空房底片"

static func follow(view: Dictionary,peer: int) -> String:
	var job=state(view)
	if job.is_empty() or not open(view): return ""
	if job.step==0: return ROOM
	if job.step==1: return DESK if int(Shift.owned(view,peer).get(FILE,0))==1 or not Shift.loose(view,peer,FILE).is_empty() or _piloting(view,peer) else ""
	if not job.paid: return KEEP
	return "" if proven(view) else ROOM

static func reason(view: Dictionary) -> String:
	var job=state(view)
	if job.step==0: return "看护人托你转交一箱旧底片。"
	if job.step==1: return "箱号对上了，交接点在廊下。"
	if proven(view): return "两张底片只差一秒，\n看护人却出现在两处。"
	return "只交了一箱，屋里却又响了。"

static func goal(view: Dictionary,peer: int) -> String:
	var job=state(view)
	if job.step==0: return "到红灯下取出 07 号箱"
	if job.step==1:
		if Shift.Freight.aboard(view.get("physical_items",{}),FILE): return direction(view,peer)
		if not Shift.loose(view,peer,FILE).is_empty(): return "捡回档案箱，再到廊下交接"
		if follow(view,peer).is_empty(): return direction(view,peer)
		return "把档案箱放在廊下的木桌上"
	if not job.paid: return "拿照片问问看护人" if proven(view) else "找看护人结账，或回红灯下看看"
	return "回红灯下检查多出来的箱子"

static func pinned(c) -> bool:
	var book=c.handbook
	return book.tracked_place in PLACES and book.tracked_event==c.public.five_day.event and not c.State.FiveDay.parcel_lost(c.public)

static func add_note(c,entries: Array,peer: int):
	var job=state(c.public)
	if job.is_empty() or not open(c.public) or (job.paid and proven(c.public)): return
	if c.public.five_day.event in ["D4-03","D4-04","D5-05","D5-06","D5-07","E-01","E-02"]: return
	var route=follow(c.public,peer)
	var down=job.step==1 and not Shift.loose(c.public,peer,FILE).is_empty()
	var carrying=route==DESK and int(Shift.owned(c.public,peer).get(FILE,0))>0
	var clue="A04  /  廊下交接桌" if route==DESK else "A04  /  照相馆后门" if route==KEEP else "A04  /  暗房红灯"
	var line="红灯下有只绿箱子。看护人嘱咐了两遍，别碰红绳上的蜡。"
	var last="接下了照相馆的活"
	var footnote="麻烦出门的时候，回头看一眼。"
	if job.step==1:
		line="箱子轻得出奇。绳结还硌手，标签上写的却是我家的门牌。"
		last="核对了箱号，封口还在"
		if down: clue="找回落在地上的 07 号箱"
		elif route.is_empty(): clue="07 号箱在无人机上" if Shift.Freight.aboard(c.public.get("physical_items",{}),FILE) else "同伴正携带 07 号箱"
	elif job.step==2:
		line="放下箱子时，屋里也咚地响了一下。两张桌子隔着一堵墙。"
		last="已放上廊下的交接桌"
		footnote="只交了一箱。"
		if proven(c.public):
			line="两个人，隔着我家的窗户。就差一秒，他怎么进去的？"
			last="在暗房里留下两张底片"
			footnote="甲片背后还有一行字。"
		elif job.paid: last="领了报酬，红灯还亮着"
	var receipt={"step":job.step,"paid":job.paid,"body":line,"last":last,"postscript":footnote}
	entries.append({"id":"A04","title":goal(c.public,peer),"route":route,"place":clue,"receipt":receipt,
		"side":TITLE,"phone":false,"tracked":not route.is_empty() and pinned(c),
		"label":"封存档案箱" if carrying else "","gear":FILE if carrying else "",
		"have":carrying,"busy":false,"choice":false})

# The imported graph takes a considerable detour around the house even at
# the open door. Use only the actual walked lane between its two jambs,
# and only when the resident is already in the hallway or on the porch.
static func lane(key: String,from: Vector3,to: Vector3,origin: Vector3) -> PackedVector3Array:
	var here=from-origin
	var near=absf(here.x-23.79)<.63 or (here.z>37.23 and absf(here.x-24.13)<1.22)
	if key not in PLACES or not near or absf(here.y-.45)>.22 or here.z<31.92 or here.z>38.: return PackedVector3Array()
	var path=PackedVector3Array([from])
	var porch=origin+Vector3(23.79,.49,34.72)
	var inside=origin+Vector3(23.79,.49,32.59)
	var way=origin+Vector3(23.79,.40,37.39)
	if key==ROOM:
		if here.z>37.23: path.append(way)
		if here.z>34.90 or (here.z>34.02 and absf(here.x-23.79)>.16): path.append(porch)
		if here.z>32.75: path.append(inside)
	else:
		if here.z<32.44 or (here.z<33.15 and absf(here.x-23.79)>.16): path.append(inside)
		if here.z<34.57: path.append(porch)
		if (key==KEEP and here.z<37.20) or (key==DESK and here.z>37.23): path.append(way)
	path.append(to)
	return path

static func options(c,key: String):
	var data=c.public
	var job=state(data)
	if not open(data): return
	if key==KEEP:
		var spec=c.State.Civic.JOBS[NAME]
		if job.is_empty():
			c.paragraph(BLURB)
			c.option("我帮你搬  ·  ¥%d 和恢复药"%spec.reward,"civic_visit",NAME,key)
		elif job.paid:
			c.paragraph(final_line(data))
		elif job.step<2:
			c.paragraph(direction(data,c.game.local_player.peer_id))
		else:
			c.paragraph("我怎么会在屋里？" if proven(data) else "刚才那声，是你又开门了？")
			c.option("照片上的两个人都是你。" if proven(data) else "箱子到了。结账吧。","civic_visit",NAME,key)
		return
	var step=int(job.get("step",-1))
	if key==ROOM and step==0: c.option("收起封存档案箱","civic_work",ROOM,ROOM)
	elif key==ROOM and step==2: c.option("重看底片" if proven(data) else "查看多出来的箱子","archive_scope","",ROOM)
	elif key==DESK and step==1:
		var player=c.game.local_player
		if int(Shift.owned(data,player.peer_id).get(FILE,0))==0: return
		if player.inventory.equipped!=FILE: c.option("拿出档案箱","archive_hand","",DESK)
		else: c.option("把档案箱放到桌上","civic_work",DESK,DESK)
