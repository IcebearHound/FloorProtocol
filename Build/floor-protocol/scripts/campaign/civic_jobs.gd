extends RefCounted
const Archive=preload("res://scripts/campaign/registry_job.gd")
const Ticket=preload("res://scripts/campaign/carbon_ticket.gd")
const Voice=preload("res://scripts/campaign/narrative_voice.gd")
## Public-building work is independent of the residents' introduction chain.
const JOBS={
	"hospital":{"title":"急救物资入柜","giver":"hospital_reception","speaker":"接诊护士","mode":"carry","tip":8,"reward":120,"item":"defibrillator","parcel":"急救物资箱","brief":"接诊台旁那箱补给，麻烦送到对面的收货处。走廊要留给病人。交接完给你八块钱和一台便携起搏器，队友倒下时用得上。\n[收货处] 在大厅右侧，认准棕色牌子。"},
	"diner":{"title":"餐厅配餐归位","giver":"diner_service","speaker":"餐厅老板","mode":"carry","tip":6,"reward":80,"item":"bread","parcel":"封装餐盒","brief":"来得正好，取餐桌上的餐盒封好了，帮我搬到交接架。别搁后厨门口，里头端着热锅呢。忙完给你六块钱，再拿份面包。"},
	"laundry":{"title":"洗衣房整理回收袋","giver":"laundry_service","speaker":"洗衣房店员","mode":"clean","tip":5,"reward":60,"item":"bandage","parcel":"回收袋","brief":"门口那两袋包装老绊脚，帮我收进筐里吧。五块钱，另有一包绷带，收完来拿。"},
	"security":{"title":"门岗巡查","giver":"civic_security","speaker":"门卫老许","mode":"inspect","tip":5,"reward":60,"item":"battery","parcel":"门禁接点","brief":"大门两边的接点，你替我走一趟。两边都看，灯亮正常了回来报我。五块钱和一组电池，登记完给你。"},
	"water":{"title":"水塔供水巡检","giver":"civic_water","speaker":"设备管理员","mode":"inspect","tip":7,"reward":100,"item":"water","parcel":"泵站开关","brief":"水泵旁有两个控制开关，都查一下，指示灯得转绿才算好。回来告诉我结果，七块钱和一份水给你备着。"},
	"abandoned":{"title":"旧屋档案回收","giver":"civic_abandoned","speaker":"旧屋看护人","mode":"carry","tip":8,"reward":120,"item":"medicine","parcel":"封存档案箱","brief":"门里那箱档案，帮我搬到外头交接桌。封条别拆。搬好了给你八块钱，还有一份恢复药。"},
	"park":{"title":"公园清理落叶袋","giver":"civic_park","speaker":"园艺管理员","mode":"clean","tip":5,"reward":60,"item":"food","parcel":"落叶袋","brief":"叶子装好了，长椅边上两袋，帮我拎进维护箱就成。从步道走，别踩花。回来拿五块钱和一份吃的。"},
	"gas":{"title":"加油站备件入库","giver":"gas_service","speaker":"加油站值班员","mode":"carry","tip":7,"reward":100,"item":"parts","parcel":"泵机滤芯箱","brief":"值班台这箱是泵机滤芯，封好的。替我搬到仓储点，送到了回来领七块钱，再给你份维修材料。"}
}
# A one-line invitation before acceptance, then the two actual stops.
# Only acceptance plays the recorded offer and shows the subsidy.
const STOPS={
	"hospital":["担架得从这儿过，能帮我挪走那箱补给吗？","提起接诊台旁的急救物资箱","把箱子搬到大厅右边的收货处，认准棕色牌子"],
	"diner":["后厨正端热锅出来，能把餐盒搬上交接架吗？","提起取餐桌上的封装餐盒","把餐盒送上交接架"],
	"laundry":["门口那两袋包装又绊着人了。搭把手？","把门口的回收袋收进筐","门口还剩一袋，也收进筐"],
	"security":["一边的灯亮了，另一边呢？能替我看看吗？","检查大门旁的门禁接点","再查大门另一边的接点"],
	"water":["水泵那两盏灯，得亲眼看着它们都变绿。","检查水泵旁的控制开关","再查另一个开关，看灯亮没亮"],
	"abandoned":["门里那箱档案要交出去。能搬吗？封条不能拆。","提起门里的封存档案箱","把档案箱放到门外的交接桌上"],
	"park":["叶子装好两袋了。能帮我收走吗？别踩着花。","把长椅旁的落叶袋收进维护箱","长椅旁还剩一袋，也收进维护箱"],
	"gas":["滤芯到了，我走不开。能帮我送进库吗？","提起值班台的泵机滤芯箱","把滤芯箱送到仓储点"]
}
const SALES={"hospital_pharmacy":["medicine","bandage","aid","defibrillator"],"diner_service":preload("res://scripts/campaign/food_catalog.gd").ITEMS,"gas_service":["parts","battery","powerbank","aid"]}
static func state(v: Dictionary,key: String) -> Dictionary: return v.get("civic_jobs",{}).get(key,{})
# Asking about unfinished work is never consent to collect another
# resident's pay. Keep that choice stable through UI refresh and transit.
static func visit_request(view: Dictionary,key: String) -> String:
	var job=state(view,key)
	if job.is_empty(): return key+":accept"
	if job.paid: return key+":closed"
	return key+(":claim" if job.step==2 else ":ask")
