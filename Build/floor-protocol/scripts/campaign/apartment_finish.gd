extends RefCounted
const Props=preload("res://scripts/campaign/residential_objects.gd")
const Layout=preload("res://scripts/campaign/huaiyin_apartment.gd")
const COLORS=["b16b4e","5d8880","657b95","8c645d","ba9051","4d787c"]
const DOOR=Color("c48855")
const MOSS=Color("4c6761")
const ENAMEL=Color("e6dfc8")


static func restore_enamel(unit: Node3D,tint: Color):
	for node in unit.get_children():
		if not node is MeshInstance3D: continue
		var key=str(node.get_meta("asset_key",""))
		var fridge=key.ends_with("_Refrigerator")
		var wc=key.ends_with("_Toilet")
		var oven=key.ends_with("_Oven")
		var bed=key.ends_with("_Bed_Queen")
		if not (fridge or wc or oven or bed): continue
		# Both appliance fronts were against the wall. Rotate the visual about
		# its bounds, not its import pivot; sibling collision boxes stay put.
		if fridge or wc:
			var pivot=node.transform*node.get_aabb().get_center()
			node.basis=Basis(Vector3.UP,PI)*node.basis
			node.position+=pivot-node.transform*node.get_aabb().get_center()
		for i in node.mesh.get_surface_count():
			var source=node.get_active_material(i)
			if not source is StandardMaterial3D: continue
			var label=source.resource_name
			var m=source.duplicate()
			m.metallic=.27 if "Trim" in label or label=="Silver" else .03
			m.roughness=.4 if not bed else .88
			if bed and label.begins_with("Fabric"):
				m.albedo_texture=Props.LINEN; m.uv1_triplanar=true
				m.albedo_color=Color(1.84,1.86,2.17)*(tint if label=="Fabric_5" else ENAMEL)
			elif bed:
				m.albedo_texture=Props.OAK; m.uv1_triplanar=true; m.albedo_color=Color(2.14,1.89,1.61)
			elif oven: m.albedo_color=Color("afaca2") if "Trim" in label else Color("555d5d")
			elif "Trim" in label or label=="Silver": m.albedo_color=Color("82795f")
			else: m.albedo_color=ENAMEL if wc else ENAMEL.lerp(tint,.19)
			node.set_surface_override_material(i,m)

# The room plan is independent of save data. No nodes, materials, or
# render-server objects are needed to cut the six sets of triangles.
static func draw_flat(level: int,i: int) -> Dictionary:
	var room: Rect2=Layout.ROOMS[i]
	var x=room.position.x; var z=room.position.y
	var ex=room.end.x; var ez=room.end.y
	var y=level*Layout.STOREY+(.02 if level==0 else 0.)
	var seed=level*3+i
	var tint=Color(COLORS[seed])
	var b=Props.new()
	var offset=3. if i==2 else 1.55
	var sofa=Vector3(x+offset,y,ez-.85)
	var table=Vector3(x+(3. if i==2 else 1.6),y+.278,ez-2.)
	b.runner(Vector3(sofa.x,y+.002,ez-1.956),Vector2(2.478,1.85),tint)
	b.cushion(sofa+Vector3(-.41,.681,.114),tint,PI-.19)
	if seed%2==0: b.cushion(sofa+Vector3(.416,.681,.096),ENAMEL,PI+.095)
	b.book(table+Vector3(.265,0,.023),tint,.13)
	if seed in [0,2,4]:
		b.book(table+Vector3(.254,.036,.021),b.NAVY,-.17,.87)
	# Do not duplicate the invitation cup in 101, or the task plant in 102.
	if seed!=0: b.mug(table+Vector3(-.211,0,.03),b.IVORY,-.86)
	if seed in [0,3,5]: b.pot(table+Vector3(-.427,0,0),MOSS,.59)
	var partition_z=z+[2.95,3.15,2.82][i]
	b.print_frame(Vector3(x+1.65,y+2.024,partition_z+.094),1.512,tint,seed)
	var flat={"living":b.cut_pattern(),"blinds":window_dressing(i,level,tint)}
	var dresser=Vector3(x+3.8,y+.689,z+.55)
	b=Props.new()
	b.throw_over(Vector3(x+1.55,y+.805,z+2.064),1.711,.507,ENAMEL if level==0 else tint.lightened(.35))
	var lamp=dresser+Vector3(-.416,0,-.064)
	b.turn(lamp,[Vector2(.105,0),Vector2(.115,.017),Vector2(.09,.045),Vector2(.068,.06),Vector2(.064,.102),Vector2(.092,.176),Vector2(.085,.222),Vector2(.03,.26),Vector2(.02,.345)],tint,b.GLAZE)
	for r in [Vector2(.204,.312),Vector2(.128,.563)]:
		b.turn(lamp,[r,Vector2(r.x-.001,r.y+.01)],b.BRASS,b.METAL,32)
	if seed%2==0: b.pot(dresser+Vector3(.42,0,-.07),tint,.79)
	else: b.book(dresser+Vector3(.35,0,0),b.CLAY,-.16)
	b.book(dresser+Vector3(.037,0,.034),b.JADE,.028)
	flat.linen=b.cut_pattern()
	flat.lamp=lamp
	flat.sink_at=Vector3(ex-3.5,y,ez-.55)
	kitchen(flat,flat.sink_at,i,tint,seed)
	flat.bath=bathroom(Vector3(ex-2.2,y,z+.5),tint)
	return flat

