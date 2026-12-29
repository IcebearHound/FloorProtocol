extends "res://scripts/campaign/residential_mesh.gd"
## Both sides of B01 are set out from the same measured window and door
## openings. All positions in hospital metres, after the turn to the road.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Lining=preload("res://scripts/campaign/clinic_lining.gd")
const PORCELAIN=preload("res://shaders/clinic_ceramic.gdshader")
const GLASS=preload("res://shaders/building_window.gdshader")
const STOREY=3.2
const FACE=.12
const SET=.043
const TILE=Color(1,1,1,0)
const PIER=Color(.86,.85,.77,.21)
const FASCIA=Color(.49,.65,.62,.35)
const ROOF=Color(.48,.53,.51,.5)
const FOG=Color("cbd5ca")
const SHADE=Color("738582")
const MINT=Color("769892")
const ENAMEL=Color("2c6468")
const BLUE=Color("285377")
const STEEL=Color("889798")
const FLINT=Color("445357")
const WALLS=[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT]

var windows=[]
var casings={}

# The cloth, weather screen and each floor are separate loading-budget
# boundaries. Complete them before shadow batching on both loading paths.
static func steps(map: Node3D) -> Array:
	var house=map.get_node_or_null("Buildings/B01")
	if not house or not house.has_node("HospitalUpper") or house.has_node("WardWalls"): return []
	var site=new()
	var jobs=[]
	if not house.has_node("WardRails"): jobs.append(rail.bind(map))
	# A bare method Callable does not own its RefCounted target. Keep the
	# survey and the casing cache alive until the last floor is dressed.
	jobs.append(func(): site.install(house))
	for level in 3: jobs.append(func(): site.line_floor(map,house,level))
	jobs.append(preload("res://scripts/campaign/clinic_deck.gd").apply.bind(map,house))
	return jobs

static func rail(map: Node3D):
	preload("res://scripts/campaign/ward_veil.gd").new().mount(map)

func line_floor(map: Node3D,house: Node3D,level: int):
	if windows.is_empty(): return
	var floor_node=house if level==0 else house.get_node("HospitalUpper/Floor"+str(level+1))
	# Only the casings and the three permanent liners are physical in
	# infrared. The prepared camera still knows the pre-fit tile meshes.
	var refits=map.get_meta("thermal_refits",[])
	refits.append(Lining.new().install(house,floor_node,level,windows,casings))
	if level==2:
		for row in windows: refits.append(row[3])
	map.set_meta("thermal_refits",refits)

func install(house: Node3D):
	var upper=house.get_node("HospitalUpper")
	var rails=house.get_node_or_null("WardRails")
	# The liner replaces entire runs. A partial source cannot safely
	# supply its openings: leave the authored geometry intact instead.
	if not rails or rails.panes.size()!=22 or not house.has_node("HospitalArchitecture"):
		push_error("B01: the fitted partitions and 22 ground panes must precede the wall finish.")
		return
	var ground=rails.panes
	var glass=ground[0][3].get_active_material(1)
	windows=ground.duplicate()
	# The upper modules use the same tile centred at its AABB. Transfer
	# the measured daylight opening from ground level without reading back
	# 48 identical packed arrays. The pane and its collision stay in place.
	var local=house.global_transform.affine_inverse()
	for story in ["Floor2","Floor3"]:
		for tile in upper.get_node(story).get_children():
			if tile.get_meta("hospital_source_part","")!="Tile_Wall_Window": continue
			var bounds=local*tile.global_transform*tile.get_aabb()
			var at=bounds.get_center()
			at.y=bounds.position.y+ground[0][0].origin.y
			var out=Vector3.BACK*signf(at.z) if bounds.size.x>bounds.size.z else Vector3.RIGHT*signf(at.x)
			var frame=Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),at)
			windows.append([frame,ground[0][1],ground[0][2],tile])
	if windows.size()!=70:
		push_error("B01: expected 48 glazed upper openings, found %d."%(windows.size()-ground.size()))
		windows.clear()
		return
	for i in range(ground.size(),windows.size()):
		var tile=windows[i][3]
		var sheet=tile.get_active_material(1) as ShaderMaterial
		if glass and sheet and sheet.shader==GLASS: tile.set_surface_override_material(1,glass)
	var far=new()
	use(PAINT); far.use(PAINT)
	envelope(far)
	canopy()
	extracts()
	var skin=ShaderMaterial.new()
	skin.shader=PORCELAIN
	skin.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	skin.set_shader_parameter("zinc",preload("res://assets/fieldwork/old_zinc.png"))
	var finishes=house.get_meta("rain_finishes",[])
	finishes.append(skin)
	house.set_meta("rain_finishes",finishes)
	var front=Street.mount(self,upper,"ClinicShell")
	front.material_override=skin
	# Source tiles are 2.5 m high and retire at 75 m. Cover the farthest
	# corner before its wall is culled, even on GL's hysteresis path.
	var closed=Street.mount(far,upper,"DistantWard")
	closed.visibility_range_begin=49.
	closed.visibility_range_begin_margin=5.
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		closed.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	var stools=new().surrounds(upper,windows)
	for part in [front,closed,stools]:
		part.set_meta("optical_only",true)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

