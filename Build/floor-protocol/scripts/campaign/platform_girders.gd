extends "res://scripts/campaign/casting_surface.gd"
## Hardware tied to the surveyed platform, not the moving train. All of this
## stays outside the swept loading gauge, public stair, bay and service ramp.
const Signs=preload("res://scripts/campaign/station_signs.gd")
const TRANSIT=Color("12544e")
const WARM=Color("efb446")
const BLUE=Color("385958")
const TILE=Color("cec6aa")
const EDGING=Color("93918a")
const LOUVRE=Color("2b3b3b")
const WALL=-70.18455
const CEILING=-5.368
const FLOOR=-10.0764
const FIXTURES=11
const RELIEF=12
const SHAFT=13

static func install(host: Node3D,station: Node3D,layer: int):
	var m=new()
	m.gallery(host,station)
	m.baffles()
	m.mouth()
	m.lining()
	m.edge()
	m.track()
	var iron=m.mount(host,"PlatformHardware",layer,0.)
	iron.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func surface(finish: int) -> StandardMaterial3D:
	if finish<FIXTURES: return super.surface(finish)
	if finish==BALLAST:
		var bed=StandardMaterial3D.new()
		bed.albedo_texture=preload("res://huaiyin_v6/assets/metro/Metro_road_rails.jpg")
		bed.vertex_color_use_as_albedo=true
		bed.vertex_color_is_srgb=true
		bed.albedo_color=Color(1.11,1.10,1.07)
		bed.metallic_specular=.19
		bed.roughness=.84
		bed.emission_enabled=true
		bed.emission_texture=bed.albedo_texture
		bed.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		bed.emission=Color("ccbba1")
		bed.emission_energy_multiplier=.011
		bed.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return bed
	if finish==SHAFT:
		# The same damp passage printed on the station bulletin.
		var wall=StandardMaterial3D.new()
		wall.albedo_texture=preload("res://assets/fieldwork/cross_tunnel.png")
		wall.vertex_color_use_as_albedo=true
		wall.vertex_color_is_srgb=true
		wall.albedo_color=Color(1.41,1.29,1.23)
		wall.roughness=.69
		wall.metallic_specular=.26
		wall.emission_enabled=true
		# Additive white here erases the pipes, grime and ladder.
		wall.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
		wall.emission_texture=wall.albedo_texture
		wall.emission=Color("ffe7c6")
		wall.emission_energy_multiplier=.069
		wall.texture_repeat=false
		wall.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return wall
	var m=super.surface(PAINT)
	if finish==FIXTURES:
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*.47
		m.albedo_color=Color(1.54,1.56,1.62)
		m.roughness=.74
	return m

func gallery(host: Node3D,station: Node3D):
	# In the source model the backs of all eight prints float a third of
	# a metre off the tiles. Box their actual individual setbacks, leaving
	# the falling receiver in front of the existing glazed print.
	for i in 9:
		var sheet=station.get_node("Poster_%02d"%(i+1) if i<8 else "metro_map")
		var bounds=(host.global_transform.affine_inverse()*sheet.global_transform)*sheet.mesh.get_aabb()
		var base=bounds.get_center()
		var depth=WALL-bounds.position.z-.012
		var pivot=Vector3(base.x,base.y,WALL-depth*.5)
		box(pivot,Vector3(bounds.size.x+.102,bounds.size.y+.135,depth+.012),Color.WHITE,IRON)
		# Stepped lip behind each lithograph, with one recessed strip.
		var front=Vector3(base.x,base.y,bounds.position.z+.018)
		box(front,Vector3(bounds.size.x+.061,bounds.size.y+.089,.023),EDGING,ZINC)
		var cap_at=front+Vector3.UP*(bounds.size.y*.5+.066)
		box(cap_at,Vector3(bounds.size.x+.157,.066,.22),Color.WHITE,IRON)
		box(cap_at+Vector3(0,-.031,-.057),Vector3(bounds.size.x-.04,.016,.041),Color("e4d1a8"),FIXTURES)
		for side in [-1,1]:
			for k in 4:
				box(pivot+Vector3((bounds.size.x*.5+.058)*side,.42-k*.039,0),Vector3(.016,.014,.189),LOUVRE)
	# The jade ceramic course continues from the reception bay. No strip across the
	# actual passage to the desk or the gallery shutters.
	var x=49.84
	for y in [FLOOR+.32,FLOOR+3.16]:
		box(Vector3(x,y,WALL-.047),Vector3(41.32,.268,.101),TRANSIT)
		for side in [-1,1]:
			box(Vector3(x,y+side*.137,WALL-.099),Vector3(41.32,.034,.022),EDGING,ZINC)
		box(Vector3(x,y-.064,WALL-.101),Vector3(41.32,.043,.016),WARM)
		for j in 29:
			box(Vector3(x+(j-14)*1.425,y,WALL-.11),Vector3(.013,.236,.013),INK)
	for part in 12:
		var at=Vector3(29.4+part*3.5,FLOOR,WALL)
		if part==0 or part>=9:
			pier(at+Vector3.RIGHT*(.071 if part==0 else .02))
			continue
		# Narrow ribs at the halfway points never cut through a picture.
		pier(at-Vector3.RIGHT*1.75)
	station_name(host,38.15)
	station_name(host,52.15)
	station_name(host,62.65)