static func furnish(unit: Node3D,level: int,i: int,flat: Dictionary={}):
	if flat.is_empty(): flat=draw_flat(level,i)
	var seed=level*3+i
	restore_enamel(unit,Color(COLORS[seed]))
	var b=Props.new()
	b.mount_pattern(unit,"Living",flat.living)
	b.mount_pattern(unit,"SlattedBlinds",flat.blinds)
	b.mount_pattern(unit,"BedLinen",flat.linen)
	var lamp: Vector3=flat.lamp
	# A translucent shade must not turn black around its own light.
	var shade=Props.new()
	shade.turn(lamp,[Vector2(.203,.314),Vector2(.129,.561)],ENAMEL,shade.CLOTH,32)
	var diffuser=shade.mount(unit,"LampShade")
	var fabric=diffuser.mesh.surface_get_material(0)
	fabric.emission_enabled=true; fabric.emission=Color("ffcd85"); fabric.emission_energy_multiplier=.76
	diffuser.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light=OmniLight3D.new()
	light.position=lamp+Vector3.UP*.446; light.name="ReadingLamp"
	light.light_color=Color("ffd19c"); light.light_energy=.58; light.light_specular=.18
	light.omni_range=2.56; light.omni_attenuation=1.23
	light.distance_fade_enabled=true; light.distance_fade_begin=10; light.distance_fade_length=4
	# HouseholdView switches all apartment lights off during the blackout.
	# Keep the unlit fabric visible, but remove the glow with the light.
	light.visibility_changed.connect(func(): fabric.emission_energy_multiplier=.76 if light.visible else 0.)
	unit.add_child(light)
	# The moving front belongs to this map's hinge, never the template.
	var rig=unit.get_node("../../../../Cabinets/cabinet_apartment_"+str(seed*3+1))
	var hinge=rig.leaves[0].node
	b.mount_pattern(hinge,"SinkFront",flat.fronts).position=-hinge.position
	preload("res://scripts/campaign/apartment_tiling.gd").splashback(unit,flat.sink_at,i)
	b.mount_pattern(unit,"KitchenTrim",flat.kitchen)
	b.mount_pattern(unit,"BathTrim",flat.bath)

static func window_dressing(index: int,level: int,tint: Color) -> Dictionary:
	var b=Props.new()
	# The facade repeats at three metres. Hang from the header, preserving
	# the actual opening and sill; the shorter pull faces the kitchen.
	var wall=-10.27 if index<2 else 10.27
	var yaw=PI/2 if index<2 else -PI/2
	for z in [[-3.,0.,3.],[6.,9.,12.],[6.]][index]:
		b.pose=Transform3D(Basis(Vector3.UP,yaw),Vector3(wall,level*Layout.STOREY,z))
		b.box(Vector3(0,3.341,.122),Vector3(1.592,.108,.173),DOOR,b.WOOD)
		b.box(Vector3(0,3.33,.211),Vector3(1.541,.015,.011),b.BRASS,b.METAL)
		var rows=6+posmod(int(z)+level*4+index,7)
		for j in rows:
			b.box(Vector3(0,3.263-j*.064,.169),Vector3(1.406,.026,.089),ENAMEL if j<rows-1 else tint,b.CLOTH,Basis(Vector3.RIGHT,.581))
		for x in [-.54,.54]: b.box(Vector3(x,3.29-rows*.032,.214),Vector3(.021,rows*.064,.01),tint,b.CLOTH)
		b.rod(Vector3(.738,3.3,.15),Vector3(.738,1.868,.15),.004,MOSS)
		b.rod(Vector3(.738,1.85,.15),Vector3(.738,1.913,.15),.014,b.BRASS)
	return b.cut_pattern()

