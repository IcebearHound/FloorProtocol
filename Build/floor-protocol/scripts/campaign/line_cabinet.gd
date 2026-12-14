extends Node3D
## A-02 full-size listening model. The shelf copy is scaled in metres and
## has a shorter rear lead, fewer bevel segments and no studio light.
var indicator: StandardMaterial3D
var volume: Node3D
var compact=false
var grain=preload("res://shaders/listening_housing.gdshader")

func surface(hex: String,rough: float=.66,metal: float=.0) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(hex); mat.roughness=rough; mat.metallic=metal
	return mat

func put(parent: Node3D,mesh: Mesh,mat: Material,at: Vector3) -> MeshInstance3D:
	var item=MeshInstance3D.new(); item.mesh=mesh
	item.material_override=mat; parent.add_child(item); item.position=at
	return item

func rounded(at: Vector3,dimensions: Vector3,color: String,radius: float) -> MeshInstance3D:
	var mesh=BoxMesh.new(); mesh.size=dimensions
	mesh.subdivide_width=8 if compact else 36
	mesh.subdivide_height=12 if compact else 36
	mesh.subdivide_depth=6 if compact else 22
	var mat=ShaderMaterial.new(); mat.shader=grain
	mat.set_shader_parameter("enamel",Color(color)); mat.set_shader_parameter("half_extent",dimensions*.5)
	mat.set_shader_parameter("rim",minf(radius,dimensions[dimensions.min_axis_index()]*.475))
	return put(self,mesh,mat,at)

func wheel(parent: Node3D,at: Vector3,radius: float,depth: float,mat: Material,top: float=-1.) -> MeshInstance3D:
	var mesh=CylinderMesh.new(); mesh.top_radius=top if top>=0 else radius
	mesh.bottom_radius=radius; mesh.height=depth; mesh.radial_segments=48; mesh.rings=1
	var item=put(parent,mesh,mat,at); item.rotation.x=PI*.5
	return item

func stencil(caption: String,at: Vector3,px: float,tone: Color,number: bool=false):
	var plate=Label3D.new(); self.add_child(plate); plate.position=at
	plate.text=caption; plate.modulate=tone; plate.font_size=56; plate.pixel_size=px/56.0
	plate.font=preload("res://scripts/registry_skin.gd").INDEX if number else preload("res://scripts/registry_skin.gd").BODY
	plate.outline_size=0; plate.double_sided=false; plate.shaded=true
	plate.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func lamp(at: Vector3):
	wheel(self,at,.042,.028,surface("281d12",.29,.42))
	indicator=surface("d45522",.24)
	indicator.emission_enabled=true; indicator.emission=Color("ff5929"); indicator.emission_energy_multiplier=2.
	wheel(self,at+Vector3.BACK*.021,.0275,.026,indicator,.023)
	if compact: return # Lighting on the rack already spans the two receivers.
	var glow=OmniLight3D.new(); self.add_child(glow)
	glow.position=at+Vector3.BACK*.09; glow.light_color=Color("fe5727"); glow.omni_range=.235; glow.light_energy=.37

func build(shelf: bool=false):
	compact=shelf
	# The close-up of the off-white, single-driver intercom at the washer.
	var black=surface("171919"); var rubber=surface("272a2b",.72)
	var steel=surface("7f7e73",.41,.84)
	rounded(Vector3(0,0,-.09),Vector3(1.44,2.20,1.31),"847965",.118)
	rounded(Vector3(0,0,.508),Vector3(1.439,2.196,.15),"262722",.065)
	rounded(Vector3(0,0,.635),Vector3(1.46,2.22,.244),"bdb49e",.105)
	rounded(Vector3(0,.18,.766),Vector3(1.259,1.487,.07),"393730",.042)
	rounded(Vector3(0,.18,.803),Vector3(1.202,1.422,.025),"111315",.012)
	wheel(self,Vector3(0,.18,.825),.578,.018,black)
	wheel(self,Vector3(0,.18,.84),.535,.024,rubber)
	wheel(self,Vector3(0,.18,.861),.483,.025,surface("666052"),.45)
	wheel(self,Vector3(0,.18,.881),.426,.012,surface("34322f"),.407)
	wheel(self,Vector3(0,.18,.891),.164,.013,black,.148)
	var mesh=QuadMesh.new(); mesh.size=Vector2(1.20,1.424)
	var grille=ShaderMaterial.new(); grille.shader=preload("res://shaders/listening_grille.gdshader")
	put(self,mesh,grille,Vector3(0,.18,.903))
	for side in [-1,1]:
		for row in [-1,1]:
			var pos=Vector3(.58*side,.965*row,.765)
			wheel(self,pos,.031,.015,steel)
			var slot=BoxMesh.new(); slot.size=Vector3(.042,.006,.002)
			put(self,slot,black,pos+Vector3.BACK*.008).rotation.z=.34*side-row*.8
	# A worn inventory stencil and a physical volume control.
	rounded(Vector3(-.265,-.79,.769),Vector3(.62,.25,.022),"342e23",.013)
	stencil("A  /  02",Vector3(-.265,-.75,.783),.113,Color("eee4cc"),true)
	stencil("槐 荫  •  有 线",Vector3(-.265,-.853,.783),.052,Color("ece3d1"))
	lamp(Vector3(.161,-.802,.769))
	wheel(self,Vector3(.407,-.798,.778),.146,.029,steel)
	volume=Node3D.new(); self.add_child(volume); volume.position=Vector3(.407,-.798,.836)
	wheel(volume,Vector3.ZERO,.126,.117,rubber,.116)
	wheel(volume,Vector3.BACK*.063,.105,.015,black)
	var track=BoxMesh.new(); track.size=Vector3(.015,.078,.003)
	put(volume,track,surface("f0e5c3"),Vector3(0,.063,.073)); volume.rotation.z=-.55
	for i in 11:
		var angle=lerpf(-2.28,2.28,i/10.)
		var mark=BoxMesh.new(); mark.size=Vector3(.009,.029,.004)
		put(self,mark,black,Vector3(.407+sin(angle)*.17,-.798+cos(angle)*.17,.759)).rotation.z=-angle
	for i in 5:
		var slot=BoxMesh.new(); slot.size=Vector3(.008,.055,.65)
		put(self,slot,black,Vector3(-.721,-.44+i*.103,-.058))
	if compact:
		var lead=CylinderMesh.new(); lead.height=1.6; lead.top_radius=.033; lead.bottom_radius=.033
		put(self,lead,black,Vector3(-.42,-.71,-1.5)).rotation.x=PI*.5
		return
	var cable=Curve3D.new()
	cable.add_point(Vector3(-.66,-.84,-.39),Vector3.ZERO,Vector3(-.73,0,0))
	cable.add_point(Vector3(-1.36,-1.18,-.57),Vector3(.16,.27,0),Vector3(-.14,-.3,.02))
	cable.add_point(Vector3(-2.7,-1.29,-.54),Vector3(.67,-.32,0))
	cable.bake_interval=.09
	var prev=cable.sample_baked(0)
	for v in cable.get_baked_points():
		if v.distance_to(prev)<.001: continue
		var wire=CylinderMesh.new(); wire.height=v.distance_to(prev)+.009; wire.top_radius=.024; wire.bottom_radius=.024
		wire.radial_segments=10; wire.rings=1
		var part=put(self,wire,black,(v+prev)*.5)
		part.quaternion=Quaternion(Vector3.UP,(v-prev).normalized()); prev=v
