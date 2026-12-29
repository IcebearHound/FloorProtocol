extends "res://scripts/campaign/night_masks.gd"
## Sets measured against NightTrial. Walkable floors share Y=0. Signs
## and shutters are separate so a camera cut never has to bake a font.
const Trial=preload("res://scripts/campaign/night_trial.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")

func tiles(width: float,start: float,end: float,dye: Color,scale_by:=.76):
	var span=end-start
	var mid=-(end+start)*.5
	box(Vector3(0,-.104,mid),Vector3(width,.204,span),dye.darkened(.12),STONE)
	for n in ceili(width/scale_by):
		var x=(n+.5)*scale_by-width*.5
		for m in ceili(span/scale_by):
			var z=-start-(m+.5)*scale_by
			box(Vector3(x,-.013,z),Vector3(scale_by-.011,.025,scale_by-.011),dye.darkened(.078*(1.+cos(m*37.+n*57.))),STONE)

func portal(end: float,width: float,height: float,dye: Color):
	var lintel=Vector3(0,2.46,-end-.164)
	box(lintel+Vector3(0,(height-2.42)*.5,0),Vector3(width,height-2.42,.28),dye,LIME)
	for s in [-1,1]:
		box(Vector3((width*.25+.57)*s,1.24,lintel.z),Vector3(width*.5-1.125,2.48,.28),dye,LIME)
		box(Vector3(s*1.116,1.196,-end),Vector3(.117,2.413,.32),STEEL,ZINC)
		box(Vector3(s*1.116,1.197,-end+.174),Vector3(.064,2.392,.026),COLD,LIT)
		box(Vector3(s*.967,1.24,-end-1.3),Vector3(.223,2.48,2.6),MINT,IRON)
	box(lintel,Vector3(2.54,.191,.731),NIGHT,ZINC)
	box(lintel+Vector3(0,-.066,.372),Vector3(2.29,.054,.028),COLD,LIT)
	box(Vector3(0,1.4,-end-2.566),Vector3(2.6,3.3,.21),Color("b2dfd9"),LIT)
	box(Vector3(0,-.043,-end-.98),Vector3(2.46,.084,3.9),STEEL,ZINC)
	for j in 3: arrow(Vector3(0,.009,-end+.47+j*.34),.62)

func subway_roof(width: float,span: float,mid: float,sideways:=false):
	var b=Basis(Vector3.UP,PI*.5 if sideways else 0.)
	var origin=Vector3(0,0,mid)
	box(origin+Vector3.UP*3.05,Vector3(width,.15,span) if not sideways else Vector3(span,.15,width),COAL,LACQUER)
	for s in [-1,1]:
		var a=origin+b*Vector3(width*.25*s,2.893,0)
		box(a,Vector3(.26,.164,span),NIGHT,IRON,b)
		box(a-Vector3.UP*.092,Vector3(.167,.026,span-.034),Color("97aa90"),LIT,b)
		var start=origin+b*Vector3(1.344*s,2.477,span*.5)
		rod(start,start+b*Vector3.FORWARD*span,.029,STEEL,ZINC)
		for i in floori(span/.8):
			var seat=start+b*Vector3(0,0,-.4-i*.8)
			rod(seat,seat-Vector3.UP*.185,.019,SOOT,RUBBER)
			ring(seat-Vector3.UP*.263,.092,.014,PARCHMENT,LACQUER,b*FACE,10)
			if i%3==0:
				rod(seat,seat+Vector3.UP*.503,.027,STEEL,ZINC)
				box(seat+Vector3.UP*.37,Vector3(.207,.023,.032),NIGHT,IRON,b)

