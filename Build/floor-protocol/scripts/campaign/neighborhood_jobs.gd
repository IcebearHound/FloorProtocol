extends RefCounted
const Voice=preload("res://scripts/campaign/narrative_voice.gd")
const Pets=preload("res://scripts/campaign/companion_rules.gd")
## Shared quest definitions; only campaign_state mutates progress and rewards.
const ORDER=["sorting","cleaning","repair","plants","stock","tidying","radio","laundry","feeding"]
const JOBS={
	"sorting":{"title":"快递分拣","giver":"parcel_desk","person":-1,"door":"","tip":5,"reward":60,"item":"food","verb":"按面单归入货架","steps":3,"brief":"101 送到了？谢啦。我这儿还压着三箱件，照面单分到货架就行。忙完给你五块钱，再带份点心。张阿姨那儿也在找人。"},
	"cleaning":{"title":"张阿姨的客厅","giver":"neighbor_0","person":0,"door":"npc_302","tip":6,"reward":80,"item":"water","verb":"清走杂物","steps":3,"brief":"想翻点旧东西出来，结果客厅堆得没法走了。101 钥匙给你，帮阿姨清掉那三处杂物吧。六块钱和水给你留着。忙完去问问周师傅，他那儿也缺人手。"},
	"repair":{"title":"两台备用设备","giver":"neighbor_2","person":2,"door":"npc_a_401","tip":8,"reward":120,"item":"parts","verb":"修复备用设备接点","steps":2,"brief":"103 钥匙拿着。屋里两台备用设备，接点都检查一遍，工具和备件就在边上。楼道回路先别动。弄好给你八块钱，余料带走。林护士也找过帮手，回头去一楼问她。"},
	"plants":{"title":"窗边的三盆花","giver":"neighbor_1","person":1,"door":"npc_303","tip":6,"reward":80,"item":"aid","verb":"用备好的水浇花","steps":3,"brief":"我得去值班，来不及浇花了。102 钥匙在这儿，窗边三盆，水都备好了。回来给你六块钱和急救用品。许店长那边也缺人，有空替我问一声。"},
	"stock":{"title":"便利店新货","giver":"neighbor_3","person":3,"door":"","tip":5,"reward":60,"item":"battery","verb":"整理到货箱","steps":2,"brief":"两箱新货堵这儿了，帮我理上架？五块钱，外加一组电池。做完可以去二层 202，小陈刚来问过有没有人帮忙。"},
	"tidying":{"title":"小陈的杂物篮","giver":"neighbor_4","person":4,"door":"npc_a_402","tip":6,"reward":80,"item":"food","verb":"收整杂物篮","steps":2,"brief":"女儿送去外婆家了，我才腾出手收拾屋子。两篮东西还堆着，能帮我归一下吗？202 钥匙给你。六块钱和吃的我备好了，忙完也帮我去二层 203 看看，老何的收音机不响了。"},
	"radio":{"title":"老何的收音机","giver":"neighbor_5","person":5,"door":"npc_b_301","tip":8,"reward":120,"item":"water","verb":"安装备用电池并校准频道","steps":1,"brief":"早上没听见报时，才发现收音机没声了。203 钥匙你拿着，旁边有新电池，换上再帮我调准频道。八块钱，水也带一份回去。"},
	"laundry":{"title":"一袋换洗衣物","giver":"neighbor_4","person":4,"door":"npc_a_402","tip":10,"reward":160,"item":"aid","verb":"操作洗衣机","steps":3,"brief":"还得麻烦你一趟。洗衣袋在 202 客厅，送到槐荫里路西边的洗衣店，靠街那排有台做了标记的机器，钱我付过了。洗好取出来带回给我，十块钱和急救用品算我的谢礼。"},
	"feeding":{"title":"小黑的晚饭","giver":"pet_keeper","person":-2,"speaker":"寄养员 · 阿岚","door":"","tip":6,"reward":80,"item":"water","verb":"补充犬粮与清水","steps":2,"brief":"小陈跟我提过你。小黑的粮和水都备好了，能帮我添进院子里两个碗吗？添完来找我，给你六块钱和水。你要愿意一直照顾它，这次办完就能免费领养。"}}
# Address, field action, and what changed after the last interaction.
# These notes never replace the residents' recorded lines.
const NOTES={
	"sorting":["驿站小方","在驿站按面单把箱子上架","三箱都上架了"],
	"cleaning":["101 张阿姨","清走 101 客厅的杂物","客厅的路腾出来了"],
	"repair":["103 周师傅","用屋里的工具修好 103 备用设备的接点","两台设备的接点都接牢了"],
	"plants":["102 林护士","用备好的水浇 102 窗边的花","三盆花都浇过了"],
	"stock":["便利店许店长","把便利店的新货理上架","两箱新货都上架了"],
	"tidying":["202 小陈","收好 202 的杂物篮","两篮东西都归好类了"],
	"radio":["203 老何","给 203 的收音机换电池、调准频道","收音机又响了"],
	"laundry":["202 小陈","去 202 客厅拿洗衣袋","衣服洗好了"],
	"feeding":["寄养员阿岚","给院子里的小黑添粮和水","小黑的两个碗都装满了"]
}
const LAUNDRY_WAIT=20.0
static func verb(key: String,step: int) -> String:
	if key=="feeding": return "添入准备好的清水" if step==1 else "分装准备好的犬粮"
	return ["拿取待洗衣物","放入衣物 / 启动清洗","取出洗净衣物"][step] if key=="laundry" else JOBS[key].verb
