extends RefCounted
## Changes to A01 accumulated one flat at a time: one structural grid,
## not seven identical purchases of the same sliding window and blind.
const Plan=preload("res://scripts/campaign/huaiyin_apartment.gd")
const Tiling=preload("res://scripts/campaign/apartment_tiling.gd")
const Elevation=preload("res://scripts/campaign/apartment_elevation.gd")
const Forms=preload("res://scripts/campaign/veranda_forms.gd")
const Signs=preload("res://scripts/campaign/apartment_joinery.gd")
const STEEL=preload("res://shaders/veranda_fittings.gdshader")
const SCREEN=preload("res://shaders/veranda_sliders.gdshader")
# Perimeter run, first opening, then floors 2–7. E = aluminium, C = old green steel, O = open;
# q = quilt, h = hangers, p = plants, r = empty rack. The front pair ends
# a full window short of the entrance; the east stair has no projecting bay.
const STACKS=[
	[0,0,"EEOCEE","p.q.hr"],
	[0,3,"OCOEEO","h.pr.."],
	[1,1,"EEOEOE","r.p..h"],
	[1,7,"EOEOEE",".h..r."],
	[2,0,"EOCEEO",".p..qh"],
	[5,1,"EEOOEC","h.pq.."],
	[5,4,"OCEEEO","p..r.h"]
]
# Keys are zero-based bays along Tiling.CORNERS, never arbitrary world
# offsets. Cages on the first storey stop before both folded gate leaves.
const LOW_BARS=[[0,1,2],[0,1,2,3,7,8],[0,1,2,3],[0,1],[1,2],[0,1,2,3,4,5]]
# Exposed singles: run, bay, compressor floors, grilles, rain shields.
const PIERS=[
	[0,2,"2357","23","1357"],[0,6,"246","25","25"],
	[1,0,"257","24","24"],[1,3,"2346","2","136"],
	[2,2,"357","23","135"],[2,3,"24","2","24"],
	[3,0,"236","24","13"],[3,1,"457","25","25"],
	[4,1,"256","23","36"],[4,2,"37","2","24"],
	[5,0,"2457","23","137"],[5,3,"346","26","26"]
]
var building: Node3D
var root: Node3D
var locations={}
var painted: ShaderMaterial
var glass: ShaderMaterial

static func steps(block: Node3D) -> Array:
	var plan=new()
	plan.building=block
	# The closures hold the layout across loading-frame budget boundaries.
	return [
		func(): plan.structure(),
		func(): plan.enclose(),
		func(): plan.washing(),
		func(): plan.singles(),
		func(): plan.service()
	]

static func wall(edge: int,along: float,y: float) -> Transform3D:
	var a: Vector2=Tiling.CORNERS[edge]
	var u: Vector2=(Tiling.CORNERS[(edge+1)%6]-a).normalized()
	var right=Vector3(u.x,0,u.y)
	return Transform3D(Basis(right,Vector3.UP,right.cross(Vector3.UP)),Vector3(a.x,y,a.y)+right*along)

func place(group: String,xf: Transform3D,seed: float):
	if not locations.has(group): locations[group]=[]
	locations[group].append([xf,seed])

func mount(group: String,shape: Mesh,reach: float,finish: Material=null):
	var material=painted if not finish else finish
	Elevation.batch(root,group,shape,material,locations[group],0.,reach,1)

func structure():
	root=Node3D.new()
	root.name="Verandas"
	root.set_meta("optical_only",true)
	building.add_child(root)
	painted=ShaderMaterial.new()
	painted.shader=STEEL
	glass=ShaderMaterial.new()
	glass.shader=SCREEN
	for material in [painted,glass]:
		material.set_shader_parameter("weave",Elevation.WEAVE)
		material.set_shader_parameter("zinc",Tiling.OXIDE)
		building.get_meta("rain_finishes").append(material)
	# The outer pane composites after the existing, recessed room glass.
	glass.render_priority=1
	for index in STACKS.size():
		var row=STACKS[index]
		for j in range(Plan.FLOORS-1):
			var xf=wall(row[0],3.*(row[1]+1),(j+1)*Plan.STOREY)
			var seed=posmod(71*index+j*43+9,101)*.01
			place("Landings",xf,seed)
			if row[2][j]=="O":
				place("Rails",xf,seed)
			else:
				if row[2][j]=="C": seed=.04+seed*.12
				place("Sliders",xf,seed)
			var item=row[3][j]
			if item=="p":
				place("Herbs",xf.translated_local(Vector3(.974 if j%2 else -1.02,0,0)),seed)
			elif item!=".":
				place("Racks",xf,seed)
				if item=="q":
					place("Quilts",xf.translated_local(Vector3(.881 if index%2 else -.714,0,0)),.16 if index==0 else .84)
				if item=="h":
					place("Washing",xf.translated_local(Vector3(-.659 if j%2 else .74,0,0)),seed)
	mount("Landings",Forms.new().landing(),360.)

func enclose():
	mount("Sliders",Forms.new().sliders(),260.)
	mount("Rails",Forms.new().rails(),200.)
	locations["BalconyGlass"]=locations["Sliders"]
	mount("BalconyGlass",Forms.new().glass(),239.,glass)

