extends "res://scripts/campaign/route_objects.gd"
## B07 shop coordinates: origin is the centre of the open door at the
## pavement edge, +Z points out to the road, +X towards the loading shutter.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const Signs=preload("res://scripts/campaign/shop_signs.gd")
const Frame=preload("res://scripts/campaign/huaiyin_parcel_layout.gd")
const Aisles=preload("res://scripts/campaign/parcel_aisles.gd")
const Notices=preload("res://scripts/campaign/service_counter_cards.gd")
const PRINT=preload("res://assets/fieldwork/parcel_depot.png")
const CARD=preload("res://assets/fieldwork/carton.png")
const ENTRANCE=Transform3D(Basis(Vector3.UP,PI),Vector3(-38.8,0.,64.76))
const INFILL=AABB(Vector3(-43.03,-.01,64.74),Vector3(10.03,3.024,.117))
const COBALT=Color("085cba")
const OCEAN=Color("133e68")
const SNOW=Color("e6eded")
const ALLOY=Color("98abb4")
const FLOOR=-.16
# From the door: wall row 01, then 02 and 03 back to back. Zone 04
# wraps the original shelving at the rear. Keep the ramp (first 2 m)
# and the loading shutter free of shelving, tables and loose packages.
const ROW_X=[-5.49,-3.293,-2.837]
const BAY_Z=[-2.91,-4.54]
const BAY_SIZE=Vector3(1.6,2.18,.45)
const TILL=AABB(Vector3(-1.012,FLOOR,-4.095),Vector3(2.024,1.12,.69))
const WING=AABB(Vector3(1.012,FLOOR,-4.095),Vector3(1.328,1.12,.69))
const RETURN=AABB(Vector3(1.65,FLOOR,-3.405),Vector3(.69,1.12,1.295))
const STAFF_STEP=AABB(Vector3(-.988,FLOOR,-4.693),Vector3(1.132,.2,.618))
const OUTGOING=AABB(Vector3(3.655,FLOOR,-3.71),Vector3(.49,1.006,1.6))
const SHIPPING=Vector3(1.995,1.176,-2.193)
const PICKUP=Vector3(.207,.511,-3.379)
const STAGING=Vector3(2.186,.871,-7.237)
const SORT_X=[1.,2.2,3.4]
const INCOMING=-6.46
const SHELVED=Vector3(0,1.08,-7.595)
const WHITE_LIGHT=Color("e0f1ff")
enum { INKJET=5, BACKLIT, FLUORESCENT, PAPERBOARD, WINDOW }

# Called by the existing fittings worker. Only arrays cross back to the map.
static func patterns() -> Dictionary:
	var front=new()
	front.shopfront()
	var room=new()
	room.ceiling()
	for i in ROW_X.size()*BAY_Z.size(): room.bay(i)
	room.packing_desk()
	room.despatch_bins()
	room.rear_wall()
	return {"front":front.cut_pattern(),"room":room.cut_pattern()}

static func bake_drawings(drawings: Dictionary) -> Dictionary:
	var builder=new()
	var packed={}
	for key in drawings:
		packed[key]={"mesh":builder.pattern_mesh(drawings[key]),"finishes":drawings[key].keys()}
	return packed

func surface(finish: int) -> StandardMaterial3D:
	var mat=super.surface(PAINT if finish>=INKJET else finish)
	match finish:
		INKJET,BACKLIT:
			mat.albedo_texture=PRINT
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			mat.roughness=.54
			if finish==BACKLIT:
				mat.emission_enabled=true
				mat.emission=Color.WHITE
				mat.emission_texture=PRINT
				mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		FLUORESCENT:
			mat.emission_enabled=true
			mat.emission=WHITE_LIGHT
		PAPERBOARD:
			mat.albedo_texture=CARD
			mat.uv1_triplanar=true
			mat.uv1_scale=Vector3.ONE*2.4
			mat.albedo_color=Color(1.38,1.41,1.52)
			mat.roughness=.91
	return mat

# The public opening was already cut in the imported single-skin hall.
# Replace only its two infill panels, including the 79 mm window recesses.
# Glass occupies the same plane and uses the same obstruction as the wall.
static func kept(vertices: PackedVector3Array,indices: PackedInt32Array,pose_in_map: Transform3D) -> PackedInt32Array:
	if indices.is_empty(): indices=PackedInt32Array(range(vertices.size()))
	var result=PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a=indices[i]; var b=indices[i+1]; var c=indices[i+2]
		if INFILL.has_point(pose_in_map*vertices[a]) and INFILL.has_point(pose_in_map*vertices[b]) and INFILL.has_point(pose_in_map*vertices[c]): continue
		result.append(a); result.append(b); result.append(c)
	return result

static func open_front(map: Node3D,lot: Node3D):
	var shell=lot.get_node("Hangar1") as MeshInstance3D
	var section=ArrayMesh.new()
	var space=Frame.relative(map,shell)
	for i in shell.mesh.get_surface_count():
		var data=shell.mesh.surface_get_arrays(i)
		var indices=data[Mesh.ARRAY_INDEX]
		data[Mesh.ARRAY_INDEX]=kept(data[Mesh.ARRAY_VERTEX],indices if indices!=null else PackedInt32Array(),space)
		section.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		section.surface_set_material(i,shell.get_active_material(i))
	shell.mesh=section
	# Old prepared pages have the wall triangles in a shared occlusion
	# cell. Never disable the neighbouring buildings, roof or side walls.
	var cells=map.get_node_or_null("CurrentBuildingOcclusion")
	if not cells: return
	for cell in cells.get_children():
		if not cell is OccluderInstance3D or not cell.occluder is ArrayOccluder3D: continue
		var tr=Frame.relative(map,cell)
		if not INFILL.intersects(tr*cell.get_aabb()): continue
		var old=cell.occluder
		var vertices=old.get_vertices()
		var indices=old.get_indices()
		var remaining=kept(vertices,indices,tr)
		if remaining.size()==indices.size(): continue
		if remaining.is_empty():
			cell.hide()
		else:
			var revised=ArrayOccluder3D.new()
			revised.set_arrays(vertices,remaining)
			cell.occluder=revised

