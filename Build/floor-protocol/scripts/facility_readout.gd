extends RefCounted
## Near-eye instruments. Only repeat what has been seen or physically fitted;
## balance jobs compare pair sums, never the three hidden dial positions.
const Ninth=preload("res://scripts/campaign/ninth_shift.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Controls=preload("res://scripts/field_controls.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const INK=Color("f2e8d9")
const GOLD=Color("ffbf83")
const MINT=Color("97dec5")
const DIM=Color("9b9c99")
const CASE=Color("0b1014eb")

static func centered(h,at: Vector2,word: String,size: int,color: Color):
	h.canvas.draw_string(h.font,at-Vector2(210,0),word,HORIZONTAL_ALIGNMENT_CENTER,420,size,color)

static func stamp(h,word: String,color=MINT,y=Prompt.Ribbon.TOP):
	Prompt.Ribbon.paint(h.canvas,[["",word,color]],y)

const Airlock=preload("res://scripts/campaign/safe07_airlock.gd")

static func supply_actions(g,key: String) -> Array:
	var p=g.local_player
	var busy=p.inventory.busy(p)
	if busy and p.inventory.action!="bag": return []
	var pick=g.storage.intent(p,key)
	var held=g.storage.held_item(p,key)
	var same_stack=not pick.is_empty() and not pick.take and pick.item==held
	var actions=[]
	if pick.is_empty():
		actions.append(["E","查看箱内"])
	elif pick.amount==0:
		# Another player may have taken the last one since the lid closed.
		var empty=g.state.containers[key].items.get(pick.item,0)==0 if pick.take else p.inventory.amount(pick.item,p)==0
		var reason=("已取空" if pick.take else "已用完") if empty else ("携带已达上限" if pick.take else "箱子已满")
		actions.append(["",Prompt.Caption.new("",p.inventory.NAMES[pick.item],""," · "+reason)])
	elif not busy:
		var verb="手持" if pick.equip else "取出" if pick.take else "放入"
		var count=" ×%d"%pick.amount if not pick.equip and pick.amount>1 else ""
		actions.append(["E",Prompt.Caption.new(verb,p.inventory.NAMES[pick.item],count)])
	# Never offer two controls for the same one-item deposit.
	if not held.is_empty() and g.storage.quick_deposit(p,key):
		var single=same_stack and pick.amount>1
		actions.append(["左键",Prompt.Caption.new("放入",""," 1 件") if single else Prompt.Caption.new("放入",p.inventory.NAMES[held])])
	if not pick.is_empty(): actions.append(["V","查看箱内"])
	return actions

static func supply(h,key: String):
	Prompt.Ribbon.paint(h.canvas,supply_actions(h.game,key))

static func aim(h,key: String):
	var g=h.game; var s=g.state
	if key.begins_with("metro_") or key.begins_with("person_"):
		if g.subway.active() and s.metro.stage=="docked" and key.begins_with("person_p"):
			var mark=g.subway.Pass.stamp_for(s.metro,key,g.local_player)
			if not mark.is_empty(): stamp(h,mark,INK,658.)
		return
	if key.begins_with("door_") and g.world.doors.has(key):
		var door=g.world.doors[key]
		if Airlock.return_only(g,key,g.local_player.position):
			stamp(h,Airlock.refused(key),INK)
		elif key in Airlock.RAIL:
			var notice=Airlock.status(s,key)
			if not notice.is_empty(): stamp(h,notice,GOLD)
			elif g._near(g.local_player,key): Prompt.aim(h.canvas,"E","开启"+Airlock.LABEL[key])
			else: stamp(h,"靠近门前黄线",DIM)
		elif door.locked: stamp(h,preload("res://scripts/sliding_door.gd").SEALED.get(key,"门禁锁定"),DIM)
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
	if key.begins_with("haul_"):
		var mark=preload("res://scripts/campaign/safe07_freight.gd").status(s,key)
		if not mark.is_empty() and g._near(g.local_player,key): stamp(h,mark,GOLD)
		return
	if key.begins_with("proof_"):
		if g._near(g.local_player,key): stamp(h,g.world.targets[key].title)
		return
	if key.begins_with("bleed_"):
		if g.local_player.station_latched: stamp(h,"松开手轮")
		elif g._near(g.local_player,key): stamp(h,g.world.targets[key].title)
		return
	var counterfoil=preload("res://scripts/campaign/safe07_underprint.gd")
	if counterfoil.October.index(key)>=0: return
	if key in counterfoil.KEYS or key==counterfoil.PALM:
		if s.get("section_file",{}).has("choice"): stamp(h,g.world.targets[key].title)
		return
	# The built-in displays show stock, faults and timers. Don't offer a
	# tap through the HUD when the physical station cannot accept one.
	if key in ["medical_station","charge","valve"]: return
	if key in ["coffee","radio"]:
		if not g._near(g.local_player,key): stamp(h,"请靠近设备",DIM)
		elif key=="coffee" and s.elapsed>=s.coffee_next: Prompt.aim(h.canvas,"E","取咖啡")
		elif key=="radio" and s.elapsed>=s.radio_next and s.noise_at<=0.: Prompt.aim(h.canvas,"E","启动广播")
		return
	if key=="campaign_manifest" and s.get("campaign_manifest",false):
		if g._near(g.local_player,key):
			if g.local_player.hold_key!=key: Prompt.aim(h.canvas,"E","按住再看")
		else: stamp(h,"名单已核对",MINT,659.)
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
	if key=="rescue":
		var reader=g.world.terminals.rescue
		if not reader.showing_receipt(s.elapsed) and reader.can_inquire(g):
			Prompt.aim(h.canvas,"E","查验本人身份")
		return
	if key=="exit":
		var step=g.director.lift_step(g.local_player)
		if step in ["equip","file","call","depart"] and not g._near(g.local_player,key):
			stamp(h,"靠近读卡器",DIM)
			return
		match step:
			"equip": Prompt.aim(h.canvas,"E","按住交档")
			"lost": stamp(h,"档案遗落",GOLD)
			"escort": stamp(h,"等持档人交接",DIM)
		# Only the campaign has a working display beside the slot.
		if not s.get("campaign_mode",false):
			match step:
				"off": stamp(h,"先恢复主配电",DIM)
				"orders": stamp(h,"查看值班簿，完成剩余工作",DIM)
				"wait": stamp(h,"电梯上行中 · 还需 %d 秒"%ceili(s.elevator_ready_at-s.elapsed),DIM)
				"gather": stamp(h,"还有 %d 人未到电梯"%g.director.outside_lift(),DIM)
		return
	if key=="security": Prompt.aim(h.canvas,"E","接入监控"); return
	var title=str(g.world.targets[key].title).replace(" · 按住 E "," · ").replace(" · 长按 E "," · ").replace(" · E "," · ")
	Prompt.aim(h.canvas,"E",title)

static func draw(h,key: String):
	var g=h.game; var s=g.state; var p=g.local_player
	if key=="power":
		if s.power_done or not g._near(p,key) or p.downed or preload("res://scripts/campaign/safe07_fault.gd").on_grid(s): return
		if s.fuses_installed: Prompt.aim(h.canvas,"E","查看回路")
		elif p.inventory.amount("fuse",p)>0:
			if not p.inventory.busy(p): Prompt.aim(h.canvas,"E",Prompt.Caption.new("插入" if p.inventory.equipped=="fuse" else "拿出",p.inventory.NAMES.fuse),565.)
		elif g.guidance.campaign_facility():
			var needed=2-int(s.get("fuses_inserted",0))
			if s.team_fuses>=needed: stamp(h,"保险丝在同伴手里，请同伴来装",GOLD)
			else: Prompt.aim(h.canvas,"E","查找保险丝 · 还缺 %d 枚"%(needed-s.team_fuses))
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
	h.line(Vector2(585,521),Vector2(585+270*clampf(left/span,0.,1.),521),GOLD,2.)

# The receiver opens on its auxiliary bank. The next bank contains
# the physical 1–3 keys used by both the sequencer and the dials.
static func panel_hint(left: float,rotary=false,aligned=false) -> String:
	if left>0: return "接点冷却"
	if not rotary:
		return "View → RB　选数字，按 A 接通" if Pad.active else "按顺序接通"
	if aligned: return Pad.label("E")+"  确认配平"
	return "View → RB　选数字按 A　RT 提交" if Pad.active else "1 / 2 / 3  调旋钮      E  提交"

static func sequence(h,digits: Array,step: int,left: float):
	h.canvas.draw_style_box(Controls.panel(),Rect2(564,514,312,94))
	for i in 3:
		var at=Vector2(644+i*76,545)
		var live=i==step and left<=0
		var color=MINT if i<step else GOLD if live else DIM
		Controls.key(h.canvas,at,46.,live or i<step,color)
		centered(h,at+Vector2(0,8),str(digits[i]),22,CASE if live or i<step else color)
		if i<2: h.line(at+Vector2(27,0),at+Vector2(49,0),color,1.5)
	centered(h,Vector2(720,591),panel_hint(left),16,DIM if left>0 else INK)
	cooldown(h,left,1.)

static func balance(h,job: Dictionary,left: float):
	h.canvas.draw_style_box(Controls.panel(),Rect2(564,514,312,179))
	var aligned=true
	for i in 3:
		var at=Vector2(625+i*95,562)
		Controls.rotary(h.canvas,at,job.values[i])
		for q in 4: h.canvas.draw_circle(at+Vector2.UP.rotated(q*PI*.5)*29.,2.5,GOLD if q==job.values[i] else DIM)
		centered(h,at+Vector2(0,7),str(job.values[i]),18,INK)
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
