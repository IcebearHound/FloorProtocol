extends "res://scripts/campaign/field_hardware.gd"
## The original searched flag and shared storage, seen in the room. Never
## grants stock: the player must still reach for the part after picking it.
const KEY="supply_campaign"
const Items=preload("res://scripts/storage.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
var monitor=preload("res://scripts/campaign/custody_monitor.gd").new()
const BAND=Color("d27d3d")
const SEA=Color("233c62")
const FOAM=Color("131725")
var game
var lid: Node3D
var lock: Node3D
var lamp: StandardMaterial3D
var amount=0.
var tray: Node3D
var target_lid: CollisionShape3D
var beam: OmniLight3D
var displays={}
var battery_rack
var stamp=""
var inspection=preload("res://scripts/campaign/custody_inspection.gd").new()

func badge(at: Vector3,yaw: float,size: Vector2):
	var face=mount(self,at,yaw)
	plate(face,Vector3.ZERO,Vector3(size.x,size.y,.008),INK)
	Press.face(face,Vector3(0,0,.0055),size,"records/custody",Rect2i(6,841,597,408))
	Digits.put(face,Vector3(0,-.265*size.y,.007),stamp,.171*size.y,INK)

func build(chapter,scene):
	game=chapter.game
	var chest=scene.get_node("haunted_chest")
	# Preserve the baked body and footprint. The old pickup volume started
	# 70 cm above the floor: looking at the actual number plate missed it.
	chest.get_node("chest").hide()
	position=chest.position; rotation.y=-PI/2
	name="CustodyB07"
	stamp="S-"+str(chapter.public.code)
	var target=scene.get_node(KEY)
	target.position.y=.805
	var hit=target.get_child(0)
	hit.shape=BoxShape3D.new(); hit.shape.size=Vector3(.74,.78,.9)
	hit.position.y=-.36
	target_lid=CollisionShape3D.new()
	target_lid.shape=BoxShape3D.new(); target_lid.shape.size=Vector3(.88,.141,.65)
	target.add_child(target_lid)
	plate(self,Vector3(0,.297,0),Vector3(.804,.54,.56),SEA)
	for side in [-1,1]:
		plate(self,Vector3(0,.363,side*.285),Vector3(.81,.56,.028),SEA)
		plate(self,Vector3(side*.405,.36,0),Vector3(.036,.572,.604),CAST)
		plate(self,Vector3(side*.428,.4,0),Vector3(.015,.17,.292),INK)
		plate(self,Vector3(side*.447,.43,0),Vector3(.035,.041,.215),TRIM)
		for z in [-.268,.268]:
			plate(self,Vector3(side*.372,.357,z),Vector3(.063,.635,.069),TRIM)
			plate(self,Vector3(side*.372,.06,z),Vector3(.112,.11,.104),INK)
		for x in [-.271,.271]:
			plate(self,Vector3(x,.394,side*.299),Vector3(.041,.567,.016),BAND)
		badge(Vector3(0,.335,side*.312),PI if side<0 else 0.,Vector2(.396,.244))
	# The aisle approaches the narrow end. Seat the third plate below
	# its carrying handle, rather than floating a number in front of it.
	badge(Vector3(.425,.221,0),PI/2,Vector2(.274,.18))
	plate(self,Vector3(0,.103,0),Vector3(.862,.047,.635),INK)
	tray=mount(self,Vector3(0,.556,0))
	plate(tray,Vector3(0,-.018,0),Vector3(.765,.037,.521),FOAM)
	plate(tray,Vector3(0,.013,0),Vector3(.79,.031,.015),CAST)
	for x in [-.133,.133]: plate(tray,Vector3(x,.013,0),Vector3(.013,.031,.54),CAST)
	lid=mount(self,Vector3(0,.674,-.302))
	place_lid()
	plate(lid,Vector3(0,.045,.3),Vector3(.865,.083,.633),SEA)
	plate(lid,Vector3(0,-.002,.30),Vector3(.824,.015,.575),INK)
	for side in [-1,1]:
		plate(lid,Vector3(.375*side,.045,.30),Vector3(.057,.103,.64),TRIM)
		for i in 3: plate(lid,Vector3((.194+i*.055)*side,.09,.305),Vector3(.026,.014,.448),CAST)
		plate(lid,Vector3(.284*side,.051,.605),Vector3(.177,.055,.029),BAND)
	var cover=mount(lid,Vector3(0,.092,.306))
	cover.rotation.x=-PI/2
	plate(cover,Vector3.ZERO,Vector3(.316,.422,.008),PAPER)
	Press.face(cover,Vector3(0,0,.0055),Vector2(.316,.422),"records/custody",Rect2i(4,4,618,825))
	Digits.put(cover,Vector3(0,-.080,.007),stamp,.037,INK)
	var back=mount(lid,Vector3(0,-.014,.31))
	back.rotation.x=PI/2
	monitor.mount_lid(back,stamp)
	lock=mount(self,Vector3(0,.647,.346))
	plate(lock,Vector3.ZERO,Vector3(.19,.124,.045),TRIM)
	plate(lock,Vector3(0,0,.027),Vector3(.164,.102,.018),INK)
	lamp=lit(plate(lock,Vector3(0,0,.04),Vector3(.109,.021,.008),GOLD),GOLD)
	light(self,Vector3(-.207,1.28,.34),Color("deedff"),.62,2.26)
	beam=light(self,Vector3(0,1.06,.147),GREEN,0.,1.04)
	var library=game.world.library
	for i in Items.ITEMS.size():
		var key=Items.ITEMS[i]
		var holder=mount(tray,Vector3((i%3-1)*.253,0,(i/3-.5)*.249))
		var fitting=preload("res://scripts/campaign/custody_tray.gd").new()
		holder.add_child(fitting)
		if key=="battery":
			battery_rack=fitting
			battery_rack.batteries(library)
		else:
			fitting.fit(key,library)
			if key=="tool": fitting.rotation.y=.31
		displays[key]=holder
		holder.hide()
	add_child(inspection)
	inspection.build(self)

func place_lid():
	target_lid.global_transform=lid.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,.045,.30))

func _process(delta):
	if game.phase!="playing" or not game.state.get("campaign_mode",false): return
	var s=game.state
	var container=s.get("containers",{}).get(KEY,{})
	if container.is_empty(): return
	var opened=s.searched.has(KEY)
	var goal=1. if opened else 0.
	if not opened:
		for p in game.players.values():
			if p.hold_key==KEY: goal=maxf(goal,minf(.91,p.hold_progress/2.))
	if amount!=goal:
		amount=move_toward(amount,goal,delta*3.4)
		lock.position.y=lerpf(.647,.521,smoothstep(0.,.21,amount))
		lid.rotation.x=-1.86*smoothstep(.18,1.,amount)
		place_lid()
		var raised=smoothstep(.49,1.,amount)
		tray.position.y=.556+.164*raised
		tray.rotation.x=.40*raised
		beam.light_energy=.19*raised
	lamp.emission=GREEN if opened else GOLD
	lamp.albedo_color=lamp.emission
	var pick=game.storage.intent(game.local_player,KEY) if opened and is_instance_valid(game.local_player) else {}
	for key in displays:
		var item=displays[key]
		var count=int(container.items.get(key,0))
		item.visible=amount>.25 and count>0
		if key=="battery": battery_rack.amount(count)
	inspection.sync(delta,pick)
