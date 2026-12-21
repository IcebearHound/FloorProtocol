extends "res://scripts/campaign/night_tailor.gd"
## Neighbourhood diner. A pastry cook's linen skullcap; the belt, pleats,
## bar towel and brass bib clips are cut to the same shopkeeper's rig.
const MILK=Color("f9edd3")
const TICK=Color("933629")
const VOILE=Color("eee2c7")
const TANNED=Color("955532")
const SEAM_DYE=Color("42362e")
const WEFT=Color("c2ae91")
const BRONZE=Color("f4bd76")
const TWILL=Color("5a6462")

func hat():
	cut([[.101,.103,.117,.012],[.117,.106,.12,.012],[.158,.108,.121,.012],[.17,.113,.127,.009],[.179,.115,.127,.01],[.202,.108,.12,.012],[.221,.089,.106,.006],[.231,.048,.053,.002],[.233,.001,.001,0]],MILK,.021,44)
	for n in 14:
		var a=TAU*n/14.
		var path=[]
		for row in [[.105,.105,.119],[.142,.109,.122],[.185,.116,.13],[.213,.1,.115],[.228,.065,.073]]:
			path.append(Vector3(cos(a)*row[1],row[0],sin(a)*row[2]+.012))
		tube(path,.0016,WEFT,CLOTH)
	band(.111,.107,.123,.018,WEFT,.012,0.,CLOTH)
	band(.115,.108,.125,.007,TICK,.012,0.,CLOTH)
	band(.125,.108,.124,.003,TICK,.012,0.,CLOTH)
	# A little folded pull-tab, not a billboard.
	soft(Vector3(-.048,.14,.121),Vector3(.043,.005,.03),.003,TICK,CLOTH, Basis(Vector3.UP,-.44)*FRONT)
	wheat(Vector3(-.048,.14,.124),Basis(Vector3.UP,-.44),.48)

func wheat(origin: Vector3,frame: Basis,s: float):
	rod(origin-frame.y*.021*s,origin+frame.y*.021*s,.0015*s,MILK,PAINT,6)
	for n in 3:
		var tip=origin+frame.y*(n*.011-.013)*s
		for sign_x in [-1.,1.]:
			rod(tip,tip+(frame.y*.009+frame.x*.009*sign_x)*s,.0029*s,MILK,PAINT,7)

func bib():
	# Blankets overlap at the pelvis and turn back on themselves at the hem.
	cut([[-.406,.231,.185,.042],[-.393,.235,.188,.042],[-.379,.234,.187,.041],[-.282,.22,.18,.039],[-.238,.214,.178,.035],[-.113,.199,.167,.026],[-.029,.19,.154,.009],[.005,.187,.145],[.023,.192,.15],[.053,.176,.139]],VOILE,.036,48,CLOTH,false)
	band(-.39,.238,.193,.014,TICK,.042,.012,CLOTH)
	band(-.366,.238,.192,.005,TICK,.042,.012,CLOTH)
	cut([[.004,.187,.143],[.039,.197,.158],[.071,.19,.148]],WEFT,.01,42,CLOTH,false)
	band(.048,.198,.157,.033,TANNED,0.,-.02,CLOTH)
	for n in [-1.,1.]:
		# Neck straps run over the cusps of the shoulders.
		var strap=[Vector3(.09*n,.334,.16),Vector3(.101*n,.394,.148),Vector3(.111*n,.444,.126),Vector3(.112*n,.474,.078),Vector3(.11*n,.49,.018),Vector3(.111*n,.475,-.069),Vector3(.117*n,.41,-.14),Vector3(.113*n,.185,-.167),Vector3(.065*n,.046,-.158)]
		for j in range(1,strap.size()):
			var start=strap[j-1]; var end=strap[j]
			var up=(end-start).normalized()
			var out=Vector3.RIGHT.cross(up).normalized()
			box((start+end)*.5,Vector3(.024,start.distance_to(end)+.01,.007),TANNED,CLOTH,Basis(up.cross(out),up,out))
		var clip=Vector3(.09*n,.334,.16)
		for shift in [-1.,1.]:
			rod(clip+Vector3(-.013,.009*shift,0),clip+Vector3(.013,.009*shift,0),.003,BRONZE,METAL)
			rod(clip+Vector3(.013*shift,-.009,0),clip+Vector3(.013*shift,.009,0),.003,BRONZE,METAL)
		soft(clip+Vector3(0,-.022,-.001),Vector3(.021,.008,.047),.003,TANNED,CLOTH,FRONT)
		rod(clip+Vector3(0,-.033,.001),clip+Vector3(0,-.033,.009),.0055,BRONZE,METAL)
	bodice()
	band(.025,.201,.16,.009,SEAM_DYE,0.,-.02,CLOTH)
	pocket()

