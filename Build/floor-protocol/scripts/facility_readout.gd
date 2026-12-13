extends RefCounted
## Near-eye instruments. Only repeat what has been seen or physically fitted;
## balance jobs compare pair sums, never the three hidden dial positions.
const Prompt=preload("res://scripts/field_prompt.gd")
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

static func aim(h,key: String):
	var g=h.game; var s=g.state
	if key.begins_with("metro_") or key.begins_with("person_"):
		if g.subway.active() and s.metro.stage=="docked":
			if s.metro.has("escort") and (key.begins_with("metro_") or key.begins_with("person_n")): return
			var mark=g.subway.Pass.stamp_for(s.metro,key,g.local_player)
			if not mark.is_empty(): stamp(h,mark,INK,683.)
		return
	if key.begins_with("door_") and g.world.doors.has(key):
		var door=g.world.doors[key]
		if door.locked: stamp(h,"门禁锁定",DIM)
		else: Prompt.aim(h.canvas,"E","关门" if door.opened else "开门")
		return
	if key.begins_with("hide_"):
		if s.hide_spots.has(key): stamp(h,"有人",GOLD)
		elif g.expedition.cabinets.available(g.local_player,key): Prompt.aim(h.canvas,"E","躲进柜里")
		else: stamp(h,"靠近柜门",DIM)
		return
	if key.begins_with("supply_") and s.searched.has(key):
		var pending=g.storage.intent(g.local_player,key)
		if not pending.is_empty() and g.local_player.inventory.busy(g.local_player):
			stamp(h,"取出中",GOLD)
		else: Prompt.aim(h.canvas,"E",pending.get("title","存取物资"),657. if key=="supply_campaign" else 525.)
		return
	# The cabinet shows its remaining stock on the wall. Only the hold
	# indicator may offer E; a full or empty cabinet has no tap action.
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
		stamp(h,"封条未退",DIM)
		return
	if key=="archive" and s.archive_done or key in s.get("tapes",[]): stamp(h,"已封存"); return
	if key=="rescue": stamp(h,"收容室无人",DIM); return
	if key=="exit" and s.get("campaign_mode",false):
		var step=g.director.lift_step(g.local_player)
		if step in ["equip","file","call","depart"] and not g._near(g.local_player,key):
			stamp(h,"靠近读卡器",DIM)
			return
		match step:
			"equip": Prompt.aim(h.canvas,"E","拿出档案")
			"lost": stamp(h,"档案遗落",GOLD)
			"escort": stamp(h,"等持档人交接",DIM)
			"gather": stamp(h,"等候同伴   ·   还差 %d 人"%g.director.outside_lift(),GOLD)
		# Power, clearance and countdown are on the actual reader.
		return
	if key=="security": Prompt.aim(h.canvas,"E","接入监控"); return
	var title=str(g.world.targets[key].title).replace(" · 按住 E "," · ").replace(" · 长按 E "," · ").replace(" · E "," · ")
	Prompt.aim(h.canvas,"E",title)

