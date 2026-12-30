extends "res://scripts/campaign/field_hardware.gd"
## The printed surface itself is the observation target. Only the courier
## supplies the dynamic number; neither texture contains a baked-in code.
const WAYBILL=preload("res://assets/fieldwork/waybill.png")
const FREEZER=preload("res://assets/fieldwork/cold_chain.png")

func slip(food: bool):
	var face=MeshInstance3D.new()
	face.name="Adhesive"
	face.mesh=QuadMesh.new()
	face.mesh.size=Vector2(.324,.209)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=FREEZER if food else WAYBILL
	mat.roughness=.86
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	face.material_override=mat
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)

func address(box: Node3D,width: float):
	box.add_child(self)
	name="AuntWaybill"
	scale=Vector3.ONE*(width/.5)
	position=Vector3(0,.154,-.018)*(width/.5)
	rotation=Vector3(-PI/2,.055,0)
	slip(false)
	# A second, small sorting stub is legible from the queue. The full
	# instruction is for the carrier looking down at the parcel.
	var stub=Node3D.new()
	box.add_child(stub)
	stub.name="SortingStub"
	stub.scale=scale
	stub.position=Vector3(.068,.005,.182)*(width/.5)
	stub.rotation.z=-.062
	plate(stub,Vector3.ZERO,Vector3(.155,.11,.001),Color("fff1ca"))
	plate(stub,Vector3(-.067,0,.0007),Vector3(.012,.11,.0006),Color("b13e26"))
	print_on(stub,Vector3(.008,0,.0014),"101",.064,INK)
	print_on(self,Vector3(.011,.071,.0012),"槐 荫 驿 站    /    张女士",.025,Color("173d68"))
	print_on(self,Vector3(-.066,.003,.0012),"101",.076,INK)
	print_on(self,Vector3(.069,.004,.0012),"请先来电\n勿放门口",.024,INK)

func attach(box: Node3D,food: bool,number: String,width: float=.65) -> Label3D:
	box.add_child(self)
	if food:
		position=Vector3(.007,.189,.17)
		rotation.z=-.053
		plate(self,Vector3(.006,-.01,-.003),Vector3(.333,.211,.003),Color("af9d7e")).rotation.z=.062
		print_on(self,Vector3(.06,.052,.002),"冷 链    /    -18°C",.022,Color("8f371f"))
		print_on(self,Vector3(.065,-.054,.002),"已 签 收",.024,Color("aa3720")).rotation.z=.094
	else:
		var factor=width/.65
		scale=Vector3.ONE*factor
		position=Vector3(0,.238,-.05)*factor
		rotation=Vector3(-1.075,PI,0.)
		# Folded carbon copy. Its viewer-facing edge meets the taped lid.
		plate(self,Vector3(0,0,-.002),Vector3(.325,.209,.003),Color("dfceb3"))
		plate(self,Vector3(0,.162,-.088),Vector3(.324,.209,.003),Color("d5bb96")).rotation.x=2.15
		light(self,Vector3(.14,.09,.48),Color("fff1d7"),.28,1.23)
		print_on(self,Vector3(.01,.071,.002),"槐 荫 快 递    /    交付联",.026,Color("173d68"))
	slip(food)
	var words="速冻披萨" if food else number
	var size=.043 if food else .073 if number.length()<=4 else .032
	var text=print_on(self,Vector3(.061 if food else .012,0,.0024),words,size,INK)
	text.name="DeliveryLabel"; text.set_meta("paper_waybill",true)
	return text

# Only the first visitor carries the torn picking list. Its right corner
# curls off the lid. Leave the old food label and its optical target clear.
func picking(glass: bool):
	var lip=mount(self,Vector3(-.061,-.087,.006))
	lip.rotation.z=-.129
	var paper_mesh=SurfaceTool.new()
	paper_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=20
	for i in n+1:
		var u=float(i)/n
		var curl=maxf(0.,u-.63)
		for side in 2:
			paper_mesh.set_uv(Vector2(u,side))
			paper_mesh.set_normal(Vector3(-curl*.77,0,1).normalized())
			paper_mesh.add_vertex(Vector3((u-.5)*.277,(.5-side)*.093,.108*curl*curl+.0015*sin(u*PI)))
		if i>0:
			var old=2*i-2
			for index in [0,2,1,1,2,3]: paper_mesh.add_index(old+index)
	var paper=MeshInstance3D.new()
	paper.name="TornPickingList"
	paper.mesh=paper_mesh.commit()
	var stock=StandardMaterial3D.new()
	stock.albedo_texture=load("res://assets/backline/dispatch.png")
	stock.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	stock.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	stock.alpha_scissor_threshold=.52
	stock.cull_mode=BaseMaterial3D.CULL_DISABLED
	stock.roughness=.89
	paper.material_override=stock
	lip.add_child(paper)
	print_on(lip,Vector3(-.033,.014,.003),"分拣  /  摄像头×2",.015,Color("192948"))
	print_on(lip,Vector3(-.033,-.009,.003),"另包：玻璃" if glass else "单件",.014,Color("792e1f"))