func face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,colour: Color):
	var n=(c-a).cross(b-a).normalized()
	var start=count
	for p in [a,b,c,d]: point(p,n,colour)
	tri(start,start+1,start+2); tri(start,start+2,start+3)

func field(left: float,right: float,base: float,head: float,tone: Color,depth: float=FACE):
	face(Vector3(left,base,depth),Vector3(left,head,depth),Vector3(right,head,depth),Vector3(right,base,depth),tone)

func jambs(left: float,right: float,base: float,head: float,door: bool):
	var edge=[Vector3(left,base,FACE),Vector3(left,head,FACE),Vector3(right,head,FACE),Vector3(right,base,FACE)]
	for i in (3 if door else 4):
		var a: Vector3=edge[i]
		var b: Vector3=edge[(i+1)%4]
		var back=Vector3.FORWARD*(FACE-SET)
		face(a,b,b+back,a+back,SHADE if i==1 else FOG)

func envelope(far):
	var spans={}
	for row in windows:
		var frame: Transform3D=row[0]
		var level=roundi((frame.origin.y-windows[0][0].origin.y)/STOREY)
		var key=3*WALLS.find(frame.basis.z)+level
		if not spans.has(key): spans[key]=[]
		var x=frame.origin.dot(frame.basis.x)
		var half=row[1]*.5-.032
		var h=row[2]*.5-.029
		spans[key].append(Vector4(x-half,x+half,frame.origin.y-h,frame.origin.y+h))
	for i in WALLS.size():
		var out: Vector3=WALLS[i]
		var radius=10. if i<2 else 12.
		var length=22.-radius+FACE
		pose=Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),out*radius)
		far.pose=pose
		for level in 3:
			var y=STOREY*level
			var foot=y if level else -.18
			var head=y+2.5
			var cuts=spans.get(i*3+level,[])
			if i==0 and level==0: cuts.append(Vector4(-1.88,1.88,foot,2.34))
			cuts.sort_custom(func(a,b):return a.x<b.x)
			var left=-length
			for cut in cuts:
				var portal=cut.z<0.
				field(left,cut.x,foot,head,TILE)
				if not portal: field(cut.x,cut.y,foot,cut.z,TILE)
				field(cut.x,cut.y,cut.w,head,TILE)
				jambs(cut.x,cut.y,cut.z,cut.w,portal)
				# Recess the opaque distant light behind the real glass. A
				# one-sided face cannot block a ward looking out to the road.
				var tone=Color("334849").lerp(Color("859896"),.28+.207*sin(2.91*cut.x+level*4.4+i))
				far.field(cut.x-.032,cut.y+.032,cut.z-.03,cut.w+.03,INK if portal else tone,-.023)
				left=cut.y
			field(left,length,foot,head,TILE)
			# Rebated spandrel, behind the unmodified enamel fascia at
			# z=10.2275. Fold over the original structural floor band.
			var width=22.-radius+.194
			field(-width,width,y+2.52,y+3.19,FASCIA,.194)
			rim(i,y+2.529,.183,.073,.065,ENAMEL)
			rim(i,y+3.18,.178,.037,.05,FOG)
			piers(i,level,y,foot)
		field(-length-.044,length+.044,9.688,10.166,PIER,.164)
		rim(i,10.187,.026,.062,.326,STEEL)
		if i>=2: intake()
		if i==0: stair_front()
	pose=Transform3D.IDENTITY

