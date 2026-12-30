extends RefCounted
## One occupied chart, two admissions. The curtain's mechanism is silent
## after seeking a save; a transfer requires both rooms to be unwatched.
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const L=preload("res://scripts/campaign/safe07_levels.gd")
const HALL=Rect2(24.58,-45.96,9.47,11.56)
const BEDS=[Vector3(31.7,0,-42),Vector3(31.7,0,-37)]
const WEST=Basis(Vector3.UP,-PI*.5)
const SCAN=Basis(Vector3.UP,-.153)
const LAMP=Vector3(.0,2.239,.844)
const CALL=Vector3(-.721,1.321,.286)
const CAMERA=Vector3(.739,1.781,.45)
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
	var stock=world.checkpoint.stock
	var ward=map.get_node("FacilityJoinery/Isolation")
	partition=ward
	var clinic=map.get_node("FacilityJoinery/Clinic")
	Mount.retire(map,"ward",["haunted/bed","haunted/mattress"])
	Mount.retire(map,"medical",["haunted/bed","haunted/mattress","haunted/refrigerator"])
	for i in BEDS.size():
		var bay=install_bed(stock,ward,BEDS[i],i)
		rooms.append(bay)
	# On the gallery face of the partition, between the two open doors.
	Press.face(ward,Vector3(29.086,1.493,-40.185),Vector2(.516,.344),"bed_card",cut(3),WEST)
	install_bed(stock,clinic,Vector3(5.,0,-32.),2)
	var fridge=stock.piece("check_cold",clinic,Vector3(12.8,0,-34.5))
	Mount.light(fridge,Vector3(0,.804,.239),Color("bedaff"),.864,.488)

func install_bed(stock,root: Node3D,point: Vector3,index: int) -> Dictionary:
	var on_call=index<2
	var yaw=-PI*.5 if on_call else PI*.5
	var bed=stock.piece("check_patient_bed",root,point)
	bed.rotation.y=yaw
	var sheet=stock.piece("check_quilt",bed).find_child("LS_Cotton",true,false)
	var wall=stock.piece("check_headwall",root,Vector3(33.805 if on_call else 3.164,0,point.z))
	wall.rotation.y=yaw
	var slip=Press.face(bed,Vector3(.088,.644,1.038),Vector2(.278,.1853),"bed_card",cut(index if on_call else 3))
	Mount.plate(wall,Vector3(0,2.173,.104),1.217,index if on_call else 3)
	var lamp=Mount.light(wall,LAMP,Color("edf2ff"),3.22,1.05)
	var trace=Mount.inset(wall,CAMERA+SCAN*Vector3(-.046,0,.122),Vector2(.398,.33),SCAN,preload("res://shaders/check_pulse.gdshader"))
	if not on_call: return {}
	var skin=ShaderMaterial.new()
	skin.shader=preload("res://shaders/check_vacancy.gdshader")
	skin.set_shader_parameter("transfer",sheet.material_override.get_shader_parameter("transfer"))
	sheet.material_override=skin
	sheet.extra_cull_margin=.43
	var call=Mount.light(wall,CALL,Color("ff451e"),.78,.0)
	var rail=stock.piece("check_railtrack",root,Vector3(30.38,0,point.z))
	rail.rotation.y=yaw
	var drape=stock.piece("check_curtain",rail,Vector3(-1.627,0,0))
	drape.scale.x=OPEN
	return {"drape":drape,"lamp":lamp,"call":call,"sheet":skin,"trace":trace,"slip":slip,"admitted":false}

static func sees(game,p,point: Vector3) -> bool:
	# The old physical mattress has a full-height hit box. Pick the gap
	# above the top rail and the open end, not a point inside either one.
	var center=point+Vector3(-.28,-L.RISE-.429,0)
	if game.director.observing(p,center) or game.director.observing(p,point+Vector3(-1.08,-L.RISE-.873,0)): return true
	# The centre glazed screen is solid to physics. Count a sighting through
	# that glass, but not the opaque return between the two beds.
	if p.position.x>=29.074: return false
	var eye=p.position+Vector3.UP*(1.04 if p.crouching else 1.64)
	var spot=eye.lerp(center+Vector3.UP*1.55,(29.074-eye.x)/(center.x-eye.x))
	if spot.z< -41.78 or spot.z> -38.59 or spot.y<1.017-L.RISE: return false
	if (spot.z+39.54)*(point.z+39.54)<=0.: return false
	return game.director.observing(p,spot-Vector3.UP*1.55)

func tick(game):
	var s=game.state
	var book=s.imprints
	if book.has("bed_return") or s.get("elevator_called",false): return
	var first=book.get("first_bed",-1)
	if s.elapsed<book.get("until",0.): return
	var witness
	var watching=0
	for p in game.players.values():
		if not Cues.awake(s,p) or not HALL.has_point(Vector2(p.position.x,p.position.z)): continue
		if Cues.calm(s,p): witness=p
		for i in BEDS.size():
			if not sees(game,p,BEDS[i]): continue
			if first<0 and witness==p and p.position.x<30.29:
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
	if now>=shift and game.state.has("replacement") and DisplayServer.get_name()!="headless":
		if not is_instance_valid(relay):
			relay=preload("res://scripts/campaign/backline_press.gd").new()
			relay.bracket(partition,Vector3(29.063,1.493,-39.531),-PI*.5)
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
		if moved and i==first: afterimage=smoothstep(0.,.897,age)*(1.-smoothstep(3.72,4.1,age))
		bay.trace.set_shader_parameter("contact",afterimage)
		bay.trace.set_shader_parameter("clock",age)
		var dim=1.-.946*(blind-reveal)-.28*lift*reveal
		bay.trace.set_shader_parameter("dimmer",dim)
		bay.lamp.light_energy=dim*1.05
		bay.call.light_energy=lift*(.61+.33*cos(age*6.85))
		var pos=bay.drape.global_position+Vector3(0,1.85,1.4)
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
