extends "res://scripts/campaign/residential_mesh.gd"
## Physical support stays on the surveyed wall, opening and stair modules.
## Rebuild their visible faces as uninterrupted runs: one opaque surface per
## level plus the original separately sortable windows and moving doors.
const Fit=preload("res://scripts/campaign/clinic_fit.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const FINISH=preload("res://shaders/clinic_lining.gdshader")
const CEILING=2.5
const WELL=Color("d7d7c7")
var core: Dictionary=Fit.SURVEY.get_meta("core")
const PITCH=3.2
const FACE=.05
const PANEL=Color(1,1,1,0)
const RUBBER=Color("394b4c")
const WARM=Color("d3d2bc")
const ANODISED=Color("81918e")
const BONE=Color("e6dfc9")
const FRAME=Color("455f60")
const GLAND=Color("202e2f")
const RAILS=[Color("39786e"),Color("507999"),Color("ab8157")]
const SHOES=[Color("315852"),Color("405d71"),Color("53645a")]
const PORTALS=[Color("4b7975"),Color("4b718d"),Color("66847a")]
const WALL_SOURCES=["Tile_Wall","Tile_Wall_Doorway_1","Pillar"]
var deck=0
var guard: Color
var toe: Color
var portal: Color

func install(house: Node3D,floor_node: Node3D,level: int,windows: Array,casings: Dictionary) -> MeshInstance3D:
	deck=level
	guard=RAILS[level]; toe=SHOES[level]; portal=PORTALS[level]
	use(PAINT)
	var holes={}
	var lights=[]
	var local=house.global_transform.affine_inverse()
	for row in windows:
		var frame: Transform3D=row[0]
		if floori(frame.origin.y/PITCH)!=deck: continue
		var inward=-frame.basis.z
		var x=frame.origin.dot(-frame.basis.x)
		var h=frame.origin.y-deck*PITCH
		if not holes.has(inward): holes[inward]=[]
		holes[inward].append(Vector4(x-row[1]*.5,x+row[1]*.5,h-row[2]*.5,h+row[2]*.5))
		var panel: MeshInstance3D=row[3]
		var stock=panel.mesh
		if not casings.has(stock):
			var placement=(local*panel.global_transform).affine_inverse()*frame
			casings[stock]=new().window(stock,placement,row[1],row[2])
		lights.append([panel,casings[stock],panel.get_active_material(1)])
	var runs: Array=Fit.SURVEY.get_meta(Fit.FLOORS[deck]+"_runs")
	perimeter(holes,runs)
	for row in runs: partition(row[0],row[1])
	partitions()
	if deck==0: columns()
	stair_return()
	directory(floor_node)
	var skin=ShaderMaterial.new()
	skin.shader=FINISH
	skin.set_shader_parameter("floor_number",deck)
	skin.set_shader_parameter("calcite",preload("res://assets/clinic_2013/paint.png"))
	skin.set_shader_parameter("grain",preload("res://assets/fieldwork/old_zinc.png"))
	skin.set_shader_parameter("levels",preload("res://assets/fieldwork/clinic_levels.svg"))
	if deck==0: skin.set_shader_parameter("river",preload("res://assets/clinic_2013/river.png"))
	if deck==2: skin.set_shader_parameter("ash",preload("res://assets/fieldwork/ash.png"))
	var run=Street.mount(self,floor_node,"WardWalls")
	run.material_override=skin
	run.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	run.visibility_range_end=74.
	run.visibility_range_end_margin=3.
	# The frame, not a blank stand-in, now occupies opaque slot 0. Keep
	# slot 1 on the very same node for weather, the palm and glass controls.
	for entry in lights:
		var panel: MeshInstance3D=entry[0]
		panel.mesh=entry[1]
		panel.set_surface_override_material(0,null)
		panel.set_surface_override_material(1,entry[2])
	for tile in floor_node.get_children():
		if tile.get_meta("source_node",tile.get_meta("hospital_source_part","")) in WALL_SOURCES: tile.hide()
	if deck==0:
		for tile in house.get_node("HospitalArchitecture").get_children():
			if tile.get_meta("hospital_source_part","")=="Tile_Wall": tile.hide()
	paint_returns(house,floor_node)
	return run

func paint_returns(house: Node3D,floor_node: Node3D):
	var enamel=StandardMaterial3D.new()
	enamel.resource_name="B01 enamel door stop"
	enamel.albedo_color=portal
	enamel.roughness=.432
	enamel.metallic=.13
	var head=StandardMaterial3D.new()
	head.resource_name="B01 header"
	head.albedo_color=[Color("c5d4c6"),Color("cfdbda"),Color("dfd7c2")][deck]
	head.roughness=.82
	var jambs=house.get_node("HospitalArchitecture") if deck==0 else floor_node
	for frame in jambs.get_children():
		if not str(frame.name).begins_with("CarePassage") and not str(frame.name).begins_with("RoomDoorLining"): continue
		for part in frame.get_children():
			if part is MeshInstance3D:
				part.material_override=head if str(part.name).begins_with("DoorHeader") else enamel
	# Repeated boxes in the source scene have engine-generated names.
	var parent=house.get_node("HospitalUpper") if deck==0 else floor_node
	for part in parent.get_children():
		if not part is MeshInstance3D or not part.mesh is BoxMesh: continue
		var size=part.mesh.size
		if deck==0:
			if size.is_equal_approx(Vector3(.12,2.36,.2)) or size.is_equal_approx(Vector3(4,.16,.2)): part.material_override=enamel
		elif size.is_equal_approx(Vector3(.18,.36,2.)): part.material_override=head

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tone: Color):
	var n=(c-a).cross(b-a).normalized()
	var k=count
	for p in [a,b,c,d]: point(p,n,tone)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func field(left: float,right: float,y: float,top: float,depth: float=FACE,tone: Color=PANEL):
	if right-left<.0001 or top-y<.0001: return
	quad(Vector3(left,y,depth),Vector3(left,top,depth),Vector3(right,top,depth),Vector3(right,y,depth),tone)