func piers(side: int,level: int,y: float,foot: float):
	# The dense ground-level row has no blind bays. Return the arris
	# around both corners but never across an existing window or stool.
	for s in [-1.,1.]:
		if side<2:
			box(Vector3(12.049*s,(y+2.5+foot)*.5,.049),Vector3(.236,y+2.5-foot,.236),PIER)
			if level==0: continue
		for j in (3 if side<2 else 2):
			var x=(3.+4.*j)*s
			var top=y+2.498
			var a=Vector3(x-.253,foot,FACE)
			var b=Vector3(x-.214,foot,.174)
			var c=Vector3(x+.214,foot,.174)
			var d=Vector3(x+.253,foot,FACE)
			var rise=Vector3.UP*(top-foot)
			face(a,a+rise,b+rise,b,PIER)
			face(b,b+rise,c+rise,c,PIER)
			face(c,c+rise,d+rise,d,PIER)
			face(a,b,c,d,SHADE)

func stair_front():
	# The paired central lights above the existing hospital lettering
	# form a single blue bay. All projections clear the top of the canopy.
	for s in [-1.,1.]:
		box(Vector3(s*2.067,6.48,.177),Vector3(.137,6.18,.16),FOG)
		box(Vector3(s*2.006,6.48,.261),Vector3(.029,6.18,.025),STEEL)
	for level in [1,2]:
		var y=STOREY*level
		box(Vector3(0,y+2.414,.259),Vector3(4.018,.073,.302),FOG,PAINT,Basis(Vector3.RIGHT,.081))
		box(Vector3(0,y+2.398,.408),Vector3(4.032,.081,.029),BLUE)
		box(Vector3(0,y+1.564,.146),Vector3(.127,1.596,.099),MINT)

func intake():
	# Paired rain cowls on the two windowless service walls. A dark
	# backing keeps these legible when the slots are below a pixel.
	for s in [-1.,1.]:
		var centre=Vector3(s*5.,1.858,.146)
		box(centre,Vector3(1.434,.691,.067),MINT)
		box(centre+Vector3.BACK*.036,Vector3(1.33,.596,.024),FLINT)
		box(centre+Vector3(0,.35,.065),Vector3(1.504,.042,.212),FOG,PAINT,Basis(Vector3.RIGHT,.122))
		for j in 6:
			box(centre+Vector3(0,.245-.096*j,.071),Vector3(1.321,.036,.091),STEEL,PAINT,Basis(Vector3.RIGHT,.52))

func rim(side: int,y: float,z: float,h: float,depth: float,paint: Color):
	var span=12.+z+depth*.5 if side<2 else 10.+z-depth*.5
	box(Vector3(0,y,z),Vector3(2.*span,h,depth),paint)

func canopy():
	# Cantilever from the floor band ABOVE the enamel sign. Recessed
	# opal inserts, folded edge and tapered fascia; no additional lamps.
	box(Vector3(0,3.307,10.904),Vector3(12.392,.144,1.63),FOG,PAINT,Basis(Vector3.RIGHT,.024))
	box(Vector3(0,3.271,11.706),Vector3(12.416,.156,.077),BLUE)
	box(Vector3(0,3.362,11.718),Vector3(12.432,.029,.091),STEEL)
	for s in [-1.,1.]:
		box(Vector3(s*6.192,3.28,10.902),Vector3(.052,.15,1.55),BLUE)
		box(Vector3(s*6.136,2.947,10.236),Vector3(.14,.605,.152),ENAMEL)
		rod(Vector3(s*6.136,2.72,10.263),Vector3(s*6.136,3.26,11.557),.039,STEEL,PAINT,8)
		box(Vector3(s*1.956,1.186,10.142),Vector3(.139,2.372,.092),ENAMEL)
		box(Vector3(s*1.956,.172,10.165),Vector3(.151,.36,.071),STEEL)
	box(Vector3(0,2.43,10.149),Vector3(4.064,.158,.098),ENAMEL)
	for i in range(-5,6):
		box(Vector3(1.107*i,3.224,10.904),Vector3(.041,.059,1.554),SHADE,PAINT,Basis(Vector3.RIGHT,.024))
	for i in [-4,-2,0,2,4]:
		box(Vector3(i*1.107,3.198,11.25),Vector3(.96,.035,.206),FLINT)
		box(Vector3(i*1.107,3.179,11.25),Vector3(.912,.014,.168),IVORY)

