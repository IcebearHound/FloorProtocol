extends RefCounted
## Host-owned personal needs; identity profiles remain private to the save.
const Food=preload("res://scripts/campaign/food_catalog.gd")
const FOODS=Food.DEFINITIONS
const STAGES=["home"]
const DAY_SECONDS=1200.0
const HUNGER_PER_DAY=40.0
const WATER_PER_DAY=60.0
const CAPACITY=8
const LOW_THRESHOLD=10.0
const REVIVE_MINIMUM=30.0
const DEPLETION_DAMAGE_PER_SECOND=2.0
const RECOVERY_THRESHOLD=50.0
const RECOVERY_HP_PER_SECOND=0.5
static func initial() -> Dictionary: return {"hunger":100.0,"hydration":100.0}
static func bind(data: Dictionary,id: int,token: String):
	if not data.has("nutrition_profiles"): data.nutrition_profiles={}
	if not data.has("nutrition"): data.nutrition={}
	if not data.nutrition_profiles.has(token): data.nutrition_profiles[token]=initial()
	data.nutrition[str(id)]=data.nutrition_profiles[token]
static func state(data: Dictionary,id: int) -> Dictionary: return data.get("nutrition",{}).get(str(id),initial())
static func revive(needs: Dictionary):
	if needs.is_empty(): return
	needs.hunger=maxf(needs.hunger,REVIVE_MINIMUM)
	needs.hydration=maxf(needs.hydration,REVIVE_MINIMUM)
static func tick(data: Dictionary,delta: float,players: Dictionary,protected_ids: Array=[]):
	if data.stage not in STAGES: return
	for id in players:
		if id in protected_ids: continue
		if not data.get("nutrition",{}).has(str(id)): continue
		var n=data.nutrition[str(id)]
		n.hunger=maxf(0,float(n.hunger)-delta*HUNGER_PER_DAY/DAY_SECONDS)
		n.hydration=maxf(0,float(n.hydration)-delta*WATER_PER_DAY/DAY_SECONDS)
		# Count down only the owner's active play, just like hunger and thirst.
		if n.has("energy_left"):
			n.energy_left-=delta
			if n.energy_left<=0.: n.erase("energy_left")
static func energy_seconds(data: Dictionary,id: int) -> int:
	return ceili(data.get("nutrition",{}).get(str(id),{}).get("energy_left",0.)) if data.get("stage") in STAGES else 0
static func recovery_factor(data: Dictionary,id: int) -> float:
	var factor=stamina_factor(data,id)
	return factor*(1.+Food.RECOVERY_BONUS*.01) if energy_seconds(data,id)>0 else factor
static func stamina_factor(data: Dictionary,id: int) -> float:
	var n=state(data,id); var lowest=minf(n.hunger,n.hydration)
	return clampf(lowest/LOW_THRESHOLD,0.0,1.0)
static func deprivation(data: Dictionary,id: int) -> float:
	return 1.0-stamina_factor(data,id)
static func health_rate(data: Dictionary,id: int) -> float:
	# The HUD defaults to full bars before binding. Only real needs can heal.
	var n=data.get("nutrition",{}).get(str(id))
	if n==null: return 0.0
	var lowest=minf(n.hunger,n.hydration)
	if lowest<=0.0: return -DEPLETION_DAMAGE_PER_SECOND
	if data.stage in STAGES and lowest>=RECOVERY_THRESHOLD: return RECOVERY_HP_PER_SECOND
	return 0.0
static func restore_consumed(data: Dictionary,id: int,item: String):
	# Other host mechanics may consume a stored ration before delivering it
	# to a patient. Apply its ordinary benefit through this data owner once.
	if not FOODS.has(item) or not data.get("nutrition",{}).has(str(id)): return
	var n=data.nutrition[str(id)]
	for field in ["hunger","hydration"]: n[field]=minf(100,float(n[field])+FOODS[item][field])
	# A bar can still feed a hungry player during a boost, but cannot
	# reset, shorten or stack the drink's recovery clock.
	if FOODS[item].has("boost") and n.get("energy_left",0.)<=0.: n.energy_left=float(FOODS[item].boost)
static func useful(needs: Dictionary,item: String) -> bool:
	if needs.is_empty() or not FOODS.has(item): return false
	if item=="energy_drink": return needs.get("energy_left",0.)<=0.
	for field in ["hunger","hydration"]:
		if FOODS[item][field]>0 and needs[field]<100: return true
	return false

static func consume(model,id: int,item: String) -> String:
	if not FOODS.has(item) or model.data.stage not in STAGES: return "当前阶段无法使用这份补给。"
	if not model.data.get("nutrition",{}).has(str(id)): return "个人状态尚未就绪。"
	var n=model.data.nutrition[str(id)]
	if not useful(n,item):
		if item=="energy_drink": return "体力恢复加速中，%d 秒后可再喝。"%ceili(n.energy_left)
		return "状态充足，保留这份补给。"
	if not model.spend(item): return "背包里没有这份补给。"
	restore_consumed(model.data,id,item)
	return "已使用%s，饱食度 %s · 水分 %s。"%[FOODS[item].name,roundi(n.hunger),roundi(n.hydration)]