func carriage(r: Dictionary):
	var length=Trial.LENGTH[r.kind]
	var mid=1.-length*.5
	var span=length+2.
	var festive=r.kind=="veil"
	var shade=Color("9d6742") if festive else Color("7b8781")
	box(Vector3(0,-.078,mid),Vector3(4.8,.156,span),Color("706952") if festive else Color("425252"),STONE)
	subway_roof(4.8,span,mid)
	box(Vector3(0,1.525,2.104),Vector3(4.8,3.05,.21),NIGHT,IRON)
	for s in [-1,1]:
		box(Vector3(s*2.464,1.54,mid),Vector3(.16,3.08,span),shade,LACQUER)
		box(Vector3(s*1.679,.007,mid),Vector3(.062,.011,span),HONEY,LACQUER)
		box(Vector3(s*2.344,2.524,mid),Vector3(.157,.212,span),RUST if festive else MINT,IRON)
		box(Vector3(s*2.352,2.706,mid),Vector3(.108,.058,span),BRASS,COPPER)
		for i in ceili(span/2.68):
			var z=.49-i*2.68
			soft(Vector3(2.365*s,1.714,z),Vector3(.081,1.071,2.374),.036,STEEL,ZINC)
			soft(Vector3(2.316*s,1.711,z),Vector3(.045,.976,2.268),.022,SOOT,SCALES)
			box(Vector3(2.29*s,1.98,z),Vector3(.025,.028,2.244),STEEL,ZINC)
			for k in 8:
				var t=i+k*37.
				box(Vector3(2.288*s,1.72+.264*sin(t*1.4),z+.93*cos(t)),Vector3(.009,.024,.087),RUST if festive else Color("40555a"),LIT)
			rod(Vector3(1.773*s,0,z+1.231),Vector3(1.773*s,2.872,z+1.231),.026,STEEL,ZINC)
			box(Vector3(2.201*s,.234,z),Vector3(.32,.44,2.325),COAL,IRON)
			for n in 4:
				var end=Vector3(2.097*s,.516,z+(n-1.5)*.6)
				soft(end,Vector3(.587,.127,.564),.062,RUST if festive else MINT,LACQUER)
				soft(end+Vector3(.153*s,.357,0),Vector3(.095,.594,.547),.036,RUST if festive else MINT,LACQUER,Basis(Vector3.BACK,-s*.093))
		if festive:
			for y in [2.02,2.72]:
				for n in 7:
					var a=Vector3(1.769*s,y,-4*n+1.63)
					sweep([a,a+Vector3(0,-.27,-.856),a+Vector3(0,-.39,-2.),a+Vector3(0,-.27,-3.14),a+Vector3(0,0,-4.)],.078,RED,CLOTH)
		if r.kind=="flood":
			rod(Vector3(s*1.896,1.162,1.71),Vector3(s*1.896,1.162,-length),.068,RUST,ZINC)
			for v in Trial.VALVES:
				if signf(v.x)!=s: continue
				box(Vector3(s*1.851,1.184,-v.y),Vector3(.169,.82,.83),LEMON,LACQUER)
				box(Vector3(s*1.731,1.184,-v.y),Vector3(.092,.752,.752),SOOT,RUBBER)
				for z in [-1,1]:
					box(Vector3(s*1.618,1.193,-v.y+z*.404),Vector3(.132,.968,.051),LEMON,LIT)
	if festive:
		box(Vector3(0,.004,mid),Vector3(1.588,.007,span),LIVER,CLOTH)
		for s in [-1,1]:
			box(Vector3(s*.714,.01,mid),Vector3(.031,.009,span),PARCHMENT,COPPER)
			for i in int(length):
				box(Vector3(s*.631,.014,-i),Vector3(.054,.012,.054),PARCHMENT,COPPER,Basis(Vector3.UP,PI*.25))
	if r.kind=="hooks":
		for i in Trial.ARCH.size():
			var z=-Trial.ARCH[i]
			box(Vector3(0,2.855,z),Vector3(4.52,.156,.18),SOOT,IRON)
			for x in Trial.LANES:
				if x==Trial.gap(r,i):
					arrow(Vector3(x,.008,z+.71),.51,Color("b4e2b9"))
					continue
				for s in [-1,1]:
					box(Vector3(x+s*.431,.006,z),Vector3(.03,.008,1.12),RUST,LIT)
				for j in 5:
					box(Vector3(x+.091*(j-2),.007,z+.117),Vector3(.062,.007,.693+.088*cos(j)),SOOT)
				orb(Vector3(x,.011,z-.127),Vector3(.293,.01,.362),SOOT)
	portal(length,4.8,3.14,shade)

