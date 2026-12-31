extends Node3D
## The long edge runs along the tiled wall beside the washer.
## The seal, print and sight windows face the aisle (+Z).
const Coating=preload("res://scripts/campaign/casting_surface.gd")
const Enamel=preload("res://scripts/campaign/refuge_enamel.gd")
const FACE=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const HALF_WIDTH=.415
const LID=.422
var materials={}
var tabs={}
var clasps=[]
var travel=0.

func paint(color: String,glow: float=0.0) -> StandardMaterial3D:
	if materials.has(color): return materials[color]
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color); mat.roughness=.72
	if glow>0:
		mat.emission_enabled=true; mat.emission=Color(color); mat.emission_energy_multiplier=glow
	materials[color]=mat
	return mat

func piece(at: Vector3,extent: Vector3,color: String,glow: float=0.0) -> MeshInstance3D:
	var n=MeshInstance3D.new(); var shape=BoxMesh.new(); shape.size=extent
	n.mesh=shape; n.material_override=paint(color,glow); n.position=at
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func build():
	name="ResidentialReserve"
	var shell=Coating.new()
	shell.soft(Vector3(0,.178,0),Vector3(.812,.35,.385),.039,Color.WHITE,Coating.JADE,Basis.IDENTITY,.019)
	shell.soft(Vector3(0,.024,0),Vector3(.826,.046,.396),.046,Color.WHITE,Coating.RUBBER,Basis.IDENTITY,.01)
	shell.soft(Vector3(0,.346,0),Vector3(.823,.024,.397),.04,Color.WHITE,Coating.RUBBER)
	shell.soft(Vector3(0,.389,0),Vector3(.83,.066,.406),.037,Color.WHITE,Coating.JADE,Basis.IDENTITY,.015)
	for side in [-1,1]:
		for x in [-.341,-.282,.282,.341]:
			shell.soft(Vector3(x,.19,side*.19),Vector3(.024,.305,.028),.011,Color.WHITE,Coating.JADE,Basis.IDENTITY,.009)
		for x in [-.379,.379]:
			shell.soft(Vector3(x,.387,side*.176),Vector3(.069,.076,.061),.022,Color.WHITE,Coating.RUBBER,Basis.IDENTITY,.012)
			shell.stud(Vector3(x,.425,side*.176),.64,Basis.IDENTITY)
		for z in [-.13,.13]:
			shell.soft(Vector3(side*.41,.344,z),Vector3(.025,.143,.06),.008,Color.WHITE,Coating.RUBBER)
			shell.soft(Vector3(side*.428,.36,z),Vector3(.019,.086,.046),.009,Color.WHITE,Coating.ZINC)
			shell.rod(Vector3(side*.427,.404,z-.022),Vector3(side*.427,.404,z+.022),.009,Color.WHITE,Coating.COPPER)
			shell.rod(Vector3(side*.43,.403,z),Vector3(side*.398,.433,z),.012,Color.WHITE,Coating.ZINC)
			clasp(side,z)
		# Angled mounts, steel bail and ribbed overmould on both ends.
		shell.soft(Vector3(side*HALF_WIDTH,.212,0),Vector3(.023,.116,.203),.01,Color.WHITE,Coating.IRON)
		for z in [-.076,.076]:
			shell.rod(Vector3(side*.415,.234,z),Vector3(side*.451,.216,z),.014,Color.WHITE,Coating.ZINC,14)
		shell.rod(Vector3(side*.451,.216,-.08),Vector3(side*.451,.216,.08),.016,Color.WHITE,Coating.RUBBER,16)
		for index in 12:
			var z=index*.011-.063
			shell.rod(Vector3(side*.451,.216,z),Vector3(side*.451,.216,z+.006),.017,Color.WHITE,Coating.RUBBER,16)
		shell.soft(Vector3(side*.333,.424,0),Vector3(.022,.008,.354),.008,Color.WHITE,Coating.ORANGE)
		shell.soft(Vector3(0,.424,side*.17),Vector3(.619,.008,.017),.008,Color.WHITE,Coating.JADE)
	# A faded reflective coating keeps the ribs legible in the unlit room.
	var body=shell.attach(self,"EnamelShell")
	for i in body.mesh.get_surface_count():
		var mat=body.mesh.surface_get_material(i)
		if mat.albedo_texture==Coating.COATS[Coating.JADE][0]: mat.albedo_color=Color("88a6e9")
		if mat.albedo_texture in [Coating.COATS[Coating.JADE][0],Coating.COATS[Coating.ORANGE][0]]:
			mat.emission_enabled=true; mat.emission=mat.albedo_color
			mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission_texture=mat.albedo_texture; mat.emission_energy_multiplier=.12
	tag()

func clasp(side: int,z: float):
	var clip=Node3D.new(); add_child(clip)
	clip.position=Vector3(side*.394,.433,z)
	clasps.append(clip)
	var lever=Coating.new()
	lever.soft(Vector3(-side*.015,0,0),Vector3(.078,.013,.054),.008,Color.WHITE,Coating.ZINC)
	lever.rod(Vector3(0,0,-.031),Vector3(0,0,.031),.008,Color.WHITE,Coating.COPPER,14)
	lever.soft(Vector3(-side*.042,0,0),Vector3(.031,.018,.054),.006,Color.WHITE,Coating.RUBBER)
	for i in 3: lever.box(Vector3(-side*.042,.009,.012*(i-1)),Vector3(.022,.002,.006),Color.WHITE,Coating.ORANGE)
	lever.attach(clip,"Latch")

func tag():
	Enamel.fit(self,"InventoryPlate",Enamel.LID,Vector3(.168,LID+.003,0),FACE,Vector2(.268,.268))
	for i in 3:
		var key=["bread","water","parts"][i]
		tabs[key]=piece(Vector3(.168+(i-1)*.08,LID+.004,.104),Vector3(.04,.002,.008),"373544",.04)

func handles(opened: bool):
	var next=move_toward(travel,1. if opened else 0.,get_process_delta_time()*6.)
	if next==travel: return
	travel=next
	for i in clasps.size(): clasps[i].rotation.z=(1 if i<2 else -1)*smoothstep(0.,1.,travel)*1.95

func show_stock(goods: Dictionary):
	for item in tabs:
		var mat=paint("ffb249",.95) if int(goods.get(item,0))>0 else materials["373544"]
		if tabs[item].material_override!=mat: tabs[item].material_override=mat
