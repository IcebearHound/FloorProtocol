extends RefCounted
## Grass_1 was a flat 2 m x 0.609585 m card tripled at 60-degree
## intervals. Keep its surveyed feet and tile partitions. A narrow fan of
## opaque, tapered stems fits in the original radius for each third.
const PARTERRE="res://assets/threshold_lane/parterre.scn"
const WINDROWS="res://assets/threshold_lane/windrows.scn"
const Grass=preload("res://shaders/courtyard_tuft.gdshader")
const Soil=preload("res://shaders/courtyard_bank.gdshader")
const FIELD=Rect2(-56,-48,96,100)
const Branch=preload("res://shaders/courtyard_frond.gdshader")
const CEDAR="res://assets/huaiyin-v6-courtyard-cedar.res"
const GROVE={
	"Canopy0":"res://assets/huaiyin-v6-courtyard-plane.res",
	"Canopy1":"res://assets/huaiyin-v6-courtyard-locust.res",
	"Canopy2":"res://assets/huaiyin-v6-courtyard-poplar.res"
}
static var fan: ArrayMesh
static var fern: ArrayMesh
static var shrub: ArrayMesh

static func boughs(tree: ArrayMesh) -> ShaderMaterial:
	var coat=ShaderMaterial.new()
	coat.shader=preload("res://shaders/courtyard_cedar.gdshader")
	coat.set_shader_parameter("foot",tree.get_meta("foot"))
	coat.set_shader_parameter("meter",tree.get_meta("scale"))
	coat.set_shader_parameter("cultivar",tree.get_meta("cultivar",0))
	coat.set_shader_parameter("bark",preload("res://huaiyin_v6/assets/trailer/BarkDecidious.jpg"))
	coat.set_shader_parameter("grain",preload("res://assets/fieldwork/ash.png"))
	coat.set_shader_parameter("wash",preload("res://assets/fieldwork/rain_limewash.png"))
	return coat

static func flowers(garden: Node3D) -> ShaderMaterial:
	# Keep the authored scatter for independent bakes. A prepared campaign
	# can already contain the new beds; never expose both sets of petals.
	var bed=garden.get_node_or_null("FlowerBeds")
	if not bed: return null
	var row=garden.get_node_or_null("Flowering")
	if not row:
		row=load(PARTERRE).instantiate()
		garden.add_child(row)
		bed.hide()
	return row.get_child(0).material_override

static func verges(garden: Node3D):
	var row=garden.get_node_or_null("Windrows")
	if not row:
		row=load(WINDROWS).instantiate()
		garden.add_child(row)
		garden.get_node("GardenConcreteEdging").mesh=row.get_meta("edging")
	return row

static func borders(garden: Node3D,mulch: ShaderMaterial):
	mulch.set_shader_parameter("leaves",preload("res://assets/threshold_lane/couchgrass.png"))
	mulch.set_shader_parameter("loam",preload("res://assets/threshold_lane/loam.png"))
	var plot=garden.get_node_or_null("Flowering")
	if plot: mulch.set_shader_parameter("tilth",plot.get_meta("tilth"))

static func in_season(garden: Node3D,coats: Array):
	var petals=flowers(garden)
	if not petals: return
	# Prepared maps can be retained through a disconnect. Their material
	# resources must not keep the last resident's rain.
	petals=petals.duplicate()
	for tile in garden.get_node("Flowering").get_children():
		tile.material_override=petals
		tile.get_node("NearShade").material_override=petals
	coats.append(petals)
	var damp: ShaderMaterial
	for bed in garden.get_children():
		if not bed is MeshInstance3D or not str(bed.name).begins_with("PlantedTerrain_"): continue
		var skin=bed.material_override as ShaderMaterial
		if not skin or skin.shader!=Soil: continue
		if not damp:
			damp=skin.duplicate()
			borders(garden,damp)
			coats.append(damp)
		bed.material_override=damp
	var row=verges(garden)
	var lawn=row.get_child(0).material_override.duplicate()
	for tile in row.get_children(): tile.material_override=lawn
	coats.append(lawn)
	var kerb=garden.get_node("GardenConcreteEdging")
	var stone=kerb.material_override.duplicate()
	kerb.material_override=stone
	coats.append(stone)

