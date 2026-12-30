extends "res://scripts/campaign/casting_surface.gd"
## Neighbourhood street furniture. The map's surveyed lampposts and
## landmark entrances determine the arrows, including on the reverse.
const CLINIC=["医院",Vector2(-85,-42)]
const WASH=["洗衣房",Vector2(-46,-74)]
const PIZZA=["小满披萨",Vector2(60,-63)]
const MART=["便利店",Vector2(6,-75)]
const OIL=["加油站",Vector2(-110,17)]
const POST=["驿站",Vector2(-37,72)]
const HALL=["槐荫里",Vector2(-16,-23)]
const GUIDE=[
	[Vector2(-69,-58),CLINIC,WASH],
	[Vector2(-17,-58),WASH,MART],
	[Vector2(8,-58),CLINIC,PIZZA],
	[Vector2(34,-58),MART,PIZZA],
	[Vector2(-65,-8),CLINIC,OIL],
	[Vector2(-65,42),OIL,POST],
	[Vector2(-16,62),POST],
	[Vector2(-43.6,51.34),POST],
	[Vector2(36,17),PIZZA,POST],
	[Vector2(45,-33),PIZZA,HALL]
]
const LAMP=preload("res://scripts/campaign/huaiyin_streetlights.gd")
const Street=preload("res://scripts/campaign/street_visibility.gd")
const LETTER=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const CHARCOAL=Color("4a555b")
const BONE=Color("f3ecd6")
const SOIL=11
const PORCELAIN=12
const REFLECTOR=13
const ENAMEL=14
# Survey of the v6 planter centres in local metres, on the same grade as
# the parked cars. Static set dressing is built before a physics step.
const PLANTERS={
	Vector2i(-74,-49):.15, Vector2i(45,-46):.15, Vector2i(-80,2):.15,
	Vector2i(-65,46):.15, Vector2i(45,23):.15, Vector2i(133,32):.15,
	Vector2i(84,32):.15, Vector2i(-66,-102):.15,
	Vector2i(-31,12):.155, Vector2i(-36,46):.155, Vector2i(-51,-46):.155,
	Vector2i(-39,-46):.155, Vector2i(5,-41):.155, Vector2i(5,-46):.155,
	Vector2i(88,70):-.15, Vector2i(97,74):-.15
}

static func install(map: Node3D):
	var decoration=map.get_node("Decoration")
	if decoration.has_node("Roadside"): return
	var holder=Node3D.new(); holder.name="Roadside"; decoration.add_child(holder)
	var foot=new().foundation()
	var total=0
	var feet={}
	for pole in map.get_node("StreetLights").get_children():
		if not pole is MeshInstance3D or not pole.has_meta("road_inward"): continue
		Street.landmark(pole)
		var front: Vector3=pole.get_meta("road_inward")
		if not feet.has(pole.mesh): feet[pole.mesh]=pole.to_local(LAMP.pole_base(pole))
		var base=map.to_local(pole.to_global(feet[pole.mesh]))
		base.y=0.
		# The original wire screen passed through several lamp bases. Keep
		# the entire casting, its collider and its light clear of the coping.
		var ring: Rect2=map.get_meta("compound_bounds")
		var axis=0 if absf(front.x)>.5 else 1
		var plan=Vector2(base.x,base.z)
		var edge=ring.end[axis] if front.x+front.z>0. else ring.position[axis]
		var gap=(plan[axis]-edge)*signf(front.x+front.z)
		if absf(gap)<.44 and plan[1-axis]>=ring.position[1-axis] and plan[1-axis]<=ring.end[1-axis]:
			var shift=front*(.48-gap)
			var nearest=null; var range2=16.
			for light in map.get_node("StreetLights").get_children():
				if not light is OmniLight3D: continue
				var bulb=map.to_local(light.global_position)
				var d=Vector2(bulb.x,bulb.z).distance_squared_to(plan)
				if d<range2: nearest=light; range2=d
			if nearest: nearest.global_position+=map.global_basis*shift
			pole.global_position+=map.global_basis*shift
			base+=shift
		var post=MeshInstance3D.new(); post.name="Post%d"%total; post.mesh=foot
		post.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(post)
		post.transform=Transform3D(Basis(Vector3.UP.cross(front),Vector3.UP,front),base)
		total+=1
		for loc in GUIDE:
			if loc[0].distance_to(Vector2(base.x,base.z))<1.4:
				nameplate(post,loc)
				break
		# A range fade moves the bands out of the opaque street-air depth
		# pass. Keep them with the pole, with or without a direction sign.
		Street.assembly(post)
	holder.set_meta("ferrules",total)
	roots(decoration,holder)