func extracts():
	# Low folded standing seams and paired louvred air handlers. The
	# low connecting duct stays behind the parapet from the pavement.
	face(Vector3(-11.91,9.714,9.91),Vector3(-11.91,9.714,-9.91),Vector3(11.91,9.714,-9.91),Vector3(11.91,9.714,9.91),ROOF)
	box(Vector3(0,9.907,-4.36),Vector3(13.4,.402,.83),STEEL)
	box(Vector3(0,10.433,-5.331),Vector3(3.512,1.48,3.844),MINT)
	box(Vector3(0,11.171,-5.331),Vector3(3.736,.128,4.016),FOG)
	box(Vector3(0,10.49,-3.398),Vector3(2.956,.806,.089),FLINT)
	for i in 6: box(Vector3(0,10.125+i*.139,-3.324),Vector3(2.993,.056,.114),STEEL,PAINT,Basis(Vector3.RIGHT,.42))
	for s in [-1.,1.]:
		var centre=Vector3(s*6.612,9.7,-4.36)
		box(centre+Vector3.UP*.138,Vector3(2.933,.276,1.981),SHADE)
		box(centre+Vector3.UP*.723,Vector3(2.784,.942,1.827),FOG)
		box(centre+Vector3.UP*1.203,Vector3(2.865,.068,1.892),STEEL)
		for x in [-.694,.694]:
			var start=centre+Vector3(x,1.232,0)
			rod(start,start+Vector3.UP*.23,.493,STEEL,PAINT,12)
			rod(start+Vector3.UP*.226,start+Vector3.UP*.242,.415,FLINT,PAINT,12)
		for d in [-1.,1.]:
			box(centre+Vector3(0,.732,.914*d),Vector3(2.438,.714,.062),FLINT)
			for i in 5: box(centre+Vector3(0,.432+i*.152,.97*d),Vector3(2.486,.061,.096),MINT)

func surrounds(upper: Node3D,panes: Array) -> MultiMeshInstance3D:
	# The folded aluminium trim is shared, including the sloping stone
	# stool and its drip. No crossbar through the condensation interaction.
	box(Vector3(0,-.544,.168),Vector3(1.596,.079,.274),FOG,PAINT,Basis(Vector3.RIGHT,.093))
	box(Vector3(0,-.586,.291),Vector3(1.606,.042,.044),SHADE)
	box(Vector3(0,.533,.142),Vector3(1.546,.078,.134),ENAMEL)
	box(Vector3(0,.567,.207),Vector3(1.563,.024,.039),STEEL)
	for s in [-1.,1.]:
		box(Vector3(.719*s,0,.133),Vector3(.061,1.006,.058),ENAMEL)
		box(Vector3(.701*s,0,.165),Vector3(.02,.994,.016),MINT)
	var batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	# The farther tier omits narrow hems and the back faces embedded
	# in the ceramic. Keep the top and bottom planes of both ledges.
	var simple=PackedInt32Array()
	for k in [8,12,20,56,60,68,116,164]:
		simple.append_array(PackedInt32Array([k,k+1,k+2,k,k+2,k+3]))
	var profile=ArrayMesh.new()
	profile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tool.commit_to_arrays(),[],{.041:simple})
	profile.surface_set_material(0,surface(PAINT))
	batch.mesh=profile
	batch.instance_count=panes.size()
	for i in panes.size(): batch.set_instance_transform(i,panes[i][0])
	var node=MultiMeshInstance3D.new()
	node.name="WardSills"; node.multimesh=batch
	# These transforms belong to B01 (including the original ground
	# storey), not the four tile batches owned by the upper-floor scene.
	upper.get_parent().add_child(node)
	node.visible=upper.visible
	upper.visibility_changed.connect(func(): node.visible=upper.visible)
	Street.detail(node,64.)
	return node
