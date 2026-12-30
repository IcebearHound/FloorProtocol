extends "res://scripts/campaign/route_objects.gd"
## Measured in metres. +Z is the street face, +X is to the customer's
## right. Static pieces are indexed together, one surface per finish.
const Prints=preload("res://scripts/campaign/arc_prints.gd")
const STONE=5
const OPAL=6
const EVERGREEN=Color("153c3a")
const LACQUER=Color("22504b")
const ASH=Color("e9e3d9")
const MINK=Color("baa185")
const CHAMPAGNE=Color("dcbd8b")
const FOG=Color("edf1e8")
const WALNUT=Color("ad7451")
const GRAPHITE=Color("1c292d")
const TRAVERTINE=preload("res://assets/dealership/travertine.webp")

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
	else:
		mat.emission_enabled=true
		mat.emission=Color("ffe7c5")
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
	# Fibreglass planter with a fluted bronze foot and a loose olive crown.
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
				var color=Color("375344").lerp(Color("a3b876"),.46+.45*cos(i+7*j+3*k))
				use(CLOTH)
				var n=(Vector3.UP-axis*.8).normalized()
				var first=count
				point(root,n,color.darkened(.22))
				point(root+axis*.5+spin.z*.046,n,color)
				point(root+axis,n,color.lightened(.11))
				point(root+axis*.5-spin.z*.046,n,color)
				tri(first,first+1,first+2); tri(first,first+2,first+3)
	pose=prev
