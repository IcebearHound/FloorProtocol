extends RefCounted
## Bearing is relative to this player's camera. Only show a visible pursuer
## committed to this player, not the patrol list or a concealed identity.
const CENTER=Vector2(720,450)
const DIM=Color("111719df")
const PAPER=Color("fff3dd")
const RISK=Color("ff7358")
const HUSH=Color("ffbe74")
const STILL=Color("8be2cd")
const TRACK=Color("46504f")
const BLACK=Color("0b0a09cc")
const EYE="eye"

static func heading(p,at: Vector3) -> Vector2:
	var v=at-p.position
	return Vector2.UP.rotated(atan2(v.x,-v.z)+p.yaw)

static func mark(g,p) -> Dictionary:
	var s=g.state
	if p.hidden or p.downed or p.captured or p.monitor or g.ui_block or g.hud.rules_visible or g.hud.modal!="" or p.inventory.bag_open: return {}
	var paused=g.director.second_bell_active(s)
	var focus={}
	if s.get("mimic_active",false) and not g.monitoring.mimic_cloaked() and g.director.can_pursue(p):
		var near=s.mimic.distance_to(p.position)
		var seen=g.director.observing(p,s.mimic)
		var grip=float(s.get("grip",{}).get(p.peer_id,0.))
		var recoil=maxf(0.,s.get("recoil_until",0.)-s.elapsed)
		if recoil>0. and near<=g.director.STARE_DISTANCE and not paused:
			focus={"kind":EYE,"text":"趁现在走","dir":heading(p,s.mimic),"color":STILL,"fill":recoil/g.director.RECOIL}
		elif recoil<=0. and (grip>0 or seen or (s.mimic_target==p.peer_id and near<9. and not s.mimic_watched and not paused)):
			var aim=heading(p,s.mimic)
			var warn=seen and p.gaze>=2.35
			var text="移开视线" if warn else "它停了" if seen else "回头看它" if aim.y>.4 else "看住它"
			if not seen and aim.y>.9 and p.can_pivot() and p.turn_phase==1.: text="C   回头"
			var color=HUSH if warn else STILL if seen else RISK if grip>0. or near<4. else HUSH
			var fill=clampf(p.gaze/3.,0.,1.) if seen else 1.-grip/g.director.GRIP_TIME if grip>0. else clampf(1.-near/10.,0.,1.)
			if seen and not paused and not warn and near<=g.director.STARE_DISTANCE:
				text="盯住它"
				fill=clampf(s.get("stare",0.)/g.director.STARE_TIME,0.,1.)
			focus={"kind":EYE,"text":text,"dir":aim,"color":color,"fill":fill,"grip":grip,"seen":seen}
			if grip>0: return focus
	if paused: return focus
	var highest=0.
	for m in s.monsters:
		if m.target!=p.peer_id or m.mode not in ["run","windup","charge","attack"]: continue
		var committed=m.mode!="run"
		if not committed and (m.kind=="borrower" or not focus.is_empty()): continue
		var distance=p.position.distance_to(m.pos)
		if distance>12 or not g.monsters.visible_to(m,p): continue
		var urgency=(30. if committed else 15.)-distance
		if urgency<=highest: continue
		var color=RISK if committed else HUSH
		var fill=clampf(1.-distance/12.,0.,1.)
		var text="拉开距离"
		if committed:
			text="侧闪" if m.kind=="brute" else "退开"
			fill=clampf(1.-(m.until-s.elapsed)/g.monsters.windup(m),0.,1.) if m.mode=="windup" else 1.
		elif m.kind=="listener": text="放轻脚步" if p.crouching else "Ctrl  蹲下"
		elif m.kind=="watcher" and p.effective_flashlight(): text="F  关手电"
		highest=urgency
		focus={"kind":m.kind,"text":text,"dir":heading(p,m.pos),"color":color,"fill":fill}
	if not focus.is_empty(): return focus
	var heard=g.campaign.survival.sensed
	if heard.is_empty(): return {}
	return {"kind":"sound","text":"异响","dir":heading(p,heard[0]),"color":HUSH,"fill":.35}

static func eye(c,at: Vector2,color: Color):
	for side in [-1.,1.]:
		var line=PackedVector2Array()
		for i in 17:
			var x=i/8.-1.
			line.append(at+Vector2(x*15.,side*(1.-x*x)*8.))
		c.draw_polyline(line,color,2.,true)
	c.draw_circle(at,4.,color)

static func down(h,g,p):
	var alone=g.campaign.vitals.team_downed()
	var center=Vector2(617,659)
	var color=RISK if alone else HUSH
	var text="失去意识" if alone else "等待队友救援"
	h.rect(Rect2(577,624,286,68),DIM)
	h.canvas.draw_arc(center,21,0,TAU,44,TRACK,2.,true)
	var t=fmod(g.state.elapsed*.72,1.)
	h.canvas.draw_arc(center,21,-PI/2,-PI/2+(1.-t)*TAU,44,color,2.,true)
	h.line(center+Vector2.UP*9.,center+Vector2.DOWN*9.,color,6.)
	h.line(center+Vector2.LEFT*9.,center+Vector2.RIGHT*9.,color,6.)
	h.text(Vector2(667,667),text,22,PAPER)

static func draw(h,g,p):
	var focus=mark(g,p)
	if focus.is_empty():
		if not p.downed and not g.ui_block and h.modal=="" and not h.rules_visible and g.state.night_phase=="omen":
			var count=1+int(g.state.phase_until-g.state.elapsed<=4.)+int(g.state.phase_until-g.state.elapsed<=1.)
			for i in 3:
				var at=Vector2(1304+20*i,105)
				h.canvas.draw_circle(at,6.,BLACK)
				h.canvas.draw_circle(at,3.5,HUSH if i<count else TRACK)
		return
	var c=h.canvas; var color=focus.color
	var direction=focus.dir
	var angle=direction.angle()
	var live=focus.get("grip",0.)>0.
	var radius=127. if live else 117.
	var arc=.54 if live else .39
	# A shadow under the chevron keeps it legible against lamps and white walls.
	var tip=CENTER+direction*radius; var side=direction.orthogonal()
	var points=PackedVector2Array([tip-direction*7.-side*10.,tip+direction*1.,tip-direction*7.+side*10.])
	c.draw_arc(CENTER,radius,angle-arc,angle+arc,34,BLACK,7.,true)
	c.draw_arc(CENTER,radius,angle-arc,angle+arc,34,color,2.4,true)
	c.draw_polyline(points,BLACK,6.,true); c.draw_polyline(points,color,3.,true)
	var width=172.
	var x=CENTER.x-width*.5
	h.rect(Rect2(x,247,width,46),DIM)
	var at=Vector2(x+28,269)
	if focus.kind==EYE: eye(c,at,color)
	else:
		for i in 7:
			var height=[2.,5.,10.,6.,8.,4.,2.][i]
			h.line(at+Vector2((i-3)*4.,-height),at+Vector2((i-3)*4.,height),color,2.)
	c.draw_string(h.font,Vector2(x+46,276),focus.text,HORIZONTAL_ALIGNMENT_CENTER,116,19,color)
	h.rect(Rect2(x,291,width,3),TRACK)
	h.rect(Rect2(x,291,width*focus.fill,3),color)