static func install(map: Node3D,drawings: Dictionary):
	var lot=map.get_node("Buildings/B07")
	if lot.has_node("Depot"): return
	open_front(map,lot)
	var portal=lot.get_node("PostalEntrance")
	for child in portal.get_children():
		if child is Label3D or child.name=="ParcelSign": child.hide()
		elif child is MeshInstance3D: child.material_override=painted(ALLOY if child.name!="ParcelCanopy" else SNOW)
	var depot=Node3D.new()
	depot.name="Depot"
	lot.add_child(depot)
	depot.transform=Frame.relative(map,lot).affine_inverse()*ENTRANCE
	var fit=new()
	var lamp=map.get_node("Dispatch/Downlight")
	if drawings.is_empty(): drawings=patterns()
	var pane=ShaderMaterial.new()
	pane.shader=preload("res://shaders/building_window.gdshader")
	pane.set_shader_parameter("single_surface",true)
	pane.set_shader_parameter("street",true)
	pane.set_shader_parameter("district_origin",map.global_position)
	pane.set_shader_parameter("zinc",preload("res://assets/fieldwork/old_zinc.png"))
	pane.set_shader_parameter("opacity",.112)
	lot.get_meta("rain_finishes").append(pane)
	var shell=fit.fit_sheet(depot,"Storefront",drawings.front,lamp,pane)
	Street.landmark(shell)
	var stock=fit.fit_sheet(depot,"Shelving",drawings.room,lamp,pane)
	Street.detail(stock,42.)
	stock.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fit.shelf_bodies(depot)
	fit.service_marks(depot)
	fit.sorting(map,lot)
	Aisles.connect_navigation(map,ENTRANCE,footprints())
	fit.lighting(depot)
	trolleys(lot)
	# Older prepared counters can arrive ahead of the new shop. Keep the
	# reader's live digits intact when fitting its removable employee badge.
	var counter=map.get_node("Dispatch/Counter")
	var badge=counter.get_node("Clerk")
	if badge is Label3D:
		badge.free()
		Notices.staff_badge(counter)
	var board=counter.get_node("Magpie")
	# Keep the original green magpie enamel on the staff side, with its own
	# outward normal. The customer side changes with the actual service.
	var back=MeshInstance3D.new()
	back.name="MagpieReverse"
	back.mesh=board.mesh
	back.material_override=board.material_override
	back.rotation.y=PI
	back.position=Vector3.FORWARD*.03
	back.visibility_range_end=board.visibility_range_end
	back.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.add_child(back)
	# The new insert slides between the bolt rows at +/-245 mm. Keep the
	# original full-depth face on the back without stretching the six glyphs.
	var strip=QuadMesh.new()
	strip.size=Vector2(1.594,.407)
	board.mesh=strip
	Notices.glaze(board,Notices.DEPOT,"请出示取件码")

# Hook only this map's materials to power and weather. The order of the
# surfaces comes from cut_pattern, even when loading a shared baked mesh.
func fit_sheet(parent: Node3D,key: String,faces: Dictionary,power: Light3D,pane: ShaderMaterial) -> MeshInstance3D:
	var node=mount_pattern(parent,key,faces)
	var finishes=faces.get("finishes",faces.keys())
	for i in finishes.size():
		match finishes[i]:
			WINDOW: node.set_surface_override_material(i,pane)
			BACKLIT: Signs.light(node.get_active_material(i),power,.79)
			FLUORESCENT: Signs.light(node.get_active_material(i),power,1.55)
	return node

static func painted(tint: Color) -> StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_color=tint
	m.roughness=.42
	m.metallic=.25
	return m

