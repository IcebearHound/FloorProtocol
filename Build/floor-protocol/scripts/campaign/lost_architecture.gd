extends "res://scripts/campaign/residential_mesh.gd"
## One instanced bay per location. The two ends meet exactly, including
## masonry joints, overhead wires and the pitch of the stair rail.
const Path=preload("res://scripts/campaign/lost_stride.gd")
const LIT=5
const WALL=6
const WET=7
const CONCRETE=preload("res://assets/library/residential_surfaces/Concrete033_2K_Color.jpg")
const PLASTER=preload("res://assets/fieldwork/rain_limewash.png")
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const JADE=Color("46605a")
const RUST=Color("99412e")
const STEEL=Color("828883")
const ASH=Color("343937")
const SOOT=Color("171d1e")
const BONE=Color("d4c8ac")
const CORD=Color("bc2718")
const SIGNAL=Color("ff5530")
const ICE=Color("c4efe1")
const H=Path.RISE*8.
const STEP=Path.GOING
const L=Path.FLIGHT
const Z=-Path.STOP
const ORANGE=Color("ffb859")

func surface(finish: int) -> StandardMaterial3D:
	if finish==LIT:
		var lit=StandardMaterial3D.new()
		lit.vertex_color_use_as_albedo=true
		lit.vertex_color_is_srgb=true
		lit.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		return lit
	var m=super.surface(PAINT if finish in [WALL,WET] else finish)
	if finish in [WALL,WET,METAL]:
		m.albedo_texture=PLASTER if finish==WALL else ZINC if finish==METAL else CONCRETE
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE*(.65 if finish==WALL else .46)
		m.albedo_color=Color(1.56,1.55,1.55)
		m.metallic=.32 if finish==METAL else 0.
		m.roughness=.81 if finish==WALL else .49 if finish==METAL else .23
	return m

