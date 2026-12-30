extends Node3D

const Motion=preload("res://scripts/actor_motion.gd")
var limbs: Array = []
var head: Node3D
var is_warden = false
var moving = false
var clock = 0.0

func material(color: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.82
	if emission > 0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m

func part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, size: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var p = MeshInstance3D.new()
	p.mesh = mesh
	p.material_override = mat
	p.position = pos
	p.scale = size
	parent.add_child(p)
	return p

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material):
	var mesh = BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, pos, mat)

func sphere(parent: Node3D, pos: Vector3, radius: float, size: Vector3, mat: Material):
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 16
	mesh.rings = 8
	return part(parent, mesh, pos, mat, size)

func tapered(parent: Node3D,pos: Vector3,top: float,bottom: float,height: float,mat: Material,depth: float=1.0):
	var mesh=CylinderMesh.new()
	mesh.top_radius=top
	mesh.bottom_radius=bottom
	mesh.height=height
	mesh.radial_segments=10
	return part(parent,mesh,pos,mat,Vector3(1,1,depth))

func build(warden: bool = false, role: int = 0):
	is_warden = warden
	var cloth = material(Color("202d2b") if warden else [Color("354e48"),Color("273c49"),Color("67583c"),Color("454e44")][role % 4])
	var black = material(Color("090d0d"))
	var skin = material(Color("b8b9a3"))
	var height = 1.16 if warden else 1.0
	scale.y = height
	tapered(self,Vector3(0,1.13,0),.23,.26,.70,cloth,.61)
	tapered(self,Vector3(0,1.51,0),.061,.075,.19,skin,.9)
	box(self,Vector3(0,1.16,.159),Vector3(.018,.6,.01),black)
	box(self, Vector3(0,1.48,0), Vector3(.43,.09,.27),black)
	for side in [-1,1]:
		var leg = Node3D.new()
		leg.position=Vector3(side*.12,.85,0)
		add_child(leg)
		tapered(leg,Vector3(0,-.34,0),.083,.058,.69,black,.94)
		box(leg,Vector3(0,-.79,.055),Vector3(.15,.11,.26),black)
		limbs.append(leg)
		var arm=Node3D.new()
		arm.position=Vector3(side*.27,1.43,0)
		add_child(arm)
		tapered(arm,Vector3(side*.015,-.32,0),.085,.052,.64,cloth,.86)
		sphere(arm,Vector3(side*.015,-.72,.01),.08,Vector3(.65,1.7,.7),skin)
		for finger in range(3):
			tapered(arm,Vector3(side*.015+(finger-1)*.024,-.844,.035),.009,.007,.115,skin)
		limbs.append(arm)
	head=Node3D.new()
	head.position=Vector3(0,1.70,0)
	add_child(head)
	sphere(head,Vector3.ZERO,.19,Vector3(.85,1.27,.83),skin)
	for side in [-1,1]:
		sphere(head,Vector3(side*.068,.038,.144),.04,Vector3(.8,1.22,.10),black)
	if warden:
		for i in range(11):
			var a = float(i)/10.0
			var mouth = sphere(head,Vector3((a-.5)*.21,-.095+pow(a-.5,2)*.14,.137),.022,Vector3(1,.6,.35),black)
			mouth.rotation.z = (a-.5)*1.2
		for i in range(7):
			var x=(float(i)-3)*.023
			box(head,Vector3(x,-.082+pow(x*3,2)*.11,.147),Vector3(.013,.012,.005),skin)
	else:
		box(head,Vector3(0,.19,-.015),Vector3(.38,.065,.32),cloth)
		box(head,Vector3(0,-.082,.15),Vector3(.095,.018,.008),black)
	box(self,Vector3(-.12,1.28,.13),Vector3(.09,.13,.015),material(Color("ceccb2")))
	for i in range(3):
		box(self,Vector3(-.12,1.30-i*.024,.14),Vector3(.065,.008,.005),black)

func _process(delta):
	clock += delta
	var key="walk" if moving else "idle"
	var data=Motion.Style.take(Motion.Style.source(key,is_warden))
	var phase=fposmod(clock/Motion.DURATIONS[key],1.)
	var blend=1.-exp(-delta*15.)
	# Rigid proxy: project the shoe path onto its single hip link.
	for i in range(0,limbs.size(),2):
		var side="right_" if i==0 else "left_"
		var step=Motion.Style.sample(data[side+"step"],phase) if moving else Vector3.ZERO
		var target=-atan2(step.z,.79-step.y)
		limbs[i].rotation.x=lerpf(limbs[i].rotation.x,target,blend)
		limbs[i].position.y=lerpf(limbs[i].position.y,.06+.79*cos(target)+step.y,blend)
		var swing=Motion.Style.sample(data[side+"arm"],phase)
		limbs[i+1].rotation=limbs[i+1].rotation.lerp(swing,blend)
	if is_instance_valid(head):
		var look=Motion.Style.sample(data.head,phase)+Motion.Style.sample(data.neck,phase)
		if is_warden: look.z+=.17
		head.rotation=head.rotation.lerp(look,blend)
