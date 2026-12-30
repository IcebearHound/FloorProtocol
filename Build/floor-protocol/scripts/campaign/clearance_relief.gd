extends RefCounted
## A single cast medallion on the intercom, the recalled car and both
## original-document desks. The rolled edge stays solid at a grazing angle.
const DECAL=preload("res://assets/backline/clearance.png")
const BLUE=Color("203b82")
const VFD=Color("8eccff")
static var dial: ArrayMesh
static var collar: CylinderMesh

static func cast():
	var edge=StandardMaterial3D.new()
	edge.albedo_color=Color("b77537")
	edge.metallic=.77
	edge.roughness=.31
	collar=CylinderMesh.new()
	collar.height=.046
	collar.radial_segments=64
	collar.top_radius=.494
	collar.bottom_radius=.48
	collar.material=edge
	var enamel=StandardMaterial3D.new()
	enamel.albedo_texture=DECAL
	enamel.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	enamel.clearcoat_enabled=true
	enamel.clearcoat=.42
	enamel.clearcoat_roughness=.27
	enamel.roughness=.43
	enamel.emission_enabled=true
	enamel.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	enamel.emission=Color.WHITE
	enamel.emission_energy_multiplier=.28
	var leaf=SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaf.set_material(enamel)
	# The little convex glass face keeps the light moving as the doors pass.
	# UVs stay inside the outer metal rim, not over the transparent corners.
	for ring in 5:
		var radius=[.0,.255,.454,.481,.493][ring]
		var z=[.072,.067,.057,.052,.038][ring]
		for i in 64:
			var a=TAU*i/64.
			var x=cos(a)*radius
			var y=sin(a)*radius
			leaf.set_normal(Vector3(x,y,[6.,5.,2.8,.95,.35][ring]).normalized())
			leaf.set_uv(Vector2(.5+x*.991,.5-y*.991))
			leaf.add_vertex(Vector3(x,y,z))
			if ring>0:
				var prev=(ring-1)*64+i
				var next=(ring-1)*64+(i+1)%64
				leaf.add_index(prev); leaf.add_index(next+64); leaf.add_index(prev+64)
				if ring>1:
					leaf.add_index(prev); leaf.add_index(next); leaf.add_index(next+64)
	dial=leaf.commit()

static func fit(parent: Node3D,point: Vector3,diameter: float) -> Node3D:
	if dial==null: cast()
	var root=Node3D.new()
	root.name="Clearance"
	parent.add_child(root)
	root.position=point
	root.scale=Vector3.ONE*diameter
	for mesh in [collar,dial]:
		var part=MeshInstance3D.new()
		root.add_child(part)
		part.mesh=mesh
		if mesh==collar:
			part.position.z=.023
			part.rotation.x=PI*.5
	return root
