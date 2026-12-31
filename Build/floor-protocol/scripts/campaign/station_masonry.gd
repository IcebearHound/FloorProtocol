extends "res://scripts/campaign/casting_surface.gd"
## Static, indexed station sections. All dimensions below are in map metres.
## No distance fade on a closure, soffit, lining or retaining member.
const FLOOR=-10.07639
const GREEN=Color("154742")
const DARK=Color("263c3b")
const MINT=Color("819e92")
const LIMESTONE=Color("d4c8ae")
const STRAW=Color("e5aa48")
const GATE=Vector3(29.103,-7.722,-74.435)
const PIER=Vector3(47.866,FLOOR,-76.774)
# Coordinates along the tiled return, front normal pointing into the hall.
const RETURN_END=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(70.6826,FLOOR,-74.925))
const RESTRICTED=Vector3(-2.39,3.128,.086)
const FIRE=Vector3(0,1.839,.115)
const NAMES=[20.24,49.84,65.18]
const BORE_X=Vector2(-23.8,112.7)
const RING_SETBACK=7.12
const MOUTH_X=70.68
const RIB_PITCH=3.74
# Alternate recessed amber lamps on the close wall and long opal lenses
# across the service ledge. The glass uses these same lens centres.
const FIRST_LAMP=Vector3(MOUTH_X+.32,-8.288,-83.298)
const LEDGE_LAMP=Vector3(FIRST_LAMP.x+RIB_PITCH,FIRST_LAMP.y,-78.419)
const LAMP_COUNT=9
const AMBER=Color("ffb568")
const OPAL_GREEN=Color("b7e5d7")
enum { OPAL=11, MOSAIC, BLACK, STONE, INSPECTION_GLASS }
const DAWN=preload("res://assets/fieldwork/huaiyin_dawn.png")

static func structure(host: Node3D) -> MeshInstance3D:
	var hall=new()
	hall.retaining_shell()
	hall.stairhead()
	hall.public_stair()
	hall.stair_edges()
	hall.ribs()
	hall.mount(host,"LandingAndVault",1,0.)
	var street=new()
	street.north_entrance()
	street.mount(host,"NorthEntrance",1,75.)
	var faces=new()
	faces.ceramics()
	faces.west_services()
	faces.mount(host,"LineSeven",1,0.)
	for west in [false,true]:
		var bore=new()
		bore.tunnel(west)
		var shell=bore.mount(host,"DepartureBore" if west else "ApproachBore",1,0.)
		if west: fit_bore(shell)
	var leaf=new()
	leaf.rolling_gate()
	return leaf.mount(host,"ClosedBay",1,0.)

func surface(finish: int) -> StandardMaterial3D:
	if finish<OPAL: return super.surface(finish)
	var mat=super.surface(PAINT)
	match finish:
		OPAL,BLACK:
			mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		INSPECTION_GLASS:
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.albedo_color=Color(.89,1.,.97,.18)
			mat.roughness=.106
		MOSAIC:
			mat.albedo_texture=DAWN
			mat.texture_repeat=false
			mat.roughness=.32
			mat.emission_enabled=true
			mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
			mat.emission_texture=DAWN
			mat.emission=Color("ffecd2")
			mat.emission_energy_multiplier=.34
			mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		STONE:
			mat.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
			mat.albedo_color=Color(1.72,1.74,1.76)
			mat.uv1_triplanar=true; mat.uv1_scale=Vector3.ONE*.64
			mat.roughness=.82
	return mat

func retaining_shell():
	# The native track and wall are split between four separate mesh
	# sections. Behind their seams run a continuous invert and retaining
	# slab, lapped into BOTH tunnels and the service ramp. The faces on
	# the platform and rails stay at their original elevations.
	var bed=Color("0c1415")
	box(Vector3(38.694,-11.672,-80.344),Vector3(66.742,.331,6.824),bed,BLACK)
	box(Vector3(38.694,-8.426,-83.592),Vector3(66.742,6.72,.258),bed,BLACK)
	box(Vector3(40.977,-7.922,-70.033),Vector3(59.925,5.17,.17),bed,BLACK)
	# Turn down the lip under the maintenance landing instead of leaving
	# an open wedge beneath the long slope.
	box(Vector3(70.283,-10.898,-78.694),Vector3(1.251,1.264,1.226),DARK,IRON)
	var a=Vector3(70.77,-10.774,-78.72)
	var b=Vector3(75.909,-12.054,-78.72)
	box((a+b)*.5,Vector3((b-a).length(),1.172,1.157),DARK,IRON,Basis(Vector3.BACK,atan2(b.y-a.y,b.x-a.x)))

func stairhead():
	# The outer end of the stairwell used to be open between the stair
	# side and the running rails. Return the masonry all the way to track bed.
	box(Vector3(6.254,-8.356,-77.972),Vector3(.42,6.48,2.014),DARK,STONE)
	box(Vector3(8.875,-8.319,-76.553),Vector3(5.192,6.44,.954),LIMESTONE,STONE)
	box(Vector3(11.274,-8.29,-70.733),Vector3(.311,6.41,1.138),LIMESTONE,STONE)
	# Seat two cast jambs precisely outside the lower stair opening.
	for side in [-1.,1.]:
		var at=Vector3(11.448,FLOOR,-73.615+2.529*side)
		soft(at+Vector3.UP*2.34,Vector3(.461,4.711,.488),.051,LIMESTONE,STONE)
		box(at+Vector3(.227,2.29,0),Vector3(.033,4.623,.271),GREEN,GLAZE)
		for y in [.142,1.081,3.773,4.496]:
			box(at+Vector3.UP*y,Vector3(.515,.118,.532),MINT,IRON)
			box(at+Vector3.UP*(y-.062),Vector3(.535,.025,.552),STRAW,COPPER)
		box(at+Vector3(0,.118,0),Vector3(.545,.236,.571),DARK,IRON)
		var bar=at+Vector3(.254,2.178,0)
		box(bar,Vector3(.089,1.643,.167),DARK,IRON)
		box(bar+Vector3.RIGHT*.046,Vector3(.064,1.504,.111),Color("ffd89e"),OPAL)
	var lintel=Vector3(11.298,-6.028,-73.614)
	box(lintel,Vector3(.471,.97,5.338),LIMESTONE,STONE)
	box(lintel+Vector3(.095,-.926,0),Vector3(.643,.886,4.731),GREEN)
	for h in [-.448,.448]:
		box(lintel+Vector3(.094,h-.923,0),Vector3(.688,.068,4.777),STRAW,COPPER)
	box(lintel+Vector3(.294,-1.412,0),Vector3(.129,.036,3.55),LIGHT,OPAL)
	box(Vector3(8.822,-8.092,-77.083),Vector3(2.029,.412,.151),GREEN)
	for side in [-1.,1.]:
		box(Vector3(8.822,-8.092+side*.198,-77.162),Vector3(2.033,.028,.028),STRAW)
	# A tile bed under the first landing protects the trim at the stair join.
	box(Vector3(9.106,-10.21,-77.829),Vector3(5.636,.182,1.757),DARK,STONE)

