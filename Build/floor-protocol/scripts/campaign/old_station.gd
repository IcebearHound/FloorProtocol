extends "res://scripts/campaign/casting_surface.gd"
## Past the kiosk, follow the north street in reverse: the soda, the hot
## slice, a sleeping cat. Opposite the last door the last swallow is gone.
const STAMPS=preload("res://assets/fieldwork/xiaoman_prints.png")
const BIRDS=preload("res://assets/fieldwork/returning_swallow.png")
const BOARD=preload("res://assets/fieldwork/folded_linen.png")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const Phone=preload("res://scripts/campaign/phone_map.gd")
const EMERALD=Color("175451")
const CLAY=Color("ba3821")
const CREPE=Color("f8edcc")
const EXHIBIT=[3,2,8,6,7,5,0,1]
const LANDMARKS={"A01":"公寓","B01":"医院","B02":"油站","B05":"便利店","B06":"小满","B07":"驿站","B04":"洗衣店"}
const UNIT=.00372
enum { ADS=11, REEDS, HANDSET, PLAN, BLOCK }

static func bounds(host: Node3D,mesh: MeshInstance3D) -> AABB:
	return (host.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()

static func install(map: Node3D):
	var host=Node3D.new()
	host.name="B10Concourse"; map.add_child(host)
	var station=map.get_node("Underground/B10")
	var dispenser=station.get_node("Vending_machine")
	preload("res://scripts/campaign/last_vendor.gd").fit(host,dispenser,bounds(host,dispenser))
	var wall=new()
	for i in EXHIBIT.size():
		var frame=station.get_node("Poster_%02d"%(i+1))
		wall.picture(host,bounds(host,frame),EXHIBIT[i])
	wall.mount(host,"Gallery",dispenser.layers,0.)
	preload("res://scripts/campaign/platform_girders.gd").install(host,station,dispenser.layers)
	var guide=station.get_node("metro_map")
	var b=bounds(host,guide)
	var paper=Node3D.new(); paper.name="StreetGuide"
	host.add_child(paper)
	paper.position=Vector3(b.get_center().x,b.get_center().y,b.position.z-.003)
	paper.rotation.y=PI
	var sheet=new()
	sheet.print_street(paper)
	sheet.mount(paper,"Map",guide.layers,0.)

func surface(finish: int) -> StandardMaterial3D:
	if finish<ADS: return super.surface(finish)
	if finish==BLOCK:
		var ink=super.surface(PAINT)
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color=Color("e1e1d9")
		return ink
	var material=StandardMaterial3D.new()
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.texture_repeat=false
	material.roughness=.51; material.metallic_specular=.22
	material.albedo_texture=STAMPS if finish==ADS else BOARD if finish==PLAN else BIRDS
	material.emission_enabled=true; material.emission_texture=material.albedo_texture
	# Backlight the print through its inks. Adding white light to every
	# texel would bleach the black outlines and hide the missing swallow.
	material.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	material.emission=Color("fff5e2")
	material.emission_energy_multiplier=.66 if finish==PLAN else .43
	return material

func sheet(at: Vector3,w: float,h: float,tile: int,finish: int):
	var columns=3 if finish==ADS else 2
	var width=Vector2(1./columns,.5)
	var corner=Vector2(tile%columns,floori(float(tile)/columns))*width
	if finish==PLAN: width=Vector2.ONE
	use(finish)
	var k=count
	for uv in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
		tool.set_uv(corner+(Vector2(.014,.014)+uv*.972)*width)
		point(at+Vector3((uv.x-.5)*w,(.5-uv.y)*h,0),Vector3.BACK,Color.WHITE)
	tri(k,k+1,k+2); tri(k,k+2,k+3)

func picture(host: Node3D,b: AABB,tile: int):
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3(b.get_center().x,b.get_center().y,b.position.z-.004))
	box(Vector3.ZERO,Vector3(b.size.x,b.size.y,.005),INK)
	for side in [-1,1]:
		box(Vector3(.465*side,0,.012),Vector3(.023,1.377,.031),Color.WHITE,ZINC)
		box(Vector3(0,.674*side,.012),Vector3(.945,.026,.031),Color.WHITE,ZINC)
		if tile>=6:
			box(Vector3(0,.554*side,.006),Vector3(.909,.216,.006),EMERALD)
			for dy in [.537,.562]:
				box(Vector3(0,dy*side,.014),Vector3(.704 if dy<.55 else .359,.007,.006),BRASS)
			for x in [-.431,.431]: stud(Vector3(x,.635*side,.011),.73)
	if tile<6:
		sheet(Vector3(0,0,.006),.906,1.322,tile,ADS)
	else:
		sheet(Vector3(0,0,.01),.906,.906,tile-6,REEDS)
		if tile==8:
			var last=new()
			last.sheet(Vector3(0,0,.015),.906,.906,3,HANDSET)
			var phone=last.mount(host,"Handset",1,0.)
			phone.transform=pose; phone.hide()

