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

static func telephone(home,visual,layer,drawings: Array=[]):
	preload("res://scripts/campaign/desk_exchange.gd").install(home,visual,layer,drawings)
