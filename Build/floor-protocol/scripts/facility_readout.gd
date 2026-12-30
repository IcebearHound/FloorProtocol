extends RefCounted
## Near-eye instruments. Only repeat what has been seen or physically fitted;
## balance jobs compare pair sums, never the three hidden dial positions.
const Ninth=preload("res://scripts/campaign/ninth_shift.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const INK=Color("f2e8d9")
const GOLD=Color("ffbf83")
const MINT=Color("97dec5")
const DIM=Color("9b9c99")
const CASE=Color("0b1014eb")

static func centered(h,at: Vector2,word: String,size: int,color: Color):
	h.canvas.draw_string(h.font,at-Vector2(210,0),word,HORIZONTAL_ALIGNMENT_CENTER,420,size,color)

static func stamp(h,word: String,color=MINT,y=545.):
	var width=h.font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+38.
	h.rect(Rect2(720.-width*.5,y-29,width,42),CASE)
	centered(h,Vector2(720,y),word,18,color)

const Airlock=preload("res://scripts/campaign/safe07_airlock.gd")

static func supply(h,key: String):
	var g=h.game; var p=g.local_player
	var pick=g.storage.intent(p,key)
	var held=g.storage.held_item(p,key)
	var actions=[]
	var status=""
	if pick.is_empty():
		actions.append(["E","查看物资"])
	elif pick.amount==0:
		var empty=g.state.containers[key].items.get(pick.item,0)==0 if pick.take else p.inventory.amount(pick.item,p)==0
		status=("已取空" if pick.take else "已用完") if empty else ("背包满" if pick.take else "箱已满")
	elif not p.inventory.busy(p):
		var direct=not pick.take and pick.item==held and pick.amount==1
		actions.append(["Q" if direct else "E",pick.title])
	if held.is_empty() and not p.inventory.busy(p):
		actions.append(["Q","放入"])
	elif not held.is_empty() and (pick.is_empty() or pick.take or pick.item!=held or pick.amount!=1):
		actions.append(["Q","放入"+p.inventory.NAMES[held]])
	if not pick.is_empty(): actions.append(["V","查看物资"])
	var span=143. if not status.is_empty() else 0.
	for pair in actions: span+=Prompt.width(pair[0],pair[1])+8.
	var at=Vector2(roundf(720.-(span-8.)*.5),657. if key=="supply_campaign" else 525.)
	if not status.is_empty():
		h.rect(Rect2(at,Vector2(135,46)),CASE)
		preload("res://scripts/item_icons.gd").draw(h.canvas,pick.item,Rect2(at+Vector2(6,0),Vector2(46,46)),false)
		h.text(at+Vector2(60,31),status,19,GOLD)
		at.x+=143.
	var primary=true
	for pair in actions:
		var enabled=pair[0]!="Q" or not held.is_empty()
		Prompt.paint(h.canvas,at,pair[0],pair[1],primary and enabled,enabled)
		if enabled: primary=false
		at.x+=Prompt.width(pair[0],pair[1])+8.

static func aim(h,key: String):
	var g=h.game; var s=g.state
	if key.begins_with("metro_") or key.begins_with("person_"):
		if g.subway.active() and s.metro.stage=="docked" and key.begins_with("person_p"):
			var mark=g.subway.Pass.stamp_for(s.metro,key,g.local_player)
			if not mark.is_empty(): stamp(h,mark,INK,683.)
		return
	if key.begins_with("door_") and g.world.doors.has(key):
		var door=g.world.doors[key]
		if Airlock.return_only(g,key,g.local_player.position):
			stamp(h,"回程专用　·　登记请走左侧蓝线",INK)
		elif key in Airlock.RAIL:
			var notice=Airlock.status(s,key)
			if not notice.is_empty(): stamp(h,notice,GOLD)
			elif g._near(g.local_player,key): Prompt.aim(h.canvas,"E","开启"+Airlock.LABEL[key])
			else: stamp(h,"靠近门前黄线",DIM)
		elif door.locked: stamp(h,"门禁锁定",DIM)
		else: Prompt.aim(h.canvas,"E","关门" if door.opened else "开门")
		return
	if key.begins_with("hide_"):
		if s.hide_spots.has(key): stamp(h,"有人",GOLD)
		elif g.expedition.cabinets.available(g.local_player,key): Prompt.aim(h.canvas,"E","躲进柜里")
		else: stamp(h,"靠近柜门",DIM)
		return
	if key.begins_with("supply_") and s.searched.has(key):
		supply(h,key)
		return
	# The cabinet shows its remaining stock on the wall. Only the hold
	# indicator may offer E; a full or empty cabinet has no tap action.
	if key==preload("res://scripts/campaign/safe07_underprint.gd").FOURTH: return
	if key.begins_with("cord_"):
		if g.local_player.station_latched: stamp(h,"松开回铃键")
		return
	if key.begins_with("proof_"):
		if g._near(g.local_player,key): stamp(h,g.world.targets[key].title)
		return
	if key.begins_with("bleed_"):
		if g.local_player.station_latched: stamp(h,"松开手轮")
		elif g._near(g.local_player,key): stamp(h,g.world.targets[key].title)
		return
	if key in preload("res://scripts/campaign/safe07_underprint.gd").KEYS:
		if s.get("section_file",{}).has("choice"): stamp(h,g.world.targets[key].title)
		return
	if key=="medical_station" and g.guidance.campaign_facility(): return
	if key=="campaign_manifest" and s.get("campaign_manifest",false):
		if g._near(g.local_player,key):
			if g.local_player.hold_key!=key: Prompt.aim(h.canvas,"E","按住再看")
		else: stamp(h,"名单已核对",MINT,684.)
		return
	if key=="campaign_neighbor":
		if s.get("campaign_help",false): stamp(h,"已接通"); return
		if s.get("campaign_neighbors",[]).is_empty(): stamp(h,"无人接听",DIM); return
	if s.get("facility_done",{}).get(key,false) or s.get("wing_relays",{}).get(key,false):
		stamp(h,"已接通" if key.begins_with("relay_") else "检修完毕"); return
	if key=="reception":
		if not s.reception_done and g.reception.reachable(g.local_player): Prompt.aim(h.canvas,"E","核对工牌" if s.has("double_entry") else "核验证件")
		return
	if key=="archive" and s.has("double_entry") and not preload("res://scripts/campaign/double_entry.gd").sealed(s):
		var mark=preload("res://scripts/campaign/safe07_underprint.gd").unaccounted(s)
		stamp(h,mark if not mark.is_empty() and s.reception_done else "底片尚未冲印",DIM)
		return
	if key=="archive" and s.archive_done or key in s.get("tapes",[]): stamp(h,"已封存"); return
	if key=="rescue": stamp(h,"收容室无人",DIM); return
	if key=="exit" and s.get("campaign_mode",false):
		var step=g.director.lift_step(g.local_player)
		if step in ["equip","file","call"] and not g._near(g.local_player,key):
			stamp(h,"靠近读卡器",DIM)
			return
		match step:
			"equip": Prompt.aim(h.canvas,"E","按住交档")
			"lost": stamp(h,"档案遗落",GOLD)
			"escort": stamp(h,"等持档人交接",DIM)
		# Power, clearance and countdown are on the actual reader.
		return
	if key=="security": Prompt.aim(h.canvas,"E","接入监控"); return
	var title=str(g.world.targets[key].title).replace(" · 按住 E "," · ").replace(" · 长按 E "," · ").replace(" · E "," · ")
	Prompt.aim(h.canvas,"E",title)

static func draw(h,key: String):
	var g=h.game; var s=g.state; var p=g.local_player
	if key=="power":
		if s.power_done or not g._near(p,key) or p.downed or preload("res://scripts/campaign/safe07_fault.gd").on_grid(s): return
		if s.fuses_installed: Prompt.aim(h.canvas,"E","查看回路")
		elif p.inventory.amount("fuse",p)>0 and not p.inventory.busy(p):
			Prompt.aim(h.canvas,"E","插入保险丝" if p.inventory.equipped=="fuse" else "拿出保险丝",565.)
		return
	var index=int(key.get_slice("_",2)); var job=s.orders[index]
	if s.has("double_entry"):
		if key in Ninth.NOTES or key in Ninth.PRESS:
			preload("res://scripts/campaign/ninth_notice.gd").draw(h,key)
			return
		if not job.active or key.begins_with("order_note_"): return
		if not s.power_done or not s.reception_done:
			stamp(h,"等待交档回执" if s.power_done else "断电",DIM)
			return
		if not g._near(p,key,3.): stamp(h,"走到底片正面",GOLD); return
		preload("res://scripts/film_viewer.gd").draw(h,job)
		return
	if not job.active: stamp(h,"本班免检",DIM); return
	if job.done: stamp(h,g.orders.NAMES[index]+"已修复"); return
	if not g._near(p,key,3.): stamp(h,"再靠近一点",GOLD); return
	if key.begins_with("order_note_"):
		if job.seen: stamp(h,g.orders.clue(index))
		else: Prompt.aim(h.canvas,"E","抄下"+g.orders.NAMES[index])
	elif not job.seen: stamp(h,"先去"+g.orders.NOTE_ROOMS[index]+"取记录",GOLD)
	elif index%2==0: sequence(h,job.code,job.step,job.next-s.elapsed)
	else: balance(h,job,job.next-s.elapsed)

static func cooldown(h,left: float,span: float):
	if left<=0: return
	h.line(Vector2(568,517),Vector2(568+304*clampf(left/span,0.,1.),517),GOLD,2.)

# The receiver opens on its auxiliary bank. The next bank contains
# the physical 1–3 keys used by both the sequencer and the dials.
static func panel_hint(left: float,rotary=false,aligned=false) -> String:
	if left>0: return "接点冷却"
	if not rotary:
		return "View → RB　选数字，按 A 接通" if Pad.active else "按顺序接通"
	if aligned: return Pad.label("E")+"  确认配平"
	return "View → RB　选数字按 A　RT 提交" if Pad.active else "1 / 2 / 3  调旋钮      E  提交"

static func sequence(h,digits: Array,step: int,left: float):
	h.rect(Rect2(568,517,304,88),CASE)
	for i in 3:
		var at=Vector2(644+i*76,545)
		var live=i==step and left<=0
		var color=MINT if i<step else GOLD if live else DIM
		h.rect(Rect2(at-Vector2(21,17),Vector2(42,36)),color if live else Color.TRANSPARENT,color)
		centered(h,at+Vector2(0,8),str(digits[i]),22,CASE if live else color)
		if i<2: h.line(at+Vector2(27,0),at+Vector2(49,0),color,1.5)
	centered(h,Vector2(720,591),panel_hint(left),16,DIM if left>0 else INK)
	cooldown(h,left,1.)

static func balance(h,job: Dictionary,left: float):
	h.rect(Rect2(568,517,304,173),CASE)
	var aligned=true
	for i in 3:
		var at=Vector2(625+i*95,562)
		var needle=Vector2.UP.rotated(job.values[i]*PI*.5)
		h.canvas.draw_arc(at,24,0,TAU,36,Color("546663"),2.,true)
		for q in 4: h.canvas.draw_circle(at+Vector2.UP.rotated(q*PI*.5)*24.,2.,GOLD if q==job.values[i] else DIM)
		h.line(at+needle*15,at+needle*23,GOLD,3.)
		centered(h,at+Vector2(0,7),str(job.values[i]),20,INK)
		centered(h,at+Vector2(0,50),"%d  %s"%[i+1,"ABC"[i]],17,GOLD)
		var j=(i+1)%3
		var value=job.values[i]+job.values[j]
		var goal=job.code[i]+job.code[j]
		var ok=value==goal
		aligned=aligned and ok
		centered(h,at+Vector2(0,83),"%s  %d/%d"%[["AB","BC","AC"][i],value,goal],16,MINT if ok else INK)
	h.line(Vector2(591,655),Vector2(849,655),Color("37494b"))
	centered(h,Vector2(720,679),panel_hint(left,true,aligned),16,MINT if aligned else INK)
	cooldown(h,left,.55)