func bib_point(t: float,u: float,depth=0.) -> Vector3:
	var w=lerpf(.168,.112,u)
	var flare=(1.-absf(t))*.0019*sin(t*18.-u*3.)
	return Vector3(t*w,.045+.299*u,.16+.017*u-.034*t*t+flare+depth)

func bodice():
	use(CLOTH)
	var wide=30
	for j in 16:
		var u=j/15.
		for i in wide+1:
			var t=i*2./wide-1.
			var col=VOILE if i in [0,1,wide-1,wide] or j in [0,1,15] else MILK
			point(bib_point(t,u),Vector3(t*.6,.016,1).normalized(),col)
		if j>0:
			for i in wide:
				var k=count-(wide+1)*2+i
				tri(k,k+wide+1,k+1)
				tri(k+1,k+wide+1,k+wide+2)
	for n in 3:
		var track=[]
		for i in 17: track.append(bib_point(i/8.-1.,.89+n*.038,.0019))
		tube(track,.0017,TICK,CLOTH)
	# Turn the seams behind the clips and run a pocket for the pencil.
	for edge in [-1.,1.]:
		tube([bib_point(edge,0.),bib_point(edge,.5),bib_point(edge,1.)],.0027,WEFT,CLOTH)
	soft(Vector3(-.011,.245,.18),Vector3(.105,.008,.078),.012,TICK,CLOTH,FRONT)
	wheat(Vector3(-.011,.246,.186),Basis(Vector3.BACK,-.2),1.16)
	for x in [-.044,.022]:
		for n in 3: box(Vector3(x,.24+n*.007,.184),Vector3(.019,.002,.001),WEFT,PAINT)
	rod(Vector3(.072,.159,.162),Vector3(.071,.27,.162),.0043,Color("df8a3b"),PAINT)
	rod(Vector3(.071,.271,.162),Vector3(.071,.281,.162),.0044,Color("91432d"),PAINT)
	soft(Vector3(.077,.179,.161),Vector3(.043,.014,.098),.004,VOILE,CLOTH,FRONT*Basis(Vector3.BACK,-.35))

func pocket():
	# Baggy twin pouch. Stitched lines follow the curved belly rather
	# than hovering on a flat rectangle.
	use(CLOTH)
	for j in 9:
		var u=j/8.
		for i in 25:
			var t=i/12.-1.
			var p=Vector3(t*.141,-.264+u*.178,.23-u*.018-.057*t*t-.009*absf(t)-.013*pow(1.-absf(t),16))
			point(p,Vector3(.92*t,.08,1).normalized(),WEFT if j==8 or i in [0,12,24] else VOILE)
		if j>0:
			for i in 24:
				var k=count-50+i
				tri(k,k+25,k+1)
				tri(k+1,k+25,k+26)
	# Folded, faded green glass cloth caught at the belt.
	for n in 4:
		var dx=.025*n
		var at=Vector3(.105+dx,-.109+.004*n,.195-dx*.69)
		var section=Basis(Vector3.UP,.57)*Basis(Vector3.BACK,-.076)
		soft(at,Vector3(.038,.028,.307-.014*n),.012,TWILL if n in [1,3] else Color("69847c"),CLOTH,section*FRONT)
		for y in [-.124,-.132]:
			box(at+section*Vector3(0,y+n*.007,.015),Vector3(.031,.004,.002),MILK,PAINT,section)
	soft(Vector3(.127,.033,.152),Vector3(.132,.032,.039),.01,TWILL,CLOTH,Basis(Vector3.UP,.51)*FRONT)

