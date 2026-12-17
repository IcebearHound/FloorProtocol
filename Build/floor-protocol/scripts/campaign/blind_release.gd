extends Node3D
## The portable screen is held by a cord under tension. Amber releases
## the living room, jade the bedrooms. The two red pulls act alone.
const Metal=preload("res://scripts/campaign/prop_surface.gd")
const Flow=preload("res://scripts/campaign/five_day_workflow.gd")
const Layers=preload("res://scripts/render_layers.gd")
const STEEL=Color("c7c1ac")
const BLACK=Color("191816")
const LIP=Color("665235")
const BRASS=Color("d9ac59")
const CORD=Color("8a764b")
var pull: MeshInstance3D
var stroke=-1.

func fit(screen,key: String,layer: int):
	name="Release_"+key
	transform=screen.transform
	var task="board_"+key
	var bank=Flow.circuit(task)
	var color=Color("e79837") if task in Flow.FRONT else Color("288f7c") if task in Flow.ROOMS else Color("b64825")
	var trim=screen.surface_hardware()
	var die=Metal.new()
	var reach=screen.height*500.
	for x in [-112,112]:
		die.strip(Vector2(x,-reach),Vector2(x,-16),5,0,6,CORD)
		die.strip(Vector2(x-1,-reach),Vector2(x-1,-16),1,6,7,STEEL)
		die.strip(Vector2(x,-reach),Vector2(x,36-reach),29,-9,12,BLACK)
		die.disc(Vector2(x,24-reach),11,12,15,BRASS)
	die.slab(PackedVector2Array([Vector2(-149,-31),Vector2(-136,-45),Vector2(136,-45),Vector2(149,-31),Vector2(149,42),Vector2(-149,42)]),-12,4,BLACK)
	die.strip(Vector2(-143,-2),Vector2(143,-2),72,4,14,color)
	for side in [-1,1]:
		var x=side*121
		die.disc(Vector2(x,-13),14,14,19,LIP)
		die.disc(Vector2(x,-13),10,19,22,BRASS,6)
		die.strip(Vector2(x-5,-11),Vector2(x+5,-15),2,22,23,BLACK)
		die.strip(Vector2(side*94,-13),Vector2(side*73,7),7,14,16,STEEL)
		die.strip(Vector2(side*73,7),Vector2(side*54,-13),7,14,16,STEEL)
	die.strip(Vector2(-47,-7),Vector2(47,-7),31,14,18,BLACK)
	part(die,trim,layer)
	var lamps=Metal.new()
	for x in ([0] if bank.is_empty() else [-31,0,31]):
		lamps.disc(Vector2(x,-7),8.5,18,22,Color.WHITE)
	var lens=StandardMaterial3D.new()
	lens.albedo_color=color.lightened(.45)
	lens.emission_enabled=true
	lens.emission=color.lightened(.24)
	lens.emission_energy_multiplier=1.1
	part(lamps,lens,layer)
	var grip=Metal.new()
	for x in [-106,106]:
		grip.disc(Vector2(x,30),13,13,36,BRASS)
		grip.strip(Vector2(x,28),Vector2(x,99),16,30,46,STEEL)
		grip.disc(Vector2(x,30),9,46,49,BLACK)
	grip.strip(Vector2(-114,99),Vector2(114,99),23,25,49,BLACK)
	grip.strip(Vector2(-88,99),Vector2(88,99),25,24,50,color)
	for x in range(-77,78,11):
		grip.strip(Vector2(x-2,89),Vector2(x+2,109),3,50,51,BLACK)
	pull=part(grip,trim,layer)

func part(die,mat: Material,layer: int) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.mesh=die.finish()
	node.material_override=mat
	node.rotation.x=PI/2
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=16.
	add_child(node)
	Layers.set_mask(node,layer)
	return node

func follow(t: float):
	if stroke==t: return
	stroke=t
	var angle=.86*smoothstep(0.,.16,t)
	pull.rotation.x=PI/2-angle
	# Pivot about the two brass eyelets, not the mesh origin.
	pull.position=Vector3(0.,-.03,.038)-pull.basis*Vector3(0.,.038,.03)