static func apply(garden: Node3D):
	if garden.has_meta("sedge") or not garden.has_node("PlantBatches"): return
	var started=Time.get_ticks_usec()
	var mat=ShaderMaterial.new()
	mat.shader=Soil
	mat.set_shader_parameter("turf",preload("res://huaiyin_v6/assets/house/Grass.jpg"))
	mat.set_shader_parameter("litter",preload("res://assets/fieldwork/ash.png"))
	var shade=verges(garden).get_meta("shade")
	var region=Vector4(FIELD.position.x,FIELD.position.y,FIELD.size.x,FIELD.size.y)
	mat.set_shader_parameter("cover",shade)
	mat.set_shader_parameter("region",region)
	preload("res://scripts/campaign/courtyard_joinery.gd").fit(garden,shade,region)
	flowers(garden)
	borders(garden,mat)
	var banks=0
	for child in garden.get_children():
		if child is MeshInstance3D and str(child.name).begins_with("PlantedTerrain_"):
			child.material_override=mat
			banks+=1
	if not fan:
		fan=make_fan()
		fern=make_fronds(false)
		shrub=make_fronds(true)
	var cedar: ArrayMesh=load(CEDAR)
	var needles=boughs(cedar)
	var trees={}; var leaves={}; var canopies=0
	for key in GROVE:
		trees[key]=load(GROVE[key])
		leaves[key]=boughs(trees[key])
	var conifers=0
	var tiles=0; var count=0; var ferns=0; var hedges=0
	for tile in garden.get_node("PlantBatches").get_children():
		if not tile is MultiMeshInstance3D: continue
		var mesh: ArrayMesh
		var kind=str(tile.name).get_slice("_",0)
		match kind:
			"Canopy0","Canopy1","Canopy2":
				mesh=trees[kind]
				tile.material_override=leaves[kind]
				tile.visibility_range_end=0.
				tile.visibility_range_end_margin=0.
				canopies+=tile.multimesh.instance_count
			"Tree":
				if not str(tile.name).begins_with("Tree_Type2__1_"): continue
				mesh=cedar
				tile.material_override=needles
				# Always keep this silhouette. The aperture of each camera,
				# rather than a distance switch, decides its needle detail.
				tile.visibility_range_end=0.
				tile.visibility_range_end_margin=0.
				conifers+=tile.multimesh.instance_count
			"Grass":
				mesh=fan
				tile.visibility_range_end=44.
				tile.visibility_range_end_margin=3.
				tiles+=1; count+=tile.multimesh.instance_count
			"Fern": mesh=fern; ferns+=tile.multimesh.instance_count
			"Bush": mesh=shrub; hedges+=tile.multimesh.instance_count
			_: continue
		# Other maps and the authored garden still own their card meshes.
		var batch=tile.multimesh.duplicate()
		batch.mesh=mesh
		tile.multimesh=batch
	var old_bush=garden.get_node("PlanterShrub").mesh
	for child in garden.get_children():
		if child is MeshInstance3D and child.mesh==old_bush:
			child.mesh=shrub
	garden.set_meta("sedge",{"conifers":conifers,"canopies":canopies,"tiles":tiles,"banks":banks,"fans":count,"ferns":ferns,"hedges":hedges,"ms":(Time.get_ticks_usec()-started)*.001})

