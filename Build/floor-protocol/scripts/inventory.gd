extends RefCounted

# One authoritative store. Shared quest entries resolve existing round state,
# so a case never exists simultaneously in a backpack and on the floor.
const ORDER=["flashlight","phone","terminal","badge","tool","detector","battery","aid","lure","fuse","tapes","case","powerbank"]
const NAMES={"phone":"手机","powerbank":"充电宝","flashlight":"手电筒","terminal":"监控终端","badge":"工作证","tool":"职业工具","detector":"EMF 感应仪","battery":"备用电池","aid":"急救包","lure":"诱饵录音机","fuse":"保险丝","tapes":"原始录音","case":"出楼档案"}
const DESCRIPTIONS={
	"phone":"Tab 使用手机；选择其他物品时自动收起。",
	"powerbank":"拿到手中后按 E 连接手机，可充满两次。",
	"flashlight":"耐用手电。F 开关；黄灯期间务必关闭。",
	"terminal":"Tab 查看监控与雷达。移动终端消耗电量，安保室可充电。",
	"badge":"Q 按住出示工作证。不要把身份交给声音相同的人。",
	"tool":"使用本班职业配给。安保可驱散视线内异常，其余员工补充终端电量。",
	"detector":"Z 扫描附近实体，消耗 5% 终端电量，冷却 6 秒。安保室领取。",
	"battery":"更换终端电池，恢复 45% 电量。电量高于 85% 时不会消耗。",
	"aid":"H 使用急救包，降低 40 点身份暴露。暴露低于 10 时不会消耗。",
	"lure":"X 放置录音机，3 秒后播放并吸引异常。静默时段使用会违反规则。",
	"fuse":"个人实物。先从背包拿出，对准配电面板按 E 安装；也可递给队友。",
	"tapes":"个人持有的原始录音。拿出并对准队友按 E 传递；使用可重听。",
	"case":"唯一任务档案。持有者无法快跑，拿出并对准队友按 E 递交；G 放在脚下；被捕会掉落。"
}
const USE_ACTIONS={"battery":"use_supply","aid":"use_supply","lure":"use_supply","detector":"scan","tool":"tool","case":"drop_case"}
const ACTION_LENGTHS={"bag":.65,"equip":.46,"battery":.95,"aid":1.25,"lure":.75,"scan":.55,"tool":.7,"interact":.6}
var counts={"flashlight":1,"terminal":1,"badge":1,"tool":1,"detector":0,"battery":0,"aid":0,"lure":0}
var tape_ids=[]
var equipped="flashlight"
var action=""
var action_started=-10.0
var action_until=0.0
var serial=0
var bag_open=false

func amount(key: String,p) -> int:
	var chapter=p.game.campaign
	if key=="phone": return 1 if is_instance_valid(chapter) and chapter.enabled and not chapter.phone_power.dropped(p.peer_id) else 0
	if key=="powerbank":
		var c=p.game.campaign
		if not is_instance_valid(c) or not c.enabled or not is_instance_valid(c.phone_power): return 0
		var power=c.phone_power.state(p.peer_id)
		if c.active and c.public.has("physical_items"):
			var token=str(c.public.physical_items.members.get(str(p.peer_id),"")); var items=c.public.physical_items.bags.get(token,{})
			return int(items.get("powerbank",0))+(1 if power.get("bank_uses",0)>0 or power.get("source","")=="bank" else 0)
		return int(c.public.get("supplies",{}).get("powerbank",0))+(1 if power.get("bank_uses",0)>0 or power.get("source","")=="bank" else 0)
	if is_instance_valid(chapter) and chapter.active:
		return preload("res://scripts/campaign/item_catalog.gd").amount(chapter.public,p.peer_id,key)
	var s=p.game.state
	match key:
		"fuse": return int(counts.get("fuse",0))
		"tapes": return tape_ids.size()
		"case": return 1 if s.get("case_carrier",0)==p.peer_id else 0
	return int(counts.get(key,0))

func available(key: String,p) -> bool:
	if key=="phone" and is_instance_valid(p.game.campaign) and p.game.campaign.enabled and p.game.campaign.phone_power.docked(p.peer_id): return false
	return amount(key,p)>0 and (key in ORDER or (is_instance_valid(p.game.campaign) and p.game.campaign.active))

func begin(p,value: String):
	action=value; action_started=p.game.state.get("elapsed",0)
	action_until=action_started+ACTION_LENGTHS.get(value,.6); serial+=1

func progress(p) -> float:
	return clampf((p.game.state.get("elapsed",0)-action_started)/maxf(.01,action_until-action_started),0,1)

func busy(p) -> bool:
	return p.game.state.get("elapsed",0)<action_until

func snapshot() -> Dictionary:
	return {"tape_ids":tape_ids.duplicate(),"counts":counts.duplicate(),"equipped":equipped,"action":action,"start":action_started,"until":action_until,"serial":serial,"bag":bag_open}

func apply(data: Dictionary):
	tape_ids=data.get("tape_ids",[]).duplicate(); counts=data.counts.duplicate(); equipped=data.equipped; action=data.action
	action_started=data.start; action_until=data.until; serial=data.serial; bag_open=data.bag

## Restore durable inventory at a save/reconnect boundary. Live network snapshots
## use apply() so an action already running in that session keeps its timing.
func restore(data: Dictionary,clock: float):
	apply(data)
	action=""; action_started=clock; action_until=clock; bag_open=false

func handle(p,request: String,key: String) -> bool:
	if request not in ["inventory_equip","inventory_bag","inventory_give"]: return false
	if p.hidden: return true
	if request=="inventory_give":
		preload("res://scripts/campaign/physical_items.gd").facility_give(p,key); return true
	if request=="inventory_bag":
		bag_open=key=="open"
		if bag_open and not busy(p): begin(p,"bag")
		return true
	if busy(p) and action!="bag" and not (request=="inventory_equip" and action=="equip"): return true
	if request=="inventory_equip" and key=="none":
		p.monitor=false; p.stationary_monitor=false; bag_open=false
		if is_instance_valid(p.game.campaign) and p.game.campaign.enabled: p.game.campaign.social.perform(p.peer_id,"pose","")
		if equipped!="none":
			equipped="none"; begin(p,"equip")
		return true
	if not available(key,p): return true
	if request=="inventory_equip":
		p.monitor=false; p.stationary_monitor=false; bag_open=false
		if key!="phone" and is_instance_valid(p.game.campaign) and p.game.campaign.enabled: p.game.campaign.social.perform(p.peer_id,"pose","")
		if equipped==key: return true
		equipped=key; begin(p,"equip")
		return true
	if key not in ["battery","aid","lure"]: return true
	var ally=null; var distance=2.5
	for other in p.game.players.values():
		if other==p or other.captured or other.hidden or other.death_until>p.game.state.elapsed or other.supplies.get(key,0)>=3: continue
		var d=p.position.distance_to(other.position)
		if d<distance and p.game.clear_line(p.position+Vector3.UP,other.position+Vector3.UP): ally=other; distance=d
	if ally==null:
		p.game.notify_player(p.peer_id,"靠近 2.5 米内的同事，且对方同类物资未满。",3); return true
	counts[key]-=1; ally.inventory.counts[key]+=1; begin(p,"interact")
	p.game.notify_player(p.peer_id,"已交给 "+ally.name_tag+"："+NAMES[key],3)
	p.game.notify_player(ally.peer_id,p.name_tag+" 交给你："+NAMES[key],3)
	return true
