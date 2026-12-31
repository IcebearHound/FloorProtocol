extends RefCounted
## One household, one brass service key. R at a real fixture changes where
## the key is seated. Host receipts are conditional on the displayed turn;
## two simultaneous operators cannot both select, or both pay an old quote.
const ACTION="five_priority"
const SITES={"garden_door_left":"rear","pantry":"lens","five_lower_stock":"store","five_fixed_alarm":"siren"}
const NAME={"rear":"后门","lens":"监控","store":"储备箱","siren":"警报器"}
const SEAL_LOCATIONS={"rear":"后门","lens":"厨房的备用电源","store":"一楼卫生间的储备箱","siren":"楼下的警报器"}
const EXTRA_SECONDS=6.
const RECORD_COST=90.
const RATIONS=2
const SHUTTER_COST=4.
const ALARM_LOAD=1.35
const MIN_ROBOT=60.
const STAMP="parcel_desk"

# Project the same issued key in every pack, including after a reconnect.
# It is not a personal supply that can be dropped, traded or granted twice.
static func issued(f: Dictionary) -> bool:
	return f.get("event","") in ["D4-02","D4-03","D4-04"] and f.get("world",{}).get("preparation",{}).get("stock_received",false)

static func seal_title(f: Dictionary) -> String:
	var seat=str(f.get("world",{}).get("preparation",{}).get("priority",""))
	return "共用铜签 · 已加强"+NAME[seat] if seat in NAME else "共用铜签 · 未使用"

static func seal_notes(f: Dictionary) -> String:
	var s=f.get("world",{}).get("preparation",{})
	var seat=str(s.get("priority",""))
	var fitted="已装在"+SEAL_LOCATIONS[seat]+"上。" if seat in SEAL_LOCATIONS else ""
	if f.get("event","")!="D4-02" or s.get("priority_settled",false) or not s.get("sleep",{}).is_empty():
		return (fitted if not fitted.is_empty() else "今晚没有使用铜签。")+"现在不能再改了。"
	if not fitted.is_empty():
		return fitted+"\n睡前对准原处按 R 取消，或对准别处按 R 改选。一次只能加强一处。"
	return "不用拿在手里。睡前对准一处按 R 加强，今晚只能选一处。\n后门：先关门，扣好锁片。\n监控：对准接好的厨房备用电源。\n储备箱：在一楼卫生间。\n警报器：先到楼下试响。"

static func valid(prep: Dictionary) -> bool:
	if prep.get("priority","") not in ["","rear","lens","store","siren"]: return false
	var n=prep.get("priority_rev",0)
	if not (n is int or n is float) or not is_finite(float(n)) or n<0 or n!=floor(n): return false
	if prep.has("priority_settled") and (not prep.priority_settled is bool or not prep.priority_settled): return false
	return true

static func bedtime(f: Dictionary) -> String:
	var seat=str(f.get("world",{}).get("preparation",{}).get("priority",""))
	return "回卧室睡觉 · 已加强"+NAME[seat] if seat in NAME else "回卧室休息 · 加强防护可选"

# Only the confirmed choice gets an explanation, never the R prompt.
static func notice(choice: String,previous: String) -> String:
	if choice==previous: return "已取消对"+NAME[choice]+"的加强。睡前还可以重新选择。"
	var prefix="已加强" if previous.is_empty() else "已改为加强"
	var effect=""
	match choice:
		"rear": effect="入侵者打不开后门，会绕到车库。"
		"lens": effect="入侵时提前 %d 秒预警，额外消耗 %d 秒的备用电量。"%[EXTRA_SECONDS,RECORD_COST]
		"store": effect="面包和水各多 %d 份，车库卷帘门抵挡入侵的时间最多缩短 %d 秒。"%[RATIONS,SHUTTER_COST]
		"siren": effect="能更快把人引下楼，但耗电增加 %d%%，还会惊动北巷的人。"%roundi((ALARM_LOAD-1.)*100.)
	return prefix+NAME[choice]+"："+effect

static func seated(f: Dictionary,station: String) -> bool:
	var s=f.get("world",{}).get("preparation",{})
	if f.get("event","")!="D4-02" or f.get("failed",false) or not f.get("done",{}).has("pickup"): return false
	if not s.get("sleep",{}).is_empty() or not s.get("stock_received",false) or s.get("priority_settled",false): return false
	match station:
		"garden_door_left": return s.get("boarding",{}).get("latch",false)
		"pantry": return s.get("backup_connected",false)
		"five_fixed_alarm": return s.get("alarm_tested",false)
		"five_lower_stock": return true
	return false

static func desk_turn(f: Dictionary,ticket: Dictionary) -> String:
	return "desk:%d:%d:%d:%d:%d"%[int(f.get("counter_sale",{}).get("serial",0)),int(ticket.goods.get("bread",0)),int(ticket.goods.get("water",0)),ticket.paid,ticket.credit]

static func key_turn(s: Dictionary) -> String:
	return "key:%s:%d"%[s.get("priority",""),int(s.get("priority_rev",0))]

static func turn_key(f: Dictionary,station: String,turn: String) -> bool:
	if not seated(f,station): return false
	var s=f.world.preparation
	if turn!=key_turn(s): return false
	var choice=SITES[station]
	s["priority"]="" if s.get("priority","")==choice else choice
	s["priority_rev"]=int(s.get("priority_rev",0))+1
	return true