func turn_to(origin: Vector3,inward: Vector3):
	pose=Transform3D(Basis(Vector3.UP.cross(inward),Vector3.UP,inward),origin)

# Mitre every station of the profile, not just its outer face. +1 is an
# inside corner, -1 a wrap into the lobby, 0 a square stop against a jamb.
func course(left: float,right: float,mitre: Vector2,section: Array,tones: Array):
	for j in range(1,section.size()):
		var a: Vector2=section[j-1]
		var b: Vector2=section[j]
		var lower=mitre*(a.y-FACE)
		var higher=mitre*(b.y-FACE)
		quad(Vector3(left+lower.x,a.x,a.y),Vector3(left+higher.x,b.x,b.y),
			Vector3(right-higher.y,b.x,b.y),Vector3(right-lower.y,a.x,a.y),tones[j-1])

func crown(left: float,right: float,mitre: Vector2):
	course(left,right,mitre,[Vector2(2.408,.049),Vector2(2.408,.067),Vector2(2.427,.075),
		Vector2(2.489,.075),Vector2(2.5,.081)],[RUBBER,WARM,WARM,ANODISED])

func edging(left: float,right: float,mitre: Vector2,rail: bool=true):
	if right-left<.06: return
	# The toe rolls up from the floor. Keep the relief within the old
	# collision profile; no second extrusion buried in the return wall.
	course(left,right,mitre,[Vector2(.001,.088),Vector2(.009,.074),Vector2(.03,.063),
		Vector2(.144,.063),Vector2(.154,.055),Vector2(.154,.049)],
		[RUBBER,toe,toe,ANODISED,WARM])
	crown(left,right,mitre)
	if not rail: return
	# Extruded resilient bump strip. A fine recessed centre line, rounded
	# shoulders and end shoes; do not wrap metal across a door opening.
	course(left,right,mitre,[Vector2(.912,.049),Vector2(.912,.069),Vector2(.923,.082),
		Vector2(.941,.088),Vector2(.956,.088),Vector2(.969,.088),
		Vector2(1.051,.088),Vector2(1.069,.082),Vector2(1.08,.069),Vector2(1.08,.049)],
		[RUBBER,RUBBER,guard,guard,WARM,guard,guard,guard,WARM])
	for i in 2:
		if mitre[i]!=0.: continue
		var x=left+.011 if i==0 else right-.011
		box(Vector3(x,.996,.069),Vector3(.022,.165,.041),toe)