func flight():
	var banister=Color("622819")
	var tile=Color("63746c")
	var slope=Basis(Vector3.RIGHT,atan2(H,Path.RUN))
	var pitch=Vector3(0,H,-Path.RUN)
	box(Vector3(1.29,H*1.22,-L*.5),Vector3(.16,6.24,L),BONE,WALL)
	box(Vector3(-1.54,H*1.22,-L*.5),Vector3(.14,6.24,L),ASH,WALL)
	box(pitch*.5+Vector3.UP*3.15,Vector3(3.,.19,pitch.length()+.07),Color("887c70"),WALL,slope)
	box(Vector3(0,H+3.15,-(L+Path.RUN)*.5),Vector3(3.,.19,L-Path.RUN+.063),Color("887c70"),WALL)
	for i in 8:
		var top=Vector3(0,(i+1)*Path.RISE,-(i+.5)*STEP)
		box(top+Vector3.DOWN*.15,Vector3(2.48,.26,STEP),tile.darkened(.02*(i%2)),WET)
		box(top,Vector3(2.48,.052,STEP+.024),Color("ad9d81"),WOOD)
		box(top+Vector3(0,.022,.12),Vector3(2.48,.017,.044),BRASS,METAL)
		for s in [-1,1]:
			box(top+Vector3(s*.82,.032,.12),Vector3(.157,.013,.024),Color("799b87"),LIT)
		box(top+Vector3(1.186,.43,0),Vector3(.05,.98,STEP),JADE,WET)
		box(top+Vector3(1.14,.068,0),Vector3(.093,.15,STEP),ASH,WOOD)
		var pin=top+Vector3(-.97,0,.023)
		rod(pin,pin+Vector3.UP*.92,.018,STEEL)
		for offset in [.085,.71]:
			box(pin+Vector3.UP*offset,Vector3(.069,.041,.069),BRASS,METAL)
	box(Vector3(0,H-.076,-Path.RUN-.68),Vector3(2.48,.19,1.36),BONE,WET)
	for i in 3:
		box(Vector3(0,H+.021,-Path.RUN-i*.455),Vector3(2.48,.002,.016),ASH)
	for x in [-.97,1.05]:
		var start=Vector3(x,1.04,0.)
		rod(start,start+pitch,.044,banister,WOOD)
		rod(start+pitch,start+Vector3(0,H,-L),.044,banister,WOOD)
		for i in 2:
			var pin=Vector3(x,H,-Path.RUN-.14-i*.79)
			if x<0.: rod(pin,pin+Vector3.UP*1.04,.033,STEEL)
			else: rod(pin+Vector3.UP*1.03,pin+Vector3(.18,.88,0.),.017,STEEL)
	# A barred window and an apartment door with a mail slot at each landing.
	var door=Vector3(1.16,H+1.136,-Path.RUN-.68)
	box(door,Vector3(.12,2.28,1.28),Color("453124"),WOOD)
	box(door-Vector3.RIGHT*.072,Vector3(.045,2.18,1.1),Color("455453"),GLAZE)
	for i in 5:
		box(door+Vector3(-.104,-.86+i*.127,0.),Vector3(.038,.062,.67),SOOT)
	for s in [-1,1]:
		box(door+Vector3(-.104,.37,s*.212),Vector3(.026,1.07,.38),JADE,METAL)
		box(door+Vector3(-.122,.37,s*.212),Vector3(.022,.98,.305),ASH)
	box(door+Vector3(-.13,.4,0),Vector3(.046,.16,.36),BRASS,METAL)
	box(door+Vector3(-.13,-.22,0),Vector3(.038,.069,.33),SOOT)
	rod(door+Vector3(-.101,-.18,.476),door+Vector3(-.195,-.18,.476),.049,BRASS)
	var window=Vector3(-1.42,H+.89,-Path.RUN-.2)
	box(window,Vector3(.13,2.72,1.83),Color("487c7e"),LIT)
	for j in 6:
		box(window+Vector3(.109,0,(j-2.5)*.341),Vector3(.13,2.73,.038),SOOT)
	for y in [-1.34,-.75,.69,1.36]:
		box(window+Vector3(.109,y,0),Vector3(.134,.061,1.84),ASH)
	# Two suspension rods and a bright enamel floor number. The letters
	# are real, front-facing type rather than a HUD waypoint.
	for side in [-1,1]:
		rod(Vector3(side*.38,H+2.51,-3.18),Vector3(side*.38,H+3.15,-3.18),.013,ASH)
	box(Vector3(0,H+2.458,-3.18),Vector3(1.22,.46,.093),Color("453526"),WOOD)
	box(Vector3(0,H+2.458,-3.124),Vector3(1.16,.4,.03),Color("243c34"),GLAZE)
	# Seven scratches on the back can only be seen looking downstairs.
	for i in 7:
		var x=(i-3)*.093+(.059 if i>4 else 0.)
		box(Vector3(x,H+2.46,-3.229),Vector3(.012,.19+.032*sin(i*9.),.009),BONE,PAINT,Basis(Vector3.BACK,.04*i-.21))
	box(Vector3(0,H+2.735,-3.061),Vector3(1.23,.052,.1),Color("ffdea1"),LIT)
	for x in [-.61,.61]:
		box(Vector3(x,H+2.854,-2.49),Vector3(.14,.12,.74),STEEL,METAL)
		box(Vector3(x,H+2.784,-2.49),Vector3(.088,.037,.663),ICE,LIT)
func slippers():
	for s in [-1,1]:
		var toe=Vector3(s*.096,0.,s*.053)
		soft(toe,Vector3(.147,.047,.312),.069,Color("661910"))
		soft(toe+Vector3.UP*.026,Vector3(.12,.022,.279),.052,Color("301a15"))
		soft(toe+Vector3(0,.052,.059),Vector3(.145,.084,.158),.06,CORD,CLOTH)
		box(toe+Vector3(0,.079,.004),Vector3(.145,.024,.03),Color("f9bd93"),CLOTH)

