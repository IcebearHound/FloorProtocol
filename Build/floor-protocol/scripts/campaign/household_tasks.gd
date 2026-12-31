extends RefCounted
## Durable shared errands. The director validates the physical station.
const CIRCUITS=["A 回路","B 回路","C 回路"]
const STATIONS={"home_diagram":"diagram_home","home_isolate":"power_home","home_replace":"power_home","home_reset":"power_home","home_load":"power_home","home_water":"shop","home_unload":"pantry","home_donate":"pantry","home_pickup":"errand_cargo"}

static func ready(s):
	if not s.data.has("home_tasks"): s.data.home_tasks={"intro_required":false,"power_route":"balanced"}
	if not s.data.has("cargo"): s.data.cargo={}

static func carrying(view: Dictionary,id: int) -> bool:
	if view.has("five_day"):
		var cargo=view.five_day.get("world",{}).get("cargo",{})
		return id>0 and not cargo.get("stored",false) and int(cargo.get("holder",0))==id
	return int(view.get("cargo",{}).get("holder",0))==id and id>0

static func needs_flashlight(view: Dictionary) -> bool:
	return view.get("stage","")=="home" and int(view.get("day",1))==1 and int(view.get("supplies",{}).get("flashlight",0))==0

static func evening(view: Dictionary) -> bool:
	if preload("res://scripts/campaign/five_day_rules.gd").active(view):
		var minute=preload("res://scripts/campaign/five_day_rules.gd").minute(view)
		return minute>=1080 or minute<360
	return view.get("stage","")=="home" and int(view.get("day",1))==1 and view.get("home_tasks",{}).get("evening_blackout",false)

