extends RefCounted
## The only black in the view is the actual steel. Footsteps, a stopped
## breath and the turning handle follow the server's single check clock.
const Prompt=preload("res://scripts/field_prompt.gd")
const AMBER=Color("ffbf7c")
const TEAL=Color("9adccc")
const RED=Color("ff8265")
const NIGHT=Color("0b1013ed")
const RAIL=Color("405057")

static func lungs(canvas,at: Vector2,color: Color):
	for side in [-1.,1.]:
		var pts=PackedVector2Array()
		for pt in [Vector2(0,-15),Vector2(0,-5),Vector2(6,1),Vector2(3,-5),Vector2(3,-9),Vector2(6,-10),Vector2(10,-6),Vector2(14,4),Vector2(14,10),Vector2(11,12),Vector2(4,10),Vector2(3,7),Vector2(3,-1)]:
			pts.append(at+Vector2(side*pt.x,pt.y))
		canvas.draw_polyline(pts,color,1.9,true)

static func wave(h,origin: Vector2,color: Color,scale: float,t: float):
	for i in 29:
		var center=origin+Vector2(i*4.,0)
		var d=1.+scale*(1.+sin(i*.48-t*4.))*absf(sin(i*1.67+.4))*(.27+.73*absf(sin(i*.13)))
		h.line(center+Vector2.UP*d,center+Vector2.DOWN*d,color,2.)

static func draw(h,g,p):
	var cabin=p.hide_cabinet
	var phase=cabin.get("phase","")
	if phase in ["exit","exit_open"] or g.ui_block or h.modal!="": return
	var now=g.state.elapsed
	var check=g.lockers.check_for(p)
	var state=check.get("stage","")
	var remaining=maxf(0.,float(check.get("until",0.))-now)
	var breath=float(check.get("air",0.))
	var urgent=state=="opening"
	var listen=state=="look"
	var can_hold=listen and remaining+breath>=g.lockers.BREATH
	var calm=float(cabin.get("calmed",0.))>now
	var strain=clampf(p.hide_pressure/120.,0.,1.)
	var tint=RED if urgent or (listen and not can_hold) else AMBER if not state.is_empty() or strain>=.5 else TEAL
	var label="呼吸平稳" if p.hide_pressure<g.lockers.GRACE else "呼吸变重" if strain<.5 else "快喘不过气了"
	if calm: label="躲过检查"
	if state=="approach": label="它跟过来了" if check.get("witness",false) else "脚步折返"
	if listen: label="它在听" if breath==0. else "屏息中"
	if urgent: label="门闩松动"
	var blocked=float(cabin.get("blocked",0.))>now
	if blocked: label="出口被挡"; tint=RED
	var left=558.
	h.rect(Rect2(left,659,324,66),NIGHT)
	var center=Vector2(left+36,692)
	h.canvas.draw_arc(center,23.,0,TAU,42,RAIL,2.,true)
	var fill=remaining/g.lockers.FORCE if urgent else remaining/g.lockers.LISTEN if listen else strain
	if fill>0.:
		h.canvas.draw_arc(center,23.,-PI*.5,-PI*.5+TAU*clampf(fill,0.,1.),42,tint,2.6,true)
	lungs(h.canvas,center,tint)
	h.text(Vector2(left+73,699),label,19,tint)
	var x=left+194
	if listen:
		h.rect(Rect2(x,689,113,6),RAIL)
		if breath>0.: h.rect(Rect2(x,689,113*clampf(breath/g.lockers.BREATH,0.,1.),6),TEAL)
	elif urgent:
		for k in 8:
			h.rect(Rect2(x+14*k,684,10,16),tint if remaining/g.lockers.FORCE*8>k else RAIL)
	else:
		wave(h,Vector2(x,692),tint,6.+strain*11.,now*(1.+strain))
	if not g.pointer.gameplay(): return
	var escape="冲出去" if urgent else "离开" if phase=="inside" else "取消"
	if can_hold:
		var instruction="按住屏息" if check.get("armed",true) else "先松开"
		var total=Prompt.width("Shift",instruction)+10.+Prompt.width("E",escape)
		var at=Vector2(roundf(720.-total*.5),732)
		Prompt.paint(h.canvas,at,"Shift",instruction,true)
		if not blocked: Prompt.paint(h.canvas,at+Vector2(Prompt.width("Shift",instruction)+10,0),"E",escape,false)
	elif not blocked: Prompt.aim(h.canvas,"E",escape,732.)