static func kitchen(flat: Dictionary,at: Vector3,index: int,tint: Color,seed: int):
	var b=Props.new()
	b.pose.origin=at
	# Bridge the gaps around the freestanding oven. Keep the full wash area
	# and cabinet opening free; the south stack has glazing instead of a wall.
	for seg in [[.539,.285],[1.63,.59]]:
		b.box(Vector3(seg[0],.421,0),Vector3(seg[1],.75,.615),MOSS)
		b.box(Vector3(seg[0],.812,0),Vector3(seg[1]+.006,.049,.68),ENAMEL)
		for j in 3:
			var p=Vector3(seg[0],.194+j*.23,-.319)
			b.box(p,Vector3(seg[1]-.024,.218,.025),DOOR,b.WOOD)
			b.rod(p+Vector3(-.058,.041,-.023),p+Vector3(.058,.041,-.023),.011,b.BRASS)
	b.box(Vector3(1.637,.055,.018),Vector3(.568,.105,.563),b.INK)
	b.box(Vector3(.537,.055,.018),Vector3(.275,.105,.563),b.INK)
	b.box(Vector3(1.,.483,-.318),Vector3(.515,.322,.039),Color("242c30"),b.GLAZE)
	b.rod(Vector3(.732,.698,-.349),Vector3(1.268,.698,-.349),.016,b.BRASS)
	for i in 4:
		b.rod(Vector3(.813+i*.124,.731,-.305),Vector3(.813+i*.124,.731,-.356),.022,ENAMEL)
	# The original kitchen asset exposes its unfinished back in this layout.
	# Dress the existing moving cut rather than putting a static door over it.
	var fronts=Props.new()
	for side in [-1,1]:
		var p=Vector3(side*.172,.352,.009)
		fronts.box(p,Vector3(.333,.489,.022),DOOR,b.WOOD)
		fronts.box(p+Vector3(0,0,.013),Vector3(.268,.419,.012),Color("ebb884"),b.WOOD)
		fronts.rod(p+Vector3(-side*.084,.02,.029),p+Vector3(-side*.084,.15,.029),.011,b.BRASS)
	flat.fronts=fronts.cut_pattern()
	b.box(Vector3(0,.677,-.336),Vector3(.746,.123,.019),DOOR,b.WOOD)
	# Apron sink. The original cabinet has solid collision and a lining up
	# to .902 m, so the floor of the new basin sits above that lining.
	b.soft(Vector3(0,.845,-.335),Vector3(.775,.177,.063),.016,ENAMEL,b.GLAZE)
	b.soft(Vector3(0,.929,0),Vector3(.806,.026,.695),.026,ENAMEL,b.GLAZE)
	b.soft(Vector3(0,.943,-.044),Vector3(.625,.004,.439),.043,Color("a3aaa4"),b.METAL)
	var steel=Color("babfb7")
	for side in [-1,1]:
		b.box(Vector3(.274*side,.961,-.044),Vector3(.092,.009,.432),steel,b.METAL,Basis(Vector3.BACK,.48*side))
		b.box(Vector3(0,.961,-.044+.187*side),Vector3(.61,.009,.087),steel,b.METAL,Basis(Vector3.RIGHT,-.49*side))
	for j in 2:
		var side=2*j-1
		b.soft(Vector3(side*.354,.961,0),Vector3(.1,.048,.694),.017,ENAMEL,b.GLAZE)
		b.rod(Vector3(side*.097,.981,.235),Vector3(side*.097,1.016,.235),.024,ENAMEL)
		b.rod(Vector3(side*.097,1.01,.235),Vector3(side*.162,1.01,.235),.009,b.BRASS)
	b.soft(Vector3(0,.961,.258),Vector3(.636,.048,.18),.012,ENAMEL,b.GLAZE)
	b.soft(Vector3(0,.961,-.299),Vector3(.636,.048,.097),.012,ENAMEL,b.GLAZE)
	b.rod(Vector3(.049,.944,.023),Vector3(.049,.948,.023),.041,b.INK,b.METAL,24)
	b.rod(Vector3(.049,.948,.023),Vector3(.049,.95,.023),.03,steel,b.METAL,24)
	for j in 5:
		b.box(Vector3(.049,.951,.005+j*.009),Vector3(.036,.002,.005),b.INK)
	b.tube([Vector3(0,.976,.246),Vector3(0,1.196,.246),Vector3(0,1.252,.204),Vector3(0,1.256,.07),Vector3(0,1.213,.033),Vector3(0,1.15,.033)],.017,Color("ded7c4"))
	b.rod(Vector3(0,.98,.246),Vector3(0,1.009,.246),.038,b.BRASS)
	var wall=.465 if index!=1 else .5
	b.box(Vector3(.759,.989,wall),Vector3(2.413,.296,.153),tint)
	if index!=1:
		b.towel(Vector3(-.927,1.626,.473),tint,PI)
		b.box(Vector3(.759,1.325,.46),Vector3(2.413,.419,.129),MOSS)
		for j in 3:
			var px=-.104+j*.755
			b.box(Vector3(px,1.998,.242),Vector3(.749,.889,.422),MOSS)
			b.box(Vector3(px,1.998,.018),Vector3(.731,.87,.041),ENAMEL)
			b.box(Vector3(px,1.998,-.005),Vector3(.645,.773,.012),Color("ccbea1"))
			b.rod(Vector3(px-.096,1.669,-.02),Vector3(px+.096,1.669,-.02),.012,b.BRASS)
		b.box(Vector3(.664,1.547,.215),Vector3(2.315,.043,.495),DOOR,b.WOOD)
		b.box(Vector3(.996,1.485,.121),Vector3(.742,.094,.609),Color("626e6c"),b.METAL)
		b.box(Vector3(.99,1.48,-.187),Vector3(.618,.042,.009),b.INK)
	else: b.pot(Vector3(-.467,1.21-fposmod(at.y,Layout.STOREY),.437),tint,.654)
	for i in 3:
		var h=.144+.04*((i+seed)%3)
		var p=Vector3(1.464+i*.154,.836,.081)
		b.rod(p,p+Vector3.UP*h,.068,[ENAMEL,tint,b.JADE][i],b.GLAZE,18)
		b.rod(p+Vector3.UP*h,p+Vector3.UP*(h+.025),.069,DOOR,b.WOOD,18)
	flat.kitchen=b.cut_pattern()

