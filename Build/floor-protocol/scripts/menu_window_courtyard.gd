extends Node3D
## Actual 3D light well outside the duty room, shared by both renderers.
var surfaces={}
func build():
	name="ExteriorLightwell"
	var concrete=StandardMaterial3D.new(); concrete.albedo_color=Color("929b91"); concrete.roughness=.96
	concrete.albedo_texture=preload("res://assets/menu_registry/Atmosphere/Concrete033_2K_Color.jpg")
	concrete.uv1_triplanar=true; concrete.uv1_scale=Vector3(.24,.24,.24)
	var iron=StandardMaterial3D.new(); iron.albedo_color=Color("202c29"); iron.roughness=.9
	var dark=StandardMaterial3D.new(); dark.albedo_color=Color("060b0a"); dark.roughness=.84
	_box("OppositeFacade",Vector3(11,-.2,-17),Vector3(.4,25,48),concrete)
	_box("ReturnWall",Vector3(8,-.2,-32),Vector3(6,25,.35),concrete)
	for floor_index in range(-3,5):
		var y=floor_index*2.95
		_box("ConcreteCourse",Vector3(10.73,y-1.30,-17),Vector3(.26,.12,45),concrete)
		for bay in 9:
			var z=2.0-bay*4.1
			_box("WindowRecess",Vector3(10.70,y,z),Vector3(.08,1.67,1.2),dark)
			_box("ExteriorSill",Vector3(10.53,y-.87,z),Vector3(.5,.1,1.4),concrete)
			_box("FarMullion",Vector3(10.64,y,z),Vector3(.1,1.67,.035),iron)
			if (bay==4 and floor_index==0) or (bay==7 and floor_index==2):
				var glow=StandardMaterial3D.new(); glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
				glow.albedo_color=Color("4e5a45") if bay==4 else Color("393c31")
				_box("OccupiedWindow",Vector3(10.61,y+.15,z-.32),Vector3(.02,1.25,.44),glow)
	for z in [-5.5,-22.0]:
		_box("DrainPipe",Vector3(10.35,0,z),Vector3(.09,24,.09),iron)
		for y in [-6,0,6]: _box("PipeBracket",Vector3(10.37,y,z),Vector3(.21,.055,.18),iron)
	_box("NearReveal",Vector3(3.75,2.77,-2),Vector3(1,.23,3.65),concrete)
	var moon=DirectionalLight3D.new(); moon.name="OvercastSky"
	moon.rotation_degrees=Vector3(-34,-63,0); moon.light_color=Color("819b94"); moon.light_energy=1.0
	moon.light_cull_mask=2
	moon.layers=2
	if RenderingServer.get_current_rendering_method()=="gl_compatibility": moon.light_energy=1.75
	moon.shadow_enabled=false; add_child(moon)
	# Hundreds of static facade pieces become five material draws, once at build.
	for material in surfaces:
		var geometry=MeshInstance3D.new(); geometry.name="FacadeBatch"
		geometry.mesh=surfaces[material].commit(); geometry.material_override=material
		geometry.layers=2; add_child(geometry)
	surfaces.clear()

func _box(_label: String,at: Vector3,dimensions: Vector3,material: Material):
	var box=BoxMesh.new(); box.size=dimensions
	if not surfaces.has(material):
		var surface=SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surfaces[material]=surface
	surfaces[material].append_from(box,0,Transform3D(Basis.IDENTITY,at))
