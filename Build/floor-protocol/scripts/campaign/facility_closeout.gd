extends RefCounted
## Optional receipt for a completed campaign. Rolling facility state is never
## a source for reconstituting a finished train: it predates the closed doors.
const FIELDS=["train_checks","registered_aboard","transfer_aboard","signature_refused","trains_declined","facility_seconds","supplies_used"]
const GRADES=["S / 无痕交接","A / 可靠员工","B / 带险交接","C / 幸存记录"]
const ROUTES={"elevator":"正门电梯","maintenance":"泵房维护通道"}
const Band=preload("res://scripts/campaign/replacement.gd")
const TITLES={"early":"提前到站","companion":"同行者","south":"南出口","erased":"查无此人","standin":"有人替我","off_duty":"明天不用来接班了"}
const BRANCH={"withdraw":"erased","sign":"standin","retire":"off_duty"}
const DISPOSITION={"withdraw":"已抽回  /  查无此人","sign":"已代签  /  一人两份","retire":"07 临时岗已注销  /  保留本人"}

static func ending(receipt: Dictionary) -> String:
	return BRANCH.get(receipt.get("counterfoil",""),"south")

# Only the lost party goes to the empty platform. A wrong train with the
# right nurse is an ordinary failed departure, not the other nurse's ending.
static func loss(data: Dictionary) -> Dictionary:
	var tag=""
	if data.get("five_day",{}).get("failure","")=="false_platform":
		tag="early"
	elif data.get("result")=="failed" and data.get("metro",{}).get("stage")=="ambush" and data.metro.get("finale")=="companion":
		tag="companion"
	if tag.is_empty(): return {}
	var card=Band.public_card(data)
	return {"finale":tag,"finale_title":TITLES[tag],"subject":card.name,"appearance":card.appearance,"serial":card.serial}

static func count(value: Variant, maximum: int=2147483647) -> int:
	if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>maximum or value!=floor(value): return -1
	return int(value)

static func sanitize(raw: Variant) -> Dictionary:
	var receipt={}
	if not raw is Dictionary: return receipt
	for key in FIELDS:
		var value=count(raw.get(key),3 if key=="train_checks" else 2147483647)
		if value>=0 and (key!="facility_seconds" or value>0): receipt[key]=value
	var start=count(raw.get("ninth_start"))
	if start>0 and start<=receipt.get("facility_seconds",0):
		var end=count(raw.get("ninth_end"))
		if not raw.has("ninth_end") or (end>=start and end<=receipt.facility_seconds):
			receipt.ninth_start=start
			if end>=0: receipt.ninth_end=end
	if raw.get("grade") in GRADES: receipt.grade=raw.grade
	if raw.get("counterfoil") in BRANCH: receipt.counterfoil=raw.counterfoil
	if raw.get("finale")==ending(receipt) and receipt.get("train_checks")==3 and receipt.get("transfer_aboard")==1 and receipt.get("registered_aboard",0)>0:
		receipt.finale=raw.finale
	elif receipt.get("counterfoil")=="retire":
		# No legacy release issued a retirement without a verified departure.
		receipt.erase("counterfoil")
	return receipt

static func at_completion(departure: Dictionary,state: Dictionary) -> Dictionary:
	if departure.is_empty(): return {}
	var receipt=departure.duplicate()
	var elapsed=state.get("elapsed")
	if (elapsed is int or elapsed is float) and is_finite(float(elapsed)) and elapsed>=1: receipt.facility_seconds=floor(elapsed)
	# Expedition increments only after a battery, aid pack or lure is actually consumed.
	var supplies=count(state.get("supplies_used"))
	if supplies>=0: receipt.supplies_used=supplies
	receipt.grade=state.get("shift_grade")
	receipt.counterfoil=state.get("section_file",{}).get("choice")
	receipt.finale=ending(receipt)
	if state.has("spare_09"):
		var stub: Dictionary=state.spare_09
		receipt.ninth_start=floor(stub.at)
		if stub.has("spent"): receipt.ninth_end=floor(stub.spent)
	return sanitize(receipt)

