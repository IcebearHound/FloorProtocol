extends RefCounted
## A sample and a field effect have separate lifetimes. Only a confirmed
## hit earns a countdown. Read the same clocks as the server, never a
## second stopwatch behind a toast or a paused menu.
const Ink=preload("res://scripts/registry_skin.gd")
const Paper=preload("res://scripts/campaign/field_ink.gd")
const JADE=Color("98e5d0")
const AMBER=Color("ffd08d")
const CORAL=Color("fa846e")
const WHITE=Color("f2ede7")
const DIM=Color("62696a")
const LEVELS=["无回波","弱回波","中回波","强回波"]

static func windows(s: Dictionary,id: int) -> Vector2:
	var times=Vector2.ZERO
	if id<=0: return times
	var now=float(s.get("elapsed",0.))
	if not s.get("mimic_active",false) and s.get("pulse_owner",0)==id and s.get("mimic_repel_until",0.)==s.get("pulse_end",-1.):
		times.x=clampf(s.mimic_repel_until-now,0.,12.)
	for body in s.get("monsters",[]):
		if body.get("pulse_owner",0)!=id or body.mode!="stun" or body.get("pulse_end",-1.)!=body.until: continue
		var left=clampf(body.until-now,0.,4.)
		if left>0.: times.y=left if times.y<=0. else minf(times.y,left)
	return times

static func aftermath(h,center: Vector2,seconds: float,watcher: bool):
	var panel=h.canvas
	var shade=JADE if watcher else AMBER
	var arc=seconds/(12. if watcher else 4.)
	if seconds<=1.5: shade=CORAL
	# Split eye for a broken gaze; interrupted current for a stunned pursuer.
	panel.draw_arc(center,16.,0.,TAU,40,DIM,1.25,true)
	panel.draw_arc(center,16.,-PI*.5,TAU*arc-PI*.5,40,shade,2.3,true)
	if watcher:
		for sign_y in [-1.,1.]:
			var lid=PackedVector2Array()
			for j in 13:
				lid.append(center+Vector2(-9.+1.5*j,sign_y*4.6*sin(j*PI/12.)))
			panel.draw_polyline(lid,shade,1.6,true)
		panel.draw_circle(center,2.,shade)
		panel.draw_line(center+Vector2(-6,8),center+Vector2(6,-8),shade,2.,true)
	else:
		panel.draw_polyline(PackedVector2Array([center+Vector2(-11,0),center+Vector2(-7,0),center+Vector2(-3,-7),center+Vector2(2,8),center+Vector2(6,0),center+Vector2(11,0)]),shade,2.,true)
	h.text(center+Vector2(28,6),"凝视客驱散" if watcher else "追击中断",17,WHITE)
	panel.draw_string(Ink.INDEX,center+Vector2(137,7),"%02d"%ceili(seconds),HORIZONTAL_ALIGNMENT_RIGHT,35,21,shade)
	h.text(center+Vector2(178,6),"秒",16,shade)

static func draw(h,p,s: Dictionary):
	var times=windows(s,p.peer_id)
	var live=p.emf_until>0.
	var equipped=p.detector and (live or p.inventory.equipped=="detector")
	if not equipped and times==Vector2.ZERO: return
	var rows=int(equipped)+int(times.x>0.)+int(times.y>0.)
	var area=Rect2(1135,105,257,42*rows)
	Paper.shade(h.canvas,area)
	h.rect(area,Color("0e1417a8"))
	var at=area.position+Vector2(24,21)
	if equipped:
		var level=clampi(p.emf_signal,0,3) if live else 0
		var color=CORAL if level==3 else AMBER if level>0 else JADE
		var power=CORAL if p.battery<5. else WHITE
		for i in 3:
			var height=7+i*6
			h.rect(Rect2(at+Vector2(-11+i*9,10-height),Vector2(5,height)),color if i<level else DIM)
		h.text(at+Vector2(24,6),LEVELS[level] if live else "感应仪",16,color)
		var status="冷却 %d s"%ceili(p.emf_until) if live else "电量不足" if p.battery<5. else "就绪"
		h.text(at+Vector2(86,6),status,16,CORAL if not live and p.battery<5. else WHITE)
		var cell=at+Vector2(157,-6)
		h.rect(Rect2(cell,Vector2(23,13)),Color.TRANSPARENT,power)
		h.rect(Rect2(cell+Vector2(24,4),Vector2(2,5)),power)
		if p.battery>0.: h.rect(Rect2(cell+Vector2(3,3),Vector2(maxf(1.,.17*p.battery),7)),power)
		h.canvas.draw_string(Ink.INDEX,at+Vector2(184,6),"%d%%"%floori(p.battery),HORIZONTAL_ALIGNMENT_RIGHT,41,17,power)
		if live:
			var a=area.position+Vector2(6,40)
			h.line(a,a+Vector2(245.*clampf(p.emf_until/6.,0.,1.),0),color,1.6)
		at.y+=42.
	if times.x>0.:
		aftermath(h,at,times.x,true)
		at.y+=42.
	if times.y>0.: aftermath(h,at,times.y,false)
