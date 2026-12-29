extends Node3D
## Local set dressing only. Doors, the reader's reach volume and all evidence
## remain owned by the chapter. All measurements are in intake-room metres.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const MINT="aeefd6"
const PAPER="eee1bf"
const PLATE="203537"
const EDGE="b3ac97"
const Clock=preload("res://scripts/campaign/watch_clock.gd")
const Dorm=preload("res://scripts/campaign/safe07_door_cast.gd")
const INDEX=preload("res://scripts/registry_skin.gd").INDEX
var hands: MeshInstance3D
var paper: Node3D
var levers={}
var slots={}
var bed_cards={}
var castings={}
var display: Label3D
var breakfast: Label3D
var spare: MeshInstance3D
var intercom
var ward
var last_state=[]
var mats={}

func group(parent: Node3D,at: Vector3,yaw: float=0) -> Node3D:
	var node=Node3D.new(); parent.add_child(node); node.position=at; node.rotation.y=yaw
	return node

func slab(parent: Node3D,at: Vector3,size: Vector3,tint: String,lit: bool=false) -> MeshInstance3D:
	var shape=BoxMesh.new(); shape.size=size
	return painted(parent,at,shape,tint,lit)

func painted(parent: Node3D,at: Vector3,shape: Mesh,tint: String,lit: bool=false) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	part.mesh=shape
	var key=tint+str(lit)
	if not mats.has(key):
		var m=StandardMaterial3D.new(); m.albedo_color=Color(tint); m.roughness=.64
		if lit:
			m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mats[key]=m
	part.material_override=mats[key]; part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part); part.position=at
	return part

func ink(parent: Node3D,at: Vector3,copy: String,height: float,tint: String=PAPER) -> Label3D:
	var line=Label3D.new(); parent.add_child(line)
	line.font=FONT; line.font_size=48; line.pixel_size=height/48; line.outline_size=0
	line.text=copy; line.position=at; line.modulate=Color(tint)
	Wayfinding.letter(line)
	return line

# Share each machined assembly between the two bedrooms, never its
# transform, animated lamp material or local bed assignment.
func fit(parent: Node3D,key: String,stamp: Callable):
	if not castings.has(key):
		var die=Dorm.new(); stamp.call(die)
		castings[key]=die.bake()
	var piece=MeshInstance3D.new()
	piece.name=key; piece.mesh=castings[key]
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)

func nameplate(c,door: String,face: Node3D,inside: bool):
	var sign=group(face,Vector3(0,.425,.009))
	sign.name="BedRegister"
	fit(sign,"Enamel",func(die): die.register_plate())
	ink(sign,Dorm.BADGE+Vector3(0,.067,.014),"SAFE",.036,"ffdc9e").font=INDEX
	ink(sign,Dorm.BADGE+Vector3(0,-.022,.014),"07",.131).font=INDEX
	ink(sign,Vector3(.129,.101,.024),"西寝室" if door.ends_with("left") else "东寝室",.107)
	ink(sign,Vector3(.129,-.133,.024),"门禁独立     请勿代开" if inside else "夜间请保持安静",.046,"eed2a7")
	ink(sign,Vector3(-.119,-.029,.024),"床号",.043)
	var column=0
	for bed in c.safe07.BED_KEYS.size():
		if c.safe07.room_for(bed)!=door: continue
		var at=Dorm.socket(column)
		var lens=slab(sign,at+Vector3.BACK*.011,Vector3(.096,.066,.002),"ffc566",true)
		var number=ink(sign,at+Vector3(0,.003,.013),"%02d"%(bed+1),.064)
		number.font=INDEX
		if not bed_cards.has(bed): bed_cards[bed]=[]
		bed_cards[bed].append([number,lens])
		column+=1

