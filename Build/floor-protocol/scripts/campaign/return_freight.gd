extends "res://scripts/campaign/guest_stage.gd"
## A return choice, not another passenger slot. The carton lives only
## at the open door. A carbon copy turns up after the aisle is clear.
const Porter=preload("res://scripts/campaign/printed_porter.gd")
const ENDS=preload("res://scripts/campaign/last_passenger.gd").LAST
const STOP=preload("res://scripts/campaign/five_day_train_departure.gd").DURATION
const END_SLIP=ENDS+.65
const SEAL=Color("9d261a")
const COAL=Color("291a13")
var guest
var receipt
var passenger
var origin
var ink
var booked
var stamp
var light
var readers={}
var phase=-1
var first=true

static func active(f) -> bool:
	if not f.done.has("medical") or not f.done.has("train"): return false
	var s=f.world.get("evacuation",{})
	if s.is_empty() or s.get("arrived",false): return false
	if not s.get("boarded",false): return true
	# The carriage clock stops while each passenger reads their station.
	# Waiting for the final arrival here would leave a hand in that view.
	var seconds=float(s.get("ride_seconds",0.))
	return seconds>=END_SLIP and seconds<STOP

# The train dispatches automatically as the last player steps inside.
# Keep the entire exchange on the platform side of that handoff.
static func address(e) -> Vector3:
	return e.entry+Vector3(.217,-.026,-.368)

static func at_door(e,p) -> bool:
	var v=p.global_position-e.c.ORIGIN-e.entry
	return present_body(p) and v.z>-.24 and absf(v.x)<2.27 and v.z<4.1 and absf(v.y)<.65

func refusal(p,label: Vector3,now: float) -> bool:
	# A glance aside isn't a refusal. Look straight at the label, shake
	# across both sides in either order, then come back to the same face.
	var v=label-eye(p)
	v.y=0.
	var angle=look(p).cross(v.normalized()).y
	var id=p.peer_id
	var r=readers.get(id,{})
	if r.is_empty() or r.body!=p or now-r.at>3.4 or r.feet.distance_to(p.global_position)>.42:
		readers.erase(id)
		if absf(angle)<.144:
			readers[id]={"body":p,"at":now,"feet":p.global_position,"side":0,"both":false}
		return false
	if r.side==0:
		if absf(angle)>.205:
			r.side=signf(angle)
			r.at=now
	elif not r.both:
		if angle*r.side<-.205: r.both=true
	else:
		return absf(angle)<.14
	return false

static func scan(model) -> String:
	var found=[]
	for key in ["box_guest","hungry_table","load","tram"]:
		if model.has_fact("five_"+key): found.append(key)
	if found.has("box_guest") and found.has("hungry_table"): return "101 第二联   /   加座单"
	if found.has("box_guest"): return "槐荫驿站   /   101 第二联"
	if found.has("hungry_table"): return "最后一炉   /   加座单"
	if found.has("load"): return "单人井笼   /   超载"
	if found.has("tram"): return "浅水桥   /   临时停靠"
	return "槐荫驿站   /   101"

func tick(w,_dt: float):
	var e=w.evacuation
	var c=w.c
	var now=c.model.data.five_day.event_seconds
	var train=e.state()
	if train.boarded:
		if shared.is_empty():
			shared={"late":true,"proof":scan(c.model),"refused":c.model.has_fact("five_returned"),"count":train.manifest.size()}
		return
	if shared.get("tag",-1.)>=0. or c.model.has_fact("five_returned"): return
	var pos=c.ORIGIN+address(e)+Vector3.UP*1.07
	var watching=[]
	for p in c.game.players.values():
		if not at_door(e,p): continue
		if shared.is_empty():
			shared={"late":false,"at":now,"seen":-1.,"tag":-1.}
		if not sees(c,p,pos,4.67,.705): continue
		if shared.seen<0. and look(p).dot(eye(p).direction_to(pos))>.84: shared.seen=now
		if shared.seen<0. or now-shared.seen<.82: continue
		watching.append(p.peer_id)
		if not refusal(p,pos,now): continue
		shared.tag=now
		readers.clear()
		remember(w,"returned","车门槛 · 拒收","开门时，101 的箱子已经到了。我朝它摇了摇头。面单往上一翻，底下那只眼睛又看了我一会儿。")
		return
	for id in readers.keys():
		if id not in watching: readers.erase(id)

func guide(c,s: Dictionary) -> Array:
	if s.late or s.tag>=0. or c.public.five_day.event_seconds-s.at>12.: return []
	var p=c.game.local_player
	if not at_door(c.five_day.evacuation,p): return []
	if s.seen<0.: return ["101 · 到付","车门口已经有一件行李。","看看箱子，或照常登车"]
	return ["101 · 拒收","面单上写着「随行壹人」。","想拒收，就在车门外对它摇头"]