func shaft():
	var span=Path.SHAFT
	for i in 16:
		var r=Basis(Vector3.UP,TAU*i/16.)
		box(r*Vector3(0,span*.5,-1.12),Vector3(.46,span,.12),Color("76746b") if i%2 else Color("887d6f"),WET,r)
		box(r*Vector3(0,.046,-1.026),Vector3(.425,.095,.075),RUST if i%3 else STEEL,METAL,r)
		box(r*Vector3(0,.048,-.986),Vector3(.037,.038,.024),BRASS,METAL,r)
	for side in [-1,1]:
		var rail=Vector3(side*.393,0,-.64)
		rod(rail,rail+Vector3.UP*span,.036,STEEL)
		for y in [.17,span-.17]:
			var pin=rail+Vector3.UP*y
			rod(pin,pin-Vector3.BACK*.42,.023,RUST)
			box(pin,Vector3(.107,.069,.103),RUST,METAL)
		var pipe=Vector3(.77*side,0,-.415)
		rod(pipe,pipe+Vector3.UP*span,.067,JADE if side<0 else RUST)
		for height in [.33,1.47]:
			rod(pipe+Vector3.UP*height,pipe+Vector3.UP*(height+.09),.091,STEEL)
	for i in 7:
		var at=Vector3(0,i*Path.RUNG,-.64)
		rod(at-Vector3.RIGHT*.394,at+Vector3.RIGHT*.394,.023,Color("ae9278"))
		for side in [-1,1]:
			for rib in 3:
				var grip=at+Vector3.RIGHT*side*(.237+rib*.021)
				rod(grip,grip+Vector3.RIGHT*.011,.028,ASH)
	# A real knot on every seventh rung. Broken strands disappear behind
	# the canary-coloured maintenance tag at the same place each time.
	for k in 6:
		var wrap=Vector3(-.2+.014*k,0,-.64)
		rod(wrap,wrap+Vector3.RIGHT*.015,.037,CORD,CLOTH)
	sweep(PackedVector3Array([Vector3(-.14,0,-.607),Vector3(-.1,-.093,-.59),Vector3(-.18,-.184,-.617),Vector3(-.14,-.267,-.601)]),.011,CORD,CLOTH)
	box(Vector3(.056,-.14,-.847),Vector3(.37,.199,.069),Color("ad531c"),METAL)
	box(Vector3(.056,-.14,-.807),Vector3(.338,.171,.014),Color("baa16a"),LIT)
	# The front wall is less than a metre away; every clamp casts a rim.
	for x in [-.292,.292]:
		box(Vector3(x,1.04,-.933),Vector3(.124,.565,.12),ASH,METAL)
		box(Vector3(x,1.04,-.851),Vector3(.07,.467,.072),SIGNAL if x>0. else ICE,LIT)
		for i in 5:
			box(Vector3(x,.84+.1*i,-.808),Vector3(.122,.009,.026),SOOT,METAL)
	for i in 3:
		var wire=PackedVector3Array()
		for j in 13:
			wire.append(Vector3(-.621+i*.027+.045*sin(TAU*j/12.),span*j/12.,-.737))
		sweep(wire,.014,SOOT)