static func draw(h,key: String):
	var g=h.game; var s=g.state; var p=g.local_player
	if key=="power":
		if s.power_done: stamp(h,"备用回路已接通"); return
		if not s.fuses_installed:
			var inserted=int(s.get("fuses_inserted",0))
			var held=p.inventory.amount("fuse",p)
			h.rect(Rect2(644,516,152,44),CASE)
			for i in 2:
				var center=Vector2(685+70*i,538)
				var color=MINT if i<inserted else GOLD if i<inserted+held else DIM
				h.rect(Rect2(center-Vector2(22,6),Vector2(44,12)),Color.TRANSPARENT,color)
				for side in [-1,1]: h.rect(Rect2(center+Vector2(20*side-5,-9),Vector2(10,18)),color)
				if i<inserted: h.line(center-Vector2(18,0),center+Vector2(18,0),MINT,5.)
			if held>0:
				if p.inventory.busy(p): stamp(h,"取出中" if p.inventory.action=="equip" else "锁紧中",GOLD,595.)
				else: Prompt.aim(h.canvas,"E","插入保险丝" if p.inventory.equipped=="fuse" else "拿出保险丝",565.)
			else: stamp(h,"还缺 %d 枚保险丝"%(2-inserted) if s.team_fuses==0 else "等同伴带来保险丝",GOLD,595.)
			return
		sequence(h,s.sequence,s.repair_step,s.repair_next-s.elapsed)
		return
	var index=int(key.get_slice("_",2)); var job=s.orders[index]
	if s.has("double_entry"):
		if not job.active or key.begins_with("order_note_"): return
		if not s.power_done or not s.reception_done:
			stamp(h,"等待交档回执" if s.power_done else "断电",DIM)
			return
	if not job.active: stamp(h,"本班免检",DIM); return
	if job.done: stamp(h,"封条已退" if s.has("double_entry") else g.orders.NAMES[index]+"已修复"); return
	if not g._near(p,key,3.): stamp(h,"走到旋钮正面" if s.has("double_entry") else "再靠近一点",GOLD); return
	if key.begins_with("order_note_"):
		if job.seen: stamp(h,g.orders.clue(index))
		else: Prompt.aim(h.canvas,"E","抄下"+g.orders.NAMES[index])
	elif not job.seen: stamp(h,"先去"+g.orders.NOTE_ROOMS[index]+"取记录",GOLD)
	elif index%2==0: sequence(h,job.code,job.step,job.next-s.elapsed)
	elif s.has("double_entry"): seal(h,job,job.next-s.elapsed)
	else: balance(h,job,job.next-s.elapsed)

static func cooldown(h,left: float,span: float):
	if left<=0: return
	h.line(Vector2(568,517),Vector2(568+304*clampf(left/span,0.,1.),517),GOLD,2.)

static func sequence(h,digits: Array,step: int,left: float):
	h.rect(Rect2(568,517,304,88),CASE)
	for i in 3:
		var at=Vector2(644+i*76,545)
		var live=i==step and left<=0
		var color=MINT if i<step else GOLD if live else DIM
		h.rect(Rect2(at-Vector2(21,17),Vector2(42,36)),color if live else Color.TRANSPARENT,color)
		centered(h,at+Vector2(0,8),str(digits[i]),22,CASE if live else color)
		if i<2: h.line(at+Vector2(27,0),at+Vector2(49,0),color,1.5)
	centered(h,Vector2(720,591),"接点冷却" if left>0 else "按顺序接通",16,DIM if left>0 else INK)
	cooldown(h,left,1.)

static func seal(h,job: Dictionary,left: float):
	var matched=true
	h.rect(Rect2(513,536,414,167),CASE)
	for i in 3:
		var at=Vector2(588+i*132,584)
		var d=Vector2.UP.rotated(job.values[i]*PI*.5)
		h.canvas.draw_arc(at,28.,0,TAU,48,Color("536966"),2.5,true)
		for q in 4:
			var tip=Vector2.UP.rotated(q*PI*.5)
			h.line(at+tip*23.,at+tip*30.,GOLD if q==job.values[i] else DIM,2.)
		h.line(at+d*16.,at+d*29.,GOLD,4.)
		centered(h,at+Vector2(0,8),str(job.values[i]),22,INK)
		var j=(i+1)%3
		var value=job.values[i]+job.values[j]; var goal=job.code[i]+job.code[j]
		var ok=value==goal
		matched=matched and ok
		var color=MINT if ok else INK
		var label=["A+B","B+C","A+C"][i]
		centered(h,at+Vector2(0,96),"%s   %d / %d"%[label,value,goal],18,color)
		h.line(at+Vector2(-51,74),at+Vector2(51,74),MINT if ok else Color("415053"),2.)
		h.rect(Rect2(at.x-29,at.y+39,24,24),GOLD if left<=0 else DIM)
		centered(h,at+Vector2(-17,58),str(i+1),16,CASE)
		centered(h,at+Vector2(14,58),"ABC"[i],18,GOLD)
	if left>0.: h.rect(Rect2(513,701,414*clampf(1.-left/.55,0,1),2),GOLD)
	elif matched: Prompt.aim(h.canvas,"E","解除封条",716.)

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
	centered(h,Vector2(720,679),"接点冷却" if left>0 else "E  确认配平" if aligned else "1 / 2 / 3  调旋钮      E  提交",16,MINT if aligned else INK)
	cooldown(h,left,.55)
