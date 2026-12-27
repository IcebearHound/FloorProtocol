extends "res://scripts/campaign/field_hardware.gd"
## PA-02: the same loudspeaker, glass and controls as the close-up.
## Both circuits draw on one battery; never infer power from a flash.
const PA=preload("res://assets/night_round/pa_02.png")
const BODY=Color("bdd0ce")
const BRONZE=Color("ffc777")
const WIDTH=.30
const CENTRE=Vector3(0,-.209,.101)
const PILOT=Vector3(.008,-.163,.105)
const GLASS_X=.064
const LO=Color("f4694d")
const MID=Color("ffbe58")
const HI=Color("8ce5c4")
var empty: Node3D
var lamp: OmniLight3D
var lever: MeshInstance3D
var pilot: MeshInstance3D
var bars: Array[MeshInstance3D]=[]
var previous=-1
var remote=false

static func tint(percent: int) -> Color:
	return LO if percent<=20 else MID if percent<=50 else HI

func build(beacon: Node3D):
	# The charge unit is present before the beacon test. Do not put a
	# second invisible post or a duplicate anchor under the installed lamp.
	empty=Node3D.new(); empty.name="EmptyStand"; add_child(empty)
	empty.position.y=-.105
	for key in ["StandStem","StandFoot","Clamp"]:
		empty.add_child(beacon.get_node(key).duplicate())
	var m=Castings.new()
	m.casting(Vector3(0,-.209,-.003),Vector3(.31,.175,.194),.022,Castings.IRON,BODY)
	for y in [-.129,-.289]:
		m.soft(Vector3(0,y,0),Vector3(.323,.022,.216),.028,Color.WHITE,Castings.ZINC,Basis.IDENTITY,.004)
		m.soft(Vector3(0,y-.011,0),Vector3(.32,.009,.211),.027,Color.WHITE,Castings.RUBBER,Basis.IDENTITY,.002)
	m.casting(Vector3(0,-.209,.0965),Vector3(.306,.157,.008),.010,Castings.RUBBER)
	# The faceplate is an actual casting: grille bezel and both controls
	# stand proud of the paint, even under a glancing torch.
	var mouth=Vector3(-.081,-.209,.102)
	m.turn(mouth,[Vector2(.063,.001),Vector2(.062,.005),Vector2(.060,.006),Vector2(.058,.003),Vector2(.058,.000)],BRONZE,Castings.METAL,52,Castings.FACE)
	for side in [-1.,1.]:
		for dx in [-.119,.115]:
			m.stud(Vector3(dx,-.118,side*.071),.52,Basis.IDENTITY)
		for row in 8:
			m.soft(Vector3(.155*side,-.253+row*.012,-.012),Vector3(.117,.006,.008),.003,Color.WHITE,Castings.RUBBER,Castings.AXLE*Basis(Vector3.UP,PI*.5),.001)
	# The rubber-sheathed lead goes back into a strain relief at the
	# base, never into the door swing or through the player's path.
	m.sweep(PackedVector3Array([Vector3(.102,-.251,-.094),Vector3(.103,-.261,-.142),Vector3(.092,-.371,-.157),Vector3(.047,-.443,-.133),Vector3(-.006,-.498,-.061),Vector3(0,-.538,-.013)]),.007,Color.WHITE,Castings.RUBBER)
	m.rod(Vector3(.102,-.251,-.098),Vector3(.102,-.258,-.128),.014,BODY,Castings.ZINC,10)
	m.rod(Vector3(0,-.549,0),Vector3(0,-.526,0),.028,Color.WHITE,Castings.RUBBER,18)
	m.turn(PILOT,[Vector2(.009,-.003),Vector2(.009,.001),Vector2(.008,.004),Vector2(.006,.003)],BRONZE,Castings.METAL,16,Castings.FACE)
	var switch_at=Vector3(.028,-.24,.109)
	m.casting(switch_at,Vector3(.057,.050,.015),.009,Castings.RUBBER)
	m.casting(Vector3(.102,-.24,.108),Vector3(.072,.050,.014),.009,Castings.ZINC)
	m.casting(Vector3(.102,-.24,.116),Vector3(.063,.042,.010),.006,Castings.RUBBER)
	for row in 4:
		m.casting(Vector3(.101,-.253+.008*row,.121),Vector3(.041,.003,.003),.001,Castings.IRON)
	m.attach(self,"Enclosure")
	var key=Castings.new()
	key.casting(Vector3.ZERO,Vector3(.043,.041,.015),.005,Castings.ORANGE)
	key.casting(Vector3(0,.009,.008),Vector3(.019,.003,.002),.0008,Castings.PAINT,PAPER)
	lever=key.attach(self,"OutsideCircuit")
	lever.position=switch_at+Vector3.BACK*.009
	var face=StandardMaterial3D.new()
	face.albedo_texture=PA; face.roughness=.52; face.metallic=.21
	face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var skin=MeshInstance3D.new()
	var paper=QuadMesh.new(); paper.size=Vector2(WIDTH,WIDTH*.5); paper.material=face
	skin.mesh=paper; skin.position=CENTRE; skin.name="PA02"
	skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(skin)
	print_on(self,Vector3(.075,-.163,.103),"外 放",.019)
	pilot=plate(self,PILOT+Vector3.BACK*.005,Vector3(.010,.010,.004),WIRE)
	lit(pilot,WIRE)
	for i in 5:
		var at=Vector3(GLASS_X+(i-2)*.025,-.19,.103)
		var bar=plate(self,at,Vector3(.021,.009,.003),GREEN)
		lit(bar,GREEN); bar.name="Cell"+str(i); bars.append(bar)
	lamp=light(self,Vector3(.08,.27,.35),Color("ffd698"),.48,1.2)

func display(installed: bool,outer: bool,energy: float,seconds: float):
	empty.visible=not installed
	var percent=ceili(clampf(energy,0.,100.))
	var audible=outer and percent>0
	if audible!=remote or previous<0:
		remote=audible
		pilot.visible=audible
		lever.rotation.x=.27 if audible else -.27
		lamp.light_color=Color("ff572b") if audible else Color("ffd698")
	if percent!=previous:
		var tone=tint(percent)
		for i in bars.size():
			var segment=bars[i]
			segment.visible=percent>20*i
			segment.material_override.albedo_color=tone
			segment.material_override.emission=tone
		previous=percent
	lamp.light_energy=.57+.23*sin(seconds*7.) if audible else .48
