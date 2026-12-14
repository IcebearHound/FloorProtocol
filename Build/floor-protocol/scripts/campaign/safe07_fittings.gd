extends Node3D
## Local set dressing only. Doors, the reader's reach volume and all evidence
## remain owned by the chapter. All measurements are in intake-room metres.
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const Wayfinding=preload("res://scripts/campaign/scene_wayfinding.gd")
const MINT="aeefd6"
const PAPER="eee1bf"
const PLATE="203537"
const EDGE="b3ac97"
var levers={}
var slots={}
var display: Label3D
var breakfast: Label3D
var intercom
var ward
var last_state=[]
var mats={}

func group(parent: Node3D,at: Vector3,yaw: float=0) -> Node3D:
	var node=Node3D.new(); parent.add_child(node); node.position=at; node.rotation.y=yaw
	return node

func slab(parent: Node3D,at: Vector3,size: Vector3,tint: String,lit: bool=false) -> MeshInstance3D:
	var part=MeshInstance3D.new()
	var shape=BoxMesh.new(); shape.size=size; part.mesh=shape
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

func install(c):
	preload("res://scripts/campaign/shift_fittings.gd").intake(self)
	for door in c.safe07.DOORS:
		var pivot=c.door_pivot(door)
		if not is_instance_valid(pivot): continue
		var leaf=pivot.get_node_or_null("Leaf")
		if not is_instance_valid(leaf): continue
		var inside=group(leaf,Vector3(0,0,-.046),PI)
		var outside=group(leaf,Vector3(0,0,.046))
		var west=door.ends_with("left")
		for face in [inside,outside]:
			var sign=group(face,Vector3(0,.425,0))
			Wayfinding.enamel(sign,Vector3.ZERO,Vector3(1.06,.405,.018),Wayfinding.BRONZE)
			Wayfinding.enamel(sign,Vector3(0,.178,.012),Vector3(1.05,.022,.003),Color("dbaf72"))
			ink(sign,Vector3(0,.045,.014),"07   /   西寝室" if west else "07   /   东寝室",.108)
			ink(sign,Vector3(0,-.09,.014),"门禁独立     请勿代开" if face==inside else "夜间请保持安静",.047,"eed2a7")
			var latch=group(face,Vector3(-.69 if face==inside else .69,-.127,.03))
			slab(latch,Vector3.ZERO,Vector3(.15,.345,.052),PLATE)
			slab(latch,Vector3(0,.113,.028),Vector3(.08,.022,.008),MINT,true)
			var lever=group(latch,Vector3(0,-.01,.06))
			slab(lever,Vector3.ZERO,Vector3(.066,.066,.085),EDGE)
			slab(lever,Vector3(.103 if face==inside else -.103,0,.045),Vector3(.248,.041,.05),EDGE)
			if face==inside: levers[door]=lever
		var slot=preload("res://scripts/campaign/safe07_slot.gd").new()
		slots[door]=slot; inside.add_child(slot); slot.build(c,self,door)
	# The old trigger was suspended across the open east bedroom doorway.
	var reader=group(self,c.targets.morning_log.position)
	slab(reader,Vector3.ZERO,Vector3(.78,.67,.115),EDGE)
	slab(reader,Vector3(0,0,.064),Vector3(.73,.615,.02),PLATE)
	slab(reader,Vector3(0,-.005,.08),Vector3(.636,.316,.01),"0a191b",true)
	ink(reader,Vector3(0,.224,.08),"医务门禁     /     独立记录",.052)
	display=ink(reader,Vector3(0,.008,.09),"隔离区   ·   在线",.055,MINT)
	for i in 10:
		slab(reader,Vector3(-.27+.028*i,-.226,.08),Vector3(.014,.049,.012),"101313")
	slab(reader,Vector3(.237,-.222,.081),Vector3(.132,.026,.01),MINT,true)
	var light=OmniLight3D.new(); reader.add_child(light); light.position=Vector3(0,.065,.19); light.light_color=Color(MINT); light.light_energy=.22; light.omni_range=1.05
	# Hang the canteen ledger where the player can see it behind the server.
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
	var state=[morning,view.evidence.has("morning_log"),view.evidence.has("morning_stub")]
	if last_state==state: return
	last_state=state
	display.text=("08:20   陈医生\n隔离区    已签入" if state[1] else "08:20  /  新记录\n按 E 查阅") if morning else "隔离区   ·   在线"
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