func surface(finish: int) -> StandardMaterial3D:
	if finish==PORCELAIN or finish==ENAMEL:
		var coating=super.surface(GLAZE)
		coating.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
		coating.uv1_triplanar=true; coating.uv1_scale=Vector3.ONE*1.8
		coating.albedo_color=Color(1.83,1.88,1.93)
		coating.emission_enabled=true
		coating.emission=Color("d13d36") if finish==PORCELAIN else Color("047e8a")
		coating.emission_energy_multiplier=.42
		return coating
	if finish==REFLECTOR:
		var film=super.surface(PAINT)
		film.emission_enabled=true; film.emission=BONE; film.emission_energy_multiplier=.68
		return film
	if finish!=SOIL: return super.surface(finish)
	var earth=StandardMaterial3D.new()
	earth.vertex_color_use_as_albedo=true; earth.vertex_color_is_srgb=true
	earth.albedo_texture=preload("res://assets/fieldwork/ash.png")
	earth.uv1_triplanar=true; earth.uv1_scale=Vector3.ONE*1.63
	earth.roughness=.91
	return earth

func foundation() -> ArrayMesh:
	# Tapered cast collar around the poured foot. Do not duplicate or
	# modify the switched lantern or an alley repair light.
	turn(Vector3.ZERO,[Vector2(.232,-.211),Vector2(.232,.166),Vector2(.224,.177),Vector2(.224,.234),Vector2(.212,.244),Vector2(.201,.263),Vector2(.177,.278)],CHARCOAL,IRON)
	for y in [.368,.598]:
		# Adjacent strips, not paint floating 1 mm over a second cylinder.
		turn(Vector3.ZERO,[Vector2(.177,y-.018),Vector2(.196,y),Vector2(.196,y+.022)],CHARCOAL,ZINC,18)
		turn(Vector3.ZERO,[Vector2(.196,y+.022),Vector2(.196,y+.112)],Color("ffedb6"),ORANGE,18)
		turn(Vector3.ZERO,[Vector2(.196,y+.112),Vector2(.196,y+.141)],CHARCOAL,ZINC,18)
		turn(Vector3.ZERO,[Vector2(.196,y+.141),Vector2(.196,y+.162)],Color.WHITE,ZINC,18)
		turn(Vector3.ZERO,[Vector2(.196,y+.162),Vector2(.196,y+.191),Vector2(.17,y+.201)],CHARCOAL,ZINC,18)
	# Both tiers reference the same skirt and stripes. Only the inspection
	# cover and fasteners switch indices as each lens loses the small details.
	var shell={}
	for finish in sections: shell[finish]=sections[finish].commit_to_arrays()[Mesh.ARRAY_INDEX]
	hardware(false)
	var near_indices={}
	for finish in sections: near_indices[finish]=sections[finish].commit_to_arrays()[Mesh.ARRAY_INDEX]
	hardware(true)
	var mesh=ArrayMesh.new()
	for finish in sections:
		var data=sections[finish].commit_to_arrays()
		var fine: PackedInt32Array=near_indices[finish]
		var lods={}
		if data[Mesh.ARRAY_INDEX].size()>fine.size():
			var coarse: PackedInt32Array=shell.get(finish,PackedInt32Array())
			coarse.append_array(data[Mesh.ARRAY_INDEX].slice(fine.size()))
			lods[.015]=coarse
		data[Mesh.ARRAY_INDEX]=fine
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
		mesh.surface_set_material(mesh.get_surface_count()-1,surface(finish))
	return mesh

