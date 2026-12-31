extends "res://scripts/campaign/route_objects.gd"
## Measured in metres. +Z is the street face, +X is to the customer's
## right. Static pieces are indexed together, one surface per finish.
const Prints=preload("res://scripts/campaign/arc_prints.gd")
const STONE=5
const OPAL=6
const PORCELAIN=7
const INDIGO=Color("142550")
const LACQUER=Color("334c8d")
const ASH=Color("f0eee9")
const MINK=Color("baa993")
const CHAMPAGNE=Color("e4c5a1")
const FOG=Color("f6f7ff")
const WALNUT=Color("c59670")
const GRAPHITE=Color("222739")
const ALLOY=Color("d5dbe8")
const TRAVERTINE=preload("res://assets/dealership/travertine.webp")
const SIDE_DOOR=Vector3(10.79,0,-1.175)

func surface(finish: int) -> StandardMaterial3D:
	if finish<STONE: return super.surface(finish)
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	if finish==STONE:
		mat.albedo_texture=TRAVERTINE
		mat.uv1_triplanar=true
		mat.uv1_scale=Vector3(.34,.34,.34)
		mat.roughness=.31
		mat.metallic_specular=.42
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	elif finish==PORCELAIN:
		# Pearl ceramic rainscreen. Keep a cool, readable white even in
		# the deep shade between the two residential blocks.
		mat.metallic=.17; mat.roughness=.24
		mat.emission_enabled=true
		mat.emission=Color("dfe6ff"); mat.emission_energy_multiplier=.26
	else:
		mat.emission_enabled=true
		mat.emission=Color("fff1dc")
	return mat

func finish_group(parent: Node3D,key: String,power: Light3D,reach: float=50.) -> MeshInstance3D:
	var visual=mount(parent,key,1,reach)
	if OPAL in sections: illuminated(visual.get_active_material(sections.keys().find(OPAL)),power,1.42)
	return visual

static func illuminated(mat: StandardMaterial3D,power: Light3D,strength: float):
	# A battery-backed path from the street to the reception desk survives
	# the district blackout, with reduced output from the track lights.
	var adjust=func(): mat.emission_energy_multiplier=strength if power.visible else strength*.52
	power.visibility_changed.connect(adjust)
	adjust.call()

static func fixed(parent: Node3D,key: String,target: String="") -> StaticBody3D:
	var body=StaticBody3D.new()
	body.name=key
	body.collision_layer=1; body.collision_mask=0
	if not target.is_empty(): body.set_meta("campaign_target",target)
	parent.add_child(body)
	return body

static func block(body: CollisionObject3D,at: Vector3,span: Vector3,yaw: float=0.):
	var hit=CollisionShape3D.new()
	var shape=BoxShape3D.new(); shape.size=span
	hit.shape=shape; hit.position=at; hit.rotation.y=yaw
	body.add_child(hit)

static func target(parent: Node3D,key: String,title: String,at: Vector3,span: Vector3) -> Area3D:
	var area=Area3D.new()
	area.name=key; area.collision_layer=4; area.collision_mask=0
	area.monitoring=false; area.monitorable=true
	area.set_meta("campaign_target",key)
	area.set_meta("title",title)
	area.position=at
	parent.add_child(area)
	block(area,Vector3.ZERO,span)
	return area

static func plaque(parent: Node3D,key: String,at: Vector3,width: float,reach:=32.,yaw:=0.) -> MeshInstance3D:
	var face=Prints.art(key)[1]
	return sheet(parent,key,at,Vector2(width,width/face.size.aspect()),Prints.lit(key),yaw,reach)

static func sheet(parent: Node3D,key: String,at: Vector3,span: Vector2,mat: Material,yaw:=0.,reach:=54.) -> MeshInstance3D:
	var plane=QuadMesh.new()
	plane.size=span
	var node=MeshInstance3D.new()
	node.name=key; node.position=at; node.rotation.y=yaw
	node.mesh=plane; node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=reach
	parent.add_child(node)
	return node

static func interior_glass(opacity: float) -> StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.72,.83,1.,opacity)
	mat.roughness=.13
	mat.metallic_specular=.66
	return mat