func public_stair():
	# Two continuous handrails with short level returns at both landings;
	# anchor them to the cheek, never to the middle of a tread.
	for side in [-1.,1.]:
		var z=-73.615+2.151*side
		var a=Vector3(3.047,-4.981,z)
		var b=Vector3(9.972,-9.146,z)
		var tangent=(b-a).normalized()
		var c=a-Vector3.RIGHT*.431
		var d=b+Vector3.RIGHT*.741
		for h in [0.,-.287]:
			var off=Vector3.UP*h
			var path=PackedVector3Array([c+Vector3(0,0,.123*side),c,c+Vector3.RIGHT*.288,a+Vector3.UP*.012,a+tangent*.178,
				b-tangent*.176,b+Vector3.DOWN*.012,d-Vector3.RIGHT*.085,d,d+Vector3(0,0,.123*side)])
			for j in path.size(): path[j]+=off
			sweep(path,.035 if h==0. else .024,Color("d4ba84") if h==0. else MINT,METAL,10)
		for i in 8:
			var p=a.lerp(b,i/7.)-Vector3.UP*.142
			var foot=p+Vector3(0,0,.119*side)
			box(foot,Vector3(.128,.481,.037),DARK,IRON)
			box(p,Vector3(.052,.358,.052),GREEN)
			for y in [-.114,.09]:
				var up=Vector3.UP*y
				rod(foot+up,p+up,.027,MINT,ZINC,8)
	# Service cupboard at the end of the rail. Its frame returns over
	# both cut edges of the original stair wall.
	var at=Vector3(6.49,FLOOR+1.354,-77.894)
	box(at,Vector3(.123,2.731,1.201),DARK,IRON)
	box(at+Vector3.RIGHT*.059,Vector3(.071,2.551,1.019),MINT,IRON)
	var face=at+Vector3.RIGHT*.095
	for i in 12:
		box(face+Vector3(0,-.973+.049*i,0),Vector3(.026,.027,.666),MINT,ZINC)
	for z in [-.701,.701]:
		var post=Vector3(6.512,FLOOR+2.355,-77.897+z)
		box(post,Vector3(.233,4.717,.205),GREEN)
		for y in [-1.925,-.881,.518]:
			box(post+Vector3.UP*y,Vector3(.248,.058,.237),STRAW,COPPER)
	box(face+Vector3(0,.513,0),Vector3(.029,.278,.91),DARK)
	box(face+Vector3(0,-.24,-.366),Vector3(.083,.207,.037),LIMESTONE,METAL)
	box(at+Vector3(.039,1.728,0),Vector3(.276,.161,1.14),DARK,IRON)
	box(at+Vector3(.084,1.636,0),Vector3(.147,.044,.993),Color("ffcb86"),OPAL)

# The three flights have two different goings. Wrap an angle over the
# measured leading edge rather than drawing a floor grid down the risers.
func stair_edges():
	var lower=Vector3(9.96548,FLOOR,-73.615)
	var upper=Vector3(-11.223,-5.88637,-71.18994)
	var gallery=Vector3(-28.6,-9.305532,-74.)
	# Stairs and St_03 meet edge to edge, short of PlatformBed. Lap the
	# full toe joint from below, 6 mm clear of the finished landing.
	box(lower+Vector3.DOWN*.096,Vector3(.48,.18,4.98),DARK,STONE)
	edge_flight(lower,30,.237687,4.19002/30.,4.561,0.)
	edge_flight(upper,41,.237682,5.72638/41.,4.726,PI*.5)
	edge_flight(gallery,24,.5,3.419162/24.,2.795,PI)

func edge_flight(at: Vector3,count_steps: int,going: float,rise: float,width: float,yaw: float):
	var axes=Basis(Vector3.UP,yaw)
	for i in count_steps:
		var edge=at+axes*Vector3(-i*going,(i+1)*rise,0)
		var tint=STRAW if i==0 or i==count_steps-1 else Color("aeaa94")
		box(edge+axes*Vector3(-.024,0,0),Vector3(.055,.009,width),DARK,IRON,axes)
		box(edge+axes*Vector3(-.013,.003,0),Vector3(.025,.007,width),tint,ZINC,axes)
		box(edge+axes*Vector3(.001,-.012,0),Vector3(.007,.029,width),tint,ZINC,axes)
	# Close the triangular cuts at the wall with a continuous stepped
	# plinth. The cap terminates flush with the upper floor.
	var slope=Vector2((count_steps-1)*going,(count_steps-1)*rise)
	var rake=axes*Basis(Vector3.BACK,-slope.angle())
	for side in [-1.,1.]:
		var base=at+axes*Vector3(-slope.x*.5,rise+slope.y*.5,side*(width*.5-.007))
		box(base+Vector3.UP*.036,Vector3(slope.length()+.163,.288,.052),DARK,IRON,rake)
		box(base+Vector3.UP*.181,Vector3(slope.length()+.18,.028,.063),Color("bfaf87"),METAL,rake)

