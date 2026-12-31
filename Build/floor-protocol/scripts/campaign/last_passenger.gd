extends Control
## The figure at the gate was never in the manifest. Its progress, like
## the carriage, uses only host ride time. One glance catches him. The
## retreat then plays on its own; missing it never locks the ending.
const Ink=preload("res://scripts/registry_skin.gd")
const Fare=preload("res://scripts/campaign/river_fare.gd")
const Cutter=preload("res://scripts/campaign/cutters_turn.gd")
const Seat=preload("res://scripts/campaign/train_seat_pose.gd")
const FIRST=11.6
const LAST=29.5
const HOLD=1.65
# Keep the old save range. The punch animation, not the gaze, takes 3 s.
const PUNCH_TIME=3.15
const AMBER=Color("ffbd79")
const MINT=Color("a5dac8")
var previous=-1.
var previous_step=-1
var cleared=false
var glow: OmniLight3D
var spill: OmniLight3D
var voice: AudioStreamPlayer3D
var progress=0.
var matched=false
var invited=false
var returned=false
var peek=""
var cutter
var angle=0.
var party=0
var arrival=0.
var waiting=0

static func valid(s: Dictionary) -> bool:
	if not s.has("watch"): return true
	var watch=s.watch
	if not watch is Dictionary or not s.get("boarded",false): return false
	for k in ["near","held","gone"]:
		var x=watch.get(k)
		if not (x is float or x is int) or not is_finite(x): return false
	return watch.near>=0 and watch.near<=1 and watch.held>=0 and watch.held<=HOLD and (watch.gone==-1 or watch.gone>=FIRST and watch.gone<=float(s.get("ride_seconds",0.)))

static func feet(e,s: Dictionary) -> Vector3:
	var pt=e.interior.get_center()
	var fraction=float(s.get("watch",{}).get("near",0.))
	# Stay between the longitudinal benches, clear of the handrail posts.
	pt.y=e.entry.y
	if Fare.sent(s):
		var steps=Cutter.retreat(float(s.get("watch",{}).get("held",0.))/HOLD)
		# His feet slide like the boat: one step away at each notch.
		pt.z+=.19
		pt.x+=lerpf(-.39,-3.61,steps)
	else:
		pt.z+=.14+.31*sin(PI*fraction)
		pt.x+=lerpf(-.87,2.14,fraction) if s.get("line",{}).get("invited",false) else lerpf(-4.38,-3.5,fraction)
	return pt+Vector3(e.travel(s),0,0)

static func gaze(p) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)

static func direction(p,target: Vector3,row: Dictionary={}) -> Vector3:
	var eye:=Seat.eye(p.yaw-p.rotation.y,p.pitch,smoothstep(0.,1.,row.get("rise",0.)))
	return (target-p.to_global(eye)).normalized()

static func tick(e,s: Dictionary,dt: float):
	var t=float(s.ride_seconds)
	if t<FIRST or t>=LAST: return
	if not s.has("watch"):
		var close=s.has("knock_at") and not Fare.sent(s)
		s.watch={"near":.58 if close else 0.,"held":0.,"gone":-1.}
	var a=s.watch
	if a.gone>=0.: return
	var face=e.c.ORIGIN+feet(e,s)+Vector3.UP*1.56
	var held=false
	for id in e.c.game.players:
		var p=e.c.game.players[id]
		if id!=1 and not e.c.ready_peers.has(id): continue
		if not s.seats.has(e.c.member_tokens.get(id,"")) or p.downed: continue
		if gaze(p).dot(direction(p,face,s.get("walkers",{}).get(e.c.member_tokens[id],{})))>.958:
			held=true
			break
	if held or a.held>0.:
		var duration=PUNCH_TIME if Fare.sent(s) else .58
		a.held=minf(HOLD,a.held+dt*HOLD/duration)
		if a.held>=HOLD: a.gone=t
	elif not Fare.sent(s):
		a.near=minf(1.,a.near+dt/10.8)

func mount(e):
	mouse_filter=MOUSE_FILTER_IGNORE
	e.c.crosshair.get_parent().add_child(self)
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	offset_left=-157; offset_right=157; offset_top=-181; offset_bottom=-119
	glow=e.transfer.light(e.train_frame,Vector3.ZERO,Color("c67343"),0.,2.76)
	spill=e.transfer.light(e.train_frame,Vector3.ZERO,Color("8ad1c6"),0.,2.24)
	voice=AudioStreamPlayer3D.new(); e.train_frame.add_child(voice)
	voice.stream=preload("res://assets/five-day/authored/platform-aboard.wav")
	voice.bus="SFX"; voice.pitch_scale=.82; voice.unit_size=3.; voice.volume_db=-7.

