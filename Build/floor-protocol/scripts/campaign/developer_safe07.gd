extends RefCounted
## Ordered, playable starts after E-02. The mission key describes the next
## action, never a persistent debug cursor: real play can change it at any time.
const Intake=preload("res://scripts/campaign/safe07_intake.gd")
const Pair=preload("res://scripts/campaign/double_entry.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const GROUPS={
	71:"SAFE-07 · 交接区",72:"SAFE-07 · 次日调查",
	73:"地下设施 · 档案路线",74:"地下设施 · 维护路线",75:"末班车 · 站台"
}
const CARE={"intake":"签收保管清单","medical":"入区体检","take":"领取晚餐","eat":"到餐桌用餐","sleep":"寝室就寝"}
const MORNING={"breakfast":"核对早餐名单","morning_log":"查医务门禁","alarm":"向值守台报告","transfer_lift":"乘七号梯下楼"}
const DESK={
	"facility":"寻找两支保险丝","power":"安装保险丝并校准主配电","reception":"核对两位交档人",
	"facility_office":"核实到场时间","facility_dense":"查西干管标高","order_console_5":"拼合 06 号底片",
	"archive":"取走出楼档案","exit":"护送档案到电梯"
}
const PUMP={
	"campaign_manifest":"核对原始转运名单","facility_inlet":"关闭进水阀","facility_outlet":"泄压",
	"relay_pump":"重启泵房旁路","campaign_service":"集合呼叫维护接应"
}
const TRAIN={"metro_register":"登记活体签章","inspect":"检查列车三处标记","escort":"核对脉搏并交付副票","metro_depart":"登车确认发车"}
const SECTIONS={71:CARE,72:MORNING,73:DESK,74:PUMP,75:TRAIN}

static func group(key: String) -> int:
	for id in SECTIONS:
		if SECTIONS[id].has(key): return id
	return 0

static func current(c,view: Dictionary) -> String:
	match view.stage:
		"intake":
			var party=view.get("safe07",{}).get("live",{}).values()
			for field in ["register","medical","meal_taken","meal"]:
				if party.is_empty() or party.any(func(row): return not row[field]):
					return {"register":"intake","medical":"medical","meal_taken":"take","meal":"eat"}[field]
			return "sleep"
		"safe_night": return "sleep"
		"morning":
			if view.has("safe07_dispatch"): return "transfer_lift"
			if not view.evidence.has("morning_list"): return "breakfast"
			return "alarm" if view.evidence.has("morning_log") else "morning_log"
		"facility": return floor_task(c.game)
	return ""

static func floor_task(g) -> String:
	var s=g.state
	if g.subway.active():
		var m=s.metro
		for id in g.players:
			if not g.subway.Pulse.signed_in(m,g.players[id]): return "metro_register"
		if m.inspected.size()<3 or g.subway.Pass.mismatch(m): return "inspect"
		return "escort" if m.escort<0 else "metro_depart"
	if not s.power_done:
		return "power" if s.fuses_installed or s.team_fuses+int(s.get("fuses_inserted",0))>=2 else "facility"
	if g.guidance.prefer_maintenance or g.guidance.selected in PUMP:
		return g.guidance.maintenance_target(s)
	if not s.reception_done: return "reception"
	if not File.witness(s,File.SECOND): return "facility_office"
	if not File.witness(s,File.THIRD): return "facility_dense"
	if not s.orders[Pair.LOCK].done: return Pair.STATION
	return "exit" if s.archive_done else "archive"

static func following(c,key: String) -> String:
	if key=="breakfast" and c.public.evidence.has("morning_log"): return "alarm"
	if key=="power" and c.game.guidance.prefer_maintenance: return "campaign_manifest"
	if key in ["exit","campaign_service"]: return "metro_register"
	if key=="metro_depart": return "" # The player chooses to depart. Never award an ending.
	var id=group(key)
	var keys=SECTIONS[id].keys()
	var index=keys.find(key)+1
	return keys[index] if index<keys.size() else SECTIONS[id+1].keys()[0]

static func clear_later(data: Dictionary):
	for key in ["safe07","safe07_dispatch","sleep_scene","facility_snapshot","facility_runtime","facility_peers","facility_players","facility_closeout"]:
		data.erase(key)
	for key in ["register","medical","meal"]: data.flags.erase(key)
	for door in Intake.DOORS:
		data.flags.erase(door+"_open")
		data.flags.erase(door+"_angle")
	for key in data.evidence.keys():
		if key in ["receipt","medic","meal","line_verified","line_receipt"] or key.begins_with("morning_"):
			data.evidence.erase(key)
	if data.has("dialogue_log"):
		data.dialogue_log=data.dialogue_log.filter(func(row): return row.get("station")!="safe_wake")
	data.route=""; data.outcome=""