# Coordinates increase to the right as viewed from inside. A full-height
# opening ends at the actual free-standing jamb, not at its door leaf.
func wall(left: float,right: float,cuts: Array,ends: Vector2=Vector2.ONE,tees: Array=[]):
	cuts.sort_custom(func(a,b):return a.x<b.x)
	var edge=left
	var stops=[]
	for cut in cuts:
		field(edge,cut.x,0.,CEILING)
		if cut.z>.1:
			field(cut.x,cut.y,0.,cut.z)
			var centre=Vector3((cut.x+cut.y)*.5,cut.z-.023,.073)
			# Curtain tracks are 161 mm from the centre of the wall.
			box(centre,Vector3(cut.y-cut.x+.089,.048,.104),WARM)
			# 205: terminate both runs at the jambs. The 1.08 m handrail
			# would otherwise bridge the 88 cm accessible counter.
			if deck==1 and is_equal_approx(cut.z,.88) and cut.y-cut.x>2.7:
				stops.append(Vector3(cut.x,cut.y,0.))
				edging(cut.x,cut.y,Vector2.ZERO,false)
		else:
			stops.append(Vector3(cut.x,cut.y,0.))
			if cut.w<2.4: crown(cut.x,cut.y,Vector2.ZERO)
		field(cut.x,cut.y,cut.w,CEILING)
		edge=cut.y
	field(edge,right,0.,CEILING)
	for x in tees: stops.append(Vector3(x-FACE,x+FACE,1.))
	stops.sort_custom(func(a,b):return a.x<b.x)
	var start=left
	var join_left=ends.x
	for stop in stops:
		edging(start,stop.x,Vector2(join_left,stop.z))
		start=stop.y; join_left=stop.z
	edging(start,right,Vector2(join_left,ends.y))

func perimeter(holes: Dictionary,runs: Array):
	for normal in [Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT]:
		var long_side=absf(normal.z)>.5
		var radius=10. if long_side else 12.
		var half=22.-radius-FACE
		var cuts=holes.get(normal,[])
		turn_to(-normal*radius,normal)
		var tees=[]
		if deck==0 and normal==Vector3.FORWARD:
			cuts.append(Vector4(-2.,2.,0.,CEILING))
		elif deck==0:
			tees=[-2.,2.] if long_side else [-1.97*normal.x]
		for row in runs:
			var span: Vector4=row[0]
			if (span.x>.5)!=long_side: continue
			var direction=normal.z if long_side else normal.x
			var edge=span.z if direction>0. else span.w
			if absf(direction*edge+radius-FACE)<.01:
				tees.append(span.y*(normal.z if long_side else -normal.x))
		wall(-half,half,cuts,Vector2.ONE,tees)

# Both faces of the very same run used by the body generator. Coordinates
# in the drawing increase along world X or Z; turn them into wall stations.
func partition(span: Vector4,openings: Array):
	var side=span.x>.5
	var start=Vector3(span.y,0,0) if side else Vector3(0,0,span.y)
	var axis=Vector3.RIGHT if side else Vector3.BACK
	var guards=[span.z,span.w]
	for face in [-1.,1.]:
		turn_to(start,axis*face)
		# Do not run a horizontal bumper, base or suspended ceiling
		# across the pitched wall, handrail or half-floor signage.
		if side and is_equal_approx(span.z,core.rear) and is_equal_approx(span.w,core.front) and signf(span.y)!=face: continue
		if not side and is_equal_approx(span.y,core.rear) and is_equal_approx(span.z,-core.half) and face>0.: continue
		var direction=-face if side else face
		var cuts=[]
		for hole in openings:
			var a=hole.x*direction
			var b=hole.y*direction
			cuts.append(Vector4(minf(a,b),maxf(a,b),hole.z,hole.w))
			if face>0. and hole.w==CEILING and hole.y-hole.x>2.1:
				guards.append(hole.x)
				guards.append(hole.y)
		var left=span.z if direction>0. else -span.w
		var right=span.w if direction>0. else -span.z
		wall(left,right,cuts,Vector2.ZERO)
	# Capped free ends at the open nurses' station, cross aisles and
	# corners. The eight retained room headers already have two jambs.
	for station in guards:
		if absf(station)>=(9.94 if side else 11.94): continue
		var x=-station if side else station
		box(Vector3(x,1.25,0),Vector3(.116,2.5,.116),WARM)
		box(Vector3(x,.079,0),Vector3(.14,.158,.14),toe)
		box(Vector3(x,1.0,0),Vector3(.149,.164,.149),guard)