func street():
	for side in [-1,1]:
		box(Vector3(side*3.93,-.053,-7.),Vector3(3.5,.27,14.),Color("817a6c"),WET)
		box(Vector3(side*5.46,5.7,-7.),Vector3(.47,11.41,14.),Color("605f58"),WALL)
		box(Vector3(side*5.11,1.14,-7.),Vector3(.314,2.17,14.),JADE,WET)
		for j in 7:
			box(Vector3(side*2.21,.04,-1.-2.*j),Vector3(.211,.147,1.972),BONE,WET)
			box(Vector3(side*1.97,.006,-1.-2.*j),Vector3(.09,.009,1.97),BONE)
		for i in 4:
			var height=2.95+2.07*i
			box(Vector3(side*5.12,height-.71,-7.),Vector3(.67,.095,14.),STEEL,METAL)
			for j in 6:
				var win=Vector3(side*5.21,height,-1.14-2.32*j)
				box(win,Vector3(.16,1.23,1.56),SOOT)
				if (i*3+j+(1 if side>0 else 0))%5==2:
					box(win-Vector3.RIGHT*side*.09,Vector3(.04,1.09,1.44),Color("806543") if j%2 else Color("33565a"),LIT)
				box(win-Vector3.RIGHT*side*.111,Vector3(.098,1.2,.084),ASH)
				box(win+Vector3(-side*.121,.33,0.),Vector3(.098,.057,1.49),ASH)
		for j in 2:
			var pipe=Vector3(side*4.89,0.,-j*6.95-.18)
			rod(pipe,pipe+Vector3.UP*12.,.059,RUST)
	for j in 4:
		box(Vector3(0,.006,-.98-3.5*j),Vector3(.114,.009,1.61),Color("d29036"))
	# The sodium light, cloth-insulated wires and its cracked porcelain bells.
	rod(Vector3(-2.59,0,-4.9),Vector3(-2.59,6.43,-4.9),.102,STEEL)
	rod(Vector3(-2.59,0,-4.9),Vector3(-2.59,1.34,-4.9),.147,ASH)
	box(Vector3(-2.59,6.,-4.9),Vector3(2.,.11,.105),ASH,WOOD)
	for x in [-3.34,-2.59,-1.84]:
		rod(Vector3(x,5.94,-4.9),Vector3(x,6.22,-4.9),.073,BONE,GLAZE)
		var sag=PackedVector3Array()
		for j in 13:
			var t=j/12.
			sag.append(Vector3(x,6.19-.75*4.*t*(1.-t),-4.9-t*14.))
		sweep(sag,.014,SOOT,METAL,5)
	tube([Vector3(-2.59,4.59,-4.9),Vector3(-1.59,5.18,-4.9),Vector3(-.68,5.18,-4.9)],.058,STEEL)
	box(Vector3(-.67,5.13,-4.9),Vector3(.76,.17,.366),ASH,METAL)
	box(Vector3(-.67,5.027,-4.9),Vector3(.614,.057,.313),ORANGE,LIT)
	# The shelter only opens on the street side. The bench and panes
	# line up with the walkable footprint used by Path.move().
	box(Vector3(3.63,2.85,Z),Vector3(3.02,.156,5.22),ASH,METAL)
	box(Vector3(3.6,2.72,Z),Vector3(3.08,.214,5.29),CORD,GLAZE)
	box(Vector3(3.6,2.603,Z),Vector3(3.08,.035,5.29),SIGNAL,LIT)
	box(Vector3(3.39,2.546,Z),Vector3(.204,.035,4.65),ICE,LIT)
	box(Vector3(4.73,1.41,Z),Vector3(.133,2.64,4.94),Color("18404a"),GLAZE)
	for s in [-1,1]:
		var at=Vector3(3.68,1.32,Z+s*2.493)
		box(at,Vector3(2.18,2.47,.07),JADE,WET)
		for x in [2.5,4.7]:
			rod(Vector3(x,.07,at.z),Vector3(x,2.75,at.z),.061,STEEL)
		box(at,Vector3(1.98,1.53,.11),Color("253334"),GLAZE)
		for j in 4:
			box(at+Vector3(0,-.49+j*.154,0),Vector3(1.65-.16*j,.038,.124),Color("829f95"),LIT)
		box(at+Vector3(0,.49,0),Vector3(1.969,.394,.13),Color("913021"),LIT)
		for x in [3.91,4.49]:
			rod(Vector3(x,.095,Z+s*1.52),Vector3(x,.52,Z+s*1.52),.052,STEEL)
		for j in 5:
			box(Vector3(4.32,1.02+j*.15,Z+s*.72),Vector3(.14,.117,1.39),Color("864529"),WOOD)
	for j in 5:
		box(Vector3(3.98+j*.112,.57,Z),Vector3(.093,.08,3.92),Color("965d38"),WOOD)
	# Short chevrons pointing into a waiting bay; not a glowing HUD arrow.
	for j in 3:
		for s in [-1,1]:
			box(Vector3(2.68+j*.24,.086,Z+.114*s),Vector3(.067,.007,.303),Color("ede1ad"),GLAZE,Basis(Vector3.UP,-s*.69))
	var post=Vector3(2.18,0,Z+2.84)
	rod(post,post+Vector3.UP*2.52,.045,STEEL)
	rod(post+Vector3(0,2.22,-.071),post+Vector3(0,2.22,.072),.454,RUST,GLAZE,32)
	rod(post+Vector3(0,2.22,-.083),post+Vector3(0,2.22,.085),.411,Color("fac884"),LIT,32)
	box(post+Vector3.UP*1.21,Vector3(.316,.984,.102),Color("a82919"),LIT)
	# Opposite: padlocked shop shutters and repeating empty bicycle hoops.
	for i in 3:
		var z=-2.35-i*4.61
		box(Vector3(-4.92,1.426,z),Vector3(.123,2.622,3.87),Color("6d7774"),METAL)
		for j in 10:
			box(Vector3(-4.83,.182+.231*j,z),Vector3(.051,.043,3.86),ASH,METAL)
		box(Vector3(-4.383,2.532,z),Vector3(1.45,.084,4.21),JADE,METAL,Basis(Vector3.BACK,-.18))
		for j in 3:
			var b=Vector3(-3.47,0,z+j*.53)
			tube([b,b+Vector3.UP*.74,b+Vector3(.57,.74,0),b+Vector3.RIGHT*.57],.025,ASH)