func sync(e,s: Dictionary):
	var c=e.c
	var t=float(s.ride_seconds)
	var a=s.get("watch",{})
	var player=c.game.local_player
	var figure=e.route.phantom
	var at=feet(e,s)
	var gone=float(a.get("gone",-1.))
	var end=gone if gone>=0. else LAST
	var close=float(a.get("near",0.))
	invited=s.get("line",{}).get("invited",false)
	returned=Fare.sent(s)
	if returned and not is_instance_valid(cutter):
		cutter=Cutter.new()
		cutter.install(figure)
	var in_view=t>=FIRST and t<end
	figure.visible=in_view
	party=s.manifest.size()
	waiting=s.get("waiting",[]).size()
	visible=not c.paused and not c.panel.visible and c.actions.talking.is_empty() and (waiting>0 or (t>=FIRST+.48 and t<end+1.55))
	matched=gone>=0.
	arrival=t-end
	progress=clampf(float(a.get("held",0.))/HOLD,0.,1.)
	if is_instance_valid(cutter): cutter.present(returned and in_view,t-FIRST,progress,c.paused or waiting>0)
	var here=c.ORIGIN+at
	var lamps=e.transfer.ceiling
	for i in lamps.size():
		var offset=(lamps.size()-1-i if returned else i)*.33
		var shade=smoothstep(9.8+i*.55,10.26+i*.55,t)*(1.-smoothstep(end+offset,end+.55+offset,t))
		var scale=lerpf(1.,.07,shade)
		lamps[i].bulb.light_energy=.78*scale
		lamps[i].strip.emission_energy_multiplier=1.2*scale
		if previous>=0. and previous<10.+i*.55 and t>=10.+i*.55: c.game.sound.spatial("switch",lamps[i].bulb.global_position,-12)
	var reveal=smoothstep(FIRST,FIRST+.56,t) if in_view else 0.
	glow.light_energy=(.54+.31*progress)*reveal
	spill.light_energy=2.07*reveal
	if in_view:
		if is_instance_valid(player):
			var look=gaze(player)
			var diff=direction(player,here+Vector3.UP*1.56,s.get("walkers",{}).get(e.identity(c.public,player.peer_id),{}))
			angle=atan2(look.cross(diff).y,look.dot(diff))
			peek=""
			if progress<=0. and absf(angle)<1.4 and player.study.phase==0. and player.study.allowed(player):
				var pad=c.game.field_pad
				peek="LT  细看" if is_instance_valid(pad) and pad.pad>=0 else "中键  放大"
		figure.position=at
		if not returned and progress>0.:
			figure.position.x-=smoothstep(.12,1.,progress)*1.46
		figure.rotation=Vector3(0.,1.56-close*.58,.088+.07*close)
		figure.moving=not returned and progress<=0. and close<1. and waiting==0
		# The live aisle fitting behind his shoulder picks out the head;
		# looking directly at him brings out the face, not an outline HUD.
		spill.global_position=here+Vector3(-.48,1.69,.32)
		glow.global_position=here+Vector3(.73,1.33,-.31)
		voice.global_position=here+Vector3.UP*1.36
		if previous>=0. and previous<FIRST:
			if invited: voice.play()
			if s.has("knock_at"): c.game.sound.spatial("door_pound",here+Vector3.UP,-7)
		var index=int(close*(8. if invited else 3.))
		if not returned and index!=previous_step and previous>=0.: c.game.sound.spatial("step_heavy",here,-7 if invited else -13)
		previous_step=index
	elif t>=end and not cleared:
		cleared=true
		voice.stop()
		if returned and matched and previous>=FIRST and previous<end:
			voice.stream=preload("res://assets/after_hours/berth_steam.wav")
			voice.volume_db=-10.
			voice.pitch_scale=1.
			voice.play()
		elif previous>=0.: c.game.sound.spatial("switch" if matched else "step_scrape",here+Vector3.UP,-8)
	voice.stream_paused=c.paused or waiting>0
	previous=t
	if visible: queue_redraw()

func _draw():
	var after=arrival>=0.
	var col=MINT if matched or progress>0. else AMBER
	var mid=Vector2(33,31)
	var fade=1.-smoothstep(.84,1.54,arrival) if waiting==0 else 1.
	modulate.a=fade
	draw_rect(Rect2(Vector2.ZERO,size),Color("080e10df"))
	draw_rect(Rect2(0,0,3,size.y),col)
	if waiting>0:
		draw_arc(mid,12,-1.,4.,24,AMBER,2.,true)
		draw_string(Ink.BODY,Vector2(64,39),"等待队友重连",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
		draw_string(Ink.INDEX,Vector2(242,40),"%d / %d"%[party-waiting,party],HORIZONTAL_ALIGNMENT_LEFT,-1,23,AMBER)
		return
	if not after:
		if peek!="":
			draw_rect(Rect2(96,-36,122,35),Color("080e10df"))
			draw_string(Ink.BODY,Vector2(96,-12),peek,HORIZONTAL_ALIGNMENT_CENTER,122,18,Ink.INK)
		var iris=mid+Vector2(clampf(-angle*10.,-6.,6.),0)
		for side in [-1,1]:
			var arc=PackedVector2Array()
			for i in 21: arc.append(mid+Vector2(i*1.6-16,side*9.*sin(PI*i/20.)))
			draw_polyline(arc,col,1.8,true)
		draw_circle(iris,4.,col,true,-1,true)
		draw_arc(mid,23,-PI*.5,PI*1.5,48,Color(col,.17),2.,true)
		if progress>0.: draw_circle(mid,23,Color(col,.2),true,-1,true)
	else:
		draw_line(mid+Vector2(-14,0),mid+Vector2(14,0),col,2.)
	var title="回头找脚步声" if progress<=0. else "他看见你了"
	if after: title="脚步停了" if matched else "脚步还在响"
	if returned:
		if after: title="他收班了" if matched else "他还在等"
		elif progress>0.: title="他在剪票"
	draw_string(Ink.BODY,Vector2(70,39),title,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Ink.INK)
	draw_line(Vector2(208,15),Vector2(208,47),Color(Ink.MUTED,.33),1.)
	if returned:
		var punched=Cutter.count_at(progress)
		for i in 3:
			var at=Vector2(234+i*26,31)
			if i<punched: draw_circle(at,6.,MINT,true,-1,true)
			else: draw_arc(at,6.,0.,TAU,21,Color(AMBER,.83),1.5,true)
		return
	draw_string(Ink.INDEX,Vector2(227,40),"%02d"%party,HORIZONTAL_ALIGNMENT_LEFT,-1,26,Ink.INK)
	if not matched: draw_string(Ink.INDEX,Vector2(263,40),"+1",HORIZONTAL_ALIGNMENT_LEFT,-1,26,AMBER)