func partitions():
	if deck!=0: return
	for s in [-1.,1.]:
		# Keep the paired live doors. The two openings into the low
		# underside are now continuous wall at z=-5.
		for face in [-1.,1.]:
			turn_to(Vector3(2.*s,0,0),Vector3.RIGHT*face)
			var cuts=[]
			for z in [1.]:
				var x=-z*face
				cuts.append(Vector4(x-.572,x+.572,0.,2.086))
				# Liner through the full depth. Build it only once.
				if face>0.:
					for j in [-1.,1.]:
						box(Vector3(x+.536*j,1.0025,0),Vector3(.072,2.005,.186),portal)
					box(Vector3(x,2.0455,0),Vector3(1.144,.081,.186),portal)
			var end=1.97-.05*s*face
			var ends=Vector2(s*face,1.) if face>0. else Vector2(1.,s*face)
			var rear: float=core.front if s*face<0. else core.rear
			wall(-end if face>0. else rear,-rear if face>0. else end,cuts,ends)
		for n in [-1.,1.]:
			turn_to(Vector3(0,0,1.97),Vector3.BACK*n)
			var dir=s*n
			var passage=9.45 if s<0. else 8.70
			var inside=2.-.05*n
			wall(inside if dir>0. else -11.95,11.95 if dir>0. else -inside,
				[Vector4(passage*dir-1.15,passage*dir+1.15,0.,CEILING)],
				Vector2(-n,1.) if dir>0. else Vector2(1.,-n))
	# 24 by 6 ceramic tiles behind the receiving counter. A slim brass
	# reveal and ceramic bead catch the light without a decal plane.
	turn_to(Vector3(4.607,1.76,2.02),Vector3.BACK)
	for s in [-1.,1.]:
		box(Vector3(2.007*s,0,.004),Vector3(.016,1.03,.012),BRASS)
		box(Vector3(0,.507*s,.004),Vector3(3.998,.016,.012),BRASS)
		box(Vector3(2.026*s,0,.003),Vector3(.022,1.074,.021),BONE)
		box(Vector3(0,.526*s,.003),Vector3(4.03,.022,.021),BONE)

func columns():
	# Two square rear piers formerly carried the same wall atlas. Match
	# their clear faces and keep the original 472 mm wide foot protection.
	for s in [-1.,1.]:
		turn_to(Vector3(11.7*s,0,-9.7),Vector3.BACK)
		box(Vector3(0,1.25,0),Vector3(.42,2.51,.42),PANEL)
		box(Vector3(0,.078,0),Vector3(.472,.156,.472),toe)
		box(Vector3(0,.155,0),Vector3(.461,.016,.461),ANODISED)
		box(Vector3(0,.996,0),Vector3(.462,.164,.462),guard)
		box(Vector3(0,.962,0),Vector3(.465,.013,.465),WARM)
		box(Vector3(0,2.455,0),Vector3(.468,.092,.468),WARM)

func stair_return():
	# A full-height, uninterrupted liner. The stair mesh supplies the
	# stepped dado, the handrails and the illumination over the turn.
	var top=PITCH if deck<2 else CEILING
	for s in [-1.,1.]:
		turn_to(Vector3(core.half*s,0,0),-Vector3.RIGHT*s)
		field(core.rear if s>0 else -core.front,core.front if s>0 else -core.rear,0.,top,FACE,WELL)
	turn_to(Vector3(0,0,core.rear),Vector3.BACK)
	field(-core.half,core.half,0.,top,FACE,WELL)