func north_entrance():
	# Keep the original glass, columns and navy public sign. The two
	# printed faces sit between folded brass edges on the existing fascia.
	var head=Vector3(-11.,3.25,-60.3)
	for side in [-1.,1.]:
		box(head+Vector3.UP*(side*.323),Vector3(5.96,.038,.213),STRAW,COPPER)
		box(head+Vector3.RIGHT*(side*2.925),Vector3(.061,.675,.216),GREEN)
		for face in [-1.,1.]:
			var start=1.66 if face>0 else 1.092
			for i in 3:
				var length=2.731-start-i*.139
				box(head+Vector3(side*(start+length*.5),.089-i*.089,face*.097),Vector3(length,.041,.016),STRAW,METAL)
		for z in [-60.3,-65.9]:
			var post=Vector3(-11.+side*2.8,0.,z)
			box(post+Vector3.UP*.145,Vector3(.213,.591,.213),DARK,IRON)
			box(post+Vector3.UP*2.779,Vector3(.196,.381,.188),GREEN)
			for y in [.434,2.623,2.815]:
				box(post+Vector3.UP*y,Vector3(.224,.042,.224),STRAW,COPPER)
			box(post+Vector3.UP*3.448,Vector3(.16,.248,.16),DARK,IRON)
		# Suspended fixture: its previous housing floated half a metre
		# below the glass. The struts stop on the new canopy rail.
		rod(Vector3(-11.+side*.327,3.011,-62.),Vector3(-11.+side*.327,3.548,-62.),.021,MINT,ZINC,8)
	box(Vector3(-11.,3.538,-62.),Vector3(6.113,.073,.084),DARK,IRON)
	box(Vector3(-11.,3.022,-62.),Vector3(1.291,.118,.243),DARK,IRON)
	box(Vector3(-11.,2.959,-62.),Vector3(1.192,.033,.184),LIGHT,OPAL)
	# Centre on the surveyed stair, not the wider (off-axis) canopy.
	for side in [-1.,1.]:
		var x=-11.223+side*2.187
		var a=Vector3(x,-4.879,-71.19)
		var b=Vector3(x,.763,-61.683)
		var end_a=a+Vector3.FORWARD*.368
		var end_b=b+Vector3.BACK*.382
		var inward=Vector3.RIGHT*side*.206
		# The tiled wall stops below the upper balustrade. Return the
		# handrail to the landing instead of bolting it into open air.
		var path=PackedVector3Array([end_a+inward,end_a+inward*.232,end_a,a,a.lerp(b,.023),
				b.lerp(a,.023),b,end_b+Vector3.FORWARD*.092,end_b+Vector3(0,-.027,-.027),
				end_b+Vector3.DOWN*.092,end_b+Vector3.DOWN*.16])
		sweep(path,.037,Color("d4ba84"),METAL,10)
		var shoe=Vector3(x,-.85841,-62.752)
		for foot in [shoe,Vector3(x,-.16,end_b.z)]:
			var top=a.lerp(b,(foot.z-a.z)/(b.z-a.z)) if foot==shoe else path[-1]
			rod(foot,top,.032,MINT,ZINC,12)
			rod(foot,foot+Vector3.UP*.025,.081,DARK,IRON,12)
			rod(foot+Vector3.UP*.025,foot+Vector3.UP*.059,.046,STRAW,COPPER,12)
		for i in 7:
			var p=a.lerp(b,i/8.)
			var at=p-Vector3.UP*.107
			rod(at,p,.025,MINT,ZINC,8)
			rod(at,at+inward,.023,DARK,IRON,8)
			rod(at+inward*.719,at+inward,.079,STRAW,COPPER,12)

func waiting_area():
	# A built-in three-seat settee next to the vending machine. This is
	# event dressing; the full-width false-platform grille still has its
	# original clear drop and the inspection bay is empty on day five.
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3(26.87,FLOOR,-70.772))
	for x in [-1.155,1.155]:
		soft(Vector3(x,.044,.057),Vector3(.23,.084,.571),.033,DARK,IRON)
		box(Vector3(x,.223,.044),Vector3(.122,.396,.25),MINT,IRON)
		for z in [-.19,.306]:
			rod(Vector3(x,.082,z),Vector3(x,.099,z),.023,STRAW,COPPER,10)
	soft(Vector3(0,.36,.061),Vector3(2.876,.122,.547),.062,GREEN,IRON)
	for i in 6:
		soft(Vector3(0,.436,.277-.082*i),Vector3(2.834,.061,.077),.019,Color("ccad85"),WOOD)
	for i in 5:
		var y=.544+i*.106
		soft(Vector3(0,y,-.178-.021*i),Vector3(2.831,.097,.059),.015,Color("c8a277"),WOOD,Basis(Vector3.RIGHT,-.19))
	for x in [-1.405,-.469,.469,1.405]:
		var at=Vector3(x,0.,0.)
		var rail=PackedVector3Array()
		for p in [Vector2(.364,.238),Vector2(.602,.238),Vector2(.653,.219),Vector2(.681,.176),Vector2(.681,-.15),Vector2(.734,-.208),Vector2(1.015,-.273)]:
			rail.append(at+Vector3(0,p.x,p.y))
		sweep(rail,.027,STRAW,COPPER,12)
		box(at+Vector3(0,.707,-.228),Vector3(.061,.727,.053),MINT,IRON,Basis(Vector3.RIGHT,-.202))
	# Fit a return grille to the cradle used by the false platform's
	# high-level batch monitor. It opens again for that earlier event.
	pose=Transform3D.IDENTITY
	box(Vector3(25.88,-6.391,-70.603),Vector3(1.024,.481,.536),DARK,IRON)
	for i in 4:
		box(Vector3(25.88,-6.222-i*.103,-70.872),Vector3(.956,.023,.056),MINT,ZINC)
	box(Vector3(25.88,-6.619,-70.603),Vector3(1.02,.027,.578),STRAW,COPPER)
	# The dispenser's existing face stays on its collision. Close its
	# 850 mm service void with a louvred back and a recessed header.
	pose=Transform3D(Basis(Vector3.UP,PI),Vector3(23.914,FLOOR,-70.2))
	box(Vector3(0,1.141,.419),Vector3(1.434,2.283,.861),DARK,IRON)
	for x in [-.729,.729]:
		for j in 24:
			box(Vector3(x,1.324+j*.031,.396),Vector3(.044,.017,.664),MINT,ZINC)
	box(Vector3(0,2.441,.703),Vector3(1.617,.155,1.472),GREEN)
	box(Vector3(0,2.395,1.467),Vector3(1.533,.022,.063),Color("ffcd84"),OPAL)