static func bathroom(at: Vector3,tint: Color) -> Dictionary:
	var b=Props.new()
	b.pose.origin=at
	# Fix the old floating mirror plate to its backing. Add the rail for
	# the sliding panel without reducing the 1.18 m opening.
	b.box(Vector3(0,1.55,-.391),Vector3(.807,.708,.08),MOSS)
	b.box(Vector3(0,1.55,-.323),Vector3(.779,.679,.013),b.BRASS,b.METAL)
	b.box(Vector3(0,1.55,-.311),Vector3(.73,.627,.017),Color("9cb6b8"),b.GLAZE)
	b.box(Vector3(0,1.163,-.294),Vector3(.819,.036,.2),DOOR,b.WOOD)
	b.mug(Vector3(-.268,1.182,-.269),tint)
	# Return the enamel down to the cabinet, covering the old recessed bowl.
	b.soft(Vector3(0,.838,.009),Vector3(.807,.16,.624),.024,ENAMEL,b.GLAZE)
	b.turn(Vector3(0,.917,.063),[Vector2(.171,0),Vector2(.217,.066),Vector2(.207,.072),Vector2(.164,.017),Vector2(0,.01)],Color("fffaeb"),b.GLAZE,32)
	b.rod(Vector3(0,.925,.063),Vector3(0,.934,.063),.026,b.INK)
	b.tube([Vector3(0,.916,-.20),Vector3(0,1.078,-.20),Vector3(0,1.078,-.04),Vector3(0,1.034,-.04)],.016,b.BRASS)
	b.rod(Vector3(-.267,1.197,-.27),Vector3(-.236,1.388,-.26),.008,ENAMEL)
	b.towel(Vector3(-.524,1.646,.783),tint,PI/2)
	b.box(Vector3(.89,2.345,2.015),Vector3(2.53,.064,.084),MOSS)
	b.box(Vector3(1.105,1.138,2.038),Vector3(.031,.294,.043),b.BRASS,b.METAL)
	b.rod(Vector3(2.038,.861,1.247),Vector3(2.038,1.106,1.247),.032,ENAMEL)
	b.rod(Vector3(1.94,1.028,1.247),Vector3(2.158,1.028,1.247),.027,b.BRASS)
	b.rod(Vector3(1.53,.08,1.31),Vector3(1.53,.085,1.31),.069,MOSS,b.METAL,18)
	for i in 5:
		b.box(Vector3(1.53,.086,1.278+i*.016),Vector3(.077,.002,.005),b.INK)
	return b.cut_pattern()