const KRAFT=8
const CRUMB=Color("f0be72")

func surface(finish: int) -> StandardMaterial3D:
	if finish!=KRAFT: return super.surface(finish)
	var f=StandardMaterial3D.new()
	f.vertex_color_use_as_albedo=true; f.vertex_color_is_srgb=true
	f.albedo_texture=preload("res://assets/fieldwork/carton.png")
	f.albedo_color=Color(1.15,1.25,1.42)
	f.uv1_triplanar=true; f.uv1_scale=Vector3.ONE*1.42
	f.cull_mode=BaseMaterial3D.CULL_DISABLED
	f.roughness=.92
	return f

func sack():
	# Mill-folded brown paper. The side gussets narrow at the roll.
	var y=[-.343,-.337,-.3,-.195,-.156,-.137,-.125]
	var wide=[.13,.136,.137,.141,.139,.139,.138]
	var thick=[.081,.083,.085,.084,.08,.079,.079]
	var fold=[.004,.01,.011,.019,.025,.028,.029]
	var cuts=[]
	for j in y.size():
		var w=wide[j]; var h=thick[j]
		cuts.append([Vector3(w,y[j],h),Vector3(w-fold[j],y[j],0),Vector3(w,y[j],-h),Vector3(.054,y[j]-.002,-h-.004),Vector3(-.057,y[j]-.001,-h-.003),Vector3(-w,y[j],-h),Vector3(-w+fold[j],y[j],0),Vector3(-w,y[j],h),Vector3(-.042,y[j]-.002,h+.003),Vector3(.052,y[j]-.002,h+.003)])
	use(KRAFT)
	for j in range(1,y.size()):
		var prev=cuts[j-1]; var next=cuts[j]
		for k in prev.size():
			var l=(k+1)%prev.size(); var start=count
			var n=(prev[l]-prev[k]).cross(Vector3.UP).normalized()
			var c=Color.WHITE.darkened(.17 if k in [0,1,5,6] else .03 if j>1 else .24)
			for at in [prev[k],prev[l],next[l],next[k]]: point(at,n,c)
			tri(start,start+2,start+1); tri(start,start+3,start+2)
	box(Vector3(0,-.341,0),Vector3(.262,.006,.162),Color.WHITE,KRAFT)
	for side in [-1.,1.]:
		var frame=Transform3D(Basis(Vector3.UP,0 if side>0 else PI),Vector3.ZERO)
		pose=frame
		box(Vector3(0,-.133,.08),Vector3(.278,.017,.008),WEFT,KRAFT)
		box(Vector3(0,-.321,.086),Vector3(.266,.023,.003),TICK,PAINT)
		box(Vector3(0,-.301,.087),Vector3(.268,.004,.003),TICK,PAINT)
		for x in [-.076,.076]:
			var clip=Vector3(x,-.15,.084)
			rod(clip,clip+Vector3.BACK*.004,.008,TANNED,PAINT)
			tube([clip,clip+Vector3(0,.018,.006),Vector3(x*.88,-.045,.031),Vector3(x*.63,-.01,.006),Vector3(x*.48,0,.004)],.0045,WEFT,CLOTH)
		rod(Vector3(0,-.23,.088),Vector3(0,-.23,.09),.05,TICK,PAINT,36)
		wheat(Vector3(0,-.229,.091),Basis(Vector3.BACK,-.41),1.53)
	pose=Transform3D.IDENTITY
	rod(Vector3(-.052,0,0),Vector3(.052,0,0),.008,TANNED,CLOTH,16)
	for offset in [-.047,-.038,.038,.047]:
		rod(Vector3(offset-.002,0,0),Vector3(offset+.002,0,0),.009,CRUMB,PAINT)