func caption(parent: Node3D,words: String,at: Vector3,height: float,color: Color):
	var text=Label3D.new()
	text.font=preload("res://scripts/registry_skin.gd").BODY
	text.text=words
	text.font_size=56; text.pixel_size=height/56.
	text.modulate=color; text.outline_size=0; text.double_sided=false; text.visibility_range_end=16.
	text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(text); text.position=at

func paper_xy(x: float,z: float,depth: float) -> Vector3:
	return Vector3((x-10.)*UNIT,-.046-(z+5.)*UNIT,depth)

func print_street(parent: Node3D):
	# Not a second fictional tube map. The plan in the enamel frame is a
	# survey print from the same road and building polygons as the phone.
	sheet(Vector3.ZERO,1.218,1.511,0,PLAN)
	box(Vector3(0,.661,.002),Vector3(1.22,.193,.003),EMERALD,BLOCK)
	box(Vector3(0,.558,.003),Vector3(1.22,.012,.003),Color("eba733"),BLOCK)
	caption(parent,"槐荫里站",Vector3(-.307,.662,.009),.103,CREPE)
	caption(parent,"周 边 导 览",Vector3(.372,.652,.009),.043,CREPE)
	for shape in Phone.atlas.surfaces:
		if shape.kind=="paint": continue
		var pigment={"road":Color("899998"),"park":Color("85a777"),"paving":Color("c6beaa")}[shape.kind]
		var points=PackedVector2Array()
		use(BLOCK)
		var k=count
		for v in shape.points:
			var xy=paper_xy(v[0],v[1],.002 if shape.kind=="road" else .003)
			point(xy,Vector3.BACK,pigment); points.append(Vector2(xy.x,xy.y))
		var order=Geometry2D.triangulate_polygon(points)
		for j in range(0,order.size(),3): tri(k+order[j],k+order[j+2],k+order[j+1])
	for site in Phone.atlas.buildings:
		var dim=Vector3(site.bounds_size[0]*UNIT,site.bounds_size[2]*UNIT,.0016)
		if dim.x<=0. or dim.y<=0. or site.id=="residents": continue
		var center=paper_xy(site.bounds_min[0]+site.bounds_size[0]*.5,site.bounds_min[2]+site.bounds_size[2]*.5,.006)
		var hue=Signs.ink(Signs.SITES[site.id]) if Signs.SITES.has(site.id) else Color("847566")
		box(center,dim,hue,BLOCK)
		if minf(dim.x,dim.y)>.012:
			box(center+Vector3.BACK*.0017,dim-Vector3(.006,.006,0.),hue.lerp(CREPE,.31 if LANDMARKS.has(site.id) else .68),BLOCK)
		if LANDMARKS.has(site.id):
			var w=.027*LANDMARKS[site.id].length()+.012
			box(center+Vector3.BACK*.004,Vector3(w,.037,.0015),INK,BLOCK)
			caption(parent,LANDMARKS[site.id],center+Vector3.BACK*.006,.025,CREPE)
	for access in Phone.atlas.accesses:
		if access.id!="M": continue
		var center=paper_xy(access.surface[0],access.surface[1],.012)
		turn(center,[Vector2(.033,0),Vector2(.033,.002),Vector2(0,.002)],CLAY,BLOCK,32,FACE)
		caption(parent,"M",center+Vector3.BACK*.004,.043,CREPE)
	box(Vector3(0,-.665,.004),Vector3(1.21,.159,.004),EMERALD,BLOCK)
	caption(parent,"M    北街口",Vector3(-.395,-.661,.01),.051,CREPE)
	caption(parent,"50 m",Vector3(.37,-.634,.01),.029,CREPE)
	box(Vector3(.37,-.672,.007),Vector3(50*UNIT,.009,.002),CREPE,BLOCK)
	for x in [-1.,0.,1.]: box(Vector3(.37+x*25*UNIT,-.67,.007),Vector3(.007,.021,.002),CREPE,BLOCK)