func ribs():
	# The transfer concourse shares the original gallery's steel spine.
	# Broad curved haunches set a readable rhythm, not walls across the aisle.
	for z in [-77.266,-72.005]:
		box(Vector3(17.152,-5.562,z),Vector3(11.447,.301,.447),DARK,IRON)
		for side in [-1.,1.]:
			var a=Vector3(11.512,-5.585,z+side*.274)
			rod(a,a+Vector3.RIGHT*11.34,.042,MINT,ZINC,8)
		for x in [13.2,17.2,21.2]:
			var at=Vector3(x,-5.794,z)
			box(at,Vector3(3.601,.125,.383),DARK,IRON)
			for side in [-1.,1.]:
				box(at+Vector3(0,-.073,side*.083),Vector3(3.397,.04,.079),Color("ffe6c1") if z< -75 else Color("ecf4df"),OPAL)
	# Cast rings with a bronze reveal on the inner edge.
	for x in [11.81,16.74,22.49,29.31,37.48,45.5,53.52,61.49,69.79]:
		for side in [-1.,1.]:
			var prev=Vector3(x,-5.664,-74.54)
			for j in range(1,10):
				var a=1.34*j/9.
				var next=Vector3(x,-5.664-1.32*(1.-cos(a)),-74.54+side*3.945*sin(a))
				var d=next-prev
				var rot=Basis(Vector3.RIGHT,-atan2(d.y*side,d.z*side))
				var mid=(prev+next)*.5
				box(mid,Vector3(.362,.318,d.length()+.031),MINT,IRON,rot)
				box(mid-rot.y*.17,Vector3(.415,.061,d.length()+.018),GREEN,PAINT,rot)
				box(mid-rot.y*.205,Vector3(.097,.018,d.length()+.016),STRAW,COPPER,rot)
				prev=next
			# The track-side corbel seats above the illuminated diagram,
			# not across the station names or the direction blind.
			var seat=.109 if side<0 else .232
			var socket=prev+Vector3(0,.056 if side<0 else -.051,.133*side)
			box(socket,Vector3(.58,seat*2.+.009,.58),DARK,IRON)
			box(socket+Vector3.DOWN*seat,Vector3(.626,.09,.642),LIMESTONE,STONE)
			box(socket+Vector3.DOWN*(seat+.056),Vector3(.437,.04,.398),Color("ffdb9e"),OPAL)
	# Leave the high monitor cradle at X 25.88 clear in the earlier event.
	for span in [[-78.536,11.09,70.711],[-70.602,11.09,25.369],[-70.602,26.394,70.711]]:
		var z=span[0]; var width=span[2]-span[1]; var x=(span[2]+span[1])*.5
		box(Vector3(x,-5.963,z),Vector3(width,1.183,.516),GREEN,IRON)
		box(Vector3(x,-6.567,z),Vector3(width,.082,.557),DARK)
		box(Vector3(x,-6.615,z),Vector3(width,.027,.578),STRAW,COPPER)
		for y in [-6.383,-6.156]:
			box(Vector3(x,y,z),Vector3(width,.073,.555),MINT,ZINC)
	box(Vector3(25.883,-5.764,-70.602),Vector3(1.034,.77,.527),DARK,IRON)
	for i in 6:
		box(Vector3(25.883,-6.081+i*.118,-70.865),Vector3(.957,.024,.055),MINT,ZINC)
	# Match the height, depth and edge profile of the gallery from the
	# first pilaster. A stone plinth and a metal toe meet the terrazzo.
	var run=Vector3(41.071,FLOOR,-70.226)
	box(run+Vector3.UP*.078,Vector3(59.19,.161,.099),DARK,IRON)
	box(run+Vector3(0,.018,-.041),Vector3(59.19,.042,.048),MINT,ZINC)
	for level in [.32,3.16]:
		var at=Vector3(20.332,FLOOR+level,-70.18455)
		box(at+Vector3.FORWARD*.047,Vector3(17.696,.268,.101),Color("12544e"))
		for side in [-1.,1.]:
			box(at+Vector3(0,side*.137,-.099),Vector3(17.696,.034,.022),Color("93918a"),ZINC)
		box(at+Vector3(0,-.064,-.101),Vector3(17.696,.043,.016),Color("efb446"))
	# Narrow folded corner beads cover the cut vertical edges of the
	# column without passing through its four existing cast collars.
	for dx in [-.412,.412]:
		for dz in [-.387,.387]:
			for ends in [Vector2(.362,.781),Vector2(1.121,2.679),Vector2(3.017,4.117)]:
				var seam=PIER+Vector3(dx,(ends.x+ends.y)*.5,dz)
				box(seam,Vector3(.029,ends.y-ends.x,.029),Color("b0a68a"),METAL)
	for x in [11.837,16.741,22.493]:
		var pilaster=Vector3(x,-7.741,-70.348)
		box(pilaster,Vector3(.343,4.68,.352),LIMESTONE,STONE)
		for y in [-9.936,-9.027,-7.131,-6.656]:
			box(Vector3(x,y,-70.372),Vector3(.419,.137,.411),DARK,IRON)
			box(Vector3(x,y+.062,-70.372),Vector3(.443,.022,.451),STRAW,COPPER)