# Millimetre offsets put ink on the outside of the enamel, not coplanar
# with it. All labels, even tiny barcodes, share one cut of the print sheet.
func print_face(at: Vector3,w: float,h: float,region: Rect2,rot=Basis.IDENTITY,finish=INKJET):
	use(finish)
	var k=count
	var crop=region.grow(-3.)
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE]:
		tool.set_uv((crop.position+uv*crop.size)/Vector2(2048.,1024.))
		point(at+rot*Vector3((uv.x-.5)*w,(.5-uv.y)*h,0),rot.z,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func shopfront():
	# One continuous fascia. The sign returns along both sides so the
	# service is visible approaching beside the street lamp, not just head-on.
	var center=-.785
	box(Vector3(center,3.756,.54),Vector3(10.12,1.16,1.27),OCEAN)
	box(Vector3(center,4.358,.54),Vector3(10.17,.051,1.32),ALLOY,METAL)
	print_face(Vector3(center,3.765,1.18),10.07,1.117,Rect2(0,0,2048,240),Basis.IDENTITY,BACKLIT)
	for side in [-1.,1.]:
		var x=center+5.064*side
		var turn_side=Basis(Vector3.UP,PI*.5*side)
		print_face(Vector3(x,3.76,.54),1.26,1.14,Rect2(2,256,270,192),turn_side,BACKLIT)
		box(Vector3(center+side*4.907,1.54,.026),Vector3(.213,3.24,.215),SNOW)
		box(Vector3(center+side*4.907,.335,.034),Vector3(.224,.398,.226),OCEAN)
	# Existing 3.6 m canopy and lintel carry the centre. Flush extensions
	# stop on either side of the camera mount at (1,3.055,.74).
	for xw in [Vector2(-3.823,4.046),Vector2(3.038,2.476)]:
		box(Vector3(xw.x,3.11,.53),Vector3(xw.y,.138,1.264),SNOW)
		box(Vector3(xw.x,3.028,.793),Vector3(xw.y-.5,.032,.092),WHITE_LIGHT,FLUORESCENT)
	box(Vector3(center,3.102,1.178),Vector3(10.12,.158,.057),COBALT)
	box(Vector3(center,3.023,1.186),Vector3(10.134,.025,.071),ALLOY,METAL)
	box(Vector3(center,2.931,-.027),Vector3(9.99,.232,.126),SNOW)
	for x in [-5.61,-4.36,-3.16,-1.94,-1.535,1.535,2.78,4.035]:
		box(Vector3(x,1.536,0),Vector3(.061,2.757,.125),ALLOY,METAL)
		box(Vector3(x,1.536,.064),Vector3(.011,2.736,.009),SNOW)
	# Preserve the active advert's surveyed back plate at x=-2.55.
	box(Vector3(-2.55,1.433,-.027),Vector3(1.207,2.804,.055),SNOW)
	for span in [Vector2(-5.61,-3.16),Vector2(-1.94,-1.535),Vector2(1.535,4.035)]:
		window(span.x,span.y)
	for side in [-1.,1.]:
		# Stainless handles on the parked door leaves, outside the full
		# width of the live opening. The back-to-back pulls face the room.
		for face in [-1.,1.]:
			var x=side*1.687
			for h in [.86,1.68]:
				rod(Vector3(x,h,0),Vector3(x,h,.152*face),.021,SNOW,METAL)
			rod(Vector3(x,.789,.152*face),Vector3(x,1.751,.152*face),.021,ALLOY,METAL)
		box(Vector3(1.45*side,1.392,.307),Vector3(.135,2.754,.026),COBALT)
		box(Vector3(1.45*side,.347,.319),Vector3(.138,.416,.022),OCEAN)
	box(Vector3(0,2.892,.309),Vector3(2.779,.147,.031),OCEAN)
	box(Vector3(0,2.929,.335),Vector3(.213,.073,.055),RUBBER)
	box(Vector3(0,2.928,.367),Vector3(.053,.01,.006),WHITE_LIGHT,FLUORESCENT)
	# Door notice with tape corners, backed by paper inside the glass.
	box(Vector3(2.386,1.725,.025),Vector3(.415,.486,.009),PAPER)
	print_face(Vector3(2.386,1.725,.032),.414,.484,Rect2(0,688,288,336))
	for s in [-1.,1.]:
		box(Vector3(2.386+.18*s,1.961,.035),Vector3(.097,.025,.004),Color("e4d6b0"),PAINT,Basis(Vector3.BACK,-s*.41))
	# The walk is level up to the sill. Do not float over the ramp inside.
	box(Vector3(0,.154,.591),Vector3(2.392,.009,.819),Color("542621"))
	print_face(Vector3(0,.16,.591),2.346,.78,Rect2(1344,800,704,224),Basis(Vector3.RIGHT,-PI*.5))
	# The side shutter is for unloading. Its rail and the two high
	# windows stay at the original depths.
	var west=Basis(Vector3.UP,PI*.5)
	box(Vector3(4.247,3.623,-6),Vector3(2.97,.678,.086),COBALT,PAINT,west)
	print_face(Vector3(4.294,3.623,-6),2.913,.617,Rect2(1152,256,896,192),west)
	box(Vector3(4.239,1.488,-1.75),Vector3(2.13,.817,.072),OCEAN,PAINT,west)
	print_face(Vector3(4.279,1.488,-1.75),2.096,.784,Rect2(0,256,512,192),west)

func window(left: float,right: float):
	var x=(left+right)*.5
	var w=right-left
	box(Vector3(x,.147,0),Vector3(w,.577,.1),OCEAN)
	box(Vector3(x,.426,0),Vector3(w,.052,.159),SNOW)
	box(Vector3(x,2.44,0),Vector3(w,.049,.097),ALLOY,METAL)
	box(Vector3(x,2.802,0),Vector3(w,.062,.1),ALLOY,METAL)
	print_face(Vector3(x,1.61,0),w,2.358,Rect2(0,0,2048,1024),Basis.IDENTITY,WINDOW)
	if w<1.: return
	for j in 2:
		var band_x=x+w*(j-.5)*.5
		var width=w*.5-.059
		box(Vector3(band_x,1.064,.009),Vector3(width,.144,.009),COBALT)
		print_face(Vector3(band_x,1.064,.016),width,.142,Rect2(1024 if left>0 else 0,592,1024,96))
		box(Vector3(band_x,.956,.01),Vector3(width,.017,.01),COBALT)

func ceiling():
	# Suspended tile grid under the arched roof. The existing lamp and
	# counter board stay on their own drops through the ceiling.
	box(Vector3(-.785,3.325,-4.),Vector3(9.982,.05,7.982),Color("d2d7d5"))
	for i in 16:
		box(Vector3(-5.785+.625*(i+.5),3.293,-4.),Vector3(.021,.014,7.98),ALLOY)
	for i in 13:
		box(Vector3(-.785,3.29,-4.+i*.612-3.672),Vector3(9.98,.014,.021),ALLOY)
	for x in [-3.91,2.34]:
		for z in [-1.55,-4.,-6.45]:
			box(Vector3(x,3.252,z),Vector3(.248,.082,1.18),ALLOY)
			for s in [-1.,1.]:
				box(Vector3(x+s*.05,3.2,z),Vector3(.061,.039,1.127),WHITE_LIGHT,FLUORESCENT)
	# Skirting returns hide the 16 cm fall from the bottom of the imported
	# wall to the concrete. Leave the west shutter clear.
	box(Vector3(-.785,.016,-7.966),Vector3(9.99,.37,.058),NAVY)
	box(Vector3(-5.751,.016,-4.),Vector3(.058,.37,7.964),NAVY)
	box(Vector3(4.181,.016,-2.),Vector3(.058,.37,3.96),NAVY)
	# Document camera on the task bar above the actual scale. No post in
	# the courier's reach, laser across the visitor or second interaction.
	var head=Vector3(-.7,2.117,-3.7)
	rod(head,head+Vector3.UP*.52,.021,ALLOY,METAL)
	soft(head,Vector3(.203,.085,.146),.026,SNOW)
	soft(head+Vector3.DOWN*.041,Vector3(.185,.035,.132),.018,RUBBER)
	rod(head+Vector3.DOWN*.058,head+Vector3.DOWN*.081,.037,INK,PAINT,12)
	rod(head+Vector3.DOWN*.081,head+Vector3.DOWN*.084,.026,OCEAN,GLAZE,12)
	box(head+Vector3(0,-.006,.074),Vector3(.047,.008,.004),WHITE_LIGHT,FLUORESCENT)

func lighting(depot: Node3D):
	for s in [-1.,1.]:
		var light=task_light(depot,Vector3(-.785+s*3.125,3.154,-3.98),5.15,2.9,false)
		light.name="EastAisle" if s<0 else "WestAisle"
		light.spot_angle=58.
		light.distance_fade_begin=19.
		light.distance_fade_length=7.
		light.set_meta("circuit","shop")

static func bay_pose(i: int) -> Transform3D:
	var row=floori(i/float(BAY_Z.size()))
	return Transform3D(Basis(Vector3.UP,-PI*.5 if row==1 else PI*.5),Vector3(ROW_X[row],FLOOR,BAY_Z[i%BAY_Z.size()]))

# Consolidate touching sections for the route mesh: no route down a
# 6 mm seam, or across the return to reach the front of the scale.
static func footprints() -> Array:
	var half=BAY_SIZE.z*.5
	var length=BAY_Z.front()-BAY_Z.back()+BAY_SIZE.x
	var back=BAY_Z.back()-BAY_SIZE.x*.5
	return [
		Rect2(ROW_X[0]-half,back,BAY_SIZE.z,length),
		Rect2(ROW_X[1]-half,back,ROW_X[2]-ROW_X[1]+BAY_SIZE.z,length),
		Rect2(TILL.position.x,STAFF_STEP.position.z,TILL.size.x+WING.size.x,TILL.end.z-STAFF_STEP.position.z),
		Rect2(RETURN.position.x,RETURN.position.z,RETURN.size.x,RETURN.size.z),
		Rect2(OUTGOING.position.x,OUTGOING.position.z,OUTGOING.size.x,OUTGOING.size.z)
	]

func shelf_bodies(depot: Node3D):
	var body=StaticBody3D.new()
	body.name="ShelfSupports"
	depot.add_child(body)
	var shape=BoxShape3D.new()
	shape.size=BAY_SIZE
	for i in ROW_X.size()*BAY_Z.size():
		var support=CollisionShape3D.new()
		support.shape=shape
		support.transform=bay_pose(i)
		support.position.y+=BAY_SIZE.y*.5
		body.add_child(support)
	var counter=StaticBody3D.new()
	counter.name="PackingBench"
	depot.add_child(counter)
	for part in [WING,RETURN,OUTGOING,STAFF_STEP]:
		var hit=CollisionShape3D.new()
		hit.shape=BoxShape3D.new()
		hit.shape.size=part.size
		hit.position=part.get_center()
		counter.add_child(hit)

func service_marks(depot: Node3D):
	# The rails also fit a pre-baked Shelving pattern: keep the existing
	# weighted foot, shelf lip, bird mark and shipping enquiry ray in place.
	soft(PICKUP,Vector3(1.165,.018,.301),.017,ALLOY,METAL,FACE)
	soft(PICKUP+Vector3.BACK*.009,Vector3(1.142,.006,.282),.012,OCEAN,PAINT,FACE)
	Notices.plate(depot,"PickupState",PICKUP+Vector3.BACK*.013,Vector2(1.088,.267),Notices.DEPOT,"取件出库")
	soft(SHIPPING+Vector3.BACK*.01,Vector3(.537,.008,.256),.009,OCEAN,PAINT,FACE)
	Notices.plate(depot,"ShippingSign",SHIPPING+Vector3(0,.044,.015),Vector2(.504,.132),Notices.DEPOT,"寄件·问题件")
	Notices.plate(depot,"ShippingState",SHIPPING+Vector3(0,-.078,.015),Vector2(.504,.097),Notices.DEPOT,"业务咨询")
	var back=Notices.plate(depot,"ShippingReverse",SHIPPING+Vector3(0,.044,-.01),Vector2(.49,.12),Notices.DEPOT,"槐荫驿站")
	back.rotation.y=PI
	Notices.plate(depot,"Staging",STAGING+Vector3.BACK*.002,Vector2(.433,.092),Notices.DEPOT,"待分拣")
	for side in [-1.,1.]:
		var pin=PICKUP+Vector3(.56*side,0,.009)
		rod(pin,pin+Vector3.BACK*.007,.009,STEEL)
		var edge=SHIPPING+Vector3(.26*side,0,0)
		soft(edge+Vector3.BACK*.009,Vector3(.016,.018,.245),.004,ALLOY,METAL,FACE)
		for y in [-.091,.091]:
			rod(edge+Vector3(0,y,-.011),edge+Vector3(0,y,.02),.005,BRASS)
		var clip=STAGING+Vector3(.221*side,0,-.005)
		box(clip,Vector3(.01,.099,.018),STEEL,METAL)
	# Twin grooves catch the lower insert. A triangular stay ties the back
	# of the case to the metal shoe; neither print projects past the plinth.
	for y in [-.026,.116]:
		box(SHIPPING+Vector3(0,y,.012),Vector3(.51,.006,.01),STEEL,METAL)
	soft(SHIPPING+Vector3(0,-.053,-.009),Vector3(.201,.012,.058),.008,OCEAN,PAINT,FACE)
	soft(SHIPPING+Vector3(0,-.18,-.018),Vector3(.154,.014,.079),.009,ALLOY,METAL)
	for side in [-1.,1.]:
		rod(SHIPPING+Vector3(.023*side,-.176,-.049),SHIPPING+Vector3(.074*side,-.042,-.013),.009,ALLOY)
	mount(depot,"PlateHardware",1,17.)

func sorting(map: Node3D,lot: Node3D):
	# Keep the rear cross-aisle open between 04 and the numbered rows.
	# Move each real crate with its own imported body, not a visual copy.
	for i in 2:
		Frame.place(map,lot.get_node("woodPackage-"+str(i)),ENTRANCE*Vector3([-5.086,-4.062][i],FLOOR+.002,-7.381))
	# The three optional work orders formerly appeared in the customer
	# queue. The original Prop, Action and completion share one new mark.
	for i in SORT_X.size():
		var job=map.get_node("NeighborhoodJobs/job_sorting_"+str(i))
		var at=Vector3(SORT_X[i],FLOOR+.002,INCOMING)
		job.transform=Frame.relative(map,job.get_parent()).affine_inverse()*ENTRANCE*Transform3D(Basis.IDENTITY,at)
		job.get_node("Action").set_meta("approach",Vector3(0,.04,.86))
		var placed=Vector3(0,SHELVED.y,SHELVED.z-INCOMING)
		if job.get_node("Prop").position.is_equal_approx(job.get_meta("shelved")):
			job.get_node("Prop").position=placed
		job.set_meta("shelved",placed)
		job.get_node("Complete").position=placed+Vector3(0,.251,.286)

func packing_desk():
	# Ground the old dispatch counter and the clerk's measured mark on the
	# lower shop slab. Do not move the pan, the SMS reader or either wrist.
	box(Vector3(0,-.078,-3.75),Vector3(1.948,.164,.623),NAVY)
	box(STAFF_STEP.get_center()-Vector3.UP*.006,STAFF_STEP.size-Vector3.UP*.012,OCEAN)
	box(STAFF_STEP.get_center()+Vector3.UP*.094,Vector3(1.132,.012,.618),RUBBER)
	# Brush strip and enamel front continue around the L. The short side
	# offers a writing surface without strangers reaching across the scale.
	for section in [WING,RETURN]:
		var mid=section.get_center()
		var w=section.size.x; var d=section.size.z
		box(Vector3(mid.x,-.094,mid.z),Vector3(w-.077,.132,d-.081),NAVY)
		box(Vector3(mid.x,.443,mid.z),Vector3(w-.04,.946,d-.041),SNOW)
		box(Vector3(mid.x,.938,mid.z),Vector3(w,.044,d),Color("d7a46b"),WOOD)
		box(Vector3(mid.x,.516,section.end.z-.016),Vector3(w-.04,.402,.017),COBALT)
		box(Vector3(mid.x,.094,section.end.z-.019),Vector3(w-.04,.006,.007),ALLOY)
		for s in [-1.,1.]:
			box(Vector3(mid.x+(w*.5-.015)*s,.516,mid.z),Vector3(.018,.402,d-.021),COBALT)
	# Front graphic on the original desk; no drawer pulls facing the queue.
	print_face(Vector3(-.599,.511,-3.382),.411,.292,Rect2(0,256,272,192))
	print_face(Vector3(1.995,.506,-2.114),.61,.117,Rect2(1024,592,512,96))
	# Carbon copies and the counter card in a weighted two-sided holder.
	clipboard(Vector3(1.999,.96,-2.571),.136)
	soft(Vector3(SHIPPING.x,.975,SHIPPING.z),Vector3(.506,.03,.144),.018,OCEAN)
	box(Vector3(SHIPPING.x,1.027,SHIPPING.z-.018),Vector3(.053,.086,.026),ALLOY,METAL)
	soft(SHIPPING,Vector3(.542,.016,.261),.014,SNOW,PAINT,FACE)
	# Flattened cartons, a stack of padded mailers and a used roll of tape.
	for i in 6:
		var rotation=Basis(Vector3.UP,.032*sin(i*4.12))
		var at=Vector3(2.002,.967+.014*i,-3.746)
		box(at,Vector3(.524,.014,.449),KRAFT if i%2 else Color("ad794c"),PAPERBOARD,rotation)
		if i==5: box(at+Vector3.UP*.007,Vector3(.006,.001,.443),Color("6b4b34"),PAINT,rotation)
	mailer(Vector3(2.025,1.044,-3.761),Vector3(.374,.065,.305),74)
	turn(Vector3(1.868,.96,-3.138),[Vector2(.081,0.),Vector2(.081,.05),Vector2(.048,.05),Vector2(.048,0.)],Color("d4a353"),GLAZE,28)
	turn(Vector3(1.868,.96,-3.138),[Vector2(.048,0.),Vector2(.048,.051),Vector2(.043,.051),Vector2(.043,0.)],PAPER,PAINT,20)
	box(Vector3(1.94,.961,-3.042),Vector3(.13,.002,.049),Color("dfbb71"),PAINT,Basis(Vector3.UP,-.48))
	# Thermal printer: the strip curls out of its slot onto the oak.
	locate(Vector3(1.362,.96,-3.795))
	soft(Vector3(0,.083,0),Vector3(.339,.166,.306),.037,INK)
	soft(Vector3(0,.177,-.005),Vector3(.342,.048,.305),.042,Color("515e67"))
	box(Vector3(0,.126,.151),Vector3(.252,.03,.013),RUBBER)
	box(Vector3(.125,.203,.089),Vector3(.024,.005,.012),Color("91d3b4"),GLAZE)
	rod(Vector3(-.119,.096,.161),Vector3(.119,.096,.161),.012,ALLOY)
	box(Vector3(0,.114,.18),Vector3(.166,.002,.063),PAPER,PAINT,Basis(Vector3.RIGHT,.39))
	box(Vector3(0,.054,.229),Vector3(.166,.002,.115),PAPER,PAINT,Basis(Vector3.RIGHT,1.1))
	box(Vector3(0,.002,.307),Vector3(.166,.002,.108),PAPER)
	print_face(Vector3(0,.004,.306),.139,.044,waybill(5),Basis(Vector3.RIGHT,-PI*.5))
	tube([Vector3(0,.06,-.149),Vector3(0,.03,-.233),Vector3(-.052,.01,-.297),Vector3(-.056,-.021,-.331),Vector3(-.056,-.247,-.328)],.006,RUBBER)
	pose=Transform3D.IDENTITY

func despatch_bins():
	# Two outbound cages against the short wall, on the packing side of
	# the queue. Neither the bins nor their castors enter the shutter run.
	for i in 2:
		locate(Vector3(OUTGOING.get_center().x,FLOOR,-2.51-.8*i),-PI*.5)
		for side in [-1.,1.]:
			for back in [-1.,1.]:
				var hub=Vector3(side*.304,.052,back*.151)
				rod(hub-Vector3.RIGHT*.02,hub+Vector3.RIGHT*.02,.052,RUBBER,PAINT,10)
				box(Vector3(side*.355,.54,back*.222),Vector3(.029,.876,.028),ALLOY,METAL)
		box(Vector3(0,.122,0),Vector3(.75,.052,.478),OCEAN)
		for side in [-1.,1.]:
			box(Vector3(side*.353,.923,0),Vector3(.034,.069,.447),COBALT)
			for j in 4: box(Vector3(side*.353,.507,-.133+.09*j),Vector3(.012,.768,.011),ALLOY)
			box(Vector3(0,.929,.22*side),Vector3(.744,.068,.035),COBALT)
		for j in 8:
			box(Vector3((j-3.5)*.086,.509,.218),Vector3(.012,.75,.012),ALLOY)
		for level in 3:
			var h=.148+.216*level
			carton(Vector3(-.164,h,0),Vector3(.32,.214,.392),18+i+level)
			carton(Vector3(.169,h,-.01),Vector3(.299,.214,.368),44+i+level)
		mailer(Vector3(.145,.797,.028),Vector3(.328,.105,.292),29+i)
		box(Vector3(0,.692,.228),Vector3(.49,.166,.014),OCEAN)
		print_face(Vector3(0,.692,.238),.482,.154,Rect2(288,800,352,112))
	pose=Transform3D.IDENTITY

func zone_plate(index: int,at: Vector3):
	box(at,Vector3(.494,.278,.025),OCEAN)
	print_face(at+Vector3.BACK*.016,.482,.269,Rect2(index*256,448,256,144))

func shelf_ticket(index: int,at: Vector3):
	box(at,Vector3(.116,.081,.012),SAFFRON)
	print_face(at+Vector3.BACK*.008,.114,.08,Rect2(1024+index*200,448,200,144))

func bay(index: int):
	pose=bay_pose(index)
	for s in [-1.,1.]:
		for z in [-.201,.201]:
			var x=s*.777
			box(Vector3(x,1.09,z),Vector3(.046,2.18,.048),COBALT)
			box(Vector3(x,.06,z),Vector3(.051,.12,.052),OCEAN)
			if z>0:
				for j in 24:
					box(Vector3(x,.137+.084*j,.226),Vector3(.011,.026,.003),OCEAN)
		for h in [.14,1.12,2.13]:
			box(Vector3(s*.775,h,0),Vector3(.037,.044,.405),COBALT)
		rod(Vector3(s*.746,.256,-.193),Vector3(-s*.746,1.907,-.19),.013,ALLOY,PAINT,6)
	box(Vector3(0,2.143,.201),Vector3(1.538,.053,.036),COBALT)
	var zone=floori(index/float(BAY_Z.size()))
	if index%BAY_Z.size()==0:
		# One number spanning the joint, with a foot on each top rail.
		var joint=(BAY_Z.front()-BAY_Z.back())*.5*pose.basis.z.x
		for s in [-1.,1.]:
			box(Vector3(joint+.163*s,2.186,.201),Vector3(.023,.117,.032),ALLOY)
		zone_plate(zone,Vector3(joint,2.334,.219))
	for level in 5:
		var top=.166+.416*level
		box(Vector3(0,top-.021,0),Vector3(1.552,.042,.407),SNOW)
		box(Vector3(0,top-.028,.208),Vector3(1.529,.057,.024),COBALT)
		shelf_ticket(level,Vector3(-.651,top-.029,.227))
		fill_row(0.,top,0.,1.478,19*index+level)
	pose=Transform3D.IDENTITY
	# Put a number on the aisle end too. The long-face tags alone are
	# edge-on to someone stepping in from the street.
	if index%BAY_Z.size()==0:
		var end=Vector3(ROW_X[zone],1.716,BAY_Z[0]+BAY_SIZE.x*.5+.014)
		box(end,Vector3(.441,.254,.026),OCEAN)
		print_face(end+Vector3.BACK*.015,.43,.242,Rect2(zone*256,448,256,144))

func rear_wall():
	# Wrap the original rear rack. Keep the six authored parcels and their
	# three supports in place, filling only vacant space and the new top tier.
	pose.origin=Vector3(-2.3,-.16,-7.14)
	for x in [-1.2,1.2]:
		box(Vector3(x,1.036,.351),Vector3(.06,2.072,.036),COBALT)
		box(Vector3(x,1.903,-.32),Vector3(.052,.374,.054),COBALT)
	for i in 4:
		var h=[.2,.8,1.4,1.882][i]
		box(Vector3(0,h-.026,.34),Vector3(2.36,.059,.026),COBALT)
		shelf_ticket(i,Vector3(-1.046,h-.03,.362))
		if i==3:
			box(Vector3(0,h-.022,0),Vector3(2.399,.044,.65),SNOW)
			fill_row(0,h,.086,2.227,57)
		else:
			for j in 3:
				var pos_x=[-1.026,0.,1.026][j]
				carton(Vector3(pos_x,h,.112),Vector3(.158,.14+.055*((i+j)%3),.307),20+3*i+j)
	zone_plate(3,Vector3(-.3,2.351,.315))
	box(Vector3(-.3,1.997,.302),Vector3(.032,.75,.027),COBALT)
	# Long consignments below, light packets above. Cantilever brackets
	# are fixed above the existing oversized packages, not in the aisle.
	pose.origin=Vector3(2.186,FLOOR,SHELVED.z)
	for i in 3:
		var h=[SHELVED.y,1.71,2.153][i]
		box(Vector3(0,h-.021,0),Vector3(3.37,.042,.677),SNOW)
		box(Vector3(0,h-.028,.343),Vector3(3.37,.056,.024),COBALT)
		for x in [-1.521,-.42,.421,1.521]:
			rod(Vector3(x,h-.213,-.405),Vector3(x,h-.041,-.09),.017,ALLOY,PAINT,6)
		if i>0: fill_row(0,h,.139,3.304,61+i)
	# The first shelf is reserved for the three actual sorting props.
	box(Vector3(0,1.031,.352),Vector3(.457,.098,.008),OCEAN)
	for x in [-.586,.614]:
		box(Vector3(x,1.371,0),Vector3(.019,.582,.645),ALLOY)
		box(Vector3(x,1.371,.326),Vector3(.027,.582,.016),COBALT)
	pose=Transform3D.IDENTITY
	for x in SORT_X:
		for side in [-1.,1.]:
			var corner=Vector3(x+.391*side,FLOOR+.004,INCOMING+.324)
			box(corner-Vector3.RIGHT*side*.088,Vector3(.208,.005,.032),SAFFRON)
			box(corner+Vector3.FORWARD*.103,Vector3(.032,.005,.177),SAFFRON)

func fill_row(x: float,y: float,z: float,width: float,seed_id: int):
	# Different parcel proportions and gaps without consuming story RNG.
	var rng=RandomNumberGenerator.new()
	rng.seed=84073+seed_id
	var cursor=x-width*.5
	var k=0
	while cursor+.16<x+width*.5:
		var w=minf(rng.randf_range(.18,.424),x+width*.5-cursor)
		var h=rng.randf_range(.098,.324)
		var d=rng.randf_range(.176,.315)
		var at=Vector3(cursor+w*.5,y,z+rng.randf_range(.105,.163)-d*.5)
		var key=seed_id*17+k
		if key%5==1:
			mailer(at,Vector3(w,minf(h,.158),d),key)
		else:
			carton(at,Vector3(w,h,d),key)
			if h<.174 and key%3!=0: mailer(at+Vector3.UP*(h+.002),Vector3(w*.875,.081,d*.94),key+3)
		cursor+=w+rng.randf_range(.022,.047)
		k+=1

static func waybill(key: int) -> Rect2:
	var i=key%8
	return Rect2(640+352*(i if i<4 else i%2),688 if i<4 else 800+112*floori((i-4)*.5),352,112)

func mailer(foot: Vector3,size: Vector3,key: int):
	# A soft folded poly mailer: crimped ends, flattened heat seal and
	# waybill on the broad face, not on the thin edge like a carton.
	var previous=pose
	pose*=Transform3D(Basis(Vector3.UP,.06*cos(key)),foot)
	var tint=[Color("a5afb7"),Color("faf5ef"),Color("b8cbd8"),Color("535963")][key%4]
	var h=size.y
	soft(Vector3.UP*h*.5,size,.042,tint,GLAZE,Basis.IDENTITY,h*.32)
	box(Vector3(0,h*.43,size.z*.5),Vector3(size.x*.88,.009,.028),tint.darkened(.17),GLAZE)
	box(Vector3(0,h*.43,size.z*.5+.009),Vector3(size.x*.855,.01,.004),tint,GLAZE)
	var up=Basis(Vector3.RIGHT,-PI*.5)
	print_face(Vector3(0,h+.002,0),minf(size.x*.62,.15),.047,waybill(key),up)
	pose=previous

func carton(foot: Vector3,size: Vector3,key: int):
	var previous=pose
	pose*=Transform3D(Basis(Vector3.UP,.053*sin(key*1.714)),foot)
	var w=size.x; var h=size.y; var d=size.z
	var tint=[Color("d5ab75"),Color("bc9268"),Color("f6f3e9"),Color("ac774a"),Color("e8be82"),Color("e6d5ad"),Color("bd996d")][key%7]
	box(Vector3(0,h*.5,0),size,tint,PAPERBOARD)
	var tape=[Color("b48143"),Color("e4c989"),Color("ead8b8"),Color("cfa069"),Color("1f629d")][key%5]
	box(Vector3(0,h+.001,0),Vector3(.039,.002,d),tape)
	box(Vector3(0,h-.024,d*.5+.001),Vector3(.039,.048,.002),tape)
	var peel=Basis(Vector3.BACK,.103*sin(key*3.4))
	print_face(Vector3(w*.06,h*.41,d*.5+.003),.129,.043,waybill(key),peel)
	if key%7==3 and w>.25:
		print_face(Vector3(-w*.28,h*.762,d*.5+.003),.082,.027,Rect2(288,912,352,112))
	pose=previous

# The five obstructions surveyed on the level pavement were standalone
# letterboxes. Reuse their exact footprints and body paths for freight carts.
static func trolleys(lot: Node3D):
	for i in 5:
		var unit=lot.get_node("mailBox-"+str(i)) as MeshInstance3D
		var bounds=unit.transform*unit.get_aabb()
		var frame=new()
		frame.trolley(bounds.size,i)
		unit.transform=Transform3D(Basis.IDENTITY,bounds.get_center()-Vector3.UP*bounds.size.y*.5)
		for s in unit.get_surface_override_material_count(): unit.set_surface_override_material(s,null)
		unit.material_override=null
		unit.mesh=frame.bake()
		# The original importer can bake the mesh transform into its shape.
		# Use the visible load and handle, not a box of air above the totes.
		var body=unit.find_children("*","StaticBody3D",true,false)[0]
		body.transform=Transform3D.IDENTITY
		var hit=body.find_children("*","CollisionShape3D",true,false)[0]
		hit.transform=Transform3D.IDENTITY
		hit.shape=unit.mesh.create_trimesh_shape()
		hit.shape.backface_collision=true
		Street.detail(unit,52.)

func trolley(size: Vector3,index: int):
	var w=size.x
	var h=size.y
	var d=size.z
	var recycle=index==2
	var paint=COBALT if index%2==0 else OCEAN
	# A rolled handle, platform, toe stop and four rubber castors.
	box(Vector3(0,.147,0),Vector3(w,.058,d),paint)
	box(Vector3(0,.199,d*.5-.012),Vector3(w,.056,.024),paint)
	for side in [-1.,1.]:
		var x=(w*.5-.034)*side
		for z in [-d*.37,d*.37]:
			var hub=Vector3(x,.052,z)
			rod(hub-Vector3.RIGHT*.023,hub+Vector3.RIGHT*.023,.052,RUBBER,PAINT,12)
			rod(hub-Vector3.RIGHT*.026,hub+Vector3.RIGHT*.026,.023,ALLOY,PAINT,8)
			box(Vector3(x,.108,z),Vector3(.023,.066,.052),ALLOY)
		rod(Vector3(x,.175,-d*.5+.022),Vector3(x,h-.022,-d*.5+.022),.018,ALLOY,PAINT,8)
	rod(Vector3(-w*.5+.017,h-.022,-d*.5+.022),Vector3(w*.5-.017,h-.022,-d*.5+.022),.022,paint,PAINT,8)
	if recycle:
		# Wire cage with folded returns sticking out above the rim.
		for j in 9:
			var at=Vector3(-.292+.073*j,.176,0.)
			var board_h=.83+.053*((j*3)%7)
			box(at+Vector3.UP*board_h*.5,Vector3(.061,board_h,.32+.038*(j%6)),KRAFT if j%2 else Color("a77349"),PAPERBOARD)
			box(at+Vector3(0,board_h*.56,0),Vector3(.063,.034,.326+.038*(j%6)),SAFFRON)
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				box(Vector3(.384*x,.65,.317*z),Vector3(.037,.993,.034),paint)
			for k in 7:
				box(Vector3(.382*x,.65,(k-3)*.089),Vector3(.009,.937,.009),ALLOY)
		for y in [.366,.691,.894,1.138]:
			for s in [-1.,1.]:
				box(Vector3(.389*s,y,0),Vector3(.019,.02,.65),ALLOY)
				box(Vector3(0,y,.321*s),Vector3(.774,.02,.021),ALLOY)
		for i in 9: box(Vector3((i-4)*.08,.65,.319),Vector3(.008,.958,.008),ALLOY)
		box(Vector3(0,.804,.32),Vector3(.539,.188,.022),paint)
		print_face(Vector3(0,.804,.335),.529,.17,Rect2(288,688,352,112))
	else:
		var levels=2 if index in [0,4] else 3
		for j in levels:
			var y=.176+j*.252
			if j==levels-1 and index%2==0:
				carton(Vector3(0,y,.003),Vector3(.278,.197+.017*index,d-.125),index)
			else:
				box(Vector3(0,y+.126,0),Vector3(w-.038,.25,d-.11),paint)
				for edge in [.024,.211,.24]:
					box(Vector3(0,y+edge,0),Vector3(w-.009,.016,d-.088),COBALT)
				for s in [-1.,1.]:
					for k in 6: box(Vector3(s*(w*.5-.016),y+.114,(k-2.5)*.079),Vector3(.015,.162,.012),COBALT)
				box(Vector3(0,y+.17,d*.5-.053),Vector3(.106,.031,.005),RUBBER)
				print_face(Vector3(0,y+.093,d*.5-.049),.203,.065,Rect2(288,800,352,112))