func washing():
	# These batches have different AABB centres. Allow room for both
	# visibility margins before retiring the supports behind the cloth.
	mount("Racks",Forms.new().airer(),176.)
	mount("Quilts",Forms.new().coverlet(),152.)
	mount("Washing",Forms.new().washing(),99.)
	mount("Herbs",Forms.new().herbs(),56.)

func singles():
	for edge in LOW_BARS.size():
		for bay in LOW_BARS[edge]:
			var xf=wall(edge,3.*bay+1.5,0.)
			place("Fenders",xf,posmod(edge*17+bay*29,53)*.019)
	for row in PIERS:
		for floor_no in range(1,Plan.FLOORS+1):
			var xf=wall(row[0],3.*row[1]+1.5,(floor_no-1)*Plan.STOREY)
			var seed=posmod(row[0]*17+row[1]*31+floor_no*53,97)*.01
			var digit=str(floor_no)
			if digit in row[2]:
				place("Condensers",xf.translated_local(Vector3(.405*(seed-.5),0,0)),seed)
			if digit in row[3]: place("Fenders",xf,seed)
			if digit in row[4]: place("Hoods",xf,seed)
	mount("Fenders",Forms.new().cage(),62.)
	mount("Condensers",Forms.new().condenser(),125.)
	mount("Hoods",Forms.new().hood(),97.)

func service():
	for at in [Vector2(-7.4,11.44),Vector2(-4.73,11.44),Vector2(5.56,10.98),Vector2(8.13,-7.4)]:
		place("Solar",Transform3D(Basis.IDENTITY,Vector3(at.x,Elevation.COPING-.98,at.y)),absf(at.x)*.074)
	mount("Solar",Forms.new().geyser(),260.)
	var loom=Forms.new()
	for pier in [[0,6.14],[1,9.32],[2,6.19],[3,3.09],[4,6.1],[5,9.13]]:
		loom.pose=wall(pier[0],pier[1],0.)
		riser(loom)
	# Run under the four front corbels, outboard of the grille tops.
	# The last shoe stops short of the portico and its lamp.
	loom.pose=wall(0,0.,3.455)
	var shoes=[3.-Forms.CORBEL,3.+Forms.CORBEL,12.-Forms.CORBEL,12.+Forms.CORBEL]
	for x in shoes:
		loom.box(Vector3(x,.076,.217),Vector3(.058,.055,.449),Forms.DEEP)
		loom.box(Vector3(x,.019,.368),Vector3(.048,.109,.153),Forms.RAIL)
	for span in 3:
		var sag=[.102,.077,.111][span]
		for wire in 2:
			var path=PackedVector3Array()
			for i in 9:
				var t=i*.125
				path.append(Vector3(lerpf(shoes[span],shoes[span+1],t),.047*wire-4.*(sag+.035*wire)*t*(1.-t),.327+wire*.081))
			loom.sweep(path,.014 if wire else .021,Forms.INK,Forms.PAINT,5)
	place("Bundles",Transform3D.IDENTITY,.87)
	mount("Bundles",loom.mesh(),78.)
	number_plate()

func riser(loom):
	# Rubberised lines and the cream conduit share one clamped chase.
	for pipe in [[-.072,.042,Forms.BONE],[.043,.027,Forms.DEEP]]:
		var foot=Vector3(pipe[0],.238,.139)
		var top=foot+Vector3.UP*27.42
		loom.sweep(PackedVector3Array([foot-Vector3.BACK*.146,foot-Vector3.BACK*.057,
			foot+Vector3.UP*.057,top-Vector3.UP*.057,top-Vector3.BACK*.057,top-Vector3.BACK*.146]),
			pipe[1],pipe[2],Forms.PAINT,7)
	for j in Plan.FLOORS:
		var at=Vector3(-.02,2.892+j*4.,.106)
		loom.box(at,Vector3(.246,.048,.207),Forms.RAIL)
		if j==0:
			loom.box(at+Vector3.DOWN*.479,Vector3(.32,.445,.268),Forms.BLIND)
			loom.box(at+Vector3(0,-.476,.154),Vector3(.327,.413,.045),Forms.ALLOY)
			loom.box(at+Vector3(.082,-.381,.183),Vector3(.077,.032,.018),Forms.DEEP)

func number_plate():
	# The small address remains by the buzzer. A municipal cobalt plaque
	# high on the public spine can be read from across the courtyard.
	var plate=Forms.new()
	plate.box(Vector3.ZERO,Vector3(1.866,1.328,.066),Forms.IVORY)
	plate.box(Vector3(0,0,.038),Vector3(1.803,1.262,.022),Color("235483"))
	for s in [-1.,1.]:
		plate.box(Vector3(.67*s,0,-.09),Vector3(.064,.94,.154),Forms.RAIL)
		plate.box(Vector3(.847*s,0,.055),Vector3(.018,1.152,.016),Forms.IVORY)
		plate.box(Vector3(0,.566*s,.055),Vector3(1.71,.018,.016),Forms.IVORY)
	var board=plate.mount(root,"EnamelNumber",1,168.)
	board.position=Vector3(6.,20.171,13.634)
	board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Signs.print_on(board,"槐 荫 公 寓",Vector3(0,.371,.065),.247,Forms.IVORY,Signs.SANS,74.)
	Signs.print_on(board,"A01",Vector3(0,-.133,.069),.811,Forms.IVORY,Signs.SANS,164.)