static func offer(w,view: Dictionary,station: String,host: bool=false) -> Dictionary:
	var f=view.get("five_day",{})
	if f.get("event","")!="D4-02" or f.get("failed",false): return {}
	var s=f.get("world",{}).get("preparation",{})
	if station==STAMP:
		if not f.done.has("order") or f.done.has("cache") or not s.get("sleep",{}).is_empty(): return {}
		var balance=int(view.funds) if host else int(w.c.social.money())
		var ticket=w.Rules.Run.quote(view,"desk",w.c.game.players.size(),balance)
		if ticket.goods.is_empty(): return {}
		return {"hint":"[ R ] 代购 "+ticket.items+"  "+ticket.price,"turn":desk_turn(f,ticket)}
	if not seated(f,station): return {}
	var seat=SITES[station]
	var old=str(s.get("priority",""))
	var label="取消加强" if old==seat else "加强"+NAME[seat]
	return {"hint":"[ R ] "+label,"turn":key_turn(s)}

static func press(w,station: String) -> bool:
	var action=offer(w,w.c.public,station)
	if action.is_empty(): return false
	w.c.request(ACTION,action.turn,station)
	return true

static func request(w,id: int,value: String,station: String):
	var c=w.c
	if not c.game.authority or c.failure or c.paused or not c.member_tokens.has(id) or not w.Rules.active(c.model.data): return
	if station!=STAMP and not SITES.has(station): return
	if w.request_context(id,station).is_empty(): return
	var player=c.game.players.get(id)
	if player.focus_blocked or player.monitor or player.captured or player.inventory.bag_open or player.revive_target!=0 or player.lift_riding or (player.local and c.game.ui_block): return
	var physical=load("res://scripts/campaign/physical_items.gd")
	if not physical.aimed(player,c.targets.get(station)): return
	var data=c.model.data
	var ticket=offer(w,data,station,true)
	if ticket.is_empty(): return
	if value!=ticket.turn:
		c.send_message(id,"选择已变更，请确认后再按 R。","activity")
		return
	if station==STAMP:
		if c.model.wallet_actor.is_empty() or c.model.wallet_actor!=c.member_tokens[id]: return
		var bought=w.Rules.Run.checkout(c.model,"desk",c.game.players.size(),id)
		if bought.is_empty(): return
		physical.reconcile(c,id)
		c.model.record_activity("驿站代购",bought,id,station)
	else:
		if station=="garden_door_left" and not w.interaction.closed(station):
			c.send_message(id,"先把门带上。","activity")
			return
		var previous=str(data.five_day.world.preparation.get("priority",""))
		if not turn_key(data.five_day,station,value): return
		var line=notice(SITES[station],previous)
		c.model.record_activity("今晚的防护",line,id,station)
		for peer in c.game.players: c.send_message(peer,line,"activity")
	w.commit()

# Resolve the shared choice only when the bed vote has committed. No
# grant on tapping R, no extra food on a reload or on changing stations.
static func settle(f: Dictionary):
	var s=f.world.get("preparation",{})
	if s.get("priority_settled",false) or not s.get("stock_received",false): return
	s["priority_settled"]=true
	var intrusion=f.world.intrusion
	var panels=s.get("boarding",{})
	var night=f.world.get("night",{})
	if panels.get("west_front",false) and not panels.get("latch",false) and night.get("broken",false) and night.get("glass_fixed",false):
		night.glass_fixed=false
		if f.get("doors",{}).has("back"): f.doors.back.damage="glass"
		intrusion["rear_loose"]=true
	match s.get("priority",""):
		"lens":
			s.backup_seconds=maxf(0.,float(s.backup_seconds)-RECORD_COST)
		"store":
			var stock=f.world.reserve.goods
			for key in ["bread","water"]: stock[key]=int(stock.get(key,0))+RATIONS

static func shutter_delay(f: Dictionary,base: float) -> float:
	var s=f.world.get("preparation",{})
	if not s.get("priority_settled",false): return base
	var weak=not s.get("boarding",{}).get("release",false)
	return maxf(6.,base-(3. if weak else 0.)-(SHUTTER_COST if s.get("priority","")=="store" else 0.))

static func flank_after(f: Dictionary) -> int:
	return 2 if f.world.get("preparation",{}).get("priority","")=="siren" else 4

static func wake_notice(w):
	var f=w.c.model.data.five_day
	var s=f.world.intrusion
	var choice=f.world.get("preparation",{}).get("priority","")
	var line=""
	match choice:
		"rear": line="后门挡住了他们。脚步声绕到了车库。"
		"lens": line="监控提前六秒提醒了我。备用电量少了一截。"
		"store": line="储备箱里多了两份面包、两瓶水。车库卷帘门没那么结实了。"
		"siren": line="楼下的警报器接上了外墙喇叭。警报一响，北巷的人也能听见。"
	if s.get("rear_loose",false): line+="后门的板子松了。"
	elif line.is_empty() and f.world.get("preparation",{}).get("priority_settled",false) and not f.world.preparation.get("boarding",{}).get("release",false):
		line="车库外的锁罩还锈着，卷帘门挡不了多久。"
	if line.is_empty(): return
	w.c.model.record_activity("夜里",line,0)
	for peer in w.c.game.players: w.c.send_message(peer,line,"activity")
