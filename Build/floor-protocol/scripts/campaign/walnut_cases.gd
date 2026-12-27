extends "res://scripts/campaign/residential_mesh.gd"
## A02 has two sizes, both with three full-width working slides, despite
## the old painted cupboard doors. Build in metres, on the original nodes.
const SETS=["05","05_016","05_017","03","03_002","03_006","03_011","03_012","03_013"]
const FACE=Basis(Vector3.RIGHT,PI*.5)
const RAIL=Color("c88b60")
const HONEY=Color("ffc891")
const SAP=Color("ffdfb2")
const REBATE=Color("654331")
const OIL=Color("382c22")
const PATINA=Color("967043")
const GILT=Color("e5bd78")
var upright=false
var mirrored=false

static func steps(map: Node3D,visual: Node3D,layer: int) -> Array:
	var jobs=[]
	var parts={}
	for suffix in SETS:
		var body=visual.get_node_or_null("Chest_drawers_"+suffix)
		var rig=map.get_node_or_null("Cabinets/cabinet_housea_chest_drawers_"+suffix)
		if not body or not rig or rig.drawers.size()!=3 or rig.has_meta("walnut_case"): continue
		jobs.append(fit.bind(rig,body,layer,parts))
	return jobs

static func fit(rig,body: MeshInstance3D,layer: int,parts: Dictionary):
	if rig.has_meta("walnut_case"): return
	# Replace only the render surfaces. The south TV and three wireless pads
	# use the body's mesh bounds; preserve the full top and original foot plane.
	var frame=rig.global_transform.affine_inverse()*body.global_transform
	joinery(body,rig.size,frame,-1,layer,parts)
	# The old square liners include a solid floor spanning all four legs.
	# Hiding the surfaces leaves their static collision shapes in place.
	hide_liner(rig)
	for i in 3:
		var slide=rig.drawers[i]
		# On a restored open cabinet the current position is not the origin.
		var rest=Transform3D(slide.node.transform.basis,slide.rest)
		joinery(slide.node,rig.size,rest,i,layer,parts)
		hide_liner(slide.node)
	rig.set_meta("walnut_case",true)

static func hide_liner(parent: Node):
	for old in parent.get_children():
		if old is MeshInstance3D and old.mesh is BoxMesh: old.hide()

static func joinery(node: MeshInstance3D,s: Vector3,frame: Transform3D,index: int,layer: int,parts: Dictionary):
	# Quell transform noise from the 32:1 imported units. Snap only the
	# cache key, never a vertex, the cabinet pivot or the support plane.
	var key=[index,s.snappedf(.0001),frame.origin.snappedf(.0001)]
	for i in 3: key.append(frame.basis[i].snappedf(.0001))
	if not parts.has(key):
		var b=new()
		b.pose=frame.affine_inverse()
		b.mirrored=frame.basis.determinant()<0.
		if index<0: b.casework(s)
		else: b.drawer(s,index)
		b.sections[WOOD].generate_tangents()
		parts[key]=b.bake()
	node.mesh=parts[key]
	if node.has_meta("home_receiver_mesh"): node.set_meta("home_receiver_mesh",node.mesh)
	node.material_override=null
	for surface_id in node.mesh.get_surface_count(): node.set_surface_override_material(surface_id,null)
	preload("res://scripts/render_layers.gd").set_mask(node,(node.layers & ~1)|layer)
	node.ignore_occlusion_culling=true
	node.visibility_range_begin=0.; node.visibility_range_end=0.

func tri(a: int,b: int,c: int):
	if mirrored: super.tri(a,c,b)
	else: super.tri(a,b,c)

# Wood006 runs vertically. Quarter-turn the veneer across each drawer and
# the long top; keep the stiles and turned legs on end grain. Use metres
# instead of the imported 100:1 and 32.38:1 local coordinates.
func point(p: Vector3,n: Vector3,c: Color):
	if tool==sections.get(WOOD):
		var uv=Vector2(p.x+p.z,p.y*.87+p.z*.15) if upright else Vector2(p.y+p.z,p.x*.62+p.z*.13)
		tool.set_uv(uv)
	super.point(p,n,c)

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(finish)
	if finish==WOOD:
		mat.uv1_triplanar=false
		mat.uv1_scale=Vector3.ONE
		mat.roughness=.47
		mat.normal_scale=.18
	if finish==METAL: mat.metallic=.58
	return mat