static func make_fan() -> ArrayMesh:
	var rng=RandomNumberGenerator.new()
	rng.seed=746107
	var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Original OBJ pivot is (4,0,7); scale and yaw live on each instance.
	for i in 14:
		var along=rng.randf_range(-.76,.76)
		var at=Vector3(4+rng.randf_range(-.20,.20),0.,7+along)
		var angle=TAU*rng.randf()
		var side=Vector3(cos(angle),0.,sin(angle))*rng.randf_range(.052,.081)
		var growth=Vector3(rng.randf_range(-.37,.37),rng.randf_range(.24,.62),signf(along)*rng.randf_range(.10,.36))
		var tint=rng.randf()
		var up=Vector3(rng.randf_range(-.26,.26),1.,rng.randf_range(-.24,.24)).normalized()
		for j in 3:
			tool.set_uv(Vector2(tint,1. if j==2 else 0.))
			tool.set_normal(up)
			tool.add_vertex(at+(growth if j==2 else (side if j==1 else -side)))
	var mat=ShaderMaterial.new(); mat.shader=Grass
	tool.set_material(mat)
	return tool.commit()

# One mesh per species, no transparency sorting or repeated crosses when
# looked at from above. Dimensions and pivots are those of the planted OBJ.
static func make_fronds(woody: bool) -> ArrayMesh:
	var rng=RandomNumberGenerator.new()
	rng.seed=747409 if woody else 63983
	var tool=SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center=Vector3(2,0,7) if woody else Vector3(2,-.131707,1)
	for stem in (28 if woody else 15):
		var angle=stem*2.39996+rng.randf_range(-.12,.12)
		var ray=Vector3(cos(angle),0,sin(angle))
		var side=ray.cross(Vector3.UP)
		var radius=sqrt((stem+1.)/(28. if woody else 15.))
		var height=(1.04-.32*radius*radius if woody else .84-.51*radius)*rng.randf_range(.82,1.04)
		var spread=radius*rng.randf_range(.64,.86)
		var base=center+ray*(.22 if woody else .04)*radius
		var prev=base-Vector3.UP*.105
		var tint=rng.randf()
		var steps=7 if woody else 6
		for level in steps:
			var u=(level+1.)/steps
			var at=base.lerp(center+ray*spread,u)+Vector3.UP*(u*height+sin(PI*u)*(.06 if woody else .33))
			var rib=side*(.021 if woody else .017)*(1.-.65*u)
			var direction=(at-prev).normalized()
			var normal=Vector3.UP.lerp(ray,.51).normalized()
			for pt in [prev-rib,prev+rib,at-rib,at-rib,prev+rib,at+rib]:
				tool.set_uv(Vector2(.21,.08))
				tool.set_uv2(Vector2(0.,-.5))
				tool.set_normal(normal)
				tool.add_vertex(pt)
			# Alternating pairs pick up highlights along
			# a vein, with uneven lengths and the odd dried yellow leaf.
			for sign_side in [-1.,1.]:
				var span=(.14 if woody else .142)*(.61+.45*sin(PI*u))*rng.randf_range(.78,1.12)
				var start=prev.lerp(at,.50+.17*sign_side)
				var leaf=side*sign_side*span+direction*span*.71+ray*(.10 if woody else .03)
				var tip=start+leaf+Vector3.UP*rng.randf_range(-.059,.062)
				var ridge=leaf.normalized().cross(normal).normalized()*span*(.43 if woody else .37)
				var mid=start.lerp(tip,.54)+Vector3.UP*.048
				var early=start.lerp(mid,.58)
				var light=rng.randf()*.31+tint*.69
				var points=[start,mid+ridge,tip,mid-ridge,early+ridge*.81,early-ridge*.79]
				var coords=[Vector2.ZERO,Vector2(1.,.54),Vector2(0.,1.),Vector2(-1.,.54),Vector2(.81,.31),Vector2(-.79,.31)]
				for j in ([0,4,5,5,4,1,5,1,3,3,1,2] if woody else [0,1,2,2,3,0]):
					tool.set_normal((normal+side*(.42*sign_side*coords[j].x)).normalized())
					tool.set_uv(Vector2(light,.14+.84*coords[j].y))
					tool.set_uv2(coords[j])
					tool.add_vertex(points[j])
			prev=at
	tool.index()
	var material=ShaderMaterial.new(); material.shader=Branch
	material.set_shader_parameter("shrub",woody)
	material.set_shader_parameter("pores",preload("res://assets/fieldwork/ash.png"))
	tool.set_material(material)
	return tool.commit()