static func open(v: Dictionary) -> bool: return v.get("stage","")=="home" and int(v.get("day",8))<=5
static func target(key: String,step: int) -> String: return "civic_work_"+key+"_"+str(step)
static func parse_target(key: String) -> Array:
	for job in JOBS:
		for step in 2:
			if key==target(job,step): return [job,step]
	return []
static func permitted(action: String,value: String,station: String) -> bool:
	if action==Archive.ACTION: return Archive.request_ok(value,station)
	if action=="civic_ticket":return value.is_empty() and Ticket.SITES.has(station)
	if action=="civic_info":
		return station in Ticket.STAFF and value=="counter" or station=="hospital_pharmacy" and value.is_empty()
	if action=="civic_visit": return JOBS.has(value) and JOBS[value].giver==station
	if action=="civic_buy": return value in SALES.get(station,[])
	return action=="civic_work" and value==station and not parse_target(value).is_empty()
static func destination(v: Dictionary,key: String) -> String:
	if not JOBS.has(key) or not open(v): return ""
	var job=state(v,key)
	if job.get("paid",false): return ""
	if job.is_empty() or int(job.get("step",0))==2: return JOBS[key].giver
	if JOBS[key].mode=="carry" and job.step==1 and v.get("cargo",{}).get("item","")=="civic:"+key and int(v.cargo.get("holder",0))==0: return "errand_cargo"
	return target(key,int(job.get("step",0)))
static func label(v: Dictionary,key: String) -> String:
	var job=state(v,key)
	if job.get("paid",false): return "已领取奖励"
	if not open(v): return "服务已暂停"
	if job.is_empty(): return "去找"+JOBS[key].speaker
	if job.step==2: return "找%s领报酬"%JOBS[key].speaker
	if destination(v,key)=="errand_cargo": return "对准地上的%s，按 E 接手"%JOBS[key].parcel
	return STOPS[key][int(job.step)+1]
static func verb(key: String,step: int) -> String:
	if key=="park": return "把落叶袋收进维护箱"
	if key=="hospital" and step==1: return "把急救物资箱交到收货处"
	return ("提起" if step==0 else "放入交接处 · ")+JOBS[key].parcel if JOBS[key].mode=="carry" else "收进回收筐" if JOBS[key].mode=="clean" else "检查控制开关" if key=="water" else "检修门禁接点"