func pier(at: Vector3):
	var center=at+Vector3(0,2.354,-.082)
	box(center,Vector3(.247,4.712,.18),TILE,RELIEF)
	box(center,Vector3(.154,4.712,.219),Color.WHITE,ZINC)
	for side in [-1,1]:
		box(center+Vector3(side*.041,0,-.106),Vector3(.023,4.712,.026),LOUVRE)
	for y in [.178,4.399]:
		var foot=at+Vector3(0,y,-.123)
		box(foot,Vector3(.378,.359,.258),Color.WHITE,IRON)
		box(foot+Vector3.UP*.107,Vector3(.387,.042,.278),Color.WHITE,ZINC)

func station_name(host: Node3D,x: float):
	var at=Vector3(x,-8.03,WALL)
	box(at+Vector3.FORWARD*.137,Vector3(2.285,.939,.28),Color.WHITE,IRON)
	box(at+Vector3.FORWARD*.28,Vector3(2.235,.853,.042),IVORY)
	box(at+Vector3.FORWARD*.314,Vector3(2.192,.817,.034),TRANSIT)
	Signs.fit(host,Signs.NAME,at+Vector3.FORWARD*.337,Vector2(2.17,.785),PI)

func baffles():
	# A row of white tubes follows the existing practical platform lights.
	# Leave the yellow navigation beams and carriage plates below unobstructed.
	var axis=Vector3(46.55,CEILING,-74.196)
	for z in [-3.07,2.191]:
		var base=axis+Vector3(0,-.176,z)
		box(base,Vector3(47.46,.285,.443),Color.WHITE,IRON)
		box(base+Vector3.DOWN*.121,Vector3(47.48,.067,.462),BLUE)
		for side in [-1.,1.]:
			box(base+Vector3(0,-.117,side*.228),Vector3(47.47,.067,.021),Color.WHITE,ZINC)
			var end=base+Vector3(0,.02,.324*side)
			rod(end-Vector3.RIGHT*23.72,end+Vector3.RIGHT*23.72,.044,Color.WHITE,ZINC,8)
		for j in 24:
			box(base+Vector3((j-11.5)*2.,-.106,0),Vector3(.043,.193,.809),Color.WHITE,ZINC)
	for i in 12:
		var bay=axis+Vector3((i-5.5)*4.,0,0)
		# A few dead tubes; the boards and ticket desk own the coloured cues.
		var beam=bay+Vector3(0,-.086,-.36)
		box(beam,Vector3(.188,.206,7.011),TILE,RELIEF)
		box(beam+Vector3.DOWN*.097,Vector3(.208,.039,6.972),Color.WHITE,ZINC)
		for z in [-3.07,2.191]:
			# The rail's lower skin is at -5.6985. Seat the channel 6 mm
			# into it, with 42 mm of opal below the reflector. The old
			# lenses ended exactly on the metal skin, fighting its depth.
			var carrier=bay+Vector3(0,-.38,z)
			box(carrier,Vector3(2.797,.111,.334),LOUVRE,IRON)
			box(carrier+Vector3.DOWN*.058,Vector3(2.589,.018,.275),EDGING)
			var live=(i in [1,4,7,9]) if z>0 else (i in [0,3,6,7,11])
			for d in [-1.,1.]:
				var hue=Color("aecbc6") if z>0 else Color("bed8d1")
				var tube_pos=carrier+Vector3(0,-.084,d*.067)
				box(tube_pos,Vector3(2.452,.05,.081),hue if live else Color("435051"),FIXTURES)
			for x in [-1.31,1.31]:
				box(carrier+Vector3(x,-.028,0),Vector3(.072,.162,.349),EDGING,ZINC)
	# Floor to roof shoes and two scribed courses on the real central column.
	var column=Vector3(47.866,FLOOR,-76.774)
	for y in [.183,4.294]:
		soft(column+Vector3.UP*y,Vector3(1.02,.362,.963),.113,Color.WHITE,IRON)
		soft(column+Vector3.UP*(y+.144),Vector3(1.036,.048,.985),.104,Color.WHITE,ZINC)
	for y in [.952,2.848]:
		soft(column+Vector3.UP*y,Vector3(.986,.347,.951),.117,TRANSIT)
		soft(column+Vector3.UP*(y-.108),Vector3(.992,.037,.957),.119,WARM)