func ward():
	tiles(5.,-6.,19.18,Color("a9baad"),.61)
	box(Vector3(0,3.34,-6.5),Vector3(5.3,.159,25.3),Color("6a856f"),LIME)
	box(Vector3(0,1.595,6.092),Vector3(5.31,3.23,.21),NIGHT,LIME)
	for s in [-1,1]:
		box(Vector3(s*2.468,1.64,-6.5),Vector3(.12,3.4,25.17),PEARL,LIME)
		box(Vector3(s*2.38,.686,-6.5),Vector3(.084,1.38,25.11),MINT,LACQUER)
		box(Vector3(s*2.307,1.06,-6.5),Vector3(.093,.096,25.18),PEARL,IRON)
		box(Vector3(s*.568,.007,-6.5),Vector3(.075,.009,25.15),MINT,LACQUER)
		rod(Vector3(1.83*s,3.09,5.9),Vector3(1.83*s,3.09,-19.),.037,RUST,ZINC)
		for i in 8:
			var z=4.2-3.106*i
			var a=Vector3(2.326*s,1.205,z)
			box(a,Vector3(.157,2.41,1.716),NIGHT,IRON)
			box(a-Vector3.RIGHT*.065*s,Vector3(.078,2.26,1.536),Color("74958a"),LACQUER)
			box(a+Vector3(-.113*s,.462,0),Vector3(.039,.516,.87),SOOT,SCALES)
			for k in 5:
				box(a+Vector3(-.15*s,.462,(k-2)*.167),Vector3(.04,.522,.02),STEEL,ZINC)
			box(a+Vector3(-.175*s,-.173,.566),Vector3(.16,.039,.277),STEEL,ZINC)
			box(a+Vector3(-.12*s,1.38,0),Vector3(.42,.117,.25),Color("db4840") if i%3==0 else Color("a9cda1"),LIT)
			# Buckled tracks and empty drips mark the old bed bays.
			var post=Vector3(2.2*s,0,z-1.01)
			rod(post,post+Vector3.UP*2.133,.019,STEEL,ZINC)
			box(post+Vector3.UP*2.107,Vector3(.332,.033,.06),STEEL,ZINC)
			soft(post+Vector3(-.132*s,1.882,.025),Vector3(.123,.369,.128),.04,Color("c08d7b"),WAX)
			sweep([post+Vector3(-.13*s,1.7,.02),post+Vector3(-.19*s,.47,.116),post+Vector3(-.29*s,.077,.1),post+Vector3(-.687*s,.013,.24)],.008,RUST)
			if s<0:
				box(Vector3(0,3.192,z),Vector3(1.394,.166,.38),SOOT,IRON)
				for j in [-1,1]: box(Vector3(0,3.098,z+.088*j),Vector3(1.271,.035,.064),Color("cadcbb") if i%3!=0 else Color("35473f"),LIT)
				arrow(Vector3(0,.013,z),.496,Color("57847b"))
	for n in 34:
		var at=Vector3(sin(n*1.11)*.285,.008,4.-n*.678)
		box(at,Vector3(.123,.005,.281),RUST.darkened(.25),LACQUER,Basis(Vector3.UP,.3*sin(n*2.7)))
	portal(19.,5.04,3.35,MINT)

