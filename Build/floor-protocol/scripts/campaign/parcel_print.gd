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
	print_on(self,Vector3(.011,.071,.0012),"槐 荫 驿 站    /    张女士",.025,TEAL)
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
		print_on(self,Vector3(.01,.071,.002),"槐 荫 快 递    /    House",.026,TEAL)
	slip(food)
	var words="速冻披萨" if food else number
	var size=.043 if food else .073 if number.length()<=4 else .032
	var text=print_on(self,Vector3(.061 if food else .012,0,.0024),words,size,INK)
	text.name="DeliveryLabel"; text.set_meta("paper_waybill",true)
	return text