static func present(data: Dictionary) -> Dictionary:
	var receipt=sanitize(data.get("facility_closeout"))
	var overview=[]
	var details=[]
	var grade=str(receipt.get("grade",""))
	var route=ROUTES.get(data.get("route"),"")
	if not route.is_empty(): overview.append(["撤离路线",route])
	if not grade.is_empty(): overview.append(["交接评级",grade])
	if receipt.has("facility_seconds"):
		var seconds:int=receipt.facility_seconds
		overview.append(["设施用时","%02d:%02d"%[floori(seconds/60.0),seconds%60]])
	if receipt.has("train_checks"): details.append(["发车前车况核对","%d / 3"%receipt.train_checks])
	if receipt.has("registered_aboard") and receipt.has("transfer_aboard"):
		details.append(["已核验登车","%d 人"%(receipt.registered_aboard+receipt.transfer_aboard)])
	if receipt.get("signature_refused",0)>0: details.append(["签章异常拒乘","%d 人"%receipt.signature_refused])
	if receipt.has("trains_declined"): details.append(["放弃班次","%d 班"%receipt.trains_declined])
	if receipt.has("supplies_used"): details.append(["设施补给使用","%d 次"%receipt.supplies_used])
	if receipt.has("counterfoil"):
		details.append(["B4 · 留置底联",DISPOSITION[receipt.counterfoil]])
	var archived=[]
	var neighbors=count(data.get("rescues"))
	if neighbors>=0: archived.append("互助邻居 %d 位"%neighbors)
	if data.get("evidence") is Dictionary: archived.append("留存证据 %d 条"%data.evidence.size())
	var page={"overview":overview,"details":details,"grade":grade,"summary":" · ".join(archived)}
	# Old saves can replay their route, but do not force a premiere on load.
	# A breakfast stub and a line recording are independent physical objects.
	page.finale=ending(receipt)
	page.awarded=receipt.has("finale") or receipt.has("counterfoil")
	page.premiere=receipt.has("finale")
	page.finale_title=TITLES[page.finale]
	var subject=Band.public_card(data)
	page.subject=subject.name
	var proof=data.get("evidence",{})
	if proof.has("morning_bowl") or proof.has("morning_stub"):
		page.breakfast="bowl" if proof.has("morning_bowl") else "stub"
		page.serial=subject.serial.trim_prefix("S-")
	if receipt.has("ninth_start"):
		page["ninth"]={"on":receipt.ninth_start}
		if receipt.has("ninth_end"): page.ninth["off"]=receipt.ninth_end
	var copy=preload("res://scripts/campaign/meter_record.gd").closing_copy(data)
	if not copy.is_empty(): page["water_bill"]=copy
	var line=preload("res://scripts/campaign/night_line.gd")
	var note=line.postscript(data)
	if not note.is_empty(): page["keepsake"]=line.keepsake(data)
	if page.finale=="off_duty" and page.get("keepsake")=="seam":
		note="夏禾把那截帆布塞回我手里。红线里缝着一张纸条：明天不用来接班了。"
	if note.is_empty():
		var evidence=data.get("evidence",{})
		if evidence.has("morning_bowl") or evidence.has("morning_stub"): page["chapter"]="第十三份早餐"
		if evidence.has("morning_bowl"):
			page["keepsake"]="bowl"
			note="到站后，行李里多了一只碗。碗底有两个圈。一个是我画的，另一个还没干。"
		elif evidence.has("morning_stub"):
			page["keepsake"]="stub"
			note="车停了。有人从座椅背后递来半张餐票，撕口跟我手上的严丝合缝。"
	if receipt.has("counterfoil") and note.is_empty():
		page["chapter"]="第二份签名"
		match receipt.counterfoil:
			"withdraw": note="检票员把空白的底联还给我。名字没了，压在下一张纸上的笔画还在。"
			"sign": note="到站时，玻璃里的人还坐着。他把手表拨慢了两分钟，等下一班。"
			"retire": note="离岗栏里只剩一道墨迹。电话没再响。"
	if not note.is_empty(): page["postscript"]=note
	return page