const HOMES=[Vector3(-5.6,0,8.6),Vector3(16.8,-6.4,7.1),Vector3(-5.6,3.2,7.7),Vector3(-32,-6.4,16),Vector3(5.6,3.2,7.7),Vector3(-29.6,0,-12.3)]
const ROOMS={"cleaning":[Rect2(-7.8,10.2,7.6,5.6),0.0],"repair":[Rect2(-7.8,-7.8,7.6,13.6),3.2],"plants":[Rect2(.2,10.2,7.6,5.6),0.0],"tidying":[Rect2(.2,-7.8,7.6,13.6),3.2],"radio":[Rect2(-31.8,-27.8,7.6,13.6),0.0]}
static func state(v: Dictionary,key: String) -> Dictionary:
	return v.get("neighbor_jobs",{}).get(key,{})
static func done(v: Dictionary,key: String) -> bool:
	return state(v,key).get("paid",false)
static func available(v: Dictionary,key: String) -> bool:
	var i=ORDER.find(key)
	return i>=0 and v.get("home_tasks",{}).get("parcel_done",false) and (i==0 or done(v,ORDER[i-1]))
static func open(v: Dictionary) -> bool:
	return v.stage=="home" and int(v.day)<=2
static func target(key: String,step: int) -> String:
	return "job_%s_%s"%[key,step]
static func parse_target(value: String) -> Array:
	for key in ORDER:
		for step in JOBS[key].steps:
			if value==target(key,step): return [key,step]
	return []
static func permitted(action: String,value: String,station: String) -> bool:
	if action=="job_visit": return JOBS.has(value) and (JOBS[value].giver==station or (not JOBS[value].door.is_empty() and JOBS[value].door==station))
	return action=="job_work" and value==station and not parse_target(value).is_empty()
static func door_job(v: Dictionary,door: String) -> String:
	if not open(v): return ""
	for key in ORDER:
		if JOBS[key].door==door and available(v,key) and not done(v,key): return key
	return ""
static func destination(v: Dictionary,key: String) -> String:
	if not JOBS.has(key) or not open(v) or not available(v,key) or done(v,key): return ""
	var s=state(v,key)
	if s.get("accepted",false):
		for step in JOBS[key].steps:
			if step not in s.get("completed",[]): return target(key,step)
	return JOBS[key].giver
static func current(v: Dictionary) -> String:
	for key in ORDER:
		if not destination(v,key).is_empty(): return key
	return ""
static func label(v: Dictionary,key: String) -> String:
	var s=state(v,key)
	if done(v,key): return "已领取奖励"
	if not open(v): return "社区入户服务已暂停"
	if not available(v,key): return "先送完 101 的包裹" if key==ORDER[0] else "先办完「%s」"%JOBS[ORDER[ORDER.find(key)-1]].title
	if not s.get("accepted",false): return "去找"+NOTES[key][0]
	var count=s.completed.size()
	if count==JOBS[key].steps:
		return "把洗净的衣服交还 202 小陈" if key=="laundry" else "找%s领报酬"%NOTES[key][0]
	if key=="laundry":
		if count==1: return "去洗衣店，找临街那排有标记的机器"
		if count==2:
			var left=ceili(float(s.get("ready_at",0))-float(v.get("total_time",0)))
			return "清洗中 · 还需 %s 秒"%left if left>0 else "洗好了 · 去洗衣机取回"
	if key=="feeding" and count==1:
		return "给小黑添清水" if 0 in s.completed else "给小黑添犬粮"
	if count==0: return NOTES[key][1]
	return NOTES[key][1]+" · %s / %s"%[count,JOBS[key].steps]
static func offer(key: String) -> String:
	return Voice.offer(JOBS[key])+"\n[限前两天] 用品已备好"
const PAY_PENDING="钱包暂时无法收款。报酬已留好，稍后再来领。"
static func pay(s,job: Dictionary,spec: Dictionary,collector: String="") -> bool:
	var data=s.data
	if not s.wallet_actor.is_empty():
		if not collector.is_empty() and collector!=s.wallet_actor: return false
		collector=s.wallet_actor
		if not s.Accounts.can_credit(data,collector,100*spec.reward): return false
	# The first save precedes bag reconciliation. Both parts of the receipt
	# belong to whoever collects it, not the last worker or the next host.
	job.paid=true
	data.funds+=spec.reward
	grant_item(data,spec.item,collector if data.has("physical_items") else "")
	return true

static func grant_item(data: Dictionary,item: String,collector: String):
	if not collector.is_empty():
		var kit=preload("res://scripts/campaign/physical_items.gd").member_bag(data,collector)
		kit[item]=int(kit.get(item,0))+1
	data.supplies[item]=int(data.supplies.get(item,0))+1

