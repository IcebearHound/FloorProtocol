extends RefCounted
## Water follows the authored outline; the existing recessed soil is its bed.
const NAVIGATION="res://assets/huaiyin-v6-navigation-pond.res"
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
static func apply(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6" or map.has_meta("pond_refinement"): return
	var material=ShaderMaterial.new(); material.shader=preload("res://shaders/garden_pond.gdshader"); material.resource_name="Garden pond water"
	var records=[]
	for name in ["A02","A03"]:
		var water=map.get_node("Buildings/"+name+"/Water")
		var pose=Frame.relative(map,water); var vertices=water.mesh.get_faces(); var level=INF; var retired=0
		for vertex in vertices: level=minf(level,(pose*vertex).y)
		# The source soil mesh already includes a recessed, textured, solid
		# bed at -0.1462m. Only remove the old collider at the water surface.
		# Keep the original bed, bank rocks and grass completely unchanged.
		for body in water.get_children():
			if body is PhysicsBody3D: body.free(); retired+=1
		water.set_surface_override_material(0,material); water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		records.append({"house":name,"level":level,"water_triangles":vertices.size()/3,"retired_surface_bodies":retired})
	map.set_meta("pond_refinement",records)
static func prepare_navigation(map: Node3D):
	if map.get_meta("layout_revision","")!="huaiyin-v6": return
	var region=map.get_node_or_null("Navigation")
	if region and ResourceLoader.exists(NAVIGATION): region.navigation_mesh=load(NAVIGATION)
