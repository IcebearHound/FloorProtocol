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

static func telephone(home,visual,layer):
	var b=Craft.new()
	# Two sizes of the same black bakelite rotary set.
	b.soft(Vector3(0,.013,0),Vector3(.202,.026,.211),.025,BLACK,b.PAINT)
	b.soft(Vector3(0,.042,-.006),Vector3(.193,.044,.193),.025,BLACK,b.GLAZE)
	b.soft(Vector3(0,.077,-.057),Vector3(.184,.064,.086),.016,BLACK,b.GLAZE)
	var tilt=Basis(Vector3.RIGHT,.388)
	b.soft(Vector3(0,.054,.025),Vector3(.198,.045,.157),.024,BLACK,b.GLAZE,tilt)
	b.pose=Transform3D(tilt,Vector3(0,.076,.026))
	b.turn(Vector3.ZERO,[Vector2(.078,-.006),Vector2(.078,.006),Vector2(.073,.01),Vector2(0,.01)],b.BRASS,b.METAL,48)
	b.turn(Vector3.ZERO,[Vector2(.069,.011),Vector2(0,.011)],ENAMEL,b.GLAZE,48)
	b.rod(Vector3(0,.011,0),Vector3(0,.013,0),.041,BLACK,b.PAINT,36)
	b.turn(Vector3.ZERO,[Vector2(.034,.014),Vector2(0,.014)],ENAMEL,b.GLAZE,32)
	for i in 10:
		var a=i*.549-.412
		var p=Vector3(cos(a)*.055,.012,-sin(a)*.055)
		b.turn(p,[Vector2(.011,0),Vector2(.009,.001),Vector2(0,.001)],BLACK,b.PAINT,16)
	b.box(Vector3(.052,.016,.048),Vector3(.007,.007,.042),b.BRASS,b.METAL,Basis(Vector3.UP,-.5))
	b.box(Vector3(0,.015,.001),Vector3(.047,.002,.016),MOSS)
	for i in 6:
		b.box(Vector3(-.017+i*.007,.0165,.001),Vector3(.004,.001,.009),ENAMEL)
	b.pose=Transform3D.IDENTITY
	b.soft(Vector3(0,.141,-.068),Vector3(.239,.033,.05),.022,BLACK,b.GLAZE,Basis.IDENTITY,.012)
	for side in [-1,1]:
		var p=Vector3(.122*side,0,-.067)
		b.turn(p,[Vector2(.044,.076),Vector2(.046,.087),Vector2(.042,.098),Vector2(.033,.125),Vector2(.036,.14),Vector2(.03,.156),Vector2(.021,.162),Vector2(0,.163)],BLACK,b.GLAZE)
		b.turn(p,[Vector2(.045,.089),Vector2(.044,.093)],b.BRASS,b.METAL)
		b.rod(Vector3(.065*side,.097,-.068),Vector3(.065*side,.135,-.068),.014,BLACK,b.GLAZE)
	var cord=[Vector3(-.14,.09,-.052)]
	for i in 46:
		var t=i/45.
		cord.append(Vector3(-.143-.041*sin(PI*t)+.005*cos(i*1.3),.084-.075*t+.005*sin(i*1.3),-.044+.092*t))
	cord.append(Vector3(-.093,.021,.036))
	b.tube(cord,.003,BLACK,b.PAINT)
	var shared=b.bake()
	for is_bedside in [true,false]:
		var original=visual.get_node("Phone_01" if is_bedside else "Phone")
		original.hide()
		var n=MeshInstance3D.new(); n.mesh=shared; n.layers=layer
		n.name="BedsideTelephone" if is_bedside else "HallTelephone"
		n.position=Vector3(-6.969,4.699,-.696) if is_bedside else Vector3(1.383,1.354,1.519)
		n.rotation.y=PI*.5+(-.066 if is_bedside else .08)
		n.scale=Vector3.ONE*(.94 if is_bedside else 1.27)
		n.visibility_range_end=16; home.add_child(n)