# One run of low-iron glass on each flank, continued round the back to
# the edge of the print wall. The clear stair enclosure is on the east.
func returns(room: Node3D,walls: StaticBody3D,glass: ShaderMaterial,core: float,side_entry:=false):
	var wall=Vector3(0,2.25,-7.1)
	box(wall,Vector3(core*2.,4.5,.18),ASH)
	block(walls,wall,Vector3(21.6,4.5,.18))
	for s in [-1,1]:
		var end="East" if s<0 else "West"
		var side=Vector3(s*10.79,2.25,.01)
		var entry=side_entry and s>0
		if entry:
			# One bay between mullions opens to the collection walk. The
			# glass, kick rail, safety stripe and collision break together.
			for pane in [["SideWest",-7.1,-2.36],["CornerWest",.01,7.12]]:
				var at=Vector3(side.x,2.25,(pane[1]+pane[2])*.5)
				var span=pane[2]-pane[1]
				sheet(room,pane[0],at,Vector2(span,4.47),glass,PI/2,113.)
				block(walls,at,Vector3(.148,4.5,span))
				box(Vector3(at.x,.089,at.z),Vector3(.167,.136,span),GRAPHITE,METAL)
			var head=SIDE_DOOR+Vector3.UP*3.95
			sheet(room,"SideTransom",head,Vector2(2.37,1.06),glass,PI/2)
			block(walls,head,Vector3(.148,1.1,2.37))
		else:
			sheet(room,"Side"+end,side,Vector2(14.22,4.47),glass,s*PI/2,113.)
			block(walls,side,Vector3(.148,4.5,14.21))
		var back=Vector3(s*(core+10.79)*.5,2.25,-7.1)
		sheet(room,"Rear"+end,back,Vector2(10.79-core,4.47),glass,PI,112.)
		for i in 7:
			var z=-7.1+2.37*i
			box(Vector3(s*10.79,2.25,z),Vector3(.144,4.5,.066),GRAPHITE,METAL)
			box(Vector3(s*10.871,2.25,z),Vector3(.031,4.5,.046),ALLOY,METAL)
		for y in [.089,4.418]:
			if not entry or y>4.:
				box(Vector3(s*10.79,y,0),Vector3(.167,.136,14.34),GRAPHITE,METAL)
			box(Vector3(back.x,y,-7.1),Vector3(10.81-core,.136,.161),GRAPHITE,METAL)
		box(Vector3(s*core,2.25,-7.1),Vector3(.113,4.5,.21),ALLOY,METAL)
		if core<8.:
			box(back,Vector3(.084,4.5,.139),GRAPHITE,METAL)
		# Vertical corner lights and a recessed cove return around the glass.
		box(Vector3(s*10.711,2.261,7.169),Vector3(.048,4.424,.049),FOG,OPAL)
		box(Vector3(s*10.682,4.317,0),Vector3(.08,.037,14.14),FOG,OPAL)
		for i in 6:
			if entry and i==2: continue
			box(Vector3(s*10.79,1.,-5.915+2.37*i),Vector3(.008,.021,2.255),ASH)

# A setback of dark glass between paired white nosings breaks the depth
# of the structural slab into two thin lines, carried around both corners.
func ribbon(hall: Node3D,lobby: bool):
	var z=7.68 if lobby else 7.33
	var depth=1.57 if lobby else 1.06
	var face=z+depth*.5
	soft(Vector3(0,5.055,z-.094),Vector3(22.04,1.13,depth),.43,INDIGO,GLAZE)
	for h in [4.681,5.422]:
		soft(Vector3(0,h,z),Vector3(22.503,.397,depth),.507,FOG,PORCELAIN,Basis.IDENTITY,.056)
		for s in [-1,1]:
			box(Vector3(s*10.993,h,0),Vector3(.473,.389,14.77),FOG,PORCELAIN)
		soft(Vector3(0,h,-7.076),Vector3(22.452,.397,1.189),.46,FOG,PORCELAIN,Basis.IDENTITY,.052)
	for s in [-1,1]:
		box(Vector3(s*10.924,5.05,0),Vector3(.358,.4,14.62),INDIGO,METAL)
		box(Vector3(s*11.112,5.042,0),Vector3(.026,.031,14.28),FOG,OPAL)
	box(Vector3(0,5.045,-7.348),Vector3(21.77,.398,.373),INDIGO,METAL)
	box(Vector3(0,5.045,face-.077),Vector3(21.39,.041,.044),FOG,OPAL)
	# Backlit inset, separated from the floating wing by a narrow reveal.
	var width=7.41 if lobby else 5.52
	var height=1.083 if lobby else .846
	soft(Vector3(0,5.049,face+.017),Vector3(width+.115,.156,height+.054),.104,ALLOY,METAL,FACE)
	soft(Vector3(0,5.049,face+.093),Vector3(width,.077,height),.083,INDIGO,PAINT,FACE)
	plaque(hall,"Entrance" if lobby else "Wordmark",Vector3(0,5.05,face+.139),width-.067,126.)
	var west=Vector3(11.268,5.049,SIDE_DOOR.z)
	var trim=Basis(Vector3.UP,PI*.5)*FACE
	soft(west,Vector3(width+.115,.156,height+.054),.104,ALLOY,METAL,trim)
	soft(west+Vector3.RIGHT*.076,Vector3(width,.077,height),.083,INDIGO,PAINT,trim)
	plaque(hall,"Entrance" if lobby else "Wordmark",west+Vector3.RIGHT*.122,width-.067,126.,PI*.5)