func ticket():
	receipt=branch(self,Vector3.ZERO)
	var b=Meshwork.new()
	b.box(Vector3.ZERO,Vector3(.191,.152,.001),Color("f2e6c9"))
	for i in 20:
		b.box(Vector3(i*.0094-.0893,.077,0.),Vector3(.006,.004,.0007),Color("decca4"))
	for i in 16:
		b.box(Vector3(.046+i*.00247,-.054,.0006),Vector3(.00085+.00134*absf(sin(i*5.41)),.021,.0003),COAL)
	for top in [-.037,.016,.044,.068]:
		b.box(Vector3(0.,top,.0006),Vector3(.172,.0014,.0003),SEAL)
	for side in [-1,1]:
		b.box(Vector3(side*.086,.015,.0006),Vector3(.0014,.105,.0003),SEAL)
		for i in 11:
			b.box(Vector3(side*.091,.064-.013*i,.00061),Vector3(.003,.005,.0004),Color("715440"))
	prop(b,receipt,"Stub")
	var fit=Fit.new()
	origin=Porter.label(fit,receipt,Vector3(0.,.055,.001),"",.012,COAL)
	ink=Porter.label(fit,receipt,Vector3(0.,.03,.001),"",.016,COAL)
	passenger=Porter.label(fit,receipt,Vector3(0.,-.009,.001),"",.022,SEAL)
	booked=Porter.label(fit,receipt,Vector3(-.028,-.054,.001),"",.012,COAL)
	stamp=branch(receipt,Vector3(.041,-.029,.003))
	var m=Meshwork.new()
	for side in [-1.,1.]:
		m.box(Vector3(0.,.017*side,0.),Vector3(.073,.002,.0003),SEAL)
		m.box(Vector3(.036*side,0.,0.),Vector3(.002,.035,.0003),SEAL)
	prop(m,stamp,"Chop")
	Porter.label(fit,stamp,Vector3(0.,0.,.0004),"原路退回",.014,SEAL)
	stamp.rotation.z=.24
	var wrist=Hand.new()
	receipt.add_child(wrist)
	wrist.position=Vector3(.066,-.122,-.024)
	wrist.scale=Vector3.ONE*.79
	wrist.rotation=Vector3(-.51,.0,.29)
	wrist.reach(1.,.65,.8,.67)
	wrist.flesh.set_shader_parameter("ambient",.41)
	light=fit.light(receipt,Vector3(-.049,.003,.15),Color("ffdaa1"),.48,.316)
	fit.free()

# The second appearance follows the medical handover and the person
# in the aisle; a late join sees only the ongoing part of the stamp.
func present_ticket(w,s,train):
	var p=w.c.game.local_player
	if not is_instance_valid(p) or not is_instance_valid(p.camera) or not p.camera.current:
		hide()
		return
	var age=train.ride_seconds-END_SLIP
	if not is_instance_valid(receipt):
		ticket()
		origin.text=s.proof
		ink.text="登记 %d 人  ·  行李壹件"%s.count
		passenger.text="随行壹人"
		booked.text="101    无人签收" if s.refused else "101    已随车"
		if age<.55: w.c.game.sound.effect("other_stub",-18)
	var up=smoothstep(.0,.53,age)*(1.-smoothstep(3.91,4.65,age))
	var seal=smoothstep(1.36,1.61,age)
	var click=exp(-pow((age-1.7)*8.9,2.)) if s.refused else 0.
	stamp.visible=s.refused and seal>.012
	stamp.scale=Vector3.ONE*maxf(.01,seal)
	if stamp.visible and first:
		first=false
		if age<2.1: w.c.game.sound.effect("other_stamp",-21)
	if not s.refused and age>1.67: passenger.text="共  %d  人"%(s.count+1)
	var offset=Vector3(.091,-.111-.32*(1.-up)+.006*click,-.409)
	var roll=Vector3(-.37-.73*(1.-up)+click*.17,-.16,.102+.01*sin(age*3.))
	receipt.global_transform=p.camera.global_transform*Transform3D(Basis.from_euler(roll),offset)
	light.light_energy=.38*up

func sample(w,s: Dictionary,_dt: float):
	var e=w.evacuation
	var train=w.c.public.five_day.world.evacuation
	if s.late!=bool(train.boarded):
		hide()
		return
	if s.late:
		present_ticket(w,s,train)
		return
	if not is_instance_valid(guest):
		guest=Porter.new()
		add_child(guest)
		guest.build()
		guest.position=address(e)
	var age=time-s.at
	var seen=time-s.seen if s.seen>=0. else -1.
	var returned=time-s.tag if s.tag>=0. else -1.
	var awake=smoothstep(.15,1.49,seen)
	var focus=Vector3(0.,1.37,.91)
	var p=w.c.game.local_player
	if is_instance_valid(p): focus=guest.to_local(eye(p))
	guest.pose(time,awake,returned,focus)
	var near=1.
	if is_instance_valid(p):
		var delta=p.global_position-guest.global_position
		near=smoothstep(.21,.81,Vector2(delta.x,delta.z).length())*smoothstep(-.27,.26,delta.z)
	guest.scale=Vector3.ONE*maxf(.004,1.26*near*smoothstep(0.,.36,age))
	if returned>.23 and phase!=3:
		if returned<.76: w.c.game.sound.spatial("other_stamp",guest.global_position+Vector3.UP*.92,-16)
		phase=3
	elif phase<1 and seen>=0.:
		if seen<.61: w.c.game.sound.spatial("other_freight",guest.global_position+Vector3.UP*.37,-16)
		phase=1
	elif phase<0:
		if age<1.47: w.c.game.sound.spatial("other_inside",guest.global_position,-15)
		phase=0