static func act(s,action: String,value: String,who: Dictionary) -> String:
	ready(s)
	var d=s.data; var t=d.home_tasks; var id=int(who.get("id",1))
	if d.stage!="home": return "这项社区事务已经结束。"
	if action=="home_drop":
		if not carrying(d,id): return "你没有搬运货物。"
		d.cargo.holder=0; d.cargo.token=""; d.cargo.position=who.get("position",d.cargo.position)
		return "货物已稳妥放在脚边；对准按 E 可接手。"
	if action=="home_pickup":
		if d.cargo.is_empty() or int(d.cargo.get("holder",0))!=0: return "货物已经被队友拿走。"
		d.cargo.holder=id; d.cargo.token=who.get("token",""); return "接稳了。按 G 放下，队友可以接手。"
	if action=="home_diagram":
		t.diagram=true
		s.fact("home_circuit","设备房 / 公共配电图","楼道照明维修隔离开关："+CIRCUITS[int(d.seed)%3]+"。步骤：隔离该回路 → 更换熔断片 → 重新合闸试灯。其他回路暂时保持原状。")
		return "配电图已记录。维修时可以打开 R 复查，也可请队友在图前报读。"
	if action=="home_isolate":
		if d.day<2 or t.get("lamp_fixed",false): return "当前无需维修楼道灯。"
		if not t.get("diagram",false): return "先查阅设备房配电箱旁的接线图，确认本栋的回路。"
		if not value.is_valid_int() or int(value)<0 or int(value)>2: return "请选择有标注的回路。"
		if int(value)!=int(d.seed)%3: return "测试灯没有熄灭：此开关未隔离楼道照明。已恢复原位，可回看配电图。"
		t.isolated=true; return "楼道测试灯熄灭，维修回路已隔离。现在可以更换熔断片。"
	if action=="home_replace":
		if t.get("lamp_fixed",false) or t.get("replaced",false): return "熔断片已经更换，合闸前再检查一下回路。"
		if not t.get("isolated",false): return "先按配电图隔离正确回路。"
		if not s.spend("parts"): return "需要一份维修材料。厨房初始物资或便利店均可提供。"
		t.replaced=true; return "熔断片已换好。最后合闸试灯，确认实际照明恢复。"
	if action=="home_reset":
		if t.get("lamp_fixed",false): return "照明修复已完成。停电后仍需要分配备用电力。"
		if not t.get("isolated",false) or not t.get("replaced",false): return "必须先隔离并更换熔断片。"
		t.lamp_fixed=true; t.isolated=false; d.supplies.parts=mini(12,d.supplies.parts+2)
		s.task_completed.emit("修好楼道照明",id)
		s.fact("lamp_repair","楼道配电箱 / 现场试灯","按入户配电图隔离、更换并合闸；楼道照明恢复。周师傅留下两份剩余材料。")
		return "楼道灯亮了。周师傅留下两份余料，后续可用于加固。停电后照明仍会消耗备用电力。"
	if action=="home_water":
		if d.day<3 or d.day>5: return "整箱饮水只在第 3–5 天配送，普通采购可另行选择。"
		if t.get("water_done",false): return "这户的整箱配额已经领取。"
		if not d.cargo.is_empty(): return "先送达或接回搬运中的货物。"
		if d.funds<3: return "整箱饮水需 ¥3；也可保留资金、使用家中储备。"
		d.funds-=3; set_cargo(d,"water",who)
		s.fact("water_dispatch","便利店 / 配送签收联","本户领到最后配送批次的三份饮水，外包装已经更换。许店长说明：原品牌断供，本批改用另一种包装。")
		return "已领取三份装饮水箱。搬回厨房工作台才会进入共用库存。"
	if action=="home_unload":
		if d.cargo.get("item","")!="water" or not carrying(d,id): return "请让饮水箱的搬运者到厨房工作台入库。"
		if d.supplies.water>9: return "库存空间不足三份；可先把饮水转入应急箱，或帮助邻居。箱子仍在你手里。"
		d.cargo={}; t.water_done=true; d.supplies.water+=3
		s.task_completed.emit("饮水箱已入库",id)
		return "三份饮水已放进厨房储物架，整箱配额完成。"
	if action=="home_donate":
		if d.cargo.get("item","")!="water" or not carrying(d,id): return "请让饮水箱的搬运者到厨房工作台办理转交。"
		d.cargo={}; t.water_done=true; d.funds+=1
		s.task_completed.emit("转交社区饮水储备",id)
		s.fact("water_donation","厨房储物台 / 社区签收","你把未拆封饮水箱转入邻里共用储备，回收 ¥1 运费。此份配额已经使用。")
		return "饮水箱转入社区储备，¥1 运费退回。本户配额已使用。"
	if action=="home_load":
		if value not in ["cameras","hallway","balanced"]: return "请选择标明的供电方案。"
		t.power_route=value
		return {"cameras":"备用电力优先留给监控；楼道灯熄灭，手电仍能使用。","hallway":"备用电力供应楼道照明；摄像头停止接收，旧画面仍可回看。","balanced":"同时供应楼道灯与监控，续航会缩短。"}[value]
	return "这项事务暂时无法执行。"

static func set_cargo(d: Dictionary,item: String,who: Dictionary):
	d.cargo={"item":item,"holder":int(who.get("id",1)),"token":who.get("token",""),"position":who.get("position",[11,0,6])}

static func power_rate(view: Dictionary) -> float:
	var route=view.get("home_tasks",{}).get("power_route","balanced")
	return .15+(.15*view.cameras.size() if route!="hallway" else 0)+(.22 if route!="cameras" else 0)

static func cameras_online(view: Dictionary) -> bool:
	var preparation=view.get("five_day",{}).get("world",{}).get("preparation",{})
	if preparation.get("care_camera_paused",false): return false
	if preparation.get("backup_connected",false) and float(preparation.get("backup_seconds",0))>0: return true
	if view.stage=="home" and view.day<4: return true
	return view.power>0 and view.get("home_tasks",{}).get("power_route","balanced")!="hallway"

static func camera_online(view: Dictionary,key: String) -> bool:
	return cameras_online(view) and view.get("cameras",{}).get(key,{}).get("online",true)