# The roof lantern sits over the glazed strip in the circulation aisle.
# All opaque pieces stop at its curb; it is not glass pasted over a ceiling.
func lantern(room: Node3D,walls: StaticBody3D,glass: ShaderMaterial):
	for s in [-1,1]:
		soft(Vector3(0,4.726,4.531*s),Vector3(22.62,.486,6.511),.532,FOG,PORCELAIN,Basis.IDENTITY,.063)
		box(Vector3(s*9.72,4.726,0),Vector3(3.16,.477,3.7),FOG,PORCELAIN)
		box(Vector3(0,4.695,1.321*s),Vector3(16.34,.208,.119),GRAPHITE,METAL)
		box(Vector3(0,4.477,1.302*s),Vector3(16.34,.036,.06),FOG,OPAL)
		box(Vector3(s*11.312,4.616,0),Vector3(.027,.041,14.367),ALLOY,METAL)
	for i in range(-5,6):
		box(Vector3(1.628*i,4.652,0),Vector3(.08,.157,2.607),ALLOY,METAL)
	var light=sheet(room,"RoofLantern",Vector3(0,4.741,0),Vector2(16.28,2.65),glass,0.,97.)
	light.rotation.x=-PI*.5
	block(walls,Vector3(0,4.726,0),Vector3(21.81,.486,14.47))

func suspended(parent: Node3D,key: String,at: Vector3,width: float,reach: float,yaw: float):
	var frame=Basis(Vector3.UP,yaw)
	var height=width/Prints.art(key)[1].size.aspect()
	var centre=at-frame.z*.043
	soft(centre,Vector3(width+.044,.078,height+.044),.037,INDIGO,PAINT,frame*FACE)
	for s in [-1,1]:
		var tip=centre+frame.x*width*.397*s+Vector3.UP*(height*.5)
		rod(tip,Vector3(tip.x,4.493,tip.z),.011,GRAPHITE)
	plaque(parent,key,at,width,reach,yaw)
	if yaw!=0.: plaque(parent,key,centre-frame.z*.043,width,reach,yaw+PI)

func print_box(parent: Node3D,key: String,art: Texture2D,at: Vector3,width: float,yaw: float,power: Light3D):
	var span=Vector2(width,width/art.get_size().aspect())
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=art
	mat.roughness=.48
	mat.emission_enabled=true; mat.emission_texture=art; mat.emission=Color.WHITE
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	illuminated(mat,power,.64)
	var facing=Basis(Vector3.UP,yaw)
	box(at-facing.z*.068,Vector3(span.x+.15,span.y+.15,.12),GRAPHITE,PAINT,facing)
	box(at-facing.z*.022,Vector3(span.x+.03,span.y+.03,.038),CHAMPAGNE,METAL,facing)
	sheet(parent,key,at,span,mat,yaw)
	if yaw==0.: return
	# A thin, double-sided light box inside the glazing, hung clear
	# of the window. Its back is also readable from the pavement.
	sheet(parent,key+"Outside",at-facing.z*.132,span,mat,yaw+PI)
	for s in [-1,1]:
		var tip=at-facing.z*.068+facing.x*(s*width*.424)+Vector3.UP*(span.y*.5)
		rod(tip,Vector3(tip.x,4.493,tip.z),.013,GRAPHITE)