func casework(s: Vector3):
	var w=s.x; var d=s.z; var h=s.y
	var base=h*.10; var cap_y=h*.93
	var mid=(cap_y+base)*.5
	soft(Vector3(0,h-.018,-d*.5),Vector3(w,.036,d),.023,HONEY,WOOD,Basis.IDENTITY,.007)
	soft(Vector3(0,h-.042,-d*.5),Vector3(w-.028,.012,d-.032),.012,REBATE,WOOD)
	soft(Vector3(0,(cap_y+h-.048)*.5,-d*.5),Vector3(w-.054,h-.048-cap_y,d-.056),.011,RAIL,WOOD)
	soft(Vector3(0,base-.016,-d*.5),Vector3(w-.05,.032,d-.051),.012,RAIL,WOOD)
	box(Vector3(0,mid,-d+.032),Vector3(w-.09,cap_y-base,.016),REBATE,WOOD)
	for i in 2:
		# Dark dust rails remain inside the carcass as the trays pull out.
		var y=base+(i+1)*(cap_y-base)/3.
		box(Vector3(0,y,-d*.5),Vector3(w-.09,.006,d-.105),OIL,WOOD)
	upright=true
	for side in [-1,1]:
		var x=side*(w*.5-.038)
		box(Vector3(x,mid,-d*.5-.015),Vector3(.027,cap_y-base,d-.089),RAIL,WOOD)
		soft(Vector3(x,mid,-.054),Vector3(.034,cap_y-base,.036),.007,HONEY,WOOD)
		box(Vector3(x,mid,-.0358),Vector3(.004,cap_y-base-.035,.001),REBATE,WOOD)
		for z in [-.075,-d+.075]:
			var leg=Vector3(x-side*.036,0,z)
			turn(leg,[Vector2(.021,0),Vector2(.022,.012),Vector2(.028,base-.047),Vector2(.036,base-.042),Vector2(.036,base-.031)],RAIL,WOOD,16)
			turn(leg,[Vector2(0,0),Vector2(.022,0),Vector2(.023,.012),Vector2(.022,.014)],PATINA,METAL,16)

func drawer(s: Vector3,i: int):
	var pitch=s.y*.83/3.
	var y=s.y*.10+pitch*(i+.5)
	var h=pitch-.011; var w=s.x-.119
	var face=Vector3(0,y,-.064)
	# A solid lipped front, dark routed reveal and raised book-matched field.
	soft(face,Vector3(w,.026,h),.012,RAIL,WOOD,FACE,.004)
	soft(face+Vector3.BACK*.014,Vector3(w-.043,.004,h-.042),.01,REBATE,WOOD,FACE,.001)
	soft(face+Vector3.BACK*.018,Vector3(w-.059,.012,h-.058),.009,HONEY,WOOD,FACE,.006)
	var wide=s.x>1.
	for x in ([-w*.278,w*.278] if wide else [0.]): bail(Vector3(x,y,-.04))
	if wide and i==2:
		var lock=Vector3(0,y,-.04)
		turn(lock,[Vector2(.019,0),Vector2(.018,.003),Vector2(.016,.004),Vector2(0,.004)],PATINA,METAL,20,FACE)
		rod(lock+Vector3.UP*.004,lock+Vector3(0,.004,.005),.005,OIL,METAL)
		box(lock+Vector3(0,-.005,.004),Vector3(.006,.012,.002),OIL,METAL)
	# Light ash tray behind the dark front. A step below the lip leaves
	# both sides and the back visible from above when the cabinet is open.
	var depth=minf(.47,s.z-.135)
	var foot=y-h*.5+.024
	var at=Vector3(0,foot,-.076-depth*.5)
	var rise=h*.60
	box(at,Vector3(w-.038,.013,depth),SAP,WOOD)
	box(at+Vector3(0,rise*.5,-depth*.5+.008),Vector3(w-.064,rise,.014),HONEY,WOOD)
	for side in [-1,1]:
		var rail=at+Vector3(side*(w*.5-.026),rise*.5,0)
		soft(rail,Vector3(.014,rise,depth),.003,SAP,WOOD,Basis.IDENTITY,.002)
		for mark in [-1,1]:
			var peg=rail+Vector3(.007*side,rise*.26*mark,depth*.5-.026)
			rod(peg,peg+Vector3.RIGHT*side*.001,.004,RAIL,WOOD,8)

func bail(at: Vector3):
	# A pair of stepped escutcheons, then one continuous swept brass grip.
	# The outer knuckle stops 2 mm behind the original tabletop edge.
	for side in [-1,1]:
		var base=at+Vector3.RIGHT*(side*.067)
		turn(base,[Vector2(.021,0),Vector2(.021,.001),Vector2(.018,.002),Vector2(0,.002)],OIL,METAL,16,FACE)
		turn(base,[Vector2(.017,.002),Vector2(.016,.004),Vector2(.011,.005),Vector2(.01,.009),Vector2(0,.009)],PATINA,METAL,16,FACE)
	var path=PackedVector3Array()
	for side in [-1,1]:
		for k in 5:
			var a=PI*.125*(k if side<0 else 4-k)
			path.append(at+Vector3(side*(.044+.023*cos(a)),0,.008+.023*sin(a)))
	sweep(path,.007,GILT,METAL,10)
