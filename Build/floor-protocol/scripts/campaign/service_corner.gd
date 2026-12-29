extends "res://scripts/campaign/residential_mesh.gd"
## The two service buildings travel as separate assemblies. Work in each
## prefab's own metres, not at the old valve, garden or street coordinates.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const TANK=preload("res://shaders/water_tower.gdshader")
const KIOSK=preload("res://shaders/switch_house.gdshader")
const NAMES=["posts","joists","drum","iron","bracing","plinth"]
const EXAMPLES=["Cube","Cube_004","Cylinder","Cone","Cube_015","Cube_016"]
const GUNMETAL=Color("465052")
const TIN=Color("999c92")
const SEA=Color("456462")
const BONE=Color("ccc6ae")
const MICA=Color("886552")
enum { CORE, PANEL, LEAF, FOOT, DECK, CAP }

static func steps(map: Node3D) -> Array:
	var jobs=[]
	var power=map.get_node_or_null("Buildings/A07")
	var tower=map.get_node_or_null("Buildings/A08")
	if power and not power.has_node("EastFlutes"): jobs.append(switchgear.bind(map,power))
	if tower and not tower.has_node("Standpipe"): jobs.append(water.bind(map,tower))
	return jobs

static func thermal(map: Node3D,part: MeshInstance3D):
	var refits=map.get_meta("thermal_refits",[])
	refits.append(part)
	map.set_meta("thermal_refits",refits)

func hardware(parent: Node3D,key: String):
	var node=mount(parent,key)
	node.set_meta("optical_only",true)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	Street.detail(node,47.)
	var mat=node.get_active_material(0)
	mat.metallic=.26; mat.roughness=.532
	mat.albedo_texture=preload("res://assets/fieldwork/old_zinc.png")
	mat.uv1_triplanar=true; mat.uv1_scale=Vector3.ONE*2.
	mat.albedo_color=Color(1.66,1.58,1.51)

static func water(map: Node3D,tower: Node3D):
	# Six surveyed sheets, one indexed draw. The 38 originals formerly
	# retired at four different distances, leaving a pipe or a floating cap.
	var skin=ShaderMaterial.new()
	skin.shader=TANK
	var textures=[]
	for i in EXAMPLES.size():
		var sheet=tower.get_node(EXAMPLES[i]).get_active_material(0).albedo_texture
		textures.append(sheet)
		skin.set_shader_parameter(NAMES[i],sheet)
	var parts=[]
	var body=new()
	body.use(PAINT)
	for node in tower.get_children():
		if not node is MeshInstance3D or not node.has_meta("source_node"): continue
		var family=textures.find(node.get_active_material(0).albedo_texture)
		if family<0 or node.mesh.get_surface_count()!=1:
			push_error("A08: unrecognised water tower sheet at "+str(node.name))
			return
		body.timber(node,family)
		parts.append(node)
	if parts.size()!=38:
		push_error("A08: expected 38 tower parts, found %d."%parts.size())
		return
	var whole=body.mount(tower,"Standpipe")
	whole.material_override=skin
	Street.landmark(whole)
	thermal(map,whole)
	# Only the drawing retires. The old meshes, their exact collision
	# children and their relative transforms remain on the original nodes.
	for node in parts: node.hide()
	var coats=tower.get_meta("rain_finishes",[])
	coats.append(skin)
	tower.set_meta("rain_finishes",coats)
	var irons=new()
	irons.ferrules()
	irons.hardware(tower,"TiePlates")

func timber(node: MeshInstance3D,family: int):
	var data=node.mesh.surface_get_arrays(0)
	var frame=node.transform
	var normals=frame.basis.inverse().transposed()
	var xyz: PackedVector3Array=frame*data[Mesh.ARRAY_VERTEX]
	var mid=(frame*node.get_aabb()).get_center()
	var side=absf(mid.x)>absf(mid.z)
	var stamp=Color(family*.125,0,0)
	var start=count
	for i in xyz.size():
		var at=xyz[i]
		# The zinc cap's flat underside is at 10.0895. Extend just the
		# last vertical course, leaving the roof tip and tank bands put.
		if family==2 and at.y>10.: at.y=10.096
		# Both members of each X were exactly coplanar at the crossing.
		# Bring one board out by 5 mm on each of the eight scarf joints.
		if family==4 and (at.z if side else at.x)*(at.y-mid.y)>0.:
			if side: at.x+=signf(mid.x)*.005
			else: at.z+=signf(mid.z)*.005
		tool.set_uv(data[Mesh.ARRAY_TEX_UV][i])
		point(at,normals*data[Mesh.ARRAY_NORMAL][i],stamp)
	for j in data[Mesh.ARRAY_INDEX]: tool.add_index(start+j)

