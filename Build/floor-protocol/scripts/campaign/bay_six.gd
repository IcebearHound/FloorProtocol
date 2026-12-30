extends Node3D
## Local metres in the actual B01 room, after its rotation to the north
## road. The break between the two solids is the locked-door return aisle.
const Joinery=preload("res://scripts/campaign/bay_millwork.gd")
const Felt=preload("res://scripts/campaign/contact_felt.gd")
const BED=Vector3(6.55,0,-1.515)
const LOCKER=Vector3(6.048,0,1.621)
const CALL=Vector3(5.238,1.569,1.854)
const HEAD=Vector3(.919,2.085,.981)
const ANNIVERSARY=preload("res://assets/clinic_2013/window_seat.png")
var cot: MeshInstance3D
var photograph: MeshInstance3D
var curtain: MeshInstance3D
var reading: SpotLight3D
var chair: Node3D
var solids: Array[StaticBody3D]=[]
var last_chair=Vector3.INF
var drift=0.
var speed=0.

func install(room,hospital: Node3D,rig,patient_chair: Node3D):
	name="Observation06"
	room.add_child(self)
	chair=patient_chair
	var floor_three=hospital.get_node("HospitalUpper/Floor3")
	for source in floor_three.get_children():
		if source.get_meta("hospital_prop","")=="bed_hospital":
			fit_bed(source.find_children("*","MeshInstance3D",true,false)[0],floor_three)
			break
	var metal=Joinery.new()
	metal.pose=Transform3D(Basis(Vector3.UP,PI),LOCKER)
	metal.locker()
	metal.pose=Transform3D(Basis.IDENTITY,LOCKER)
	metal.keepsakes()
	stand("Locker",LOCKER,Vector3(.542,Joinery.HEIGHT,.415))
	var front=Transform3D(Joinery.TILT,LOCKER+Joinery.PHOTO)
	var print_material=StandardMaterial3D.new()
	print_material.albedo_texture=ANNIVERSARY
	# The same factory bus photo is tucked into the folder upstairs.
	print_material.uv1_scale=Vector3(8./9.,1.,1.)
	print_material.uv1_offset=Vector3(1./18.,0.,0.)
	print_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	print_material.roughness=.55
	photograph=MeshInstance3D.new()
	photograph.name="Anniversary"
	photograph.mesh=QuadMesh.new(); photograph.mesh.size=Joinery.PRINT_SIZE
	photograph.mesh.material=print_material
	photograph.transform=front.translated_local(Vector3.BACK*.001)
	photograph.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(photograph)
	var wall=Transform3D(Basis(Vector3.UP,PI),CALL)
	metal.pose=wall
	metal.call_strip()
	var number=rig.print_on(self,wall*Vector3(.96,0,.053),"06",.196,Joinery.IVORY)
	number.rotation.y=PI; number.font=room.Index
	var bar=rig.panel_mesh(self,wall*Vector3(0,.37,.079),Vector3(1.93,.029,.124),room.diffuser)
	bar.name="ReadingStrip"
	reading=room.spot(self,wall*Vector3(-.465,.337,.369),Color("ffe6bf"),65.,1.94)
	metal.pose=Transform3D(Basis.IDENTITY,BED)
	metal.track()
	metal.pose=Transform3D(Basis(Vector3.UP,-.26),BED+Vector3(.449,0,.622))
	metal.drip()
	metal.pose=Transform3D(Basis(Vector3.UP,-1.15),BED+HEAD)
	metal.casting(Vector3.ZERO,Vector3(.428,.298,.026),.038,Joinery.ZINC)
	metal.casting(Vector3(0,0,.013),Vector3(.404,.267,.009),.031,Joinery.GLAZE,Color("1c554f"))
	var sign_face=rig.print_on(self,metal.pose*Vector3(0,0,.021),"06",.231,Joinery.IVORY)
	sign_face.rotation.y=-1.15; sign_face.font=room.Index
	metal.pose=Transform3D(Basis.IDENTITY,BED+Vector3(-.016,Joinery.DROP,-.708))
	metal.pleats(2.154,13)
	metal.pose=Transform3D(Basis(Vector3.UP,-PI*.5),BED+Vector3(1.18,Joinery.DROP,0))
	metal.pleats(1.316,8)
	metal.attach(self,"ObservationJoinery")
	var hanging=Joinery.new()
	hanging.pleats(.34,6)
	curtain=hanging.attach(self,"GatheredEnd")
	curtain.position=BED+Vector3(-.936,Joinery.DROP,.715)
	var shade=Felt.new()
	shade.patch(BED,1.47,.759,.3,true)
	shade.patch(LOCKER,.359,.296,.42,true)
	for x in [-1,1]:
		for z in [-1,1]:
			shade.patch(BED+Vector3(x*1.038,0,z*.457),.13,.105,.48)
			shade.patch(LOCKER+Vector3(x*.208,0,z*.137),.082,.064,.47)
	shade.patch(LOCKER+Joinery.CUP,.083,.073,.54)
	var foot=front*Vector3(0,-.18,0); foot.y=Joinery.HEIGHT
	shade.patch(foot,.207,.134,.25)
	shade.lay(self,"Contact",1)
	visibility_changed.connect(display)
	display()

func fit_bed(original: MeshInstance3D,upper: Node3D):
	# Only borrow the authored mesh and its finishes. No borrowed bodies,
	# floor culling, visibility ranges or mutation of the upstairs bed.
	var axes=(upper.global_transform.affine_inverse()*original.global_transform).basis
	var bounds=Transform3D(axes,Vector3.ZERO)*original.get_aabb()
	var base=bounds.get_center(); base.y=bounds.position.y
	cot=MeshInstance3D.new()
	cot.name="ObservationBed"
	cot.mesh=original.mesh
	for i in cot.mesh.get_surface_count():
		cot.set_surface_override_material(i,original.get_active_material(i))
	cot.transform=Transform3D(axes,BED-base)
	cot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(cot)
	stand("Bed",BED,Vector3(bounds.size.x,1.09,bounds.size.z))

func stand(title: String,at: Vector3,size: Vector3):
	var body=StaticBody3D.new(); body.name=title
	body.collision_layer=0; body.collision_mask=0
	body.position=at+Vector3.UP*size.y*.5
	var solid=CollisionShape3D.new(); solid.shape=BoxShape3D.new(); solid.shape.size=size
	body.add_child(solid)
	add_child(body)
	solids.append(body)

func display():
	for body in solids: body.collision_layer=1 if is_visible_in_tree() else 0
	last_chair=Vector3.INF; speed=0.; drift=0.
	curtain.rotation.x=0.

func follow(dt: float):
	# No timer and no stored story bit: only a moving chair can stir the
	# leading hem. A stopped or freshly restored chair produces no gust.
	var at=to_local(chair.global_position)
	if last_chair.is_finite():
		var dx=at.x-last_chair.x
		if dx>0. and dx<.4: speed+=.25*dx*smoothstep(3.56,4.56,at.x)
	last_chair=at
	if speed==0. and drift==0.: return
	var h=minf(dt,.08)
	speed=(speed-27.*drift*h)*exp(-3.7*h)
	drift=clampf(drift+h*speed,-.022,.022)
	if absf(speed)+absf(drift)<.0008: speed=0.; drift=0.
	curtain.rotation.x=drift
