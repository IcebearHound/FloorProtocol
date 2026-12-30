extends RefCounted
## One occupied chart, two admissions. The curtain's mechanism is silent
## after seeking a save; a transfer requires both rooms to be unwatched.
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const HALL=Rect2(18.,-16.,21.,12.)
const BEDS=[Vector3(37.193,-4.2,-14.251),Vector3(37.193,-4.2,-8.251)]
# Nursing station → observation corridor → clean lobby → bed.
# X, centre line in Z (0 follows the bed), half width, sill.
const PANES=[[27.,-11.5,3.108,.973],[30.,0.,1.046,.948],[33.,0.,1.046,.948]]
const CALL=Vector3(-.721,1.321,.286)
const OPEN=.43
const CLEAR=.696
const CLOSED=3.254
var rooms=[]
var active=false
var partition: Node3D
var relay

static func cut(index: int):
	return Press.tile([0,768,1536],[0,512,1024],index)

func install(map: Node3D,world):
	partition=map.get_node("Areas/B2")
	var details=partition.get_node("Details")
	for i in BEDS.size():
		var key="ward_%d_"%(i+1)
		var bed=details.get_node(key+"frame")
		var wall=details.get_node(key+"head")
		var pulse=details.get_node(key+"pulse").find_child("LS_AtrPulse",true,false)
		var quilt=details.get_node(key+"linen").find_child("LS_Cotton",true,false)
		var trace=ShaderMaterial.new()
		trace.shader=preload("res://shaders/check_pulse.gdshader")
		trace.set_shader_parameter("phosphor",pulse.material_override.get_shader_parameter("stock"))
		pulse.material_override=trace
		var skin=ShaderMaterial.new()
		skin.shader=preload("res://shaders/check_vacancy.gdshader")
		skin.set_shader_parameter("transfer",quilt.material_override.get_shader_parameter("stock"))
		quilt.material_override=skin
		quilt.extra_cull_margin=.43
		var circuit: Dictionary={}
		for branch in world.fixtures:
			if branch.level==2 and branch.light.get_meta("circuit")=="bed" and branch.where.distance_to(wall.global_position+Vector3.UP*2.171)<.97:
				circuit=branch
				break
		var call=Mount.light(wall,CALL,Color("ff451e"),.78,0.)
		var drape=details.get_node(key+"curtain")
		drape.scale.x=OPEN
		var slip=Press.face(bed,Vector3(-.261,.643,1.048),Vector2(.227,.151),"bed_card",cut(i))
		rooms.append({"drape":drape,"lamp":circuit,"call":call,"sheet":skin,"trace":trace,"slip":slip,"admitted":false})

static func sees(game,p,point: Vector3) -> bool:
	# A physically solid pane blocks ordinary ray tests. Test every reveal
	# along the same ray, then raycast as far as the *first* sheet of glass:
	# no sightings through the corner of an anteroom or through a desk.
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	for focus in [point+Vector3(-.294,1.094,0),point+Vector3(1.07,1.781,.675)]:
		if game.director.observing(p,focus-Vector3.UP*1.55): return true
		if eye.x>=33.: continue
		var nearest=focus
		var aligned=true
		for panel in PANES:
			if eye.x>=panel[0]: continue
			var spot=eye.lerp(focus,(panel[0]-eye.x)/(focus.x-eye.x))
			var z=point.z if panel[1]==0. else panel[1]
			if absf(spot.z-z)>panel[2] or spot.y<panel[3]-L.RISE or spot.y>2.36-L.RISE:
				aligned=false
				break
			if nearest==focus:
				nearest=eye.lerp(focus,(panel[0]-.139-eye.x)/(focus.x-eye.x))
		if aligned and game.director.observing(p,nearest-Vector3.UP*1.55): return true
	return false