func ceramics():
	# An original river crossing, split into fired, slightly recessed
	# ceramic panels. Real joints and a stepped surround catch grazing light.
	var center=Vector3(14.276,-8.299,-70.236)
	var width=4.174
	box(center,Vector3(width+.239,width*.5+.239,.132),DARK,IRON)
	box(center+Vector3.FORWARD*.066,Vector3(width+.164,width*.5+.164,.037),STRAW,COPPER)
	box(center+Vector3.FORWARD*.087,Vector3(width+.089,width*.5+.089,.022),IVORY,GLAZE)
	use(MOSAIC)
	for i in 12:
		for j in 6:
			var k=count
			for v in [Vector2(0,1),Vector2.ZERO,Vector2(1,0),Vector2.ONE]:
				var uv=(Vector2(i,j)+v)/Vector2(12.,6.)
				tool.set_uv(uv)
				var p=Vector3((.5-uv.x)*width,(.5-uv.y)*width*.5,-.102)+Vector3(v.x-.5,v.y-.5,0)*.0034
				point(center+p,Vector3.FORWARD,Color.WHITE)
			tri(k,k+1,k+2); tri(k,k+2,k+3)
	for side in [-1.,1.]:
		box(center+Vector3(0,side*1.141,-.119),Vector3(width+.259,.069,.142),DARK,IRON)
		box(center+Vector3(side*2.182,0,-.106),Vector3(.054,2.289,.088),MINT,ZINC)
	box(center+Vector3(0,1.1,-.154),Vector3(3.975,.018,.056),LIGHT,OPAL)
	for x in NAMES:
		var at=Vector3(x,-8.065,-83.402)
		box(at,Vector3(5.91,1.994,.06),DARK,IRON)
		box(at+Vector3.BACK*.037,Vector3(5.785,1.847,.035),LIMESTONE)
		box(at+Vector3.BACK*.062,Vector3(5.676,1.746,.026),GREEN)
		for y in [-.961,.961]:
			box(at+Vector3(0,y,.059),Vector3(5.941,.062,.089),MINT,ZINC)
		box(at+Vector3(0,.891,.084),Vector3(5.59,.036,.044),Color("ffe4ba"),OPAL)
	# Continuous protective rail and cable trays on the track side. The
	# outer edge is behind the swept train, including the moving leaf.
	for y in [-10.195,-10.035,-6.65]:
		var base=Vector3(6.434,y,-83.358)
		rod(base,base+Vector3.RIGHT*64.284,.049,DARK,IRON,8)
	for i in 17:
		var x=6.556+i*3.984
		for y in [-10.131,-6.646]:
			box(Vector3(x,y,-83.346),Vector3(.101,.38,.146),MINT,ZINC)
	for x in [10.17,28.46,36.98,58.26]:
		var at=Vector3(x,-7.88,-83.367)
		box(at,Vector3(.19,2.413,.075),DARK,IRON)
		box(at+Vector3.BACK*.057,Vector3(.075,2.302,.052),Color("e3ead4"),OPAL)

func west_services():
	# Use the existing service lintel, not the moving access panel below.
	pose=RETURN_END
	box(RESTRICTED+Vector3.FORWARD*.048,Vector3(1.263,.565,.084),DARK,IRON)
	box(RESTRICTED+Vector3.FORWARD*.012,Vector3(1.195,.508,.017),MINT,ZINC)
	# A recessed hose reel, isolation valve and lower locker beside door 09.
	# Only the bezel, handles and inspection window stand proud of the wall.
	var red=Color("d4372c")
	var cabinet=Vector3(0,1.089,.041)
	casting(cabinet,Vector3(.833,1.891,.117),.021,ZINC,MINT)
	box(cabinet+Vector3.BACK*.06,Vector3(.786,1.847,.012),DARK,RUBBER)
	for leaf in [Vector2(.501,.624),Vector2(1.414,1.175)]:
		casting(Vector3(0,leaf.x,.109),Vector3(.758,leaf.y,.008),.009,PAINT,red)
		for y in [-1,1]:
			var hinge=Vector3(-.368,leaf.x+y*leaf.y*.365,.121)
			rod(hinge-Vector3.UP*.037,hinge+Vector3.UP*.037,.012,MINT,ZINC,10)
		var lock=Vector3(.326,leaf.x,.113)
		rod(lock,lock+Vector3.BACK*.018,.025,LIMESTONE,ZINC,16)
		box(lock+Vector3.BACK*.019,Vector3(.006,.026,.003),INK,RUBBER)
	var reel=Vector3(-.014,1.267,.122)
	casting(reel,Vector3(.613,.701,.018),.024,ZINC,MINT)
	casting(reel+Vector3.BACK*.012,Vector3(.592,.678,.009),.016,RUBBER,Color("172329"))
	var axis=reel+Vector3(-.015,.049,.037)
	# One continuous canvas hose unwinds from the hub into the coupling.
	var hose=PackedVector3Array()
	for j in 193:
		var a=j*TAU/32.-PI*.5
		var radius=.078+.159*j/192.
		hose.append(axis+Vector3(cos(a),sin(a),0)*radius)
	hose.append(axis+Vector3(.156,-.237,0))
	sweep(hose,.013,Color("bfab88"),PAINT,8)
	rod(axis,axis+Vector3.BACK*.024,.074,red,PAINT,20)
	rod(axis+Vector3.BACK*.024,axis+Vector3.BACK*.031,.029,LIMESTONE,ZINC,16)
	for j in 4:
		var r=Vector3(cos(TAU*j/4.+.778),sin(TAU*j/4.+.778),0)
		rod(axis+Vector3.BACK*.019+r*.058,axis+Vector3.BACK*.019+r*.251,.011,red,PAINT,8)
	var pipe=reel+Vector3(.263,-.291,.04)
	rod(pipe,pipe-Vector3.RIGHT*.323,.021,MINT,ZINC,12)
	rod(pipe,pipe+Vector3.UP*.219,.022,red,PAINT,12)
	rod(pipe,pipe-Vector3.UP*.052,.025,red,PAINT,12)
	for x in [-.096,-.043]:
		var collar=pipe+Vector3.RIGHT*x
		rod(collar,collar+Vector3.RIGHT*.021,.036,BRASS,COPPER,12)
	box(reel+Vector3.BACK*.082,Vector3(.592,.679,.006),Color.WHITE,INSPECTION_GLASS)
	for side in [-1.,1.]:
		box(reel+Vector3(.295*side,0,.05),Vector3(.014,.699,.074),red,PAINT)
		box(reel+Vector3(0,.342*side,.05),Vector3(.588,.015,.074),red,PAINT)
	for j in 4:
		box(Vector3(0,.311+j*.047,.119),Vector3(.427,.02,.015),DARK,RUBBER)
	# Long intake and caged luminaire; leave the corner and floor unblocked.
	var vent=Vector3(2.496,2.557,.038)
	box(vent,Vector3(2.127,.787,.098),MINT,ZINC)
	box(vent+Vector3.BACK*.052,Vector3(2.032,.714,.025),INK,RUBBER)
	for i in 11:
		box(vent+Vector3(0,(i-5)*.061,.088),Vector3(2.015,.019,.066),MINT,ZINC,Basis(Vector3.RIGHT,.417))
	for x in [-.52,.52]:
		box(vent+Vector3(x,0,.115),Vector3(.031,.726,.039),MINT,ZINC)
	box(Vector3(.42,2.671,.064),Vector3(1.652,.175,.151),DARK,IRON)
	box(Vector3(.42,2.66,.146),Vector3(1.551,.109,.052),Color("e5eedd"),OPAL)
	for x in [-.21,.42,1.05]:
		box(Vector3(x,2.66,.17),Vector3(.026,.173,.019),MINT,ZINC)
	pose=Transform3D.IDENTITY