func foundry(r: Dictionary):
	var mid=-10.5
	box(Vector3(0,-.25,mid),Vector3(8.1,.5,25.),COAL,ZINC)
	box(Vector3(0,7.66,mid),Vector3(8.1,.32,25.),SOOT,IRON)
	box(Vector3(0,3.71,2.11),Vector3(8.17,8.,.23),RUST,LIME)
	for n in 121:
		box(Vector3(0,.004,1.72-.2*n),Vector3(7.84,.008,.021),SOOT,RUBBER)
	for s in [-1,1]:
		box(Vector3(4.12*s,3.76,mid),Vector3(.295,7.68,25.04),RUST,STONE)
		box(Vector3(3.593*s,.009,mid),Vector3(.09,.012,25.),HONEY,LIT)
		for l in 4:
			var origin=Vector3(3.676*s,4.316+l*.719,1.71)
			rod(origin,origin+Vector3.FORWARD*24.7,.308,Color("844233"),IRON)
		for n in 9:
			var z=1.5-n*2.868
			var end=Vector3(3.824*s,0,z)
			box(end+Vector3.UP*2.,Vector3(.33,4.,.303),COAL,IRON)
			box(end+Vector3(0,2.,-.09),Vector3(.48,4.,.098),HONEY,IRON)
			for y in [.71,1.98,3.04]:
				box(end+Vector3(-.21*s,y,-1.48),Vector3(.13,1.07,1.908),SOOT)
				for k in 8:
					box(end+Vector3(-.29*s,y,-.66-k*.229),Vector3(.032,.892,.047),Color("ff5326") if (k+n)%3 else Color("8e301a"),LIT)
			if s<0:
				box(Vector3(0,6.57,z),Vector3(7.604,.502,.357),COAL,ZINC)
				box(Vector3(0,6.299,z),Vector3(5.74,.071,.093),HONEY,LIT)
				for side in [-1,1]: rod(Vector3(3.54*side,4.184,z),Vector3(1.663*side,6.62,z),.128,RUST,IRON)
	for i in Trial.COVERS.size():
		var depth=Trial.COVERS[i]
		var x=Trial.shade(r,i)
		var zone=Vector3(x,.012,-depth)
		box(zone,Vector3(2.364,.012,2.84),NIGHT,LACQUER)
		for s in [-1,1]:
			box(zone+Vector3(1.16*s,.011,0),Vector3(.049,.015,2.82),COLD,LIT)
			box(zone+Vector3(0,.011,1.39*s),Vector3(2.246,.015,.06),COLD,LIT)
		var base=Vector3(.76*signf(x),0,-depth)
		box(base+Vector3.UP*3.71,Vector3(.39,7.41,2.12),NIGHT,ZINC)
		box(base+Vector3.UP*.123,Vector3(.603,.242,2.41),COAL,IRON)
		for t in [-1,1]:
			var lip=base+Vector3(0,0,t*1.059)
			box(lip+Vector3.UP*3.6,Vector3(.63,7.2,.123),RUST,ZINC)
			box(lip+Vector3(.213*signf(x),1.51,t*.075),Vector3(.087,2.38,.039),COLD,LIT)
			for n in 5:
				box(lip+Vector3(-.061*signf(x),.617+n*.342,t*.071),Vector3(.422,.12,.036),HONEY,LACQUER,Basis(Vector3.BACK,.4))
		arrow(zone+Vector3.UP*.024,.795)
	portal(23.,8.,7.67,COAL)