static func act(s,action: String,value: String,who: Dictionary) -> String:
	if not open(s.data): return "社区服务已暂停。已领取的物资保留在背包中。"
	if Archive.handles(action,value) and (action==Archive.ACTION or not s.data.get("five_day",{}).get("event","").is_empty()):
		return Archive.act(s,action,value,who,JOBS[Archive.NAME])
	if action=="civic_ticket":
		var site=str(who.get("station",""))
		if Ticket.SITES.has(site):Ticket.file(s,site)
		return ""
	if action=="civic_info":
		var site=str(who.get("station",""))
		if value=="counter" and Ticket.STAFF.has(site):
			return Ticket.STAFF[site][5 if Ticket.seen(s.data,site) else 3]
		return "自己用，拿恢复药。怕同伴倒下，就备台起搏器。你倒下时，他们也能从你包里拿。"
	if action=="civic_buy":
		var vendor=who.get("station","")
		if value not in SALES.get(vendor,[]): return "这里不出售这个物品。"
		return s._act("buy",value,{"vendor":"pharmacy" if vendor=="hospital_pharmacy" else ""})
	if not s.data.has("civic_jobs"): s.data.civic_jobs={}
	if action=="civic_visit":
		if not JOBS.has(value): return "没有这项委托。"
		var j=JOBS[value]; var job=state(s.data,value)
		if job.is_empty():
			s.data.civic_jobs[value]={"step":0,"paid":false,"accepted_day":s.data.day}; return Voice.offer(j)
		if job.paid: return Voice.CIVIC[value].repeat
		if job.step<2: return Voice.CIVIC[value].pending+"\n[下一步] "+label(s.data,value)
		if not s.Jobs.pay(s,job,j): return s.Jobs.PAY_PENDING
		s.fact("civic_"+value,j.speaker+" / "+j.title,"已交接，支付 ¥%s 和%s ×1。"%[j.reward,preload("res://scripts/campaign/item_catalog.gd").title(j.item)])
		return Voice.receipt(Voice.CIVIC[value].done,j,preload("res://scripts/campaign/item_catalog.gd").title(j.item))
	var parsed=parse_target(value)
	if parsed.is_empty() or not who.get("job_room_valid",false): return "请到标记所在的作业区域操作。"
	var key=parsed[0]; var step=parsed[1]; var job=state(s.data,key)
	if job.is_empty(): return "先找这里的工作人员接取委托。"
	if job.paid or job.step!=step: return "此处已经处理，或需要先完成前一处。"
	if JOBS[key].mode=="carry":
		if step==0:
			if not s.data.get("cargo",{}).is_empty(): return "全队还有货物在搬运，请先交接或接回地上的货物。"
			s.Household.set_cargo(s.data,"civic:"+key,who)
		else:
			if s.data.get("cargo",{}).get("item","")!="civic:"+key or int(s.data.cargo.get("holder",0))!=int(who.get("id",-1)): return "请由实际搬运这件货物的队员完成交接。"
			s.data.cargo={}
	job.step+=1
	job.actor=int(who.get("id",1))
	return ("办好了，" if job.step==2 else "")+label(s.data,key)+"。"
# A prior checkpoint can still hold a parcel that has since been
# delivered. Retire just this commission's cargo and the old reach pose.
static func keep_receipt(cp: Dictionary,key: String,job: Dictionary):
	if not cp.has("civic_jobs"): cp.civic_jobs={}
	var receipt=job.duplicate()
	receipt.erase("actor")
	cp.civic_jobs[key]=receipt
	var cargo=cp.get("cargo",{})
	if cargo.get("item","")=="civic:"+key:
		Archive.Shift._clear_saved_hand(cp,str(cargo.get("token","")),"parcel")
		cp.cargo={}
	if key==Archive.NAME: Archive.retire_box(cp)

static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if not JOBS.has(key) or not value[key] is Dictionary: return false
		var j=value[key]
		for field in ["step","accepted_day"]:
			if not (j.get(field) is int or j.get(field) is float) or not is_finite(float(j[field])) or j[field]!=floor(j[field]): return false
		if j.step<0 or j.step>2 or j.accepted_day<1 or j.accepted_day>5 or not j.get("paid") is bool: return false
		if j.paid and j.step!=2: return false
	return true