func tunnel(west: bool):
	# The old 200 m cap is outside the underground lens. Overlap the
	# original tube on all four sides, and terminate in darkness INSIDE
	# B10_SIGHT, beyond the front of the car after its full 42 m run.
	var mouth=MOUTH_X if west else 6.52
	var direction=1. if west else -1.
	var end=BORE_X.y if west else BORE_X.x
	var center=(mouth+end)*.5
	var span=absf(end-mouth)+.91
	var void_color=Color("05070a")
	# Only the approach passes under the -5.886 m concourse. Seat the
	# ribs against its native -6.273 m soffit; keep the invert and rails fixed.
	var drop=0. if west else .90
	var wall_y=-8.38-drop*.5
	var wall_height=6.676-drop
	box(Vector3(end,wall_y,-80.979),Vector3(.582,6.945 if west else wall_height,6.203),void_color,BLACK)
	box(Vector3(center,wall_y,-83.608),Vector3(span,wall_height,.222),void_color,BLACK)
	# Recess the inside return behind the jamb instead of running the
	# overlap through the service door on either platform end.
	var inner=70.93 if west else 6.28
	box(Vector3((inner+end)*.5,wall_y,-77.885),Vector3(absf(end-inner),wall_height,.222),void_color,BLACK)
	for y in [-11.698,-5.204-drop]:
		box(Vector3(center,y,-80.836),Vector3(span,.221,5.951),void_color,BLACK)
	if not west:
		# Overlap the step up to the platform vault behind the east header.
		box(Vector3(6.57,-5.67,-80.836),Vector3(.81,1.14,5.951),void_color,BLACK)
	cast_throat(end,direction)
	# The lining deepens in the direction of travel. Clear the service
	# landing, the roof and the coach's side windows.
	var lamp_y=-6.295 if west else -6.70
	for i in (10 if west else 8):
		var x=mouth+direction*(2.19+RIB_PITCH*i)
		var value=maxf(.025,1.-i*.112)
		var tint=DARK*value
		box(Vector3(x,-5.53-drop,-80.994),Vector3(.343,.313,5.291),tint,IRON)
		# The platform-side illuminators sit proud of their posts.
		# Recess the outer lenses to clear the measured roof shoulder.
		for z in [-83.322,-78.381]:
			if west and z> -79 and x<81.: continue
			box(Vector3(x,-8.415-drop*.5,z),Vector3(.284,6.18-drop,.098),tint,IRON)
			box(Vector3(x,lamp_y,z),Vector3(.354,.149,.102),MINT*value,ZINC)
			if i%2==0:
				var at=Vector3(x,lamp_y,z+(.052 if z< -81. else -.052))
				box(at,Vector3(.179,.092,.022),Color("ffd69e")*value,OPAL)
	if west:
		departure_hardware()
		# Bolt the access panels to the liner, behind the four existing
		# amber reflectors and clear of the narrow maintenance ledge.
		for i in 8:
			var at=Vector3(72.228+i*2.04,-8.636,-78.218)
			var shade=1.-.083*i
			box(at,Vector3(2.036,5.69,.091),MINT*shade,IRON)
			box(at+Vector3(-1.,0,-.055),Vector3(.064,5.69,.046),DARK*shade,IRON)
			for y in [-1.98,.917,1.821]:
				box(at+Vector3(0,y,-.066),Vector3(2.04,.049,.054),MINT*shade,ZINC)
				box(at+Vector3(-1.,y,-.068),Vector3(.119,.142,.071),DARK*shade,IRON)
	else:
		# Stop signal seen down the opposite approach.
		var stop_head=Vector3(3.361,-7.61,-78.817)
		rod(stop_head+Vector3.UP*.33,stop_head+Vector3.UP*(2.28-drop),.048,DARK,IRON)
		box(stop_head,Vector3(.279,.846,.419),DARK,IRON)
		for i in [-1,0,1]:
			var p=stop_head+Vector3(.143,.246*i,0)
			rod(p,p+Vector3.RIGHT*.017,.106,Color("ff5636") if i==1 else INK,OPAL,18)
			box(p+Vector3(.084,.119,0),Vector3(.194,.036,.256),DARK,IRON)