func ferrules():
	var centre=Vector3(-.006,0,.0125)
	for y in [7.492,9.977]:
		turn(centre,[Vector2(1.326,y-.043),Vector2(1.362,y-.034),
			Vector2(1.362,y+.035),Vector2(1.326,y+.042)],TIN,PAINT,32)
	var pipe=Vector3(.624,0,1.892)
	turn(pipe,[Vector2(.195,0),Vector2(.195,.042),Vector2(.141,.05),
		Vector2(.141,.222),Vector2(.107,.244)],GUNMETAL,PAINT,16)
	for y in [3.344,7.246]:
		var joint=pipe+Vector3.UP*y
		box(joint+Vector3(0,0,-.329),Vector3(.079,.091,.54),GUNMETAL)
		box(joint+Vector3(0,0,-.495),Vector3(.281,.151,.032),GUNMETAL)
		turn(joint,[Vector2(.103,-.061),Vector2(.139,-.054),
			Vector2(.139,.054),Vector2(.103,.061)],TIN,PAINT,16)
		for s in [-1.,1.]:
			box(joint+Vector3(s*.144,0,0),Vector3(.051,.094,.034),GUNMETAL)
			nut(Vector3(s*.146,0,.009)+joint)
	for x in [-1.285,1.253]:
		for z in [-1.22,1.279]:
			box(Vector3(x,.411,z),Vector3(.295,.146,.295),GUNMETAL)
			box(Vector3(x,.471,z),Vector3(.303,.024,.303),TIN)
	# Centre and outside face of each pair of braces. Recessed plates
	# are square to the timber rather than to the sloping diagonals.
	for row in [[1.354,1.636,0.],[-1.381,1.636,0.],[0.,1.636,1.367],[0.,1.636,-1.367],
			[1.365,5.361,0.],[-1.365,5.361,0.],[0.,5.361,1.365],[0.,5.361,-1.365]]:
		pose=Transform3D(Basis(Vector3.UP,atan2(row[0],row[2])),Vector3(row[0],row[1],row[2]))
		box(Vector3(0,0,.006),Vector3(.316,.379,.022),GUNMETAL)
		for x in [-.093,.093]:
			for y in [-.124,.124]: nut(Vector3(x,y,.015))

func nut(at: Vector3):
	rod(at,at+Vector3.BACK*.019,.023,TIN,PAINT,6)

static func switchgear(map: Node3D,booth: Node3D):
	# The east service door was mounted against the unwrapped solid
	# filler. Reflect only the west pressings about x=0; the opening and
	# the door on that side have exactly the same z interval.
	var west=booth.get_node("SideWall_002")
	var east=MeshInstance3D.new()
	east.name="EastFlutes"; east.mesh=west.mesh; east.layers=west.layers
	east.transform=Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3.ZERO)*west.transform
	booth.add_child(east)
	thermal(map,east)
	var coats=booth.get_meta("rain_finishes",[])
	var cache={}
	for spec in [
		["Base",FOOT,CORE],["Base_002",CORE],["Roof",CAP,CORE],
		["FrontPlatform",DECK],["SidePlatform",DECK],
		["Gates",LEAF],["Gates_001",LEAF],["Door",LEAF],["Door_001",LEAF],
		["SideWall_002",PANEL],["EastFlutes",PANEL],["BackWall",PANEL],["FrontWall_002",PANEL]
	]:
		var part=booth.get_node(spec[0])
		for i in range(1,spec.size()):
			var slot=i-1
			var kind=spec[i]
			var stock=part.get_active_material(slot)
			var key=stock.albedo_texture if kind!=CORE else null
			if not cache.has(key):
				var skin=ShaderMaterial.new()
				skin.shader=KIOSK
				skin.resource_name="Enclosed switchgear" if kind==CORE else stock.resource_name
				skin.set_shader_parameter("origin",booth.global_position)
				skin.set_shader_parameter("finish",kind)
				if kind!=CORE:
					skin.set_shader_parameter("sheet",key)
					skin.set_shader_parameter("relief",stock.normal_texture)
					skin.set_shader_parameter("orm",stock.roughness_texture)
				cache[key]=skin
				coats.append(skin)
			part.set_surface_override_material(slot,cache[key])
		# At distance, the twelve-triangle core carries the correct colour
		# of the two gates and side doors behind the outgoing ribs.
		if spec[1] in [PANEL,LEAF]: Street.detail(part,78.)
		else: Street.landmark(part)
	booth.set_meta("rain_finishes",coats)
	var irons=new()
	irons.switch_box()
	irons.hardware(booth,"RoofReturns")

