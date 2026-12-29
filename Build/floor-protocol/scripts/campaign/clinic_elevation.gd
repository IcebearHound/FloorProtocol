extends "res://scripts/campaign/residential_mesh.gd"
## The double-sided ward modules have a crash rail on BOTH faces. Return
## the porcelain rain screen into their existing openings, not across the
## glass. B01 local metres throughout, after the turn to the north road.
const Street=preload("res://scripts/campaign/street_visibility.gd")
const PORCELAIN=preload("res://shaders/clinic_ceramic.gdshader")
const GLASS=preload("res://shaders/building_window.gdshader")
const STOREY=3.2
const FACE=.12
const SET=.043
const TILE=Color(1,1,1,0)
const ROOF=Color(.48,.53,.51,.5)
const FOG=Color("cbd5ca")
const SHADE=Color("738582")
const MINT=Color("769892")
const ENAMEL=Color("2c6468")
const BLUE=Color("285377")
const STEEL=Color("889798")
const FLINT=Color("445357")
const WALLS=[Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT]

static func install(house: Node3D,ground: Array,glass: ShaderMaterial):
	var upper=house.get_node_or_null("HospitalUpper")
	if not upper or upper.has_node("ClinicShell"): return
	var windows=ground.duplicate()
	# The upper modules use the same tile centred at its AABB. Transfer
	# the measured daylight opening from ground level without reading back
	# 48 identical packed arrays. Keep all authored walls and their TBN.
	var local=house.global_transform.affine_inverse()
	for story in ["Floor2","Floor3"]:
		for tile in upper.get_node(story).get_children():
			if tile.get_meta("hospital_source_part","")!="Tile_Wall_Window": continue
			var bounds=local*tile.global_transform*tile.get_aabb()
			var at=bounds.get_center()
			at.y=bounds.position.y+ground[0][0].origin.y
			var out=Vector3.BACK*signf(at.z) if bounds.size.x>bounds.size.z else Vector3.RIGHT*signf(at.x)
			var frame=Transform3D(Basis(Vector3.UP.cross(out),Vector3.UP,out),at)
			windows.append([frame,ground[0][1],ground[0][2]])
			var sheet=tile.get_active_material(1) as ShaderMaterial
			if glass and sheet and sheet.shader==GLASS: tile.set_surface_override_material(1,glass)
	var shell=new()
	var far=new()
	shell.use(PAINT); far.use(PAINT)
	shell.envelope(windows,far)
	shell.canopy()
	shell.extracts()
	var skin=ShaderMaterial.new()
	skin.shader=PORCELAIN
	skin.set_shader_parameter("lime",preload("res://assets/fieldwork/rain_limewash.png"))
	skin.set_shader_parameter("zinc",preload("res://assets/fieldwork/old_zinc.png"))
	var finishes=house.get_meta("rain_finishes",[])
	finishes.append(skin)
	house.set_meta("rain_finishes",finishes)
	var front=Street.mount(shell,upper,"ClinicShell")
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

func envelope(windows: Array,far):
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
			# Keep the original slab edge and the 12 m porcelain sign clear.
			rim(i,y+2.529,.183,.073,.065,ENAMEL)
			rim(i,y+3.18,.178,.037,.05,FOG)
		rim(i,10.187,.006,.062,.302,STEEL)
	pose=Transform3D.IDENTITY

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

func surrounds(upper: Node3D,windows: Array) -> MultiMeshInstance3D:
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
	batch.instance_count=windows.size()
	for i in windows.size(): batch.set_instance_transform(i,windows[i][0])
	var node=MultiMeshInstance3D.new()
	node.name="WardSills"; node.multimesh=batch
	upper.add_child(node)
	Street.detail(node,64.)
	return node