func tick(game):
	var s=game.state
	var book=s.imprints
	if book.has("bed_return") or s.get("elevator_called",false): return
	var first=book.get("first_bed",-1)
	if s.elapsed<book.get("until",0.): return
	var witness
	var watching=0
	for p in game.players.values():
		if not Cues.awake(s,p) or absf(p.position.y+L.RISE)>.714 or not HALL.has_point(Vector2(p.position.x,p.position.z)): continue
		if Cues.calm(s,p): witness=p
		for i in BEDS.size():
			if not sees(game,p,BEDS[i]): continue
			if first<0 and witness==p and p.position.x<33.:
				book.first_bed=i
				Cues.enter(s,p,"drape",7.32)
				return
			watching|=1<<i
	if first<0: return
	if book.has("bed_shift"):
		if watching&(1<<(1-first)): book.bed_return=s.elapsed
	elif watching&(1<<first):
		if not book.has("bed_seen"): book.bed_seen=s.elapsed
		book.erase("bed_away")
	elif watching:
		book.erase("bed_away")
	elif witness and book.has("bed_seen"):
		if not book.has("bed_away"): book.bed_away=s.elapsed
		elif s.elapsed-book.bed_away>=.49: Cues.enter(s,witness,"bed_shift",1.36)

func present(game,book: Dictionary):
	if not active and not book.has("drape"): return
	active=book.has("drape")
	var now=game.state.elapsed
	var at=book.get("drape",INF)
	var first=book.get("first_bed",-1)
	var shift=book.get("bed_shift",INF)
	var show=game.world.imprint
	if is_instance_valid(relay): relay.visible=now>=shift
	if now>=shift and game.state.has("replacement") and DisplayServer.get_name()!="headless":
		if not is_instance_valid(relay):
			relay=preload("res://scripts/campaign/backline_press.gd").new()
			relay.bracket(partition,Vector3(71.842,1.493,17.898),-PI*.5)
			relay.issue(game.state)
		relay.scan((now-shift)/4.1 if now<shift+4.1 else 1.)
	for i in rooms.size():
		var bay=rooms[i]
		var start=at+(.0 if i==first else .917)
		var t=now-start
		var blind=smoothstep(.362,1.673,t)
		var reveal=smoothstep(4.026,5.71,t)
		bay.drape.scale.x=OPEN+(CLOSED-OPEN)*blind-(CLOSED-CLEAR)*reveal
		var moved=now>=shift
		var mark=shift if moved else at+2.12
		var live=(1-first if moved else first)==i and now>=mark
		var age=maxf(0.,now-mark)
		var lift=smoothstep(0.,.897,age) if live else .0
		var inked=now>=at+2.12 and (i==first or moved)
		if inked!=bay.admitted:
			bay.admitted=inked
			Press.change(bay.slip,"bed_card",cut(2 if inked else i))
		var pulse=sin(age*1.67-.694*sin(age*1.67))
		bay.sheet.set_shader_parameter("weight",lift)
		bay.sheet.set_shader_parameter("inhale",pulse)
		# After the shift the mattress is empty again but its leads continue
		# tracing exactly what the other machine prints for one revolution.
		var afterimage=lift
		if moved and i==first: afterimage=1.-smoothstep(3.72,4.1,age)
		elif now<at+2.12: afterimage=1.
		bay.trace.set_shader_parameter("contact",afterimage)
		bay.trace.set_shader_parameter("clock",age)
		var dim=1.-.946*(blind-reveal)-.28*lift*reveal
		bay.trace.set_shader_parameter("dimmer",dim)
		bay.lamp.anomaly=dim
		bay.call.light_energy=lift*(.61+.33*cos(age*6.85))
		var pos=bay.drape.to_global(Vector3(.5,1.85,0))
		show.play(game,start+.37,"cloth",pos,-5.)
		show.play(game,start+1.63,"case_clasp",pos,-11.)
		show.play(game,start+4.09,"cloth",pos,-9.)
		if first==i:
			show.play(game,start+.022,"bed_ring",bay.call.global_position,-11.)
			show.play(game,start+2.23,"desk_paper",bay.slip.global_position,-6.)
			show.play(game,start+5.411,"lung_chest",bay.slip.global_position,-12.)
		else:
			show.play(game,shift+.012,"switch",bay.call.global_position,-10.)
			show.play(game,shift+.218,"bed_ring",bay.call.global_position,-9.)