func claim():
	tiles(8.,-2.,19.1,Color("8a7461"),.96)
	box(Vector3(0,5.124,-8.5),Vector3(8.,.22,21.3),SOOT,LIME)
	box(Vector3(0,2.457,2.124),Vector3(8.1,5.06,.235),COAL,WOOD)
	var dyes=[MINT,RUST,Color("8b6155"),NIGHT,Color("7d745b"),LIVER]
	for s in [-1,1]:
		var wall=Vector3(3.9*s,2.5,-8.5)
		box(wall,Vector3(.22,5.04,21.12),COAL,WOOD)
		for row in 5:
			var h=.53+.938*row
			box(Vector3(3.718*s,h-.449,-8.5),Vector3(.177,.051,20.88),BRASS,COPPER)
			for i in 21:
				var index=(i*37+row*43)%6
				var at=Vector3(3.765*s,h,1.39-i)
				box(at,Vector3(.133,.842,.962),dyes[index],LACQUER)
				box(at+Vector3(-.081*s,.14,0),Vector3(.058,.132,.351),PARCHMENT,COPPER)
				box(at+Vector3(-.112*s,.14,0),Vector3(.019,.087,.307),IVORY)
				rod(at+Vector3(-.142*s,-.047,-.143),at+Vector3(-.142*s,-.047,.143),.025,COAL,ZINC)
		box(Vector3(s*2.754,4.83,-8.5),Vector3(.067,.123,20.93),LEMON,LIT)
	for i in 6:
		var z=.033-i*3.24
		rod(Vector3(0,3.8,z),Vector3(0,4.99,z),.027,COAL,IRON)
		turn(Vector3(0,3.56,z),[Vector2(.459,0),Vector2(.149,.259),Vector2(.055,.289)],NIGHT,IRON,18)
		orb(Vector3(0,3.568,z),Vector3(.192,.128,.182),LEMON,LIT)
		for j in 11:
			var b=Vector3(3.47-j*.692,4.82,z+1.282*cos(i+j*5.))
			var lower=b-Vector3.UP*(1.74+.446*sin(i*17.+j*1.3))
			rod(b,lower,.007,LIVER)
			box(lower,Vector3(.112,.273,.013),PARCHMENT,PAINT,Basis(Vector3.BACK,.13*sin(j+i)))
	for i in Trial.STACKS.size():
		var rect=Trial.STACKS[i]
		var active=Vector3(rect.get_center().x,0,-rect.get_center().y)
		box(active+Vector3.UP*.23,Vector3(rect.size.x,.46,rect.size.y),NIGHT,ZINC)
		box(active+Vector3.UP*.507,Vector3(rect.size.x+.063,.104,rect.size.y+.077),BRASS,COPPER)
		for n in 3:
			for j in 2:
				for layer in (3 if (n+i)%2 else 2):
					var pos=active+Vector3(rect.size.x*(n-1)*.33,.801+layer*.536,(j-.5)*rect.size.y*.5)
					luggage(pos,Vector3(rect.size.x*.308,.476,rect.size.y*.454),dyes[(i+n*23+j+layer)%6],.075*sin(i*3.+n*5.34+layer))
	portal(19.,8.,5.15,MINT)

func stop(kind: String):
	var wall=Color("8a8975")
	var line=Color("527269")
	var accent=Color("b2ccaf")
	match kind:
		"ward":
			wall=Color("aec4bb"); line=Color("466856"); accent=Color("bdffda")
		"kiln":
			wall=Color("8d6d5c"); line=Color("894733"); accent=Color("ff9c4d")
		"claim":
			wall=Color("8d7b69"); line=Color("654534"); accent=Color("ffcb6a")
	box(Vector3(0,-.113,.183),Vector3(7.,.226,3.528),MINT,STONE)
	subway_roof(3.54,6.92,.183,true)
	box(Vector3(0,1.5,2.023),Vector3(7.,3.,.154),PEARL,LACQUER)
	for i in 3:
		var x=(i-1)*2.16
		box(Vector3(x,1.551,1.923),Vector3(1.932,1.083,.118),NIGHT,ZINC)
		box(Vector3(x,1.561,1.854),Vector3(1.786,.974,.051),SOOT,SCALES)
		for j in 3:
			var at=Vector3(x+(j-1)*.66,.491,1.596)
			soft(at,Vector3(.623,.144,.646),.061,MINT,LACQUER)
			soft(at+Vector3(0,.391,.242),Vector3(.631,.674,.13),.056,MINT,LACQUER,Basis(Vector3.RIGHT,.136))
	tiles(17.,1.64,6.68,wall)
	box(Vector3(0,1.94,-6.639),Vector3(17.,4.,.18),wall,LIME)
	box(Vector3(0,3.997,-4.1),Vector3(17.,.28,5.4),SOOT,LIME)
	for y in [.266,1.11,2.527]:
		box(Vector3(0,y,-6.526),Vector3(17.,.16,.042),line,IRON)
	for i in 22:
		box(Vector3((i-10.5)*.743,1.966,-6.516),Vector3(.019,3.84,.033),COAL,ZINC)
	box(Vector3(0,1.717,-6.407),Vector3(4.68,1.804,.197),NIGHT,ZINC)
	box(Vector3(0,1.717,-6.296),Vector3(4.548,1.662,.048),line,LACQUER)
	box(Vector3(0,1.717,-6.261),Vector3(4.478,1.594,.041),SOOT,RUBBER)
	box(Vector3(0,1.609,-6.229),Vector3(4.146,.041,.021),accent,LIT)
	for s in [-1,1]:
		orb(Vector3(s*2.076,1.609,-6.208),Vector3(.083,.083,.033),accent,LIT)
		box(Vector3(s*3.389,1.5,.168),Vector3(.226,3.,3.445),NIGHT,LACQUER)
		box(Vector3(s*2.291,1.5,-1.529),Vector3(2.436,3.,.16),Color("a7aa93"),LACQUER)
		box(Vector3(s*2.248,1.653,-1.428),Vector3(1.943,1.138,.091),NIGHT,IRON)
		box(Vector3(s*2.248,1.653,-1.363),Vector3(1.84,1.018,.05),SOOT,SCALES)
		box(Vector3(s*1.047,1.347,-1.518),Vector3(.115,2.735,.319),STEEL,ZINC)
		box(Vector3(s*.978,1.355,-1.379),Vector3(.025,2.706,.026),Color("ece795"),LIT)
		for x in [2.893,6.28]:
			var column=Vector3(x*s,1.976,-4.973)
			box(column,Vector3(.56,3.951,.663),wall,LIME)
			for height in [.24,1.57,3.67]:
				box(column+Vector3.UP*(height-1.976),Vector3(.58,.216,.69),line,LACQUER)
			box(column+Vector3(.12*s,0,.365),Vector3(.088,2.799,.069),accent,LIT)
	box(Vector3(0,2.84,-1.532),Vector3(2.345,.474,.283),NIGHT,IRON)
	box(Vector3(0,2.622,-1.373),Vector3(1.736,.083,.041),LEMON,LIT)
	box(Vector3(0,.011,-1.432),Vector3(2.328,.021,.308),STEEL,ZINC)
	box(Vector3(0,.021,-1.311),Vector3(2.286,.021,.056),LEMON,LIT)
	for n in 37:
		box(Vector3((n-18)*.4,.011,-2.305),Vector3(.383,.022,.248),LEMON,LACQUER)
	box(Vector3(0,3.53,-4.724),Vector3(14.,.12,.51),COAL,ZINC)
	box(Vector3(0,3.454,-4.723),Vector3(4.23,.048,.097),accent,LIT)

