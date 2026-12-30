extends RefCounted
## The corridor is open before anyone takes the fourth receipt. The sheet
## on the public side is a single shared exhibit; the one inside the glass
## follows each witness separately. Neither sheet is an inventory slot.
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Hands=preload("res://scripts/campaign/physical_items.gd")
const Seam=preload("res://scripts/campaign/safe07_seam.gd")
const HOLD=1.19
const READY=2.51
const REACH=1.85
const THROAT=Vector3(0,1.158,-1.105)
const SLOT=Vector3(0,1.249,-1.117)
var original: Node3D
var duplicate: Node3D
var field: Area3D
var lamp: OmniLight3D
var travel=.0
var last=-INF

func fit(world,window: Node3D,stock):
	stock.piece("check_perforator",window,Vector3(0,1.041,-1.265))
	original=stock.piece("check_stub04",window,THROAT)
	duplicate=stock.piece("check_stub04",window)
	original.hide(); duplicate.hide()
	lamp=OmniLight3D.new()
	lamp.position=Vector3(-.377,1.989,-.945)
	lamp.light_color=Color("fff0dc")
	lamp.omni_range=1.57; lamp.light_energy=.0
	window.add_child(lamp)
	world.target(File.FOURTH,window.transform*SLOT,"04 窗 · 抽取退号存根",Vector3(.184,.271,.408))
	var target=world.targets[File.FOURTH]
	target["front"]=Vector3.LEFT
	target["reach"]=REACH
	field=target.area
	field.collision_layer=0

static func offered(s: Dictionary) -> bool:
	var entry=s.get("imprints",{}).get("refund",{})
	return not entry.has("claimed") and s.elapsed-entry.get("released",INF)>=READY

func sync(s: Dictionary):
	# The host may be three floors away from the player pulling the slip.
	var layer=4 if offered(s) else 0
	if field.collision_layer!=layer: field.collision_layer=layer

func hold(game,p,key: String,delta: float) -> bool:
	if key!=File.FOURTH: return false
	var s=game.state
	if not offered(s) or p.focus_blocked or p.monitor or p.station_latched or not Seam.member(game,p) or not game._near(p,key,REACH) or not Hands.aimed(p,field,REACH+.41):
		p.hold_progress=.0
		return true
	p.hold_progress+=delta
	if p.hold_progress<HOLD: return true
	p.hold_progress=.0
	p.station_latched=true
	s.imprints.refund["claimed"]=s.elapsed
	sync(s)
	if not File.evidence(game,key):
		game.log_event("04 窗退号存根",File.RECEIPT)
		game.notify_player(p.peer_id,File.RECEIPT,5.)
	return true

func display(game,p,record: Dictionary,age: float):
	var now=game.state.elapsed
	var gap=now-last
	last=now
	var taken=now-record.get("claimed",INF)
	var pull=.0
	if taken>=.0:
		pull=1.
	else:
		for member in game.players.values():
			if member.hold_key==File.FOURTH:
				pull=maxf(pull,smoothstep(.0,HOLD,member.hold_progress))
	# Let the rollers release the page if the player lets go. On a late
	# snapshot or re-entry use the current pose, never replay a stale take.
	travel=move_toward(travel,pull,4.3*gap) if gap>=0. and gap<.47 else pull
	if age<1.52:
		original.hide(); duplicate.hide(); lamp.light_energy=.0
		return
	var up=.39*smoothstep(1.52,1.786,age)+.32*smoothstep(1.912,2.148,age)+.29*smoothstep(2.201,READY,age)
	var tug=smoothstep(.0,.296,taken)
	lamp.light_energy=(.32+.38*up)*(1.-.42*tug)
	original.visible=taken<.296
	if original.visible:
		# Slide the page through the rollers at full scale. The unprinted
		# length sits behind a second face below the projecting sill.
		var base=THROAT+Vector3(0.,-.203,.074)*(1.-up)
		original.position=base+Vector3(.025,.119,.089)*travel+Vector3(.064,-.544,.203)*tug
		original.rotation=Vector3(-.351+.17*travel-.61*tug,.019*travel,.049*travel+.25*tug)
	var lift=smoothstep(.12,.91,travel)
	duplicate.visible=lift>.0
	if duplicate.visible:
		var side=clampf((p.position.z-field.position.z)*.64,-.475,.475)
		duplicate.position=Vector3(side*lift,.817+.728*lift,-1.495)
		duplicate.rotation.z=-.047*lift
	var imprint=game.world.imprint
	imprint.play(game,record.released+1.917,"spindle_return",field.position,-7.)
	if taken>=.0:
		imprint.play(game,record.claimed,"desk_paper",field.position,-1.5)
		imprint.play(game,record.claimed+.457,"case_clasp",field.position+Vector3.RIGHT*.589,-5.)