static func lens_at(i: int) -> Vector3:
	return (FIRST_LAMP if i%2==0 else LEDGE_LAMP)+Vector3.RIGHT*(i-i%2)*RIB_PITCH

static func fit_bore(shell: MeshInstance3D):
	# A short throw from the actual lamp, not a row of lights buried
	# behind the retaining wall. Let the train move through the pools.
	for i in LAMP_COUNT:
		var outer=i%2==0
		var spill=OmniLight3D.new()
		spill.name="InspectionLamp%d"%i
		spill.position=lens_at(i)+Vector3.BACK*(.15 if outer else -.21)
		spill.light_color=AMBER if outer else OPAL_GREEN
		spill.light_energy=.43 if outer else .73
		spill.light_specular=.26
		spill.omni_attenuation=1.12
		spill.omni_range=2.86 if outer else 3.64
		spill.distance_fade_enabled=true
		spill.distance_fade_begin=14.
		spill.distance_fade_length=5.
		shell.add_child(spill)
	# Three openings behind the last run of mullions look into a closed
	# gallery. The panorama has its own depth, not a second moving station.
	var pane=MeshInstance3D.new()
	pane.name="ShutteredGallery"
	pane.mesh=QuadMesh.new()
	pane.mesh.size=Vector2(3.*RIB_PITCH,2.14)
	pane.rotation.y=PI
	pane.position=Vector3(lens_at(6).x,-8.48,-78.275)
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var room=ShaderMaterial.new()
	room.shader=preload("res://shaders/bore_gallery.gdshader")
	room.set_shader_parameter("hall",preload("res://assets/fieldwork/opposite_track.png"))
	pane.material_override=room
	shell.add_child(pane)

func departure_hardware():
	# Wrap the three headers down the close wall. Keep every lip behind
	# Z=-83.27 and every ledge fitting behind Z=-78.53 on the other side.
	for i in 3:
		var post=Vector3(MOUTH_X+.206+.69*i,-8.47,-83.337)
		box(post,Vector3(.344,5.86,.061),DARK,IRON)
		box(post+Vector3.BACK*.034,Vector3(.245,5.86,.013),MINT.darkened(.21*i),ZINC)
		if i==0:
			for j in 11:
				if j in [5,6]: continue # Recess for the first amber lamp.
				var band=post+Vector3(0,(j-5)*.248,.046)
				box(band,Vector3(.263,.109,.012),STRAW,OPAL,Basis(Vector3.BACK,.41))
	# The cable tray stops at the glazed return. The fall in the cable
	# between clips gives a second depth cue below the horizontal bars.
	var end=FIRST_LAMP.x+4.5*RIB_PITCH
	for i in 8:
		var a=Vector3(end-(8-i)*2.04,-8.834,-78.387)
		var b=a+Vector3.RIGHT*2.04
		box(a+Vector3.BACK*.042,Vector3(.076,.48,.229),MINT,ZINC)
		for y in [.086,.171]:
			rod(a+Vector3.UP*y,b+Vector3.UP*y,.033,DARK,IRON,8)
		var middle=a+Vector3(1.02,-.107-.036*(i%3),-.029)
		rod(a,middle,.026,STRAW.darkened(.46),PAINT,8)
		rod(middle,b,.026,STRAW.darkened(.46),PAINT,8)
		if i in [2,4]:
			var relay=a+Vector3(.63,.534,.046)
			box(relay+Vector3.BACK*.02,Vector3(.624,.813,.187),DARK,IRON)
			box(relay+Vector3.FORWARD*.082,Vector3(.58,.761,.026),MINT,IRON)
			for j in 5:
				box(relay+Vector3(0,.268-j*.058,-.103),Vector3(.431,.022,.027),INK,BLACK)
			box(relay+Vector3(-.176,-.206,-.103),Vector3(.128,.051,.022),STRAW,OPAL)
	for y in [-9.55,-7.41]:
		box(Vector3(lens_at(6).x,y,-78.338),Vector3(RIB_PITCH*3.,.117,.146),DARK,IRON)
	for i in LAMP_COUNT:
		var outer=i%2==0
		var at=lens_at(i)
		var face=Vector3.BACK if outer else Vector3.FORWARD
		var width=.406 if outer else .918
		if not outer:
			for side in [-1,1]:
				box(at+Vector3(side*.386,0,.113),Vector3(.076,.156,.114),DARK,IRON)
		box(at-face*.04,Vector3(width+.164,.247,.071),DARK,IRON)
		box(at-face*.011,Vector3(width+.083,.183,.02),MINT,ZINC)
		box(at,Vector3(width,.106,.018),AMBER if outer else OPAL_GREEN,OPAL)
		for j in [-1,0,1]:
			box(at+face*.013+Vector3.RIGHT*(j*width*.39),Vector3(.018,.176,.019),DARK,IRON)

# Leave the rectangular loading gauge only after the 42 m run. Three
# full-depth iron rings catch the very last work lamp. No bright cut
# railheads, flat painted sky or camera-facing cap down the line.
func cast_throat(end: float,direction: float):
	for i in 3:
		var x=end-direction*(RING_SETBACK-3.08*i)
		var radius=2.125-.16*i
		var center=Vector3(x,-8.653,-81.148)
		var tint=Color("29302e").darkened(.32*i)
		var offset=Vector3.LEFT*.17*direction
		for side in [-1.,1.]:
			var bottom=center+Vector3(0,-1.443,side*radius)
			box(bottom,Vector3(.283,2.93,.279),tint,BLACK)
			box(bottom+offset,Vector3(.066,2.915,.092),tint.lightened(.065*(1.-.41*i)),BLACK)
			for j in 9:
				var angle=(j+.5)*PI/18.
				var rot=Basis(Vector3.RIGHT,angle*side)
				var p=center+rot.y*radius
				var length=.175*radius
				box(p,Vector3(.284,.281,length+.024),tint,BLACK,rot)
				var glint=Color("675038").lerp(tint,angle*.62).darkened(i*.42)
				box(p+offset,Vector3(.065,.094,length-.004),glint,BLACK,rot)
		var crown=center+Vector3.UP*(radius-.155)
		box(crown,Vector3(.465,.196,.56),DARK,IRON)
		box(crown+offset+Vector3.DOWN*.087,Vector3(.204,.083,.35),Color("ffbc66").darkened(.425*i),OPAL)