static func downlight(parent: Node3D,key: String,at: Vector3,energy: float,radius: float,angle: float,tint: Color) -> SpotLight3D:
	var spot=SpotLight3D.new()
	spot.name=key; spot.position=at; spot.rotation.x=-PI*.5
	spot.spot_angle=angle; spot.spot_range=radius
	spot.spot_attenuation=.68; spot.spot_angle_attenuation=.62
	spot.light_color=tint; spot.light_energy=energy
	spot.light_cull_mask=5
	spot.shadow_enabled=false
	spot.distance_fade_enabled=true
	spot.distance_fade_begin=22.; spot.distance_fade_length=12.
	parent.add_child(spot)
	return spot

static func bounce(parent: Node3D,at: Vector3,watts: float,radius: float):
	# The unshadowed diffuse return from a light cove. Keep it local:
	# no global ambient boost, reflections on the cars still come from
	# the narrow track lamps rather than bare bulbs in the glass.
	var lamp=OmniLight3D.new()
	lamp.name="CoveBounce"
	lamp.position=at
	lamp.light_color=Color("fff1dd")
	lamp.light_energy=watts
	lamp.light_specular=0.
	lamp.omni_range=radius
	lamp.omni_attenuation=.84
	lamp.light_cull_mask=5
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=17.
	lamp.distance_fade_length=9.
	parent.add_child(lamp)

# An etched arch in the glass and on the back of the desk monitor.
func signature(at: Vector3,scale: float,finish:=OPAL):
	var arc=PackedVector3Array()
	for i in 29:
		var t=i/28.
		arc.append(at+Vector3(t-.5,sin(t*PI)*.274-.12,0)*scale)
	sweep(arc,.022*scale,FOG,finish)
	rod(at+Vector3(-.32,-.12,0)*scale,at+Vector3(.32,-.12,0)*scale,.014*scale,CHAMPAGNE,METAL)
	rod(at+Vector3(.242,.224,-.012)*scale,at+Vector3(.242,.224,.017)*scale,.064*scale,CHAMPAGNE,METAL,24)

func halo(at: Vector3,span: Vector2,height: float):
	var rim=PackedVector3Array()
	for i in 65:
		var d=Vector2.from_angle(TAU*i/64.)*span
		rim.append(at+Vector3(d.x,0,d.y))
	for i in [0,16,32,48]:
		rod(rim[i],rim[i]+Vector3.UP*height,.009,GRAPHITE,PAINT,6)
	sweep(rim,.065,CHAMPAGNE,METAL,12)
	for i in rim.size(): rim[i].y-=.046
	sweep(rim,.044,FOG,OPAL,10)

func tree(at: Vector3,s: float):
	# A small copper-leaf maple in a fluted pot.
	var prev=pose
	pose*=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),at)
	turn(Vector3.ZERO,[Vector2(.25,0),Vector2(.27,.062),Vector2(.28,.07)],CHAMPAGNE,METAL,24)
	turn(Vector3.ZERO,[Vector2(.28,.065),Vector2(.346,.532),Vector2(.336,.55),Vector2(.298,.55),Vector2(.289,.50)],ASH,STONE,32)
	turn(Vector3.ZERO,[Vector2(.29,.509),Vector2(0,.509)],Color("493a29"))
	for i in 4:
		var heading=Basis(Vector3.UP,2.4*i)
		var start=Vector3(.033*i,.497,-.018*i)
		var tip=heading*Vector3(.12+i*.058,2.08-i*.16,.075)
		var knee=start.lerp(tip,.44)+heading.z*.092
		rod(start,knee,.029,WALNUT,PAINT,8)
		rod(knee,tip,.016,WALNUT,PAINT,7)
		for j in 5:
			var fork=knee.lerp(tip,.19*j)
			var dir=Basis(Vector3.UP,2.39*(i*3+j))
			var end=fork+dir*Vector3(.28,.18,.04)
			rod(fork,end,.008,WALNUT,PAINT,5)
			for k in 9:
				var spin=dir*Basis(Vector3.UP,k*2.4)
				var root=fork.lerp(end,.42+.067*k)
				var axis=spin.x*.205+Vector3.UP*(.065+.064*sin(12.*i+4.*j+k))
				var color=Color("80312e").lerp(Color("f6a647"),.46+.45*cos(i+7*j+3*k))
				use(CLOTH)
				var n=(Vector3.UP-axis*.8).normalized()
				var first=count
				point(root,n,color.darkened(.22))
				point(root+axis*.5+spin.z*.046,n,color)
				point(root+axis,n,color.lightened(.11))
				point(root+axis*.5-spin.z*.046,n,color)
				tri(first,first+1,first+2); tri(first,first+2,first+3)
	pose=prev