func night_bus():
	# Half a block of windows slides past the waiting traveller. The side
	# windows are open to a dark interior, not stickers on the bodywork.
	box(Vector3(0,1.014,0),Vector3(2.32,1.234,10.2),Color("a5a798"),GLAZE)
	box(Vector3(0,1.26,0),Vector3(2.345,.297,10.24),CORD,GLAZE)
	box(Vector3(0,2.97,0),Vector3(2.371,.41,10.22),BONE,GLAZE)
	box(Vector3(-1.1,2.28,0),Vector3(.1,1.41,10.1),SOOT)
	box(Vector3(0,2.24,5.07),Vector3(2.28,1.28,.073),SOOT,GLAZE)
	box(Vector3(0,2.977,5.132),Vector3(2.19,.318,.072),SOOT)
	box(Vector3(0,2.219,5.12),Vector3(.045,1.17,.034),STEEL,METAL)
	box(Vector3(0,.46,5.159),Vector3(2.376,.157,.18),ASH,METAL)
	box(Vector3(0,.72,5.114),Vector3(.416,.142,.069),ORANGE)
	box(Vector3(0,1.174,5.123),Vector3(.978,.422,.051),SOOT,METAL)
	for i in 5:
		box(Vector3(0,1.02+i*.076,5.161),Vector3(.947,.023,.033),STEEL,METAL)
	for i in 2:
		box(Vector3(-.55+i*1.1,1.883,5.163),Vector3(.741,.025,.035),ASH,METAL,Basis(Vector3.BACK,.24))
		rod(Vector3(-.77+i*1.1,1.58,5.18),Vector3(-.46+i*1.1,1.9,5.18),.012,SOOT)
	for i in 9:
		box(Vector3(1.122,2.2,5.035-i*1.26),Vector3(.114,1.29,.123),ASH,METAL)
	for y in [1.643,2.632]: box(Vector3(1.134,y,0),Vector3(.132,.057,10.14),STEEL,METAL)
	for s in [-1,1]:
		rod(Vector3(s*1.06,2.82,4.98),Vector3(s*1.42,2.82,5.36),.025,STEEL)
		rod(Vector3(s*1.42,2.82,5.36),Vector3(s*1.42,2.59,5.36),.025,STEEL)
		box(Vector3(s*1.42,2.426,5.36),Vector3(.191,.38,.103),SOOT,METAL,Basis(Vector3.UP,s*.27))
		box(Vector3(s*.812,.934,5.124),Vector3(.587,.319,.105),ASH,METAL)
		box(Vector3(s*.812,.98,5.18),Vector3(.48,.15,.052),ICE,LIT)
		box(Vector3(s*.969,.84,5.18),Vector3(.161,.056,.053),ORANGE,LIT)
		box(Vector3(s*.943,2.975,5.185),Vector3(.136,.083,.054),ORANGE,LIT)
		box(Vector3(s*.812,.98,-5.124),Vector3(.43,.22,.09),SIGNAL,LIT)
		var at=Vector3(1.07,.495,3.28*s)
		rod(at-Vector3.RIGHT*.29,at+Vector3.RIGHT*.15,.48,SOOT,PAINT,22)
		rod(at,at+Vector3.RIGHT*.16,.232,STEEL,METAL,18)
	box(Vector3(-.11,2.74,0),Vector3(.41,.066,9.86),Color("8cbaaf"),LIT)

func sleeve():
	# Continue the wrist to the edge of the first-person camera, so that
	# releasing a rung never exposes the end cap of the stock hand mesh.
	var cuff=Vector3(0,-.198,0)
	rod(cuff,cuff+Vector3(0,-.061,0),.067,Color("354341"),CLOTH,14)
	var elbow=cuff+Vector3(.34,-.39,.685)
	rod(cuff+Vector3(0,-.058,0),elbow,.079,Color("253237"),CLOTH,14)
	rod(cuff+Vector3(0,-.064,.004),cuff+Vector3(0,-.078,.008),.08,Color("686952"),CLOTH,14)
