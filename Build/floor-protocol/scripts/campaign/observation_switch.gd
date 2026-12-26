extends Node3D
## Local presentation only. The host owns station access and line routing.
const Mold=preload("res://scripts/campaign/observation_cast.gd")
const FONT=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const LINES=[4,5,6,7]
const LABELS=["换药","药房","观察"]
const BULB_OFF=Color("292c27")
const BULB_RING=Color("ff9439")
const BULB_ON=Color("87ebc5")
var original: MeshInstance3D
var stock_layers=0
var keys={}
var numbers={}
var bulbs={}
var state="idle"
var chosen=0
var pointed=0
var cycle=0.
var spill: OmniLight3D

func ink(host: Node3D,at: Vector3,copy: String,h: float,color: Color) -> Label3D:
	var mark=Label3D.new()
	mark.font=FONT; mark.text=copy
	mark.font_size=64; mark.pixel_size=h/64.
	mark.modulate=color; mark.outline_size=0
	mark.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	host.add_child(mark); mark.position=at; mark.rotation.x=-PI*.5
	return mark

func build(source: Node3D):
	original=source as MeshInstance3D
	var table=source.get_node("../Table") as MeshInstance3D
	# Keep the original collision subtree active, including during restore.
	stock_layers=original.layers
	original.layers=0
	var at=original.get_aabb().get_center()
	at.y=original.to_local(table.to_global(table.get_aabb().end)).y
	global_transform=Transform3D(original.global_basis.orthonormalized(),original.to_global(at))
	name="ObservationExchange"
	var body=Mold.new()
	body.housing()
	body.attach(self,"IvoryExchange")
	var panel=Node3D.new()
	add_child(panel); panel.transform=Mold.BED
	ink(panel,Vector3(-.001,.0036,-.059),"护士站内线",.0122,Mold.CREAM)
	for n in LINES:
		var seat=Mold.station(n)
		if n<7: ink(panel,Vector3(seat.x,.00365,.065),LABELS[n-4],.0114,Mold.TYPE)
		body=Mold.new(); body.cap_body()
		var cap=body.attach(panel,"Line%02d"%n)
		cap.position=seat; keys[n]=cap
		numbers[n]=ink(cap,Vector3(0,Mold.CAP.y*.5+.0003,-.001),"%02d"%n,.0225,Mold.CREAM)
		body=Mold.new(); body.lens()
		var lamp=body.attach(panel,"Lens%02d"%n)
		lamp.position=Vector3(seat.x,.0048,-.008)
		var glass=lamp.mesh.surface_get_material(0) as StandardMaterial3D
		glass.albedo_color=BULB_OFF; glass.roughness=.19
		glass.emission_enabled=true; glass.emission=Color.BLACK
		bulbs[n]=glass
	spill=OmniLight3D.new()
	add_child(spill); spill.position=Vector3(-.098,.25,.075)
	spill.light_color=Color("fff5db"); spill.light_specular=.36
	spill.omni_range=.46; spill.light_energy=.107
	set_process(false)

func restore():
	if is_instance_valid(original): original.layers=stock_layers
	original=null
	set_process(false)
	hide()

func _exit_tree():
	if is_instance_valid(original): original.layers=stock_layers
	original=null

func view_pose() -> Transform3D:
	var eye=to_global(Vector3(.015,.365,.205))
	var aim=to_global(Vector3(-.006,.040,.004))
	return Transform3D(Basis.looking_at((aim-eye).normalized(),global_basis.y),eye)

func view_fov() -> float:
	return 41.

func button_at(number: int) -> Vector3:
	return keys[number].to_global(Vector3.UP*Mold.CAP.y*.5)

func pick(camera: Camera3D,screen: Vector2) -> int:
	var origin=camera.project_ray_origin(screen)
	var ray=camera.project_ray_normal(screen)
	var normal=global_basis*Mold.BED.basis.y
	var cosine=ray.dot(normal)
	if cosine>=-.001: return 0
	for n in LINES:
		var cap=keys[n]
		var point=origin+ray*((button_at(n)-origin).dot(normal)/cosine)
		var local=cap.to_local(point)
		if absf(local.x)<=Mold.CAP.x*.5+.0015 and absf(local.z)<=Mold.CAP.z*.5+.002: return n
	return 0

func set_state(mode: String,number: int,hover: int):
	if state==mode and chosen==number and pointed==hover: return
	if mode=="calling" and state!="calling": cycle=0.
	state=mode; chosen=number; pointed=hover
	set_process(true)
	refresh(0.)

func _process(delta: float):
	cycle=fmod(cycle+delta,1.56)
	refresh(delta)

func refresh(delta: float):
	var moving=false
	for n in LINES:
		var locked=state=="answer" and n==chosen
		var down=state=="down" and n==chosen
		var over=n==pointed and state=="calling"
		var key=keys[n]
		var target=Mold.station(n).y+(-.0054 if down else -.004 if locked else .001 if over else 0.)
		key.position.y=move_toward(key.position.y,target,delta*.089)
		if key.position.y!=target: moving=true
		numbers[n].modulate=Color("ffcc78") if over or down else Mold.CREAM
		var lens=bulbs[n]
		# Two short summons with a distinct quiet interval. A seized circuit
		# is steady even if the caller keeps holding its mechanical key.
		var amount=0.
		var tone=BULB_RING
		if n==7 and state=="calling":
			var pulse=minf(absf(cycle-.135),absf(cycle-.52))
			amount=1.-smoothstep(.089,.184,pulse)
		elif locked:
			tone=BULB_ON if n==6 else BULB_RING
			amount=1.
		lens.albedo_color=BULB_OFF.lerp(tone,amount)
		lens.emission=Color.BLACK.lerp(tone,amount)
	set_process(moving or state=="calling")