func plate(distant: bool,at: Vector3,size: Vector3,radius: float,finish: int,tint:=Color.WHITE):
	if distant: box(at,size,tint,finish)
	else: casting(at,size,radius,finish,tint)

func hardware(distant: bool):
	plate(distant,Vector3(0,1.047,.183),Vector3(.143,.251,.017),.032,ZINC)
	plate(distant,Vector3(0,1.047,.194),Vector3(.118,.212,.012),.019,IRON,CHARCOAL)
	for i in 3:
		plate(distant,Vector3(0,1.078+i*.014,.201),Vector3(.083,.009,.008),.003,RUBBER)
	if distant: return
	for y in [.972,1.13]: stud(Vector3(0,y,.20),.71)
	for i in 8:
		var a=TAU*i/8
		rod(Vector3(.218*sin(a),.205,.218*cos(a)),Vector3(.237*sin(a),.205,.237*cos(a)),.015,Color.WHITE,ZINC,7)

static func nameplate(post: Node3D,route: Array):
	var made=new()
	var center=Vector2(post.position.x,post.position.z)
	var axis=Vector2(post.basis.x.x,post.basis.x.z)
	var signs=[]
	for i in range(1,route.size()):
		var dest=route[i]
		var sign_x=signf((dest[1]-center).dot(axis))
		var offset=Vector3(sign_x*.58,2.92-.302*(i-1),0)
		made.shield(offset,sign_x,dest[0]==CLINIC[0])
		for side in [-1,1]:
			var name_plate=Label3D.new()
			post.add_child(name_plate)
			name_plate.text=dest[0]
			name_plate.font=LETTER; name_plate.font_size=86; name_plate.outline_size=0
			name_plate.pixel_size=.00168; name_plate.double_sided=false
			name_plate.position=offset+Vector3(-.049*sign_x,0,.035*side)
			name_plate.rotation.y=PI if side<0 else 0.
			name_plate.modulate=BONE
			signs.append({"name":dest[0],"normal":side,"facing":sign_x,"at":dest[1]})
	var mesh=made.attach(post,"Fingerboard")
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	post.set_meta("faces",signs)

func shield(center: Vector3,side: float,hospital: bool):
	turn(Vector3.ZERO,[Vector2(.061,center.y-.077),Vector2(.099,center.y-.062),Vector2(.099,center.y+.062),Vector2(.066,center.y+.078)],Color.WHITE,ZINC)
	casting(center,Vector3(1.012,.273,.048),.031,REFLECTOR,BONE)
	casting(center,Vector3(.979,.242,.054),.021,PORCELAIN if hospital else ENAMEL,Color("da5555") if hospital else Color("28a9a6"))
	for face in [-1,1]:
		var y=center.y
		var z=.03*face
		var tip=Vector3(center.x+.423*side,y,z)
		for rise in [-.057,.057]:
			rod(tip,tip+Vector3(-.066*side,rise,0),.016,BONE,REFLECTOR,6)
		rod(tip,tip-Vector3(.132*side,0,0),.015,BONE,REFLECTOR,6)
		for dy in [-.062,.062]:
			rod(Vector3(.142*side,y+dy,.026*face),Vector3(.142*side,y+dy,.035*face),.012,Color.WHITE,COPPER,9)

static func roots(decoration: Node3D,holder: Node3D):
	var variations=[]
	for i in 3:
		var craft=new()
		craft.bank(i)
		var lump=craft.bake()
		var crown=craft.tuft(i)
		lump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,crown.surface_get_arrays(0))
		lump.surface_set_material(lump.get_surface_count()-1,crown.surface_get_material(0))
		variations.append(lump)
	var count=0
	for row in decoration.get_children():
		if not str(row.name).begins_with("FEATURE-"): continue
		for tree in row.get_children():
			if not tree is MeshInstance3D or not tree.has_meta("lod_source_mesh"): continue
			var foot=MeshInstance3D.new()
			foot.name="TreeWell%d"%count
			foot.mesh=variations[count%3]
			holder.add_child(foot)
			foot.position=holder.to_local(tree.global_position)
			var center=Vector2i(roundi(foot.position.x),roundi(foot.position.z))
			foot.position.y=PLANTERS.get(center,-.16)
			foot.rotation.y=2.4*count
			Street.detail(foot,32.)
			foot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			count+=1
			break
	holder.set_meta("tree_wells",count)

