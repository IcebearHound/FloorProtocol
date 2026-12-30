extends "res://scripts/campaign/guest_stage.gd"
## D1-03. Two taps are an invitation. The third needs somebody looking
## at the lamp. Reading the inside of the folded slip is a separate act.
const Lamp=preload("res://scripts/campaign/night_post_lamp.gd")
const LEFT=Vector3(-.139,.158,.047)
const HINGE=Vector3(.091,.16,-.095)
const GLASS=LEFT+Vector3.UP*.14
const INK=HINGE+Vector3.UP*.121
const FIRST=.36
const SECOND=.76
const STRIKE=.19
var lamp: Lamp
var receipt: Node3D
var palm: Hand
var stamp: Label3D
var reader
var dwell=0.
var previous=-1.
var struck=false

static func active(f) -> bool:
	return f.world.get("cargo",{}).get("stored",false)

func watching(w,at: Vector3,reading: bool,dt: float) -> bool:
	var c=w.c
	var witness=null
	for p in c.game.players.values():
		if not is_instance_valid(p) or p.focus_blocked or (p.local and c.game.ui_block): continue
		if reading and eye(p).z<=at.z+.08: continue
		if sees(c,p,at,2.25 if reading else 3.2,.957 if reading else .91):
			witness=p
			if p==reader: break
	if reader!=witness:
		dwell=0.
		reader=witness
	if not is_instance_valid(reader): return false
	dwell+=dt
	return dwell>=(.52 if reading else .26)

func tick(w,dt: float):
	var c=w.c
	var f=c.model.data.five_day
	var now=float(f.event_seconds)
	var taken=f.done.has("open")
	if shared.is_empty():
		# Restore the same fold on a reload. Late peers get this clock from
		# the ordinary guest snapshot, not from their own camera or bag.
		shared={"at":float(f.world.cargo.get("post_at",-1.)),"off":0. if taken else -1.}
	if taken:
		if shared.off<0.: shared.off=now
		return
	if now<1.23 or c.model.has_fact("five_night_post"): return
	var table=w.station_target("parcel_shelf")
	if not is_instance_valid(table): return
	var reading=shared.at>=0.
	if reading and now-shared.at<.58: return
	var at=table.global_position+Basis(Vector3.UP,-.054)*(INK if reading else GLASS)
	if not watching(w,at,reading,dt): return
	if not reading:
		shared.at=now
		f.world.cargo["post_at"]=now
		dwell=0.
		return
	remember(w,"night_post","槐荫夜邮 · 101 取件联","驿站的牌子写着「灯留本站」。我明明只抱走了纸箱。\n灯下那张单子，取件码还是 "+str(f.codes.parcel)+"。取件人：张女士。内件品名：代领人。")

func mount(w):
	lamp=Lamp.new()
	add_child(lamp)
	lamp.position=LEFT
	palm=Hand.new()
	lamp.add_child(palm)
	palm.scale=Vector3(.245,.217,.135)
	palm.flesh.set_shader_parameter("stain",Color("361e17"))
	palm.flesh.set_shader_parameter("cuff",-.042)
	receipt=branch(self,HINGE)
	receipt.name="CollectionSlip"
	var kit=Fit.new()
	var red=Color("8c2017")
	var ink=Color("292620")
	kit.plate(receipt,Vector3(0,.116,0),Vector3(.286,.232,.002),Color("f5e7c4"))
	for y in [.012,.063,.175,.218]:
		kit.plate(receipt,Vector3(0,y,.0013),Vector3(.265,.002,.0005),red)
	for side in [-1,1]:
		kit.plate(receipt,Vector3(side*.132,.115,.0013),Vector3(.002,.206,.0005),red)
	kit.print_on(receipt,Vector3(0,.197,.002),"取件人　张女士",.028,ink)
	kit.print_on(receipt,Vector3(0,.15,.002),"内 件 品 名",.024,ink)
	kit.print_on(receipt,Vector3(0,.099,.002),"代 领 人",.059,red)
	var code=kit.print_on(receipt,Vector3(0,.037,.002),"取件码  "+str(w.c.public.five_day.codes.parcel),.029,ink)
	code.name="PickupCode"
	stamp=kit.print_on(receipt,Vector3(.094,.151,.003),"",.031,red)
	stamp.rotation.z=.24
	kit.free()

func sample(w,s: Dictionary,_dt: float):
	# Stay in the original sealed parcel's frame. No pickup area, spare
	# box, light in the player's hand or collision in front of the seal.
	if not is_instance_valid(w.parcel):
		hide()
		return
	if get_parent()!=w.parcel: reparent(w.parcel,false)
	var age=time-s.at if s.at>=0. else -1.
	var cooling=time-s.off if s.off>=0. else -1.
	var audio=w.c.game.sound
	if previous>=0. and time>previous:
		for tap in [FIRST,SECOND]:
			if previous<tap and time>=tap and time-tap<.32:
				audio.spatial("rain_tap",lamp.pool.global_position,-14.)
		if s.off>0. and previous<s.off+.34 and cooling>=.34 and cooling<.66:
			lamp.snuff(audio)
	if not struck and age>=0.:
		# The recorded impact follows the intake of air by .17 seconds.
		if previous>=0. and age<STRIKE: audio.spatial("other_stamp",lamp.pool.global_position,-10.)
		struck=true
	previous=maxf(previous,time)
	var spark=smoothstep(FIRST,FIRST+.08,time)*(1.-smoothstep(FIRST+.09,FIRST+.25,time))
	var burn=smoothstep(SECOND,SECOND+.16,time)
	var blow=smoothstep(.1,STRIKE,age)*(1.-smoothstep(STRIKE,.49,age))
	var lift=.32*smoothstep(SECOND,1.36,time)+.68*smoothstep(.0,.27,age)
	var heat=.52*spark+burn*(.94+.06*sin(13.*time)+.04*sin(21.*time))+1.45*blow
	lamp.pose(lift*(1.-smoothstep(.0,.34,cooling)),heat*(1.-smoothstep(.0,.12,cooling)),.18+.16*sin(time*3.)+blow)
	# A palm flattens against the *inside* of the chimney. The paper was
	# face down on the lid; it springs past vertical, then settles back.
	var press=smoothstep(.1,STRIKE,age)*(1.-smoothstep(1.35,2.14,age))
	palm.visible=press>.01 and cooling<0.
	if palm.visible:
		palm.position=Vector3(.004,.062+.013*press,.01+.012*press)
		palm.reach(time,.81-.73*press,.94)
	var flip=smoothstep(STRIKE,STRIKE+.31,age)
	var bounce=maxf(0.,age-STRIKE-.31)
	receipt.rotation.x=lerpf(PI*.5,-.245,flip)-.18*sin(bounce*21.)*exp(-6.8*bounce)
	# The person outside never collected anything through a locked door.
	var done=w.c.public.five_day.done
	stamp.text="已取" if done.has("open") else ("未取" if done.has("refuse") else "")