func directory(floor_node: Node3D):
	# The wall plates face out of the compact core, into the two
	# circulation spines. Nothing is suspended in the walk or over glass.
	if deck==0:
		level_plate(Vector3(-1.95,1.75,-.44),Vector3.RIGHT)
		return
	# SceneWayfinding supplies the deep blue ink, its matching pictogram
	# and the white enamel panel. It may run either before or after this
	# fit. Shape the folded rim, leaving its face and lower stripe intact.
	for board in floor_node.get_children():
		var backing=board.get_node_or_null("Backing") as MeshInstance3D
		if not backing or not backing.mesh is BoxMesh: continue
		var size: Vector3=backing.mesh.size
		if not is_equal_approx(size.y,.38) or not is_equal_approx(size.z,.055): continue
		if is_equal_approx(size.x,1.85):
			if deck==1: board.position.y=2.337
			backing.scale.y=.298/size.y
			pose=board.transform
			box(Vector3(0,.006,-.018),Vector3(1.892,.31,.014),ANODISED)
		else:
			var side=signf(board.position.z)
			board.position=Vector3(side*2.088,1.79,-3.568)
			board.rotation.y=side*PI*.5
			backing.scale.x=1.944/size.x
			for label in board.get_children():
				if label is Label3D: label.scale=Vector3.ONE*.92
			pose=board.transform
			box(Vector3(0,0,-.026),Vector3(1.984,.414,.016),ANODISED)
			for s in [-1.,1.]:
				rod(Vector3(.931*s,0,.022),Vector3(.931*s,0,.032),.011,WARM,PAINT,8)
			level_plate(Vector3(side*2.05,1.79,-2.192),side*Vector3.RIGHT)

func level_plate(at: Vector3,normal: Vector3):
	turn_to(at,normal)
	box(Vector3(0,0,.005),Vector3(.509,.75,.014),GLAND)
	box(Vector3(0,0,.013),Vector3(.5,.736,.012),ANODISED)
	# Only this face needs UVs. Pass the enamel atlas coordinates in the
	# spare colour channels instead of adding UVs to the whole storey.
	var first=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
		point(Vector3((uv.x-.5)*.474,(.5-uv.y)*.711,.021),Vector3.BACK,Color(uv.x,uv.y,0,.65))
	tri(first,first+1,first+2); tri(first,first+2,first+3)

static func ring(w: float,h: float,z: float) -> Array:
	return [Vector3(-w,-h,z),Vector3(-w,h,z),Vector3(w,h,z),Vector3(w,-h,z)]

func window(source: ArrayMesh,placement: Transform3D,width: float,height: float) -> ArrayMesh:
	# Symmetric extrusion so reversed copies of the GLB can share the
	# exact same surface. Anodised rebate, rubber bead, then the glass.
	pose=placement
	use(PAINT)
	var w=width*.5
	var h=height*.5
	var edge=ring(w+.04,h+.04,-.057)
	for step in [[.04,.057,ANODISED],[.018,.073,BONE],[-.031,.073,FRAME],
			[-.049,.043,ANODISED],[-.049,.018,GLAND],[-.049,-.018,GLAND],
			[-.049,-.043,GLAND],[-.031,-.073,ANODISED],[.018,-.073,FRAME],[.04,-.057,BONE]]:
		var next=ring(w+step[0],h+step[0],step[1])
		for i in 4: quad(edge[i],edge[(i+1)%4],next[(i+1)%4],next[i],step[2])
		edge=next
	var body=bake()
	var aluminium=body.surface_get_material(0)
	aluminium.resource_name="B01 window beads"
	aluminium.metallic=.184
	aluminium.roughness=.397
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(1))
	body.surface_set_material(1,source.surface_get_material(1))
	body.custom_aabb=source.get_aabb()
	return body