func switch_box():
	# Slender zinc cap and folded shadow lip. Return around the corners
	# without dressing over the warning decals or the live circuit board.
	for s in [-1.,1.]:
		var z=-.345+s*2.75
		box(Vector3(0,3.427,z),Vector3(4.464,.083,.052),SEA)
		box(Vector3(0,3.468,z),Vector3(4.47,.019,.069),TIN)
		box(Vector3(2.202*s,3.427,-.345),Vector3(.052,.083,5.448),SEA)
		box(Vector3(2.202*s,3.468,-.345),Vector3(.068,.019,5.431),TIN)
		box(Vector3(1.981*s,2.048,2.112),Vector3(.062,2.495,.05),SEA)
		box(Vector3(2.012*s,.787,-.395),Vector3(.042,.056,5.),GUNMETAL)
		box(Vector3(1.971*s,2.051,-2.93),Vector3(.074,2.504,.116),SEA)
		# A small folded cowl over each side leaf.
		box(Vector3(2.103*s,3.277,-1.645),Vector3(.271,.046,1.164),SEA,PAINT,Basis(Vector3.BACK,-.11*s))
		box(Vector3(2.234*s,3.238,-1.645),Vector3(.03,.053,1.174),TIN)
	box(Vector3(0,3.29,2.163),Vector3(4.115,.067,.138),SEA)
	box(Vector3(0,3.26,2.225),Vector3(4.122,.026,.041),TIN)
	# Sealed porcelain glands and twin strapped conduits. This bay is
	# east of the maintenance route; nothing projects into the stair.
	pose=Transform3D(Basis(Vector3.UP,PI*.5),Vector3(2.149,0,.535))
	box(Vector3(0,1.759,.001),Vector3(.624,.843,.055),GUNMETAL)
	box(Vector3(0,1.757,.04),Vector3(.593,.808,.087),SEA)
	box(Vector3(0,1.757,.084),Vector3(.545,.763,.014),TIN)
	box(Vector3(0,2.175,.048),Vector3(.659,.036,.185),SEA,PAINT,Basis(Vector3.RIGHT,.137))
	box(Vector3(0,1.912,.097),Vector3(.317,.125,.016),GUNMETAL)
	box(Vector3(0,1.912,.107),Vector3(.269,.089,.011),BONE)
	for i in 3:
		box(Vector3(0,1.498+.044*i,.103),Vector3(.297,.018,.039),SEA,PAINT,Basis(Vector3.RIGHT,.47))
	for s in [-1.,1.]:
		for y in [1.446,2.068]: nut(Vector3(.232*s,y,.089))
		var p=Vector3(.134*s,1.347,.045)
		turn(p,[Vector2(.029,-.095),Vector2(.047,-.08),Vector2(.037,-.035),Vector2(.047,-.028),
			Vector2(.047,0.)],MICA,PAINT,10)
		sweep(PackedVector3Array([p-Vector3.UP*.069,Vector3(p.x,.943,.045),
			Vector3(p.x,.857,.018),Vector3(p.x,.772,-.093),Vector3(p.x,.678,-.125),
			Vector3(p.x,.498,-.125),Vector3(p.x,.443,-.154),Vector3(p.x,.428,-.19)]),.023,GUNMETAL,PAINT,8)
		box(Vector3(p.x,1.076,.007),Vector3(.071,.031,.14),TIN)
		box(Vector3(p.x,.589,-.123),Vector3(.071,.031,.066),TIN)
