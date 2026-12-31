extends RefCounted
const Craft=preload("res://scripts/campaign/residential_mesh.gd")
const BLACK=Color("242526")
const ENAMEL=Color("e8dfc6")
const MOSS=Color("43645c")

static func lamp(row: Dictionary,layer: int,size: Vector3,tint: Color):
	# The bulb, light and existing room circuit are owned by HomeLighting.
	# Build around their common centre, not around the imported mesh pivot.
	var b=Craft.new()
	var at=Vector3.DOWN*(size.y*.72-.015)
	b.turn(at,[Vector2(.094,0),Vector2(.106,.009),Vector2(.106,.023),Vector2(.088,.029)],BLACK,b.PAINT,32)
	b.turn(at,[Vector2(.107,.015),Vector2(.107,.022)],b.BRASS,b.METAL,32)
	b.turn(at,[Vector2(.088,.028),Vector2(.062,.052),Vector2(.059,.078),Vector2(.092,.158),Vector2(.099,.197),Vector2(.095,.219),Vector2(.078,.242),Vector2(.039,.268),Vector2(.036,.294)],tint,b.GLAZE,32)
	for y in [.164,.185,.206]:
		var radius=.094 if y<.176 else .10
		b.turn(at,[Vector2(radius,y),Vector2(radius,y+.006)],ENAMEL,b.GLAZE,32)
	b.rod(at+Vector3.UP*.293,at+Vector3.UP*.393,.028,b.BRASS,b.METAL,24)
	var r=size.x*.49
	for pair in [Vector2(r,-.099),Vector2(r*.636,.161)]:
		b.turn(Vector3.ZERO,[pair+Vector2(-.02,0),pair,pair+Vector2(0,.009),pair+Vector2(-.02,.009)],b.BRASS,b.METAL,56)
	b.mount(row.rig,"Porcelain",layer)
	var shade=Craft.new()
	shade.use(shade.CLOTH)
	for ring in 2:
		for i in 72:
			var a=TAU*i/72.
			var d=Vector3(cos(a),0,sin(a))
			var color=Color("f9ebcf") if i%2==0 else Color("cbb699")
			var p=d*(r*(1. if ring==0 else .636)-.011*(i%2))
			p.y=-.095 if ring==0 else .163
			shade.point(p,(d+Vector3.UP*.28).normalized(),color)
	shade.join(0,72)
	var diffuser=shade.mount(row.rig,"PleatedSilk",layer)
	diffuser.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fabric=diffuser.mesh.surface_get_material(0)
	fabric.emission=Color("ffd29c"); fabric.emission_enabled=true
	fabric.emission_texture=Craft.LINEN; fabric.emission_energy_multiplier=0
	row.materials.append(fabric)

static func computer(home: Node3D,visual: Node3D,layer: int):
	var desk=visual.get_node("Table_18")
	var top: AABB=home.global_transform.affine_inverse()*desk.global_transform*desk.get_aabb()
	# The original book also owns a solid body. Move it and swing the
	# reading lamp clear of the tube before the bedroom lighting is fitted.
	var book=visual.get_node("Book_02")
	book.global_position+=home.global_basis*Vector3(.034,0,.375)
	var lamp=visual.get_node("Lamp_01")
	lamp.rotate_y(-.84)
	lamp.global_position+=home.global_basis*Vector3(0,0,.047)

	# All four office models rest on Y=0 and face +Z. Use the matching CRT,
	# not the library's map replacement with a different glass and pivot.
	var pc=Node3D.new()
	pc.name="HomeComputer"; home.add_child(pc)
	pc.position=Vector3(top.position.x+.31,top.end.y,top.get_center().z)
	pc.rotation.y=PI*.5
	var library=preload("res://scripts/asset_library.gd").new()
	for part in [
		["Monitor","home/monitor",Vector3.ZERO,.85],
		["Tower","office/computer_tower",Vector3(.465,0,-.015),.8],
		["Keyboard","home/keyboard",Vector3(-.02,0,.422),.68],
		["Mouse","office/computer_mouse",Vector3(.328,.004,.435),1.]
	]:
		var model=library.instantiate(part[1])
		model.name=part[0]; pc.add_child(model)
		model.position=part[2]; model.scale=Vector3.ONE*part[3]
	for mesh in pc.find_children("*","MeshInstance3D",true,false):
		mesh.layers=layer
		mesh.ignore_occlusion_culling=true

	var trim=Craft.new()
	trim.soft(Vector3(.328,.002,.435),Vector3(.18,.004,.22),.014,Color("243550"),trim.CLOTH)
	# Leads pass through the gap between the CRT and the tower.
	trim.tube([Vector3(.08,.014,.349),Vector3(.11,.003,.302),Vector3(.244,.003,.278),
		Vector3(.284,.003,.225),Vector3(.278,.003,-.252),Vector3(.328,.032,-.277),Vector3(.429,.087,-.253)],.0026,BLACK,trim.PAINT)
	trim.tube([Vector3(.328,.021,.383),Vector3(.346,.008,.329),Vector3(.323,.003,.267),
		Vector3(.312,.003,-.237),Vector3(.354,.042,-.28),Vector3(.429,.111,-.253)],.0022,BLACK,trim.PAINT)
	trim.mount(pc,"DeskMatAndLeads",layer,10.)

static func telephone(home,visual,layer,drawings: Array=[]):
	preload("res://scripts/campaign/desk_exchange.gd").install(home,visual,layer,drawings)