static func drawn(data: Dictionary,id: int,key: String) -> bool:
	var row=data.get("water_sources",{}).get(key,{})
	return int(row.get("day",0))==int(data.day) and key in state(data,id).get("drawn_sources",[])
static func source(data: Dictionary,key: String) -> Dictionary:
	var row=data.get("water_sources",{}).get(key,{})
	if int(row.get("day",0))!=int(data.day): return {"remaining":CAPACITY,"day":int(data.day)}
	return row
static func draw(model,id: int,key: String,mode: String) -> String:
	if mode not in ["drink","fill"] or model.data.stage not in STAGES: return "现在无法取水。"
	if not model.data.get("nutrition",{}).has(str(id)): return "个人状态尚未就绪。"
	if drawn(model.data,id,key): return "今天已在这里取过水，明天再来吧。"
	if mode=="drink" and state(model.data,id).hydration>=100: return "饮水充足，无需再饮用。"
	var water=source(model.data,key).duplicate()
	if water.remaining<=0: return "这桶水已用完，明天换桶。"
	# Retire yesterday's claims before stamping the new jug. Include offline
	# residents so the first draw cannot lock them out when they reconnect.
	if int(model.data.get("water_sources",{}).get(key,{}).get("day",0))!=int(water.day):
		for resident in model.data.get("nutrition_profiles",{}).values():
			if resident.has("drawn_sources"): resident.drawn_sources.erase(key)
	var profile=model.data.nutrition[str(id)]
	if not profile.has("drawn_sources"): profile.drawn_sources=[]
	profile.drawn_sources.append(key)
	water.remaining-=1
	if not model.data.has("water_sources"): model.data.water_sources={}
	model.data.water_sources[key]=water
	if mode=="fill": model.data.supplies.water=int(model.data.supplies.get("water",0))+1
	else: restore_consumed(model.data,id,"water")
	return ("已装好一瓶饮水。" if mode=="fill" else "已补充饮水。")+"桶内剩余 %s 份。"%water.remaining
# The cutting board belongs to the household, not a bag or a member
# profile. Each physical fruit can leave the board exactly once.
static func fruit_reading(data: Dictionary,id: int) -> Dictionary:
	var n=state(data,id)
	return {"饱食":n.hunger,"水分":n.hydration}

static func take_fruit(data: Dictionary,id: int,i: int) -> Dictionary:
	if data.stage not in STAGES or i<0 or i>=3 or not data.get("nutrition",{}).has(str(id)): return {}
	var eaten=int(data.flags.get("apples_taken",0))
	if eaten&(1<<i): return {}
	var n=state(data,id)
	if n.hunger>97. and n.hydration>97.: return {}
	var before=fruit_reading(data,id)
	data.flags.apples_taken=eaten|(1<<i)
	n.hunger=minf(100.,n.hunger+9.)
	n.hydration=minf(100.,n.hydration+5.)
	return before

static func valid(data: Dictionary) -> bool:
	var flags=data.get("flags",{})
	if not flags is Dictionary: return false
	var fruit=flags.get("apples_taken",0)
	if not (fruit is int or fruit is float) or not is_finite(fruit) or fruit!=floor(fruit) or fruit<0 or fruit>7: return false
	for key in ["nutrition","nutrition_profiles"]:
		if not data.get(key,{}) is Dictionary: return false
		for entry in data.get(key,{}).values():
			if not entry is Dictionary: return false
			var left=entry.get("energy_left",0.)
			if not (left is int or left is float) or not is_finite(left) or left<0 or left>FOODS.energy_drink.boost: return false
			var used=entry.get("drawn_sources",[])
			if not used is Array or used.size()>1024: return false
			var seen={}
			for source_key in used:
				if not source_key is String or not source_key.begins_with("water_") or seen.has(source_key): return false
				seen[source_key]=true
			for field in ["hunger","hydration"]:
				var value=entry.get(field)
				if not (value is int or value is float) or not is_finite(float(value)) or value<0 or value>100: return false
	if not data.get("water_sources",{}) is Dictionary: return false
	for key in data.get("water_sources",{}):
		if not key is String or not key.begins_with("water_"): return false
		var entry=data.water_sources[key]
		if not entry is Dictionary: return false
		for field in ["remaining","day"]:
			var value=entry.get(field)
			if not (value is int or value is float) or not is_finite(float(value)) or value!=floor(value): return false
		if entry.remaining<0 or entry.remaining>CAPACITY or entry.day<1 or entry.day>8: return false
	return true