func mouth():
	# Three deep portal ribs. The train roofs reach -6.079; even the
	# innermost lip stays 250 mm above their swept envelope.
	for bay in 3:
		var x=70.886+.69*bay
		var color=TILE.darkened(.19*bay)
		var lintel=Vector3(x,-5.512,-80.906)
		box(lintel,Vector3(.384,.299,5.037),color,RELIEF)
		box(lintel+Vector3.DOWN*.146,Vector3(.428,.083,5.053),Color.WHITE,ZINC)
		box(lintel+Vector3.DOWN*.205,Vector3(.297,.099,5.01),Color.WHITE,IRON)
		# Track-side service lights are recessed in the header rail.
		for k in [-1.,1.]:
			var bar=lintel+Vector3(0,-.233,k*1.94)
			box(bar,Vector3(.31,.113,.431),LOUVRE)
			box(bar-Vector3.RIGHT*.145,Vector3(.055,.049,.266),WARM.darkened(bay*.23),FIXTURES)
		var upright=Vector3(x,-8.468,-78.32)
		box(upright,Vector3(.31,5.897,.183),color,RELIEF)
		box(upright,Vector3(.345,5.899,.117),Color.WHITE,IRON)
		box(upright+Vector3.FORWARD*.094,Vector3(.349,5.899,.046),EDGING,ZINC)
		if bay==0:
			for k in 13:
				box(upright+Vector3(-.181,.244*k-1.11,0),Vector3(.02,.094,.158),WARM,PAINT,Basis(Vector3.RIGHT,.32))
		for y in [-6.679,-8.694,-10.547]:
			box(Vector3(x,y,-78.32),Vector3(.42,.112,.237),Color.WHITE,IRON)
	# Two runs of marker lamps, not a second approach signal or a navigable path.
	for z in [-83.117,-78.946]:
		var run=Vector3(55.,-5.427,z)
		box(run,Vector3(30.92,.097,.112),Color.WHITE,IRON)
		for i in 12:
			var q=run+Vector3(i*2.666-14.66,-.052,0)
			box(q,Vector3(.361,.053,.14),Color.WHITE,ZINC)
			box(q-Vector3.UP*.026,Vector3(.305,.035,.054),Color("929183") if i%4 else TILE,FIXTURES)

# The bore, sleepers and polished head all lose the same daylight.
# Tint the actual solids; a transparent curtain would also wash over
# passengers looking back through the moving windows.
static func shadow_at(x: float) -> float:
	return (1.-smoothstep(-17.,4.,x)+smoothstep(79.,104.,x))*.98

func lining():
	# Fit the retaining-wall photograph past the tunnel mouth, not a black
	# end cap. Keep its direction of travel legible through the side glass.
	for i in 4:
		# The approach is 900 mm lower than the departure bore.
		var east=i>=2
		var at=Vector3(-1.966-(i-2)*16.668,-8.819,-83.367) if east else Vector3(79.09+i*16.668,-8.369,-83.367)
		var height=5.132 if east else 6.032
		use(SHAFT)
		var k=count
		var start=maxf(0.,.5+(FIRST_X-at.x)/16.669)
		for uv in [Vector2(start,1),Vector2(start,0),Vector2(1,0),Vector2.ONE]:
			tool.set_uv(Vector2(1.-uv.x if i%2 else uv.x,uv.y))
			var p=at+Vector3((uv.x-.5)*16.669,(.5-uv.y)*height,0)
			point(p,Vector3.BACK,Color.WHITE.darkened(shadow_at(p.x)))
		tri(k,k+1,k+2); tri(k,k+2,k+3)
		for dx in [-8.23,-4.45,-1.455,1.455,4.45,8.23]:
			if at.x+dx<FIRST_X: continue
			box(at+Vector3(dx,0,.021),Vector3(.165,height+.079,.046),EDGING.darkened(shadow_at(at.x+dx)),IRON)
		for y in [-.17,.31]:
			box(at+Vector3(start*8.34,y,.057),Vector3(16.68*(1.-start),.041,.05),Color.WHITE.darkened(shadow_at(at.x)),ZINC)
		var torch=at+Vector3(-2.847 if i%2 else 2.847,1.854 if east else 2.191,.041)
		box(torch,Vector3(.48,.185,.082),Color.WHITE,IRON)
		box(torch+Vector3.BACK*.037,Vector3(.406,.087,.016),Color("fcac62").darkened(shadow_at(torch.x)*.84),FIXTURES)

