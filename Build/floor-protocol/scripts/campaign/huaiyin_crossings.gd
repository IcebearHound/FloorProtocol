extends "res://scripts/campaign/huaiyin_paving.gd"
## A local curb frame: u travels along the street, v runs from road to lot.
## A crossing belongs to the two strips facing its painted centre, including
## the four inside walks which have no numbered SIDEWALK node.
const Paving=preload("res://scripts/campaign/huaiyin_paving.gd")
const COURT=preload("res://scripts/campaign/garden_plan.gd").LEVEL
const HALF_ROAD=3.
const DEPTH=1.65
const MOUTH=.92
const FLARE=1.32
var start: Vector3
var along: Vector3
var inland: Vector3
var length: float
var width: float
var centres=[]
var perimeter=false

static func fit(ground: Node3D,runs: Array,tile: ShaderMaterial) -> ShaderMaterial:
	var marks=[]
	for paint in ground.get_node("Crosswalks").get_children():
		marks.append(Frame.relative(ground,paint).origin)
		# The paint is 4 mm above the asphalt, not another walking surface.
		for body in paint.find_children("AssetCollision","StaticBody3D",true,false): body.free()
	var inner=ground.get_node("PerimeterSidewalk")
	runs.append_array(inner.get_children())
	var kerb=tile.duplicate()
	kerb.set_shader_parameter("crossing_strip",true)
	for strip in runs:
		var run=new()
		run.perimeter=strip.get_parent()==inner
		run.profile(strip.get_aabb(),marks)
		run.refit(strip)
		strip.material_override=kerb
		lap_support(ground,strip)
	return carriageway(ground)

func profile(box: AABB,marks: Array):
	var horizontal=box.size.x>box.size.z
	var axis=Vector3.RIGHT if horizontal else Vector3.BACK
	var across=Vector3.BACK if horizontal else Vector3.RIGHT
	width=box.size.dot(across); length=box.size.dot(axis)
	var middle=box.get_center(); middle.y=0
	for mark in marks:
		var delta=middle-mark
		if absf(delta.dot(axis))>length*.5-FLARE: continue
		if absf(absf(delta.dot(across))-width*.5-HALF_ROAD)>.01: continue
		inland=across*signf(delta.dot(across))
		along=Vector3(inland.z,0,-inland.x)
		centres.append(length*.5-delta.dot(along))
	assert(not centres.is_empty(),"Each straight run faces at least one crossing")
	start=middle-(inland*width+along*length)*.5
	var stations=[0.,length]
	for u in centres:
		stations.append_array([u-FLARE,u-MOUTH,u,u+MOUTH,u+FLARE])
	# The inner vertical runs also close the ends of the horizontal walks.
	# Carry the garden's last 5 mm of rise around both corners.
	if perimeter and not horizontal: stations.append_array([DEPTH,width,length-width,length-DEPTH])
	stations.sort()
	var previous=[]
	for u in stations:
		var y=COURT if perimeter else WALK
		if perimeter and not horizontal:
			y=lerpf(WALK,COURT,clampf((minf(u,length-u)-DEPTH)/(width-DEPTH),0,1))
		var lip=start+along*u
		var height=0. if distance_to_mark(u)<MOUTH+.001 else WALK
		var row=[lip+Vector3.UP*height,lip+inland*DEPTH+Vector3.UP*WALK,lip+inland*width+Vector3.UP*y]
		if not previous.is_empty(): panel(previous,row)
		elif perimeter and not horizontal: skirt(row[2],row[0])
		previous=row
	if perimeter and not horizontal: skirt(previous[0],previous[2])

func panel(a: Array,b: Array):
	# Mirror the two triangular wings. Each meets the flat bypass at the
	# same depth as the ramp, with no upright edge along the travel line.
	if a[0].y<b[0].y:
		triangle(a[0],b[0],a[1]); triangle(b[0],b[1],a[1])
	else:
		quad(a[0],b[0],b[1],a[1])
	quad(a[1],b[1],b[2],a[2])
	skirt(a[0],b[0]); skirt(b[2],a[2])

func distance_to_mark(u: float) -> float:
	var d=FLARE
	for centre in centres: d=minf(d,absf(u-centre))
	return d

# Fold on the centre vertex, not between crossings. This keeps the tactile
# band on the mouth without adding a decal, collision or per-ramp material.
func uv_at(p: Vector3) -> Vector2:
	return Vector2(distance_to_mark((p-start).dot(along)),(p-start).dot(inland))

static func carriageway(ground: Node3D) -> ShaderMaterial:
	# The scaled road modules include both asphalt and raised paint in their
	# imported physics mesh. Merge adjacent rectangles within each run, not
	# across the six-metre openings reserved for separate junction squares.
	var roads=ground.get_node("Roads")
	var asphalt=ShaderMaterial.new()
	asphalt.shader=preload("res://shaders/district_asphalt.gdshader")
	var nw=roads.get_node("J1").position; var se=roads.get_node("J4").position
	asphalt.set_shader_parameter("axes",Vector4(nw.x,nw.z,se.x,se.z))
	asphalt.set_shader_parameter("aggregate",preload("res://huaiyin_v6/assets/downtown/T_Concrete_Asphalt_BaseColor.png"))
	asphalt.set_shader_parameter("relief",preload("res://huaiyin_v6/assets/downtown/T_Concrete_Normal.png"))
	asphalt.set_shader_parameter("fines",preload("res://assets/fieldwork/old_zinc.png"))
	var deck=Paving.new()
	for run in roads.get_children():
		var strips=[]
		for mesh in run.find_children("*","MeshInstance3D",true,false):
			# The second surface carries the original road markings.
			mesh.set_surface_override_material(0,asphalt)
			var box=Frame.relative(ground,mesh)*mesh.get_aabb()
			var rect=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z))
			for i in range(strips.size()-1,-1,-1):
				if rect.grow(.001).intersects(strips[i]):
					rect=rect.merge(strips[i]); strips.remove_at(i)
			strips.append(rect)
		for body in run.find_children("AssetCollision","StaticBody3D",true,false): body.free()
		for rect in strips:
			var r=rect.grow(.0005)
			deck.along_z(r.position.x,r.end.x,r.position.y,r.end.y,0,0)
	deck.support(roads)
	return asphalt