static func prepare(c,data: Dictionary,key: String) -> Dictionary:
	# Keep the original breakfast choice when advancing past the counter.
	var withdrawn=data.evidence.has("morning_stub")
	clear_later(data)
	var sim=c.State.new()
	sim.data=data
	sim.connected_members=c.member_tokens
	if data.stage!="intake": sim.transition("intake")
	var order=CARE.keys()+MORNING.keys()
	var done=order.slice(0,order.find(key)) if key in order else order
	# Rebuild the shared receipts on the isolated model first. Once personal
	# wristbands exist the physical counters must never accept group stamps.
	for step in done:
		match step:
			"intake":
				preload("res://scripts/campaign/night_line.gd").register(sim)
				sim._act("intake","register")
			"medical": sim._act("intake","medical")
			"eat": sim._act("intake","meal")
			"sleep":
				sim._act("sleep")
				sim._act("wake")
			"breakfast": sim._act("morning","withdraw" if withdrawn else "list")
			"morning_log": sim._act("morning","log")
			"alarm": sim._act("morning","alarm")
			"transfer_lift": sim.transition("facility")
	var profiles={}
	for token in c.member_tokens.values():
		profiles[token]={"register":"intake" in done,"medical":"medical" in done,"meal_taken":"take" in done,"meal":"eat" in done,"bed":-1,"injury":{}}
	data.safe07={"version":Intake.VERSION,"profiles":profiles,"live":{},"activities":{},
		"legacy":{"register":false,"medical":false,"meal":false}}
	if key in MORNING and current(c,data)!=key: return {}
	data.revision=int(data.get("revision",0))+1
	return data

# Start from start_round's real randomized world. Project prerequisites
# only: no task_complete, currency, achievements or victory callbacks.
static func prepare_floor(c,key: String,maintenance: bool):
	var g=c.game
	var s=g.state
	var pump=key in PUMP or (maintenance and (key in TRAIN or key in ["facility","power"]))
	var path=["facility","power"]+PUMP.keys() if pump else DESK.keys()
	var done=path if key in TRAIN else path.slice(0,path.find(key))
	for step in done:
		match step:
			"facility":
				for box in s.containers.values(): box.items.erase("fuse")
				s.team_fuses=2
				g.local_player.inventory.counts.fuse=2
			"power":
				s.team_fuses=0
				g.local_player.inventory.counts.fuse=0
				s.fuses_inserted=2; s.fuses_installed=true; s.repair_step=3; s.power_done=true
			"reception":
				s.visitor_index=s.visitor_required; s.reception_done=true
				Pair.advance(s,true,true)
			"facility_office","facility_dense","facility_inlet","facility_outlet":
				s.facility_done[step]=true
				if step=="facility_office": s.section_file.voice=step
				if step in File.THIRD: s.section_file.depth=step
				if File.signed(s): s.section_file.matched=s.elapsed
			"order_console_5":
				var job=s.orders[Pair.LOCK]
				job.values=job.code.duplicate(); job.done=true; s.orders_done=1
			"archive":
				s.archive_done=true; s.case_carrier=1; s.case_last_owner=1; s.case_pos=g.local_player.position
			"campaign_manifest": s.campaign_manifest=true
			"relay_pump": s.wing_relays.relay_pump=true
	g.guidance.prefer_maintenance=pump
	if key in TRAIN:
		s.campaign_route="maintenance" if pump else "elevator"
		c.model.data.route=s.campaign_route
		if not pump: s.case_delivered=true; s.case_carrier=0
		platform(g,key)
	g.guidance.refresh()

static func platform(g,key: String):
	var train=g.subway
	train.begin()
	if key=="metro_register": return
	var m=g.state.metro
	for id in g.players: m.verified["p"+str(id)]=true
	if key=="inspect": return
	m.facts={"destination":"南出口","red_lights":false,"window_shadow":false}
	for field in train.FACTS: m.inspected[field]=true
	if key=="escort": return
	for actor in m.actors:
		actor.sample=train.Pulse.sample(m,train.truth[actor.id],actor.id,g.state.wristbands)
		if not train.truth[actor.id]: m.escort=actor.id
	m.issued=1