static func visit(s,key: String) -> String:
	if not JOBS.has(key): return "没有这项委托。"
	var j=JOBS[key]
	if done(s.data,key): return Voice.JOBS[key].repeat
	if not open(s.data): return "这几天不方便请人进屋了，你也少在外头走。先前办过的事，手机里都有记录。"
	if not available(s.data,key): return "先办完"+("101 的包裹交接" if key==ORDER[0] else JOBS[ORDER[ORDER.find(key)-1]].title)+"，那边忙完了咱们再说。"
	if not s.data.has("neighbor_jobs"): s.data.neighbor_jobs={}
	var job=state(s.data,key)
	if job.is_empty():
		job={"accepted":true,"completed":[],"paid":false}; s.data.neighbor_jobs[key]=job
		if not j.door.is_empty(): s.data.flags[j.door+"_invited"]=true; s.data.flags[j.door+"_key"]=true
		return offer(key)
	if job.completed.size()<j.steps: return Voice.JOBS[key].pending%(j.steps-job.completed.size())+"\n[下一步] "+label(s.data,key)
	if not pay(s,job,j): return PAY_PENDING
	var adopted=Pets.grant(s.data,"dog",s.wallet_actor) if key=="feeding" else ""
	if j.person>=0 and j.person not in s.data.saved_neighbors: s.data.saved_neighbors.append(j.person)
	s.fact("job_"+key,"邻里委托 / "+j.title,"现场作业已核验，已支付 ¥%s 和一份%s。"%[j.reward,preload("res://scripts/campaign/item_catalog.gd").title(j.item)])
	var line=Voice.JOBS[key].done
	if key=="feeding" and adopted.is_empty(): line="谢谢你帮我照顾小黑。你家里已经有一只了，工钱和水照样拿好。"
	var receipt=Voice.receipt(line,j,preload("res://scripts/campaign/item_catalog.gd").title(j.item))
	if not adopted.is_empty(): receipt+="\n["+Pets.nickname(adopted)+"] "+Pets.TAKE_HOME
	return receipt
static func work(s,value: String,who: Dictionary={}) -> String:
	var parsed=parse_target(value)
	if parsed.is_empty(): return "没有这个作业点。"
	var key=parsed[0]; var step=parsed[1]; var j=JOBS[key]; var job=state(s.data,key)
	if not open(s.data): return "入户便民服务已经暂停。"
	if not job.get("accepted",false) or not available(s.data,key): return "先找委托人接取任务。"
	if not j.door.is_empty() and (not s.flag(j.door+"_invited") or not s.flag(j.door+"_key")): return "需要住户邀请和对应房门钥匙。"
	var authored=who.get("layout_revision","")==preload("res://scripts/campaign/neighborhood_layout.gd").REVISION
	if authored and not who.get("job_room_valid",false): return "请进到对应建筑的作业区域内操作。"
	if not authored and ROOMS.has(key):
		var at=who.get("position",[]); var room=ROOMS[key]
		if at.size()!=3 or not room[0].has_point(Vector2(at[0],at[2])) or absf(float(at[1])-room[1])>.4: return "请进到受邀住户的房间里作业。"
	if step in job.completed: return "这里已经处理好了。"
	if key=="laundry":
		if step!=job.completed.size(): return "请按拿衣、清洗、取回的顺序操作。"
		var at=who.get("position",[])
		if at.size()!=3: return "请到现场操作。"
		var zone=Rect2(.2,-7.8,7.6,13.6) if step==0 else Rect2(-59,6,17,12)
		if not authored and (not zone.has_point(Vector2(at[0],at[2])) or absf(float(at[1])-(3.2 if step==0 else -6.4))>.4): return "请到衣物或洗衣机旁操作。"
		if step==2 and float(s.data.total_time)<float(job.get("ready_at",INF)): return "清洗尚未结束，还需 %s 秒。"%ceili(float(job.ready_at)-float(s.data.total_time))
		if step==1: job.ready_at=float(s.data.total_time)+LAUNDRY_WAIT
	job.completed.append(step)
	if job.completed.size()==j.steps: return NOTES[key][2]+"。"+label(s.data,key)+"。"
	if key=="laundry" and step==1: return "小陈付过钱了。%d 秒后来取衣服。"%int(LAUNDRY_WAIT)
	return label(s.data,key)
static func valid(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in value:
		if not JOBS.has(key) or not value[key] is Dictionary: return false
		var s=value[key]
		if s.get("accepted")!=true or not s.get("paid") is bool or not s.get("completed") is Array: return false
		var seen=[]
		for step in s.completed:
			if not (step is int or step is float) or not is_finite(float(step)) or step!=floor(step) or step<0 or step>=JOBS[key].steps or step in seen: return false
			seen.append(step)
		if s.paid and s.completed.size()!=JOBS[key].steps: return false
		if key=="laundry":
			for i in s.completed.size():
				if int(s.completed[i])!=i: return false
			if s.completed.size()>=2 and (not (s.get("ready_at") is float or s.get("ready_at") is int) or not is_finite(float(s.ready_at)) or float(s.ready_at)<0): return false
	return true