func bank(variant: int):
	var rng=RandomNumberGenerator.new(); rng.seed=6887+variant
	# Flared roots tie the whitewashed trunks into sunken lawns as well
	# as the paving. Keep the original stems, canopy sockets and hit boxes.
	turn(Vector3.ZERO,[Vector2(.421,-.034),Vector2(.387,.035),Vector2(.313,.127),Vector2(.278,.192),Vector2(.215,.248),Vector2(0,.248)],Color("82694d"),SOIL,21)
	var peat=Color("877c64")
	var shoulder=Color("837659")
	var n=32
	var radii=[]
	for i in n: radii.append(rng.randf_range(.82,1.11))
	use(SOIL)
	var start=count
	var tone=[Color("dfd3a9"),Color("8c7d64"),Color("695845"),Color("59442f")]
	for level in 4:
		for i in n:
			var a=TAU*i/n
			var r=[.814,.637,.46,.185][level]*radii[i]
			r+=.022*sin(3.*a)
			var stem=Vector3(sin(a),0,cos(a))
			var h=[-.036,.014,.037,.082][level]+.011*sin(i*4.1)
			point(stem*r+Vector3.UP*h,(Vector3.UP+stem*.18).normalized(),tone[level])
		if level>0:
			for i in n:
				var k=start+(level-1)*n+i
				var j=start+(level-1)*n+(i+1)%n
				tri(k,k+n,j)
				tri(j,k+n,j+n)
	for i in 6:
		var a=i*TAU/6.+rng.randf_range(-.22,.22)
		var inward=Vector3(sin(a),0,cos(a))
		var r=rng.randf_range(.48,.626)
		var bend=inward*.352+Vector3.UP*.022
		rod(inward*.196+Vector3.UP*.103,bend,.085,shoulder,SOIL,9)
		rod(bend,inward*r+Vector3.DOWN*.036,.062,peat,SOIL,8)
	# Dried leaf litter caught beneath the trunk, away from the roadway.
	use(PAINT)
	for i in 34:
		var a=TAU*rng.randf()
		var along=Vector3(sin(a),0,cos(a))
		var r=rng.randf_range(.429,.72)
		var origin=along*r+Vector3.UP*maxf(.006,.038-(r-.451)*.12)
		var dir=along.rotated(Vector3.UP,rng.randf_range(-1.8,1.8))
		var span=rng.randf_range(.025,.057)
		var wing=Vector3.UP.cross(dir)*span*.51
		var tint=[Color("926032"),Color("a18f43"),Color("706d32"),Color("724829")][i%4]
		var k=count
		for leaf in [dir*span,wing,-dir*span,-wing,Vector3.UP*(span*.29)]:
			point(origin+leaf,Vector3.UP,tint)
		for j in 4: tri(k+j,k+4,k+(j+1)%4)

func tuft(variant: int) -> ArrayMesh:
	var rng=RandomNumberGenerator.new()
	rng.seed=8993+variant
	var blades=SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 43:
		var a=rng.randf()*TAU
		var out=Vector3(sin(a),0,cos(a))
		var at=out*rng.randf_range(.478,.866)
		var h=rng.randf_range(.043,.176)
		for j in 6:
			var d=out.rotated(Vector3.UP,rng.randf_range(-PI,PI))
			var side=Vector3.UP.cross(d)*rng.randf_range(.008,.018)
			var along=Vector3.UP*h*rng.randf_range(.61,1.14)+d*h*rng.randf_range(.2,.77)
			var hue=rng.randf()
			for k in 3:
				blades.set_normal((Vector3.UP-d*.33).normalized())
				blades.set_uv(Vector2(hue,1. if k==2 else 0.))
				blades.add_vertex(at+([side,-side,along][k]))
	var mat=ShaderMaterial.new(); mat.shader=preload("res://shaders/courtyard_tuft.gdshader")
	blades.set_material(mat)
	return blades.commit()
