extends RefCounted
## Enamel, not a waypoint. The host clips a physical sheet only after an
## uninterrupted look at its printed side. Never persist a reader's gaze.
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const October=preload("res://scripts/campaign/october88_case.gd")
const PLAN=["asbuilt","asbuilt_recall"]
const DISTANCE=3.21
const READ=.38
const CELL=4.
# Same four trimmed faces as works_notice() in last_service/risers.py.
const STOCK={
	"ring":[Rect2(4,4,1246,1246),"回铃规程 · 电话交换室","逐窗听铃，按号记下。\n圆点是短铃，横线是长铃。\n第五窗，照原样回铃。"],
	"valve":[Rect2(3,3,621,621),"平台检修图 · 回水联锁","先止倒灌，再通空管。"],
	"refund":[Rect2(630,3,621,621),"退号须知 · 交档厅","03 → 02 → 01\n逐窗站定，见章再走。"],
	"sounding":[Rect2(3,630,621,621),"下梯作业 · 水准点","面朝上层，倒退十二级。"],
	"negative":[Rect2(630,630,621,621),"停电复核 · 照明总闸","一人一影。关灯后再数。"],
	"monthly":[Rect2(3,3,762,1018),"F1 · 货梯月检记录","10 月 3 日、7 日、11 日　签名：赵建新\n10 月 16 日、21 日、27 日　还是赵建新\n表底圈着一行铅笔字：「少算了一层」。"]
}
var cells={}
var held={}

static func cell(v: Vector3) -> Vector2i:
	return Vector2i(floori(v.x/CELL),floori(v.z/CELL))

func pin(tag: String,at: Vector3,normal: Vector3):
	# The counter props recycle. Index all physical bays, not the nine
	# meshes currently visible on the host's machine.
	var item={"tag":tag,"at":at,"normal":normal}
	var lo=cell(at-Vector3.ONE*DISTANCE)
	var hi=cell(at+Vector3.ONE*DISTANCE)
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var id=Vector2i(x,z)
			if not cells.has(id): cells[id]=[]
			cells[id].append(item)

func sight(game,p,known: Dictionary) -> Dictionary:
	if not Seam.member(game,p): return {}
	var lane=Passage.lane(game.state,p)
	var offset=Vector3.ZERO
	if lane==Passage.RETURN:
		offset=Vector3.RIGHT*Passage.WINDOW*floori(Passage.phase(lane,p.position))
	elif lane==Passage.STAFF:
		offset=Passage.L.INTERVAL*floori(Passage.phase(lane,p.position))
	var id=cell(p.position-offset)
	if not cells.has(id): return {}
	if p.monitor or p.focus_blocked or (p.local and (game.ui_block or game.hud.rules_visible)): return {}
	var s=game.state
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var yaw=p.yaw if p.local else p.target_yaw
	var face=Vector3(-sin(yaw)*cos(p.pitch),sin(p.pitch),-cos(yaw)*cos(p.pitch))
	for indexed in cells[id]:
		if indexed.tag in October.TAGS: continue # Filed by the hand-operated machines only.
		if lane>=0 and indexed.tag!=Passage.TAGS[lane]: continue
		if lane<0 and indexed.tag in ["sounding","refund"]: continue
		var sheet=indexed
		if offset!=Vector3.ZERO:
			sheet=indexed.duplicate()
			sheet.at+=offset
		if known.has(sheet.tag) or eye.distance_squared_to(sheet.at)>DISTANCE*DISTANCE: continue
		if sheet.tag=="monthly":
			var car=s.get("shafts",[])
			if car.is_empty() or car[0].depart>=0. or Passage.L.number(p.position)!=car[0].dock+1: continue
		if sheet.tag in ["negative","sounding"] and not s.get("section_file",{}).has("opened"): continue
		if sheet.tag=="asbuilt_recall":
			if not known.has("asbuilt") or not s.get("section_file",{}).has("choice"): continue
			if s.elapsed<s.imprints.get("until",0.) or not Cues.awake(s,p) or not Cues.calm(s,p): continue
		var look=eye.direction_to(sheet.at)
		if look.dot(sheet.normal)>-.36 or face.dot(look)<.954: continue
		# Sample just in front of the wall's simplified collision skin.
		if game.clear_line(eye,sheet.at+sheet.normal*.21,Passage.sight(p)): return sheet
	return {}

func observe(game):
	var book=game.state.imprints
	var known=book.get("notices",{})
	if known.size()==STOCK.size()+PLAN.size()+October.TAGS.size() and held.is_empty(): return
	for id in held.keys():
		if not game.players.has(id): held.erase(id)
	for p in game.players.values():
		var id=p.peer_id
		var sheet=sight(game,p,known)
		if sheet.is_empty():
			held.erase(id)
			continue
		var t=game.state.elapsed
		if not held.has(id) or held[id].tag!=sheet.tag or held[id].at!=sheet.at or held[id].start>t:
			held[id]={"at":sheet.at,"tag":sheet.tag,"start":t}
		elif t-held[id].start>=READ:
			known[sheet.tag]=t
			book["notices"]=known
			if sheet.tag=="asbuilt_recall": Cues.enter(game.state,p,"overprint",5.44)
			elif sheet.tag=="monthly":
				game.log_event(STOCK.monthly[1],STOCK.monthly[2])
				game.notify_player(id,"月检表上有一行铅笔字：少算了一层。",3.47)
			held.erase(id)

static func append(out: Dictionary,marks: Dictionary,day: int):
	for tag in marks.get("notices",{}):
		if not STOCK.has(tag): continue
		var page=STOCK[tag]
		out["measure:print:"+tag]={"source":page[1],"text":page[2],"day":day,"cutting":tag}

# The same stock used by the printer, the reading room and the two-part
# paper trail. Do not crop a teammate's view or stamp the document twice.
const CUTTINGS={
	"gazette":["personnel",Rect2(2,2,539,720)],
	"dossier":["personnel",Rect2(545,2,539,720)],
	"directory":["personnel",Rect2(2,726,539,720)],
	"voucher":["supper",Rect2(546,1190,537,255)]
}

static func cutting(key: String) -> Texture2D:
	if key=="oct_roll": return load("res://assets/october88/crew.png")
	if key=="oct_cancel": return load("res://assets/october88/clock.png")
	if key=="oct_memo": return load("res://assets/october88/memo.png")
	if key in PLAN: return load("res://assets/last_service/check_"+key+".png")
	if key=="stub": return load("res://assets/last_service/check_carbonstub.png")
	if key=="patchlog": return load("res://assets/last_service/check_patchlog.png")
	var spec=["ringing" if key=="ring" else "notices",STOCK[key][0]] if STOCK.has(key) else CUTTINGS[key]
	var leaf=AtlasTexture.new()
	leaf.atlas=load("res://assets/last_service/atrium_freightfolio03.png") if key=="monthly" else load("res://assets/last_service/check_"+spec[0]+".png")
	leaf.region=spec[1]
	leaf.filter_clip=true
	return leaf
