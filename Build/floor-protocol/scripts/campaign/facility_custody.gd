extends "res://scripts/campaign/field_hardware.gd"
## The original searched flag and shared storage, seen in the room. Never
## grants stock: the player must still reach for the part after picking it.
const KEY="supply_campaign"
const MODELS={
	"battery":"survival/Battery","aid":"scifi/Prop_HealthPack","lure":"exploration/Voice_Recorder",
	"detector":"exploration/EMF_Detector","tool":"exploration/Spirit_Box","fuse":""
}
const BAND=Color("d27d3d")
const SEA=Color("2a4d4e")
const FOAM=Color("121b1a")
var game
var lid: Node3D
var lock: Node3D
var lamp: StandardMaterial3D
var amount=0.
var tray: Node3D
var target_lid: CollisionShape3D
var beam: OmniLight3D
var displays={}
var stamp=""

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
		var face=mount(self,Vector3(0,.335,side*.312),PI if side<0 else 0.)
		plate(face,Vector3.ZERO,Vector3(.415,.208,.008),INK)
		print_on(face,Vector3(0,.024,.009),"B-07",.114)
		print_on(face,Vector3(0,-.065,.009),stamp,.048,GREEN)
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
	plate(cover,Vector3.ZERO,Vector3(.316,.458,.008),PAPER)
	plate(cover,Vector3(0,.19,.005),Vector3(.316,.077,.005),BAND)
	print_on(cover,Vector3(0,.19,.009),"寄   存",.048,INK)
	print_on(cover,Vector3(0,.064,.008),"B-07",.113,INK)
	print_on(cover,Vector3(0,-.053,.008),stamp,.073,INK)
	for i in 22: plate(cover,Vector3(-.122+i*.0116,-.155,.007),Vector3(.005+.003*(i%2),.067,.003),INK)
	var back=mount(lid,Vector3(0,-.014,.31))
	back.rotation.x=PI/2
	print_on(back,Vector3(0,.083,.004),"B-07",.151)
	print_on(back,Vector3(0,-.082,.004),stamp,.081,GREEN)
	for side in [-1,1]:
		for i in 6: plate(back,Vector3(.285*side,-.16+i*.06,0),Vector3(.12,.009,.008),CAST)
	lock=mount(self,Vector3(0,.647,.346))
	plate(lock,Vector3.ZERO,Vector3(.19,.124,.045),TRIM)
	plate(lock,Vector3(0,0,.027),Vector3(.164,.102,.018),INK)
	lamp=lit(plate(lock,Vector3(0,0,.04),Vector3(.109,.021,.008),GOLD),GOLD)
	light(self,Vector3(-.207,1.28,.34),Color("c2eadc"),.62,2.26)
	beam=light(self,Vector3(0,1.06,.147),GREEN,0.,1.04)
	var library=game.world.library
	for i in MODELS.size():
		var key=MODELS.keys()[i]
		var holder=mount(tray,Vector3((i%3-1)*.253,0,(i/3-.5)*.249))
		if key=="fuse":
			game.world.tube(Vector3(-.081,.043,0),Vector3(.081,.043,0),.023,game.world.mats.warm_emit,holder)
			for side in [-1,1]:
				game.world.tube(Vector3(side*.075,.043,0),Vector3(side*.096,.043,0),.027,game.world.mats.brass,holder)
		else:
			var mesh=library.place(holder,MODELS[key],Vector3.ZERO,.174 if key!="battery" else .133,-1)
			var bounds=library.bounds(mesh)
			if bounds.size.y>bounds.size.z:
				mesh.rotation.x=PI/2; mesh.position.z=-bounds.size.y*.5; mesh.position.y=bounds.size.z*.5
		displays[key]=holder
		holder.hide()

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
		item.visible=amount>.25 and int(container.items.get(key,0))>0
		var lift=.146 if pick.get("item","")==key and pick.take else 0.
		item.position.y=move_toward(item.position.y,lift,delta*.65)
