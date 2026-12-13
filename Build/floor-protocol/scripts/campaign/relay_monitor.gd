extends "res://scripts/campaign/prop_surface.gd"
## Pocket unit 07. The visible face is +Y, the same palm space as the
## food tins. Millimetres in the shell and one dynamic phosphor sweep.
const SHELL=Color("dcae46")
const LIP=Color("936022")
const LIGHT=Color("ffe893")
const RUBBER=Color("24292b")
const CORE=Color("102426")
const CHROME=Color("aaa899")
const GLASS=Color("114c42")
const FACE=Color("85fed1")
const IVORY=Color("f0e5cb")
const RED=Color("bd4931")
static var shell: ArrayMesh
static var sweep: BoxMesh

func bevel(x: float,z: float,w: float,h: float,r: float,low: float,high: float,paint: Color):
	var points=PackedVector2Array()
	for side in 4:
		var center=Vector2(x+(w*.5-r)*(1 if side in [0,3] else -1),z+(h*.5-r)*(1 if side<2 else -1))
		for n in 6: points.append(center+Vector2.RIGHT.rotated(PI*.5*(side+n*.2))*r)
	slab(points,low,high,paint)

func cable(a: Vector2,b: Vector2,c: Vector2,shade: Color):
	var from=a
	for i in range(1,16):
		var t=i/15.
		var to=a.lerp(b,t).lerp(b.lerp(c,t),t)
		strip(from,to,4,0,4,shade)
		disc(to,2,0,4,shade,8)
		from=to

func housing() -> ArrayMesh:
	bevel(0,0,180,133,19,-29,-26,RUBBER)
	bevel(0,0,188,142,19,-26,-16,LIP)
	bevel(0,0,192,143,18,-17,0,SHELL)
	bevel(0,0,194,145,19,-4,2,RUBBER)
	bevel(0,0,192,143,18,2,18,SHELL)
	bevel(0,0,185,137,16,18,21,LIGHT)
	bevel(0,0,181,135,16,21,23,SHELL)
	for side in [-1,1]:
		for end in [-1,1]:
			var pt=Vector2(side*79,end*56)
			bevel(side*84,end*59,29,29,11,-27,25,RUBBER)
			disc(pt,4.3,25,26,CHROME)
			strip(pt-Vector2(2,2),pt+Vector2(2,2),1.3,26,26.3,RUBBER)
		for i in 5:
			bevel(side*95,i*12-24,7,8,2,3,16,LIP)
		for i in 4:
			bevel(side*(52+8*i),0,5,83,2,-30,-29,RUBBER)
	bevel(-16,-9,127,90,10,23,26,LIP)
	bevel(-16,-9,124,88,10,26,29,RUBBER)
	bevel(-16,-9,110,69,6,29,30,CORE)
	for i in 10: strip(Vector2(-64+i*10,-37),Vector2(-64+i*10,19),.65,30,30.2,GLASS)
	for i in 6: strip(Vector2(-65,-35+10*i),Vector2(33,-35+10*i),.65,30,30.2,GLASS)
	var pulse=[Vector2(-65,-7),Vector2(-46,-7),Vector2(-41,-13),Vector2(-34,-7),Vector2(-28,-7),Vector2(-24,0),Vector2(-17,-31),Vector2(-11,10),Vector2(-5,-7),Vector2(9,-7),Vector2(15,-14),Vector2(21,-7),Vector2(34,-7)]
	for i in range(1,pulse.size()): strip(pulse[i-1],pulse[i],2.6,30.3,31,FACE)
	for i in 4: bevel(-61+6*i,16,4,6,1,30.3,31,FACE)
	for i in 7: bevel(62,-40+i*5,17,2.7,1,23,24,LIP)
	disc(Vector2(63,18),16,23,26,RUBBER,32)
	disc(Vector2(63,18),12,26,30,RED,32)
	bevel(63,18,4,15,1,30,31,IVORY); bevel(63,18,15,4,1,30,31.1,IVORY)
	bevel(-24,50,76,17,2,23,24,IVORY)
	for i in 18: bevel(-56+i*2,50,1.4 if i%3 else .6,11,0.24,24,24.5,RUBBER)
	for i in 2:
		disc(Vector2(39+15*i,48),5,23,25,RUBBER)
		disc(Vector2(39+15*i,48),3.3,25,26,FACE if i else RED)
	bevel(1,71,41,19,5,-14,13,RUBBER)
	for i in 4: bevel(0,76+i*4,20-2*i,4,1,-6,8,RUBBER)
	cable(Vector2(0,89),Vector2(-67,126),Vector2(-83,64),RUBBER)
	cable(Vector2(3,89),Vector2(-65,142),Vector2(-90,60),RED)
	return finish()

static func make() -> Node3D:
	if shell==null:
		shell=new().housing()
		sweep=BoxMesh.new(); sweep.size=Vector3(.002,.001,.055)
		var mat=StandardMaterial3D.new(); mat.albedo_color=FACE
		mat.emission_enabled=true; mat.emission=FACE; mat.emission_energy_multiplier=1.7; sweep.material=mat
	var unit=Node3D.new(); unit.name="PocketRelay"
	var body=MeshInstance3D.new(); body.mesh=shell; unit.add_child(body)
	var cursor=MeshInstance3D.new(); cursor.name="Sweep"; cursor.mesh=sweep
	unit.add_child(cursor); cursor.position=Vector3(-.061,.032,-.009)
	var serial=Label3D.new(); serial.text="HY · 07"
	serial.position=Vector3(-.004,.025,.05); serial.rotation.x=-PI*.5
	serial.font=preload("res://scripts/registry_skin.gd").INDEX
	serial.font_size=48; serial.pixel_size=.00022; serial.outline_size=0; serial.modulate=RUBBER
	unit.add_child(serial)
	return unit

static func update(unit: Node3D,fraction: float):
	unit.get_node("Sweep").position.x=lerpf(-.061,.032,fraction)
