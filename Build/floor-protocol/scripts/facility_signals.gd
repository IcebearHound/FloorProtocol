extends RefCounted
## The badges on the landing are the same four pictograms used in play.
## Only the two rules actually drawn for the shift appear on the wall.
const Pad=preload("res://scripts/pad_caps.gd")
const Quiet=preload("res://scripts/facility_quiet.gd")
static var painted={}
const LABELS={"bell":["二次铃响","走廊止步"],"light":["走廊黄灯","关闭手电"],"quiet":["静默时段","避免噪音"],"crouch":["红框通道","低姿通过"]}
const PATHS={
	"bell":'M7 23h18l-2-4v-6a7 7 0 0 0-14 0v6z M14 27q2 3 4 0 M16 3v3 M3 13q0-5 3-8 M29 13q0-5-3-8',
	"light":'M6 20l6 6-4 4-6-6z M10 24l6-6 5-1 2-2-7-7-2 2-1 5-6 6 M21 4l-1 3 M26 6l-3 3 M28 11l-3 1 M4 4l24 24',
	"quiet":'M5 12h5l7-6v20l-7-6H5z M21 12l8 8 M21 20l8-8',
	"crouch":'M3 13V4h26v9 M21 13a3 3 0 1 0 0-.1 M15 12l-6 8 8 1-4 7h5 M15 12l2 5h7 M9 20l-2 7H3'
}
const SAFE=Color("91e2cd")
const WAIT=Color("ffcb87")
const STOP=Color("ff8465")

static func icon(key: String) -> Texture2D:
	var im=Image.new()
	im.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="96" height="96"><path d="%s" fill="none" stroke="white" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.35"/></svg>'%PATHS[key])
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

static func signals(g,p) -> Array:
	var s=g.state; var alerts=[]
	if g.director.Car.aboard(s,p): return alerts
	var phase=fmod(float(s.elapsed),48.)
	if (s.rules.has("bell") and phase>=36 and phase<44) or g.is_yellow():
		var room=g.world.layout.at(p.position)
		var hall=room.hall
		if g.is_yellow() and hall:
			var on=p.effective_flashlight()
			alerts.append(["light","F   关闭手电" if on else "黄灯",STOP if on and phase>=32. else WAIT if on else SAFE,39.-phase,9.])
		if s.rules.has("bell") and phase>=36 and phase<44 and not (room.id=="elevator" and g.director.Car.called(s)):
			var pending=phase<40
			var moving=Vector2(p.velocity.x,p.velocity.z).length()>.35
			var title="准备停步" if pending else "保持静止"
			if not hall: title="走廊即将限行" if pending else "暂留室内"
			var color=WAIT if pending else STOP if hall and moving else SAFE
			alerts.append(["bell",title,color,(40. if pending else 44.)-phase,4.])
	if s.rules.has("crouch") and p.position.distance_to(g.world.layout.GATE)<3.9:
		alerts.append(["crouch","低姿通过" if p.crouching else "Ctrl   蹲下",SAFE if p.crouching else WAIT,0.,0.])
	if Quiet.active(s):
		var source=p.quiet_rule.cue
		var title=LABELS.quiet[1] if source.is_empty() else "%s 暴露%d"%[source,floori(p.exposure)]
		var left=Quiet.PERIOD-fmod(float(s.elapsed),Quiet.PERIOD)
		alerts.append(["quiet",title,WAIT if source.is_empty() else STOP,left,Quiet.PERIOD-Quiet.START])
	return alerts

static func draw(h,g,p):
	var landing=g.campaign.facility_story
	if not is_instance_valid(landing) or not is_instance_valid(landing.landing): return
	paint(h,p,signals(g,p),landing.landing.icons)

# Standalone shifts have no campaign landing. Show the same warning signs
# for the first six seconds, then only display live warnings.
static func shift(h,g,p):
	var alerts=signals(g,p)
	var intro=alerts.is_empty() and g.state.elapsed<6.
	if intro:
		for key in g.state.rules:
			alerts.append([key,"定时静默" if key=="quiet" else LABELS[key][1],WAIT,0.,0.])
	for a in alerts:
		if not painted.has(a[0]): painted[a[0]]=icon(a[0])
	paint(h,p,alerts,painted,intro)

static func paint(h,p,alerts: Array,icons: Dictionary,intro=false):
	if alerts.is_empty(): return
	var x=724-alerts.size()*111
	for a in alerts:
		var at=Vector2(x+28,62); var color=a[2]
		var panel=Rect2(x,36,214,52)
		h.rect(panel,Color("0a1014eb"))
		h.rect(Rect2(x,86,214,2),Color(color,.55))
		h.canvas.draw_arc(at,20.,0,TAU,36,Color("434743"),2.,true)
		if a[4]>0: h.canvas.draw_arc(at,20.,-PI/2,-PI/2+TAU*a[3]/a[4],36,color,2.35,true)
		h.canvas.draw_texture_rect(icons[a[0]],Rect2(at-Vector2(13,13),Vector2(26,26)),false,color)
		# In a chase the bearing already gives the input. Keep the location
		# and the rule's own countdown, never two copies of the same key.
		var key="Ctrl" if a[0]=="crouch" and not p.crouching else "F" if a[0]=="light" and p.effective_flashlight() else ""
		if intro or key.is_empty() or key==h.pursuit_key:
			h.text(Vector2(x+56,69),a[1] if intro or key.is_empty() else LABELS[a[0]][0],17,color)
		else:
			var width=44 if key=="Ctrl" else 24
			if not Pad.draw(h.canvas,Rect2(x+56,49,width,26),key,color,true):
				h.rect(Rect2(x+56,49,width,26),color)
				h.canvas.draw_string(h.font,Vector2(x+56,68),key,HORIZONTAL_ALIGNMENT_CENTER,width,17,Color("111719"))
			h.text(Vector2(x+63+width,69),"蹲下" if key=="Ctrl" else "关手电",17,color)
		if a[4]>0:
			h.line(Vector2(x+171,52),Vector2(x+171,72),Color(color,.44))
			h.canvas.draw_string(preload("res://assets/fonts/Oswald-Variable.ttf"),Vector2(x+172,70),"%02d"%ceili(a[3]),HORIZONTAL_ALIGNMENT_CENTER,40,20,color)
		x+=222
