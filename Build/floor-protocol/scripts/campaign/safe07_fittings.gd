extends Node3D
## Local set dressing only. Doors, the reader's reach volume and all evidence
## remain owned by the chapter. All measurements are in intake-room metres.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Vfd=preload("res://scripts/campaign/safe07_display.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const MINT="b2d7ff"
const PAPER="eee1bf"
const PLATE="202f4c"
const EDGE="b3ac97"
const Clock=preload("res://scripts/campaign/watch_clock.gd")
const Dorm=preload("res://scripts/campaign/safe07_door_cast.gd")
var hands: MeshInstance3D
var paper: Node3D
var levers={}
var slots={}
var bed_cards={}
var castings={}
var display
var breakfast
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
	Press.face(sign,Dorm.BADGE+Vector3.BACK*.014,Vector2(.146,.159),Print.TOKENS,Print.BADGE,Basis.IDENTITY,.45)
	Press.face(sign,Vector3(.129,.101,.024),Vector2(.498,.13),Print.PLATES,Print.WEST if door.ends_with("left") else Print.EAST,Basis.IDENTITY,.44)
	Press.face(sign,Vector3(.129,-.138,.024),Vector2(.444 if inside else .352,.073),Print.PLATES,Print.LATCH if inside else Print.QUIET,Basis.IDENTITY,.42)
	Press.face(sign,Vector3(-.119,-.029,.024),Vector2(.104,.078),Print.TOKENS,Print.BEDS,Basis.IDENTITY,.41)
	var column=0
	for bed in c.safe07.BED_KEYS.size():
		if c.safe07.room_for(bed)!=door: continue
		var at=Dorm.socket(column)
		# Runtime assignment backlights the same number on both faces.
		Print.display(sign,at+Vector3.BACK*.010,Vector2(.096,.069))
		var lens=Press.face(sign,at+Vector3.BACK*.011,Vector2(.096,.069),Print.STOCK,Print.BAND,Basis.IDENTITY,1.)
		lens.material_override.albedo_color=Color("ffc566")
		lens.material_override.emission=Color("ffc566")
		var number=Digits.put(sign,at+Vector3(0,0,.013),"%02d"%(bed+1),.043,Color(PAPER))
		if not bed_cards.has(bed): bed_cards[bed]=[]
		bed_cards[bed].append([number,lens])
		column+=1

func install(c):
	for door in c.safe07.DOORS:
		var pivot=c.door_pivot(door)
		if not is_instance_valid(pivot): continue
		var leaf=pivot.get_node_or_null("Leaf")
		if not is_instance_valid(leaf): continue
		var inside=group(leaf,Vector3(0,0,-.046),PI)
		var outside=group(leaf,Vector3(0,0,.046))
		var feed=group(outside,Vector3(.075,.082,.008))
		feed.name="MealChute"
		fit(feed,"Bezel",func(die): die.hatch(false,0))
		Press.face(feed,Vector3(0,.043,.044),Vector2(.37,.063),Print.PLATES,Print.DELIVERY,Basis.IDENTITY,.43)
		fit(group(feed,Vector3(0,-.026,.044)),"Shutter",func(die): die.shutter())
		for face in [inside,outside]:
			var side=1. if face==inside else -1.
			var detail=Clock.new()
			detail.stile(-side)
			detail.attach(face,"PressedSteel")
			nameplate(c,door,face,face==inside)
			var latch=group(face,Vector3(-.529 if face==inside else .529,-.127,.03))
			detail=Clock.new(); detail.faceplate(side); detail.attach(latch,"Rose")
			slab(latch,Vector3(0,.108,.037),Vector3(.081,.017,.005),MINT,true)
			var lever=group(latch,Vector3(0,-.01,.06))
			detail=Clock.new(); detail.spindle(side); detail.attach(lever,"TurnedBrass")
			if face==inside: levers[door]=lever
		var slot=preload("res://scripts/campaign/safe07_slot.gd").new()
		slots[door]=slot; inside.add_child(slot); slot.build(c,self,door)
	var reader=group(self,Vector3.ZERO)
	reader.transform=c.map.marker("punch")
	var metal=Clock.new(); metal.reader(); metal.attach(reader,"PunchClock")
	metal=Clock.new(); metal.stamp(); hands=metal.attach(reader,"LastEntry")
	Press.face(reader,Vector3(0,.222,.128),Vector2(.428,.063),Print.PLATES,Print.READER,Basis.IDENTITY,.48)
	display=Vfd.fit(reader,Vector3(-.098,.006,.149),Vector2(.428,.229),"隔离区   ·   在线",Color(MINT))
	slab(reader,Vector3(.246,-.087,.139),Vector3(.103,.013,.004),MINT,true)
	paper=group(reader,Vector3(-.066,-.177,.155))
	slab(paper,Vector3(0,-.108,0),Vector3(.365,.216,.004),"e2d7bf")
	Press.face(paper,Vector3(0,-.108,.003),Vector2(.364,.215),Print.FORMS,Print.PUNCH,Basis.IDENTITY,.4)
	paper.rotation.x=-.193
	var light=OmniLight3D.new(); reader.add_child(light); light.position=Vector3(0,.065,.19); light.light_color=Color(MINT); light.light_energy=.22; light.omni_range=1.05
	# Hang the canteen ledger where the player can see it behind the server.
	spare=preload("res://scripts/campaign/twelve_cups.gd").install_counter(c.safe07.hot)
	breakfast=meal_board(c.safe07.hot)
	intercom=preload("res://scripts/campaign/safe07_intercom.gd").new()
	add_child(intercom); intercom.install(self,c)
	ward=preload("res://scripts/campaign/safe07_shift.gd").new()
	add_child(ward); ward.build(self,c)
	sync(c.public)