func door(side: int):
	var x=side*.524
	box(Vector3(x,1.323,0),Vector3(1.042,2.658,.132),Color("adb7a5"),LACQUER)
	soft(Vector3(x,1.7,.065),Vector3(.831,1.101,.084),.041,SOOT,RUBBER)
	soft(Vector3(x,1.704,.093),Vector3(.728,1.016,.052),.025,NIGHT,SCALES)
	box(Vector3(x,.65,.069),Vector3(1.032,.218,.019),MINT,IRON)
	box(Vector3(x,.857,.072),Vector3(1.033,.028,.019),HONEY,LIT)
	box(Vector3(side*.033,1.28,.069),Vector3(.063,2.66,.038),SOOT,RUBBER)

func gate():
	tiles(8.63,-3.,10.34,Color("bcc4b5"),.822)
	box(Vector3(0,4.041,-3.6),Vector3(8.9,.167,14.243),Color("c4c2ae"),LIME)
	box(Vector3(0,1.95,3.11),Vector3(8.88,4.211,.212),MINT,LACQUER)
	box(Vector3(0,1.98,-10.38),Vector3(9.91,4.17,.152),Color("dbecd4"),LIT)
	for s in [-1,1]:
		box(Vector3(4.35*s,2.,-3.6),Vector3(.152,4.,13.47),Color("bfd7c9"),LIME)
		box(Vector3(4.24*s,1.129,-3.6),Vector3(.079,.228,13.47),MINT,IRON)
		for i in 4:
			var z=1.12-2.993*i
			box(Vector3(3.722*s,2.,z),Vector3(.587,4.122,.611),PEARL,LACQUER)
			box(Vector3(3.722*s,1.839,z),Vector3(.608,.292,.634),MINT,IRON)
			if s>0:
				box(Vector3(0,3.873,z),Vector3(4.212,.147,.243),COAL,ZINC)
				box(Vector3(0,3.792,z),Vector3(3.831,.034,.113),BRIGHT,LIT)
		box(Vector3(s*.861,.012,-4.727),Vector3(.048,.016,8.591),HONEY,LACQUER)
		for q in [1.212,2.697]:
			var foot=Vector3(q*s,.562,-7.384)
			soft(foot,Vector3(.41,1.143,1.785),.109,STEEL,ZINC)
			soft(foot+Vector3.UP*.574,Vector3(.427,.107,1.812),.171,NIGHT,IRON)
			box(foot+Vector3(0,.227,.898),Vector3(.246,.234,.023),SOOT,RUBBER)
			box(foot+Vector3(0,.565,.844),Vector3(.311,.052,.124),COLD,LIT)
			for n in [-1,1]:
				box(foot+Vector3(.044*n,.228,.918),Vector3(.039,.135,.022),COLD,LIT,Basis(Vector3.BACK,n*.72))
		box(Vector3(1.255*s,2.,-7.551),Vector3(.22,4.,.26),MINT,IRON)
		box(Vector3(1.222*s,1.672,-7.396),Vector3(.071,2.976,.071),COLD,LIT)
	for i in 7: arrow(Vector3(0,.017,-.763-i*.761),.533,Color("327f83"))
	box(Vector3(0,2.926,-7.426),Vector3(7.81,.987,.281),NIGHT,IRON)
	box(Vector3(0,2.598,-7.263),Vector3(7.553,.022,.069),HONEY,LIT)
	for s in [-1,1]:
		var p=Vector3(2.825*s,2.938,-7.258)
		box(p,Vector3(.431,.129,.019),BRIGHT,LIT)
		box(p,Vector3(.128,.43,.023),BRIGHT,LIT)

