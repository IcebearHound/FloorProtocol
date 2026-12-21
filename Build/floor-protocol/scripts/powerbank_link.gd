extends RefCounted
## The phone, its short strap cable and the cell move with a single grip.
## Position the plugs at the actual USB apertures. World and view models
## share the mould, never the OLED material.
const Device=preload("res://scripts/campaign/phone_device.gd")
const Mould=preload("res://scripts/campaign/handset_mesh.gd")
const RUBBER=Color("29292e")
const EDGE=Color("575659")
const RIB=Color("121214")
static var cable: ArrayMesh

static func sync(bank: Node3D,player) -> Node3D:
	var c=player.game.campaign
	var power=c.phone_power if is_instance_valid(c) and c.enabled else null
	if bank.visible and is_instance_valid(power):
		preload("res://scripts/powerbank_model.gd").readout(bank,power,player.peer_id)
	var paired=bank.visible and is_instance_valid(power) and power.state(player.peer_id).get("source","")=="bank"
	var link=bank.get_node_or_null("Tether")
	if not paired:
		if link and link.visible:
			link.hide()
			bank.get_node("Aluminium").rotation.z=0.
		return null
	var built=not link
	if built:
		link=Node3D.new(); link.name="Tether"; link.hide(); bank.add_child(link)
		var phone=Node3D.new(); phone.name="Handset"; link.add_child(phone)
		Device.build_handset(phone); phone.scale=Vector3.ONE*.015
		phone.position=Vector3(0.,.008,.018)
		var strap=MeshInstance3D.new(); strap.name="USB"
		if not cable: cable=build_cable()
		strap.mesh=cable; strap.scale=Vector3.ONE*.01; link.add_child(strap)
	if not link.visible:
		bank.get_node("Aluminium").rotation.z=PI
		link.show()
	var percent=power.shown_percent(player.peer_id)
	if int(link.get_meta("charge",-1))!=percent:
		Device.set_display(link.get_node("Handset"),Device.Display.TETHER,percent)
		link.set_meta("charge",percent)
	return link if built else null

static func build_cable() -> ArrayMesh:
	var m=Mould.new()
	var axis=Basis(Vector3.RIGHT,PI*.5)
	var a=Vector3(1.36,-7.01,0)
	var b=Vector3(0,-5.50,1.8)
	for end in [a,b]:
		var scale=1. if end==a else .76
		m.shell(end+Vector3.DOWN*.10,1.36*scale,.58*scale,.11,.28,.055,EDGE,axis)
		m.shell(end+Vector3.DOWN*.97,1.57*scale,.85*scale,.26,1.55,.13,RUBBER,axis)
		m.shell(end+Vector3.DOWN*.4,1.58*scale,.86*scale,.26,.11,.03,Color("af6038"),axis)
		m.dot(end+Vector3.DOWN*2.,.57,.61,RUBBER,axis)
		for j in 3:
			m.dot(end+Vector3.DOWN*(1.86+.15*j),.58,.064,RIB,axis)
	# Parallel circular sections along a smooth U, with no rotation at the turn.
	var x=(b-a).slide(Vector3.UP).normalized()
	var z=x.cross(Vector3.UP)
	var start=a+Vector3.DOWN*2.25; var finish=b+Vector3.DOWN*2.25
	var leg=Vector3.DOWN*3.36
	const SEGMENTS=36
	const SIDES=10
	for i in SEGMENTS+1:
		var t=float(i)/SEGMENTS
		var pt=start.bezier_interpolate(start+leg,finish+leg,finish,t)
		var along=start.bezier_derivative(start+leg,finish+leg,finish,t).normalized()
		var across=z.cross(along)
		var offset=m.points.size()
		for j in SIDES:
			var phi=TAU*float(j)/SIDES
			var normal=across*cos(phi)+z*sin(phi)
			m.vertex(pt+normal*.184,normal,RUBBER)
			if i==0: continue
			var left=offset+j
			var right=offset+(j+1)%SIDES
			m.faces.append_array(PackedInt32Array([left-SIDES,left,right-SIDES,right-SIDES,left,right]))
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=m.points; data[Mesh.ARRAY_NORMAL]=m.normals
	data[Mesh.ARRAY_COLOR]=m.colors; data[Mesh.ARRAY_INDEX]=m.faces
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true; mat.vertex_color_is_srgb=true; mat.roughness=.56
	result.surface_set_material(0,mat)
	return result