func meal_board(room: Node3D) -> Vfd:
	var ledger=group(room,Vector3(0,2.255,-7.81))
	var frame=Clock.new()
	frame.casting(Vector3.ZERO,Vector3(2.65,.872,.046),.092,Clock.ZINC)
	frame.casting(Vector3(0,0,.023),Vector3(2.60,.822,.014),.074,Clock.GLAZE,Color("1d4695"))
	frame.casting(Vector3(0,-.159,.033),Vector3(2.37,.385,.012),.04,Clock.COPPER)
	frame.casting(Vector3(0,-.159,.039),Vector3(2.34,.367,.009),.027,Clock.RUBBER)
	for side in [-1,1]:
		for y in [-.32,.32]: frame.stud(Vector3(1.232*side,y,.032),1.83)
		frame.rod(Vector3(.86*side,.21,.036),Vector3(1.16*side,.21,.036),.008,Color("ffd699"),Clock.GLAZE)
	frame.attach(ledger,"CobaltMarquee")
	ink(ledger,Vector3(0,.213,.035),"03   /   集中配餐",.181,"fff0cf")
	return Vfd.fit(ledger,Vector3(0,-.159,.046),Vector2(2.312,.345),"",Color("ffb586"))

func docket(holder: Node3D,code: String,signer: String="") -> Digits:
	slab(holder,Vector3(0,.012,.023),Vector3(.492,.358,.01),"e8dec0")
	# Leave the heading below the spring clip and the stamp above the ticket.
	Press.face(holder,Vector3(0,.017,.029),Vector2(.49,.299),Print.FORMS,Print.DOCKET,Basis.IDENTITY,.43)
	ink(holder,Vector3(.061,.017,.031),Print.abbreviate(signer),.021,PLATE)
	return Digits.put(holder,Vector3(-.073,.017,.031),"S-"+code,.029,Color(PLATE))

func meal_ticket(holder: Node3D,code: String,signer: String="") -> Node3D:
	var ticket=group(holder,Vector3(.014,-.091,.048))
	ticket.rotation.z=.061
	slab(ticket,Vector3.ZERO,Vector3(.494,.117,.007),"d6ab77")
	Press.face(ticket,Vector3(0,0,.004),Vector2(.493,.116),Print.STOCK,Print.TICKET,Basis.IDENTITY,.57)
	Digits.put(ticket,Vector3(-.033,0,.006),"S-"+code,.028,Color("75291b"))
	ink(ticket,Vector3(.083,0,.006),Print.abbreviate(signer),.020,"75291b")
	return ticket

func sync(view: Dictionary):
	var morning=view.stage=="morning"
	var row=view.get("safe07",{}).get("live",{}).get(str(multiplayer.get_unique_id()),{})
	var assigned=int(row.get("bed",-1)) if not morning and view.flags.get("meal",false) and row.get("meal",false) else -1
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