func construct(kind: String,r: Dictionary):
	match kind:
		"hooks","flood","veil": carriage(r)
		"ward": ward()
		"kiln": foundry(r)
		"claim": claim()
		"stop": stop(r.kind)
		"gate","safe": gate()

# The first strip of daybreak is between two triage tents. The parapet,
# incoming vans and skyline are successively further away from the apron.
func apron():
	var sand=Color("cfb991")
	var chalk=Color("dad6b4")
	var asphalt=Color("757570")
	var horizon=Color("a29a8c")
	for i in 23:
		var x=(i-11)*1.95
		var h=2.38+absf(2.77*sin(i*4.91))*smoothstep(.0,6.,absf(x))
		var at=Vector3(x,0,-18.3+sin(7.*i))
		box(at+Vector3.UP*h*.5,Vector3(1.92,h,1.23),horizon.darkened(.23*sin(i*4.)),LIME)
		box(at+Vector3.UP*h,Vector3(1.98,.123,1.32),asphalt,STONE)
		box(at+Vector3(.19,h+.14,0),Vector3(.61,.26,.631),horizon,LIME)
		if i%3==0: rod(at+Vector3.UP*h,at+Vector3.UP*(h+.78),.023,COAL,IRON,6)
		for side in [-1,1]:
			for n in floori(h/.647):
				var p=at+Vector3(.461*side,.319+n*.636,.621)
				box(p,Vector3(.623,.419,.029),Color("756b5a") if (i+n)%5!=0 else PARCHMENT,LIME if (i+n)%5!=0 else LIT)
				box(p+Vector3(0,-.21,.041),Vector3(.752,.062,.153),horizon,STONE)
	for i in 9:
		var p=Vector3(i*2.33-9.32,0,-13.47)
		box(p+Vector3.UP*.381,Vector3(2.323,.762,.312),MINT,STONE)
		for n in 12:
			var a=p+Vector3(-1.04+n*.19,.732,0)
			rod(a,a+Vector3.UP*.813,.014,COAL,IRON,6)
		box(p+Vector3(0,1.39,.02),Vector3(2.34,.061,.05),STEEL,IRON)
		box(p+Vector3(1.166,.755,0),Vector3(.101,1.53,.349),STEEL,ZINC)
	box(Vector3(0,-.14,-7.876),Vector3(20.22,.278,25.38),asphalt,STONE)
	for i in 20:
		box(Vector3(0,.001,-i*.816),Vector3(10.18,.004,.012),COAL,RUBBER)
	for i in 6:
		var p=Vector3(0,.015,-4.238-i*.978)
		arrow(p,.58,PEARL)
	for s in [-1,1]:
		var base=Vector3(s*3.28,0,-7.434)
		# Ribs and fabric of a folding ambulance bay.
		for q in [-1,1]:
			var x=2.061*q
			var pin=base+Vector3(x,0,1.57)
			rod(pin,pin+Vector3.UP*2.746,.038,STEEL,ZINC)
			rod(pin+Vector3.UP*2.682,base+Vector3(0,3.354,1.57),.028,STEEL,ZINC)
			box(pin+Vector3.UP*.072,Vector3(.258,.145,.319),COAL,RUBBER)
			box(base+Vector3(x*.5,3.03,0),Vector3(2.249,.083,3.88),chalk,LIME,Basis(Vector3.BACK,-q*.317))
		box(base+Vector3(0,2.591,1.739),Vector3(4.26,.312,.098),MINT,LACQUER)
		box(base+Vector3(0,2.46,1.79),Vector3(4.21,.031,.02),PARCHMENT,LIT)
		box(base+Vector3(0,1.364,-1.77),Vector3(4.08,2.71,.071),sand,LIME)
		for q in 16:
			var p=base+Vector3(q*.253-1.89,1.376,-1.726)
			box(p,Vector3(.132,2.661,.021),sand.lightened(.12),LIME,Basis(Vector3.UP,.369))
		for dims in [Vector3(.157,.751,.103),Vector3(.76,.166,.102)]:
			box(base+Vector3(-s*.559,1.75,-1.631),dims,RED,LACQUER)
		var counter=base+Vector3(.14*s,.429,.358)
		soft(counter,Vector3(3.023,.831,1.114),.062,PEARL,LACQUER)
		box(counter+Vector3(0,.003,.56),Vector3(2.993,.198,.018),MINT,LACQUER)
		soft(counter+Vector3.UP*.431,Vector3(3.127,.067,1.219),.065,STEEL,ZINC)
		for i in 4:
			var p=counter+Vector3((i*.548-.79)*s,.465,.084)
			if i%2:
				box(p+Vector3.UP*.173,Vector3(.461,.339,.294),NIGHT,IRON)
				box(p+Vector3.UP*.331,Vector3(.487,.072,.329),MINT,IRON)
				box(p+Vector3(.0,.156,.15),Vector3(.193,.097,.01),PEARL,LACQUER)
			else:
				for a in 7: box(p+Vector3(.007*sin(a),.015+a*.031,0),Vector3(.307,.028,.264),chalk if a%2 else PEARL,LIME)
		var bay=Vector3(.817*s,0,-8.55)
		for i in 3:
			var a=bay+Vector3(.1*i*s,0,-1.134*i)
			rod(a,a+Vector3.UP*.883,.043,NIGHT,IRON)
			rod(a,a+Vector3.UP*.063,.158,STEEL,ZINC)
			rod(a+Vector3.UP*.77,a+Vector3.UP*.879,.053,LEMON,LACQUER)
			if i!=2: box(a+Vector3(.048*s,.717,-.563),Vector3(.012,.087,1.143),MINT,IRON,Basis(Vector3.UP,-.088*s))
		var light=Vector3(3.22*s,0,-11.397)
		rod(light,light+Vector3.UP*4.25,.046,STEEL,ZINC)
		rod(light+Vector3.UP*4.215,light+Vector3(-1.07*s,4.44,0),.043,STEEL,ZINC)
		box(light+Vector3(-1.13*s,4.427,0),Vector3(.65,.086,.298),PARCHMENT,LIT)
	# A welcome board at the head of the path, not a blank back wall.
	var board=Vector3(0,2.143,-11.847)
	for s in [-1,1]: rod(board+Vector3(s*1.168,-2.143,0),board+Vector3(s*1.168,.319,0),.042,STEEL,ZINC)
	casting(board,Vector3(2.512,.716,.129),.075,JADE,MINT)
	box(board+Vector3(0,-.271,.076),Vector3(2.389,.043,.016),PARCHMENT,LIT)
