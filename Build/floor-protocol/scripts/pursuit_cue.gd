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
const KEYS={"F  关手电":["F","关手电"],"Ctrl  蹲下":["Ctrl","蹲下"],"C   回头":["C","回头"],"C   回身":["C","回身"],"C   抽回":["C","抽回转身"]}
const Rush=preload("res://scripts/campaign/rush_line.gd")
const Pad=preload("res://scripts/pad_caps.gd")

static func heading(p,at: Vector3) -> Vector2:
	var v=at-p.position
	return Vector2.UP.rotated(atan2(v.x,-v.z)+p.yaw)

static func mark(g,p) -> Dictionary:
	var s=g.state
	if p.hidden or p.downed or p.captured or p.monitor or g.ui_block or g.hud.rules_visible or g.hud.modal!="" or (p.inventory.bag_open and s.get("grip",{}).get(p.peer_id,0.)<=0.): return {}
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
	var highest=-INF
	for m in s.monsters:
		if m.target!=p.peer_id or m.mode not in ["run","windup","charge","attack"]: continue
		var committed=m.mode!="run"
		if not committed and (m.kind=="borrower" or not focus.is_empty()): continue
		var distance=p.position.distance_to(m.pos)
		if distance>12 or not g.monsters.visible_to(m,p): continue
		var rush=committed and m.kind=="brute"
		var line=Rush.alignment(m,p.position) if rush else Vector2.ZERO
		if rush and line.y<-.12: continue
		var off_line=rush and not Rush.exposed(line)
		if off_line and not focus.is_empty(): continue
		var urgency=(5. if off_line else 30. if committed else 15.)-distance
		if urgency<=highest: continue
		var color=RISK if committed else HUSH
		var fill=clampf(1.-distance/12.,0.,1.)
		var text="拉开距离"
		var options=[]
		var bearing=heading(p,m.pos)
		if committed:
			text="退开"
			if not rush and g.campaign.survival.can_counter(p,m): text="推开"
			elif not rush and m.mode=="windup" and bearing.y>.88 and p.can_pivot() and p.turn_phase==1.:
				text="C   抽回" if p.hold_key=="exit" and p.hold_progress>0. and p.peer_id==s.get("case_carrier",0) else "C   回身"
			if rush:
				if off_line:
					text="等它冲过"; color=STILL
				else:
					options=p.sidestep.choices(p,m)
					text="避开冲撞" if options.is_empty() else "侧闪"
			fill=clampf(1.-(m.until-s.elapsed)/g.monsters.windup(m),0.,1.) if m.mode=="windup" else 1.
		elif m.kind=="listener" and distance>=2.2 and not p.crouching: text="Ctrl  蹲下"
		elif m.kind=="watcher" and distance>=1.8 and p.effective_flashlight(): text="F  关手电"
		highest=urgency
		focus={"kind":m.kind,"text":text,"dir":bearing,"color":color,"fill":fill,"options":options}
	if not focus.is_empty(): return focus
	var relief=float(p.get_meta("deflected_until",0.))-s.elapsed
	if relief>0.: return {"kind":"break","text":"趁现在走","dir":Vector2.ZERO,"color":STILL,"fill":relief}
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
	if not direction.is_zero_approx():
		c.draw_arc(CENTER,radius,angle-arc,angle+arc,34,BLACK,7.,true)
		c.draw_arc(CENTER,radius,angle-arc,angle+arc,34,color,2.4,true)
		c.draw_polyline(points,BLACK,6.,true); c.draw_polyline(points,color,3.,true)
	var options=focus.get("options",[])
	var width=190. if options.size()==2 else 172.
	var x=CENTER.x-width*.5
	h.rect(Rect2(x,247,width,46),DIM)
	var at=Vector2(x+28,269)
	if not options.is_empty():
		var left=x+13.
		for side_key in options:
			var key="A" if side_key==-1 else "D"
			var box=Rect2(left,255,29,29)
			if not Pad.draw(c,box,key,color):
				h.rect(box,color)
				c.draw_string(h.font,Vector2(left,277),key,HORIZONTAL_ALIGNMENT_CENTER,29,20,DIM)
			left+=37.
		var cue="横推侧闪" if Pad.active and not Pad.cursor else focus.text
		c.draw_string(h.font,Vector2(left,277),cue,HORIZONTAL_ALIGNMENT_CENTER,x+width-left-9,21,PAPER)
	elif KEYS.has(focus.text):
		var help=KEYS[focus.text]
		h.pursuit_key=help[0]
		var key_width=47 if help[0]=="Ctrl" and Pad.token(help[0]).is_empty() else 30
		var box=Rect2(x+12,255,key_width,29)
		if not Pad.draw(c,box,help[0],color,true):
			h.rect(box,color)
			c.draw_string(h.font,Vector2(x+12,277),help[0],HORIZONTAL_ALIGNMENT_CENTER,key_width,19,DIM)
		var center=Vector2(x+key_width+36,269)
		if focus.kind==EYE: eye(c,center,color)
		elif help[0]=="C":
			c.draw_arc(center,10.,0.,PI*1.68,22,color,2.3,true)
			c.draw_polyline(PackedVector2Array([center+Vector2(-1,-12),center+Vector2(6,-9),center+Vector2(2,-3)]),color,2.3,true)
		elif focus.kind=="watcher":
			c.draw_arc(center,10,0,TAU,24,color,1.7,true)
			c.draw_circle(center,4.,color)
			h.line(center-Vector2(10,-10),center+Vector2(10,-10),PAPER,2.)
		else:
			for i in 5:
				var bar=[3.,8.,12.,8.,3.][i]
				var start=center+Vector2(4*(i-2),0)
				h.line(start+Vector2.UP*bar,start+Vector2.DOWN*bar,color,2.)
		c.draw_string(h.font,Vector2(center.x+17,277),help[1],HORIZONTAL_ALIGNMENT_CENTER,width-key_width-61,21,PAPER)
	elif focus.text=="推开" and Pad.active and not Pad.cursor:
		# Facility counter uses the right stick click, not LT (use).
		Pad.glyph(c,Rect2(x+13,254,31,31),"R3",color,true)
		c.draw_string(h.font,Vector2(x+44,276),"按下推开",HORIZONTAL_ALIGNMENT_CENTER,120,19,PAPER)
	elif focus.text=="推开":
		c.draw_arc(at-Vector2(0,4),10,PI,TAU,16,PAPER,2.,true)
		c.draw_arc(at+Vector2(0,4),10,0,PI,16,PAPER,2.,true)
		for i in [-1,1]: h.line(at+Vector2(i*10,-4),at+Vector2(i*10,4),PAPER,2.)
		c.draw_colored_polygon(PackedVector2Array([at+Vector2(-1,-12),at+Vector2(-6,-10),at+Vector2(-9,-5),at+Vector2(-9,-1),at+Vector2(-1,-1)]),color)
		c.draw_string(h.font,Vector2(x+44,276),"左键  推开",HORIZONTAL_ALIGNMENT_CENTER,120,19,PAPER)
	elif focus.kind==EYE: eye(c,at,color)
	else:
		for i in 7:
			var height=[2.,5.,10.,6.,8.,4.,2.][i]
			h.line(at+Vector2((i-3)*4.,-height),at+Vector2((i-3)*4.,height),color,2.)
	if options.is_empty() and focus.text!="推开" and not KEYS.has(focus.text): c.draw_string(h.font,Vector2(x+46,276),focus.text,HORIZONTAL_ALIGNMENT_CENTER,116,19,color)
	h.rect(Rect2(x,291,width,3),TRACK)
	h.rect(Rect2(x,291,width*focus.fill,3),color)