func end_lamps(skin: Node3D,axis_z: float):
	# The waist below each end pane lies at X=±11.631. Keep the bezel
	# inside the original 11.695 m half-length, even during a train change.
	for direction in [-1.,1.]:
		var face=Basis(Vector3.FORWARD,PI*.5*direction)
		var lens=Color("ffe6bd") if direction>0. else Color("ff3023")
		for side in [-1,1]:
			var at=Vector3(direction*11.626,.846,axis_z+side*1.21)
			turn(at,[Vector2(.155,0),Vector2(.155,.023),Vector2(.136,.043),Vector2(.107,.043)],MINT,ZINC,20,face)
			turn(at,[Vector2(.11,.041),Vector2(.099,.055),Vector2(.072,.063),Vector2(0,.063)],lens,OPAL,20,face)
		# One pool per end, facing away from the cabin. Pick out the rail
		# heads and portal cheeks without throwing shadows through the seats.
		var beam=SpotLight3D.new()
		beam.name="Headlight" if direction>0. else "TailLight"
		beam.position=Vector3(direction*11.694,.846,axis_z)
		beam.rotation=Vector3(-.22,-direction*PI*.5,0)
		beam.light_color=lens
		beam.light_energy=2.1 if direction>0. else .59
		beam.light_specular=.36
		beam.spot_range=8.2 if direction>0. else 5.14
		beam.spot_angle=39.
		beam.distance_fade_enabled=true
		beam.distance_fade_begin=23.
		beam.distance_fade_length=8.
		skin.add_child(beam)

func rolling_stock():
	# 07 enamel is fitted to the moving coach, clear of each pocket
	# and of the reinforced service ledge. Origin: central door seam
	# at sill height, on the actual outside face of the steel skin.
	var opal=Color("f5deb0")
	for span in [Vector2(-11.469,-10.721),Vector2(-9.777,-7.891),Vector2(-6.09,-.902),
			Vector2(.902,6.099),Vector2(7.902,11.474)]:
		var width=span.y-span.x
		var x=(span.x+span.y)*.5
		box(Vector3(x,.696,.003),Vector3(width,.309,.018),GREEN,IRON)
		box(Vector3(x,.885,.003),Vector3(width,.054,.018),STRAW)
		box(Vector3(x,.501,.004),Vector3(width,.023,.018),MINT,ZINC)
		box(Vector3(x,.585,.014),Vector3(width,.017,.009),STRAW)
		for j in 3:
			box(Vector3(x,.12+j*.119,.005),Vector3(width,.025,.018),MINT,ZINC)
	# The line emblem: a sun over two rails, in a brass ring.
	for side in [-1,1]:
		var at=Vector3(side*3.52,.717,.019)
		turn(at,[Vector2(.209,-.014),Vector2(.209,.008),Vector2(.201,.017),Vector2(0,.017)],STRAW,PAINT,40,FACE)
		turn(at,[Vector2(.177,.017),Vector2(.177,.021),Vector2(0,.021)],GREEN,PAINT,40,FACE)
		var disc=at+Vector3(0,.063,.022)
		turn(disc,[Vector2(.051,0),Vector2(.051,.005),Vector2(0,.005)],opal,PAINT,24,FACE)
		for signum in [-1,1]:
			box(at+Vector3(.048*signum,-.049,.026),Vector3(.026,.172,.008),opal,PAINT,Basis(Vector3.BACK,.419*signum))
			for j in 3:
				box(at+Vector3(.414*signum,.052-.043*j,0),Vector3(.343-j*.076,.019,.012),STRAW)
		box(at+Vector3(0,-.035,.026),Vector3(.254,.022,.008),opal)
	box(Vector3(0,2.694,.008),Vector3(22.964,.181,.022),GREEN,IRON)
	box(Vector3(0,2.815,.01),Vector3(22.96,.026,.024),STRAW)
	for x in [-6.985,0.,7.001]:
		for side in [-1,1]:
			box(Vector3(x+.895*side,1.238,.021),Vector3(.061,2.48,.053),DARK,IRON)
		box(Vector3(x,2.496,.027),Vector3(1.856,.066,.061),DARK,IRON)
		if x==0.: continue
		box(Vector3(x,2.607,.029),Vector3(.783,.111,.057),MINT,ZINC)
		for j in 12:
			box(Vector3(x+(j-5.5)*.056,2.607,.055),Vector3(.023,.076,.013),DARK)
	var sign=Vector3(0,2.724,.028)
	casting(sign,Vector3(2.27,.437,.079),.061,ZINC)
	casting(sign+Vector3.BACK*.034,Vector3(2.20,.38,.027),.048,RUBBER)
	box(sign+Vector3(-.877,0,.048),Vector3(.38,.339,.008),STRAW,OPAL)
	for side in [-1,1]:
		box(sign+Vector3(side*1.279,0,.007),Vector3(.21,.116,.052),DARK)
		box(sign+Vector3(side*1.279,0,.033),Vector3(.177,.078,.015),opal,OPAL)

func rolling_gate():
	# Full-depth rolled steel substitutes for the idle bay's end wall.
	var at=GATE
	box(at,Vector3(.164,4.71,8.491),DARK,IRON)
	for i in 39:
		box(at+Vector3(0,(i-19)*.117,0),Vector3(.183,.109,8.46),MINT,IRON)
	for i in [-1,1]:
		box(at+Vector3(0,0,4.169*i),Vector3(.337,4.72,.182),GREEN,IRON)
		box(at+Vector3(0,1.954*i,0),Vector3(.211,.088,8.465),STRAW)