func install(c):
	preload("res://scripts/campaign/shift_fittings.gd").intake(self)
	preload("res://scripts/campaign/safe07_concourse.gd").install(c.map)
	for door in c.safe07.DOORS:
		var pivot=c.door_pivot(door)
		if not is_instance_valid(pivot): continue
		var leaf=pivot.get_node_or_null("Leaf")
		if not is_instance_valid(leaf): continue
		var rolled=StandardMaterial3D.new()
		Clock.coat(rolled,Clock.JADE)
		rolled.uv1_scale=Vector3.ONE*1.48
		rolled.albedo_color=Color(1.64,1.19,1.26)
		leaf.material_override=rolled
		var inside=group(leaf,Vector3(0,0,-.046),PI)
		var outside=group(leaf,Vector3(0,0,.046))
		var feed=group(outside,Vector3(.075,.082,.008))
		feed.name="MealChute"
		fit(feed,"Bezel",func(die): die.hatch(false,0))
		ink(feed,Vector3(0,.043,.044),"配餐   /   投递口",.047)
		fit(group(feed,Vector3(0,-.026,.044)),"Shutter",func(die): die.shutter())
		for face in [inside,outside]:
			var side=1. if face==inside else -1.
			var detail=Clock.new()
			detail.stile(-side)
			detail.attach(face,"PressedSteel")
			nameplate(c,door,face,face==inside)
			var latch=group(face,Vector3(-.69 if face==inside else .69,-.127,.03))
			detail=Clock.new(); detail.faceplate(side); detail.attach(latch,"Rose")
			slab(latch,Vector3(0,.108,.037),Vector3(.081,.017,.005),MINT,true)
			var lever=group(latch,Vector3(0,-.01,.06))
			detail=Clock.new(); detail.spindle(side); detail.attach(lever,"TurnedBrass")
			if face==inside: levers[door]=lever
		var slot=preload("res://scripts/campaign/safe07_slot.gd").new()
		slots[door]=slot; inside.add_child(slot); slot.build(c,self,door)
	# The old trigger was suspended across the open east bedroom doorway.
	var reader=group(self,c.targets.morning_log.position)
	var metal=Clock.new(); metal.reader(); metal.attach(reader,"PunchClock")
	metal=Clock.new(); metal.stamp(); hands=metal.attach(reader,"LastEntry")
	ink(reader,Vector3(0,.222,.128),"医务门禁   /   独立记录",.044)
	slab(reader,Vector3(-.098,.006,.145),Vector3(.428,.229,.008),"081415",true)
	display=ink(reader,Vector3(-.099,.012,.154),"隔离区   ·   在线",.047,MINT)
	slab(reader,Vector3(.246,-.087,.139),Vector3(.103,.013,.004),MINT,true)
	paper=group(reader,Vector3(-.066,-.177,.155))
	slab(paper,Vector3(0,-.108,0),Vector3(.365,.216,.004),"e2d7bf")
	slab(paper,Vector3(-.148,-.108,.003),Vector3(.008,.216,.002),"a5442b")
	ink(paper,Vector3(0,-.059,.005),"08:20    医务",.044,"463b31")
	ink(paper,Vector3(.013,-.127,.005),"陈医生   /   签入",.035,"463b31")
	paper.rotation.x=-.193
	var light=OmniLight3D.new(); reader.add_child(light); light.position=Vector3(0,.065,.19); light.light_color=Color(MINT); light.light_energy=.22; light.omni_range=1.05
	# Hang the canteen ledger where the player can see it behind the server.
	spare=preload("res://scripts/campaign/twelve_cups.gd").install(self,false)
	var ledger=group(self,Vector3(0,2.255,-7.81))
	Wayfinding.enamel(ledger,Vector3.ZERO,Vector3(3.7,.872,.038),Color("603526"))
	Wayfinding.enamel(ledger,Vector3(0,.39,.023),Vector3(3.69,.04,.005),Color("e7b376"))
	ink(ledger,Vector3(0,.155,.031),"03       /       集 中 配 餐",.167)
	breakfast=ink(ledger,Vector3(0,-.163,.031),"晚餐     ·     本批 12 份",.15,"ffde9e")
	intercom=preload("res://scripts/campaign/safe07_intercom.gd").new()
	add_child(intercom); intercom.install(self,c)
	ward=preload("res://scripts/campaign/safe07_shift.gd").new()
	add_child(ward); ward.build(self,c)
	sync(c.public)

func sync(view: Dictionary):
	var morning=view.stage=="morning"
	var row=view.get("safe07",{}).get("live",{}).get(str(multiplayer.get_unique_id()),{})
	var assigned=int(row.get("bed",-1)) if row.get("meal",false) and not morning else -1
	var state=[morning,view.evidence.has("morning_log"),view.evidence.has("morning_stub"),assigned]
	if last_state==state: return
	last_state=state
	for bed in bed_cards:
		for card in bed_cards[bed]:
			card[0].modulate=Color("352113" if bed==assigned else PAPER)
			card[1].visible=bed==assigned
	hands.visible=morning
	if state[1] and not paper.visible:
		paper.scale.y=.03
		paper.show()
		create_tween().tween_property(paper,"scale:y",1.,.31).set_trans(Tween.TRANS_SINE)
	elif not state[1]: paper.hide()
	display.text=("08:20   陈医生\n隔离区    已签入" if state[1] else "08:20\n新记录") if morning else "隔离区   ·   在线"
	spare.visible=morning and not state[2]
	breakfast.text=("早餐     ·     12 份    撤 1 份" if state[2] else "早餐     ·     本批 13 份") if morning else "晚餐     ·     本批 12 份"
	breakfast.modulate=Color("ffb586" if morning else "ffde9e")

func wake(door: String):
	var lever=levers.get(door)
	if not is_instance_valid(lever): return
	var motion=create_tween()
	motion.tween_interval(.21)
	motion.tween_property(lever,"rotation:z",-.56,.21).set_trans(Tween.TRANS_SINE)
	motion.tween_interval(1.17)
	motion.tween_property(lever,"rotation:z",0.0,.27).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