func edge():
	# The access hatch is narrow and set behind the tactile strip.
	# Zinc drain, worn paint, fixed bolts and the corners of the drop.
	var lip=Vector3(70.229,FLOOR,-79.245)
	soft(lip,Vector3(1.09,.006,.062),.015,WARM,PAINT)
	for n in 5:
		var bar=lip+Vector3(.188*(n-2),.003,0)
		box(bar,Vector3(.082,.002,.06),SHADE,RUBBER,Basis(Vector3.UP,-.22))
	for i in 2:
		var at=lip+Vector3(.0,.002,.163+.334*i)
		box(at,Vector3(1.053,.006,.073),Color.WHITE,ZINC)
		for j in 19:
			box(at+Vector3(.052*(j-9),.004,.0),Vector3(.028,.003,.056),SHADE,RUBBER)
		for j in [-1.,1.]: stud(at+Vector3(.5*j,.004,.0),.7,Basis.IDENTITY)

# The old strip of sleepers was only a photograph, ending at the mouth
# of the tunnel. Seat the full 42 m run on the surveyed
# undercarriage flats, not on an inferred real-world track gauge.
const BALLAST=14
const BEAMS=[-80.0414,-82.5946]
const TOP=-11.40788
const ENDS=preload("res://scripts/campaign/station_masonry.gd").BORE_X
const FIRST_X=ENDS.x
const LAST_X=ENDS.y
const SLEEPER_ORIGIN=6.37
const PITCH=6.5/9.

# Keep the I-section and the wheel-contact height in the dark stretches.
# Interpolate the glint between stations: reflective zinc picks up the sky
# at grazing angles even when tinted black, revealing the end of the rail.
func dark_rail(z: float,stations: Array):
	use(FIXTURES)
	const SECTION=[Vector2(.0925,-.002),Vector2(.0925,.012),Vector2(.024,.012),
		Vector2(.024,.05),Vector2(.046,.05),Vector2(.046,.07)]
	for i in stations.size():
		var x=stations[i]
		var fade=shadow_at(x)
		for side in [1.,-1.]:
			for j in SECTION.size():
				var p=SECTION[j if side>0 else SECTION.size()-1-j]
				var color=Color("405263") if p.y>.06 else Color("252930")
				point(Vector3(x,TOP-.07+p.y,z+side*p.x),Vector3.UP,color.darkened(fade*.96))
		if i: join(count-4*SECTION.size(),2*SECTION.size())

func track():
	var y=TOP-.070
	var steps=26
	use(BALLAST)
	var first=count
	for i in steps+1:
		var x=lerpf(FIRST_X,LAST_X,i/float(steps))
		var tint=Color.WHITE.darkened(shadow_at(x))
		for z in [-78.529,-83.418]:
			tool.set_uv(Vector2((x-SLEEPER_ORIGIN)/6.50,.32+(-80.0414-z)*.1716))
			point(Vector3(x,y,z),Vector3.UP,tint)
		if i:
			var at=first+(i-1)*2
			tri(at,at+1,at+2);tri(at+1,at+3,at+2)
	for z in BEAMS:
		const LIT=84.
		dark_rail(z,[FIRST_X,-17.,-12.,-8.,-4.,0.])
		dark_rail(z,[LIT,88.,92.,96.,100.,104.,LAST_X])
		var middle=Vector3(LIT*.5,y,z)
		box(middle+Vector3.UP*.005,Vector3(LIT,.014,.185),Color("56483f"),IRON)
		box(middle+Vector3.UP*.036,Vector3(LIT,.051,.048),EDGING,IRON)
		box(middle+Vector3.UP*.06,Vector3(LIT,.02,.092),Color.WHITE,ZINC)
		# Two chairs on the outer edges of each sleeper, not floating
		# studs on the polished running surface.
		for n in range(ceili((FIRST_X-SLEEPER_ORIGIN)/PITCH-.25),ceili((LAST_X-SLEEPER_ORIGIN)/PITCH-.25)):
			var x=SLEEPER_ORIGIN+(n+.25)*PITCH
			var shade=shadow_at(x)
			for side in [-1.,1.]:
				var seat=Vector3(x,y,z+side*.092)
				box(seat+Vector3.UP*.009,Vector3(.119,.024,.11),EDGING.darkened(shade),FIXTURES if shade>.91 else IRON)
				box(seat+Vector3.UP*.027,Vector3(.031,.019,.04),IVORY.darkened(shade),FIXTURES if shade>.91 else ZINC)
