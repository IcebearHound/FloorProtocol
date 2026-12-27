extends SceneTree
## The two street keepers share a folding bamboo frame, but not a silhouette.
## Bake once. Never cut a coat or a paper panel when a chase starts.
const Tailor=preload("res://scripts/campaign/night_tailor.gd")
const Uniform=preload("res://scripts/campaign/night_uniform.gd")
const DEST="res://assets/fieldwork/rain_watch.res"

class Cut extends Tailor:
	const BLACK=Color("242227")
	const RED=Color("922e22")
	const BUFF=Color("b2a183")
	const WRAP=Color("cec3a7")
	const RUST=Color("66463b")
	const MUD=Color("302729")

	func coat(pale: bool):
		var dye=Color("8e8773") if pale else Color("30343b")
		# A loose storm cape over the buttoned coat, turned collar, double
		# stitched placket, short steel chain and a stamped square of cloth.
		cut([[-.207,.258,.184,0,0,.52],[-.197,.262,.19],[-.126,.242,.174],[-.04,.237,.17],[.066,.211,.154],[.098,.225,.162],[.128,.214,.161],[.25,.228,.171],[.394,.249,.179],[.46,.253,.164,-.01],[.518,.217,.155,-.022],[.587,.122,.109,-.026]],dye,.037,40)
		cut([[.219,.311,.22,-.024,0,.43],[.231,.321,.226,-.026],[.262,.309,.218,-.027],[.391,.302,.202,-.018],[.464,.301,.182,-.016],[.534,.25,.164,-.024],[.608,.143,.138,-.019],[.642,.146,.142,-.019]],dye.lightened(.023),.029,46)
		band(.24,.32,.224,.014,MUD,-.022,.008)
		band(.257,.318,.224,.005,BUFF,-.022,.008)
		band(.15,.232,.186,.057,BLACK)
		band(.148,.235,.19,.009,RED)
		band(.621,.157,.157,.066,dye.darkened(.4),-.009)
		var fold=PackedVector3Array([Vector3(-.034,-.202,.194),Vector3(-.024,.051,.172),Vector3(.012,.142,.2),Vector3(.009,.23,.207),Vector3(.009,.4,.197),Vector3(.015,.54,.149),Vector3(.021,.61,.145)])
		sweep(fold,.006,BLACK,CLOTH)
		for i in 6:
			var at=fold[i]
			turn(at,[Vector2(.012,0),Vector2(.012,.009),Vector2(.008,.012),Vector2(.003,.011)],BRASS,METAL,14,FRONT)
			rod(at-Vector3(.05,0,0),at,.004,BLACK,CLOTH,6)
		for i in [-1,1]:
			var badge=Basis(Vector3.UP,.38*i)*Basis(Vector3.BACK,.05*i)
			soft(Vector3(i*.142,.327,.171),Vector3(.086,.084,.006),.003,BUFF if pale else BLACK,WAX,badge)
			for j in 3:
				var x=i*.142+(j-1)*.021
				box(Vector3(x,.326,.177-.38*i*(x-i*.142)),Vector3(.009,.048 if j==0 else .032,.002),RED if pale else BUFF,WAX,badge)
		for i in 3:
			var a=.16*i
			receipt(Vector3(.11-a*.26,.109,.179+a*.061),Basis(Vector3.RIGHT,-.09-a)*Basis(Vector3.BACK,.23-a*1.32),.206+.05*sin(8.*a),.063)

	func tails(pale: bool):
		var dye=Color("847966") if pale else Color("292a31")
		# A pair of ragged, weighted tails, open at the front. No rigid
		# inverted cone swinging out of the knee on a run.
		use(CLOTH)
		var n=27
		var start=count
		for j in 7:
			var v=j/6.
			for i in n:
				var u=i/float(n-1)
				var a=lerpf(-1.59,1.46-.41*(1.-v),u)
				var fold=sin(a*21.+v*.82)*.016+sin(a*13.-v*3.1)*.009
				var hem=(1.-v)*(.12*u+.024*sin(8.*i)-.04*cos(34.*u))
				var at=Vector3((.19+fold-.077*v)*cos(a),lerpf(-.746 if pale else -.65,-.008,v)+hem,(.272+fold-.103*v)*sin(a)-.064*(1.-v))
				point(at,Vector3(cos(a),-.08,sin(a)).normalized(),dye.darkened(.13+.18*(1.-v)+.12*sin(19.*a+v*.8)) if j!=1 else dye.lightened(.052))
			if j: join(start+(j-1)*n,n,false)

	func sleeve(pale: bool,lower: bool):
		var c=Color("88806c") if pale else Color("2b2b30")
		if lower:
			cut([[-.363,.086,.093],[-.327,.08,.083],[-.303,.083,.081],[-.263,.071,.072],[-.245,.079,.083],[-.154,.09,.088],[-.11,.076,.078],[-.092,.087,.087],[-.02,.093,.092],[.048,.075,.075]],c,.039)
			band(-.326,.088,.092,.029,BLACK)
			band(-.308,.088,.09,.007,RED)
		else:
			cut([[-.363,.08,.076],[-.296,.09,.091],[-.265,.076,.084],[-.24,.094,.092],[-.101,.105,.106],[-.072,.115,.113],[.021,.106,.116],[.072,.066,.075],[.093,.022,.038]],c,.036)
			band(-.21,.108,.107,.049,RED if pale else BLACK)
			band(-.186,.109,.106,.009,BUFF)

	func veil(pale: bool):
		# The face is wrapped in overlapping strips, with a deep sunken
		# crease where the eyes should be. No billboard and no glass eyes.
		var cloth=Color("383238") if pale else Color("ac9a82")
		cut([[-.107,.07,.08],[-.053,.083,.106,.01],[.018,.094,.116,.018],[.059,.117,.131,.018],[.097,.116,.119,.011],[.128,.121,.137,.006],[.209,.127,.127,-.003],[.25,.109,.113,-.014],[.287,.082,.086,-.02],[.302,.026,.039,-.024]],cloth,.024,40)
		for j in 7:
			var y=.004+j*.038
			var width=.121-.023*absf(.122-y)*8.
			var length=.138+.002*sin(j)
			if j in [2,3]: length-=.019
			band(y,width+.008,length,.046,cloth.darkened(.11+.13*sin(j*7.)),.016-.09*y,.093*sin(j*4.),CLOTH)
		band(.096,.123,.131,.024,BLACK,.008,-.011)
		band(.132,.127,.142,.008,RED,.005,.031)
		band(.067,.129,.141,.005,RED,.007,-.062)
		# Cross-wound thread sinks into the cloth instead of drawing a mouth.
		band(.143,.137,.152,.012,RED,.014,-.31)
		band(.119,.134,.152,.006,STAIN,.013,.42)
		for i in range(12):
			var a=i*8.5
			var x=.062*sin(a)-.028
			var front=.171-x*x*5.3
			rod(Vector3(x,.134+.039*sin(a),front),Vector3(x-.012*sin(a*3.),.05-.04*cos(a*1.7),front-.024),.0016,STAIN,WAX,5)
		# Ropes of hair are crushed flat over the crown and peel away below
		# the jaw. One patch of stained linen shows between the wet strands.
		for i in 96:
			var a=i*.066+2.19
			var dx=cos(a); var dz=sin(a)
			if dz>.83 and dx>.04 and not pale: continue
			if pale and dx>.52 and dz>-.46: continue
			var drape=.401+.231*(.5+.5*sin(i*6.81))+.29*absf(cos(i*.317))
			var path=PackedVector3Array()
			for j in 12:
				var t=j/11.
				var r=.018+.13*sqrt(maxf(0.,1.-pow(1.-minf(1.,t*3.4),2.)))+.153*smoothstep(.32,.79,t)+.009*sin(t*6.+i)
				var y=.309-drape*t
				path.append(Vector3(r*dx+.009*sin(i+t*11.)-.076*maxf(dz,0.)*t,y,(r+.018)*dz-.019+.037*t))
			sweep(path,.006+.004*cos(i),Color("141114").lightened(.033*(1.+cos(a*4.))),CLOTH,5)
		if pale:
			# A solitary small brass mouth, not a pair of earphones.
			turn(Vector3(.113,.115,-.016),[Vector2(.036,0),Vector2(.043,.015),Vector2(.035,.025),Vector2(.056,.04),Vector2(.054,.045),Vector2(.049,.044),Vector2(.03,.032)],IRON,METAL,24,Basis(Vector3.BACK,-PI*.5))
			rod(Vector3(.13,.11,-.016),Vector3(.143,.11,-.016),.03,BLACK,WAX)
		else:
			receipt(Vector3(.114,.143,.116),Basis(Vector3.UP,1.17)*Basis(Vector3.RIGHT,-.22),.209,.047)

	func grip():
		cut([[-.067,.034,.047],[-.035,.043,.05],[-.009,.052,.051],[.056,.047,.042],[.08,.034,.024]],Color("574439"),.028,16,WAX)
		for i in 4:
			var y=.052-.027*i
			sweep(PackedVector3Array([Vector3(-.023,y,.023),Vector3(.005,y,.067),Vector3(.044,y,.077),Vector3(.081,y,.055),Vector3(.082,y,.028)]),.012,Color("a38c76").darkened(.056*i),WAX)
		sweep(PackedVector3Array([Vector3(.023,.06,0),Vector3(.073,.04,.014),Vector3(.069,.022,.061)]),.016,Color("b7997f"),WAX)

	func bamboo():
		rod(Vector3(0,-.201,0),Vector3(0,.953,0),.011,Color("ba884a"),WOOD,12)
		turn(Vector3.ZERO,[Vector2(.003,-.203),Vector2(.019,-.199),Vector2(.02,-.184),Vector2(.016,-.169),Vector2(.016,.116),Vector2(.022,.125),Vector2(.021,.146),Vector2(.009,.146)],BLACK,GLAZE)
		for i in 12:
			rod(Vector3(0,.127-i*.024,0),Vector3(0,.131-i*.024,0),.017,BRASS if i%4==0 else RED,WAX)
		for h in [.31,.483,.69,.872]:
			rod(Vector3(0,h,0),Vector3(0,h+.022,0),.015,IRON)
		rod(Vector3(0,.874,0),Vector3(0,.964,0),.02,IRON)
		turn(Vector3(0,.958,0),[Vector2(.018,.0),Vector2(.014,.028),Vector2(.005,.066)],BRASS,METAL)
		# A matching door-cord, through a hole in the handle.
		sweep(PackedVector3Array([Vector3(0,-.194,0),Vector3(.021,-.204,0),Vector3(.026,-.264,.011),Vector3(0,-.337,0),Vector3(-.026,-.266,-.012),Vector3(0,-.194,0)]),.004,RED,WAX)
		rod(Vector3(0,-.35,0),Vector3(0,-.322,0),.016,BRASS)

	func bell():
		turn(Vector3.ZERO,[Vector2(.04,-.107),Vector2(.072,-.095),Vector2(.083,-.061),Vector2(.078,-.026),Vector2(.056,.0),Vector2(.028,.014)],BRASS,METAL)
		rod(Vector3(0,.018,0),Vector3(0,-.015,0),.017,RUST)
		band(-.075,.087,.087,.008,RED)
		rod(Vector3(0,-.104,0),Vector3(0,-.131,0),.022,TAR)
		for i in 7:
			rod(Vector3(.01*cos(i),-.126,.012*sin(i)),Vector3(.04*cos(i),-.26-.033*cos(i*2.),.037*sin(i)),.004,RED,WAX,6)

	func canopy():
		# Radius is stored in UV.y. The common vertex deformation turns ribs
		# and cloth together around their cap as the runner slides down.
		use(WAX)
		var n=24
		for k in n:
			var first=count
			for j in 19:
				var v=j/18.
				for i in 7:
					var u=i/6.
					var a=(k+u)*TAU/n
					var dip=sin(u*PI)
					var r=.007+v*(.714-.032*dip*pow(v,4.))
					var y=-.054*v-.156*v*v-dip*.018*sin(PI*v*.84)
					var normal=Vector3(cos(a)*(.09+.49*v),1.,sin(a)*(.09+.49*v)).normalized()
					tool.set_uv(Vector2(k+u,v))
					point(Vector3(r*cos(a),y,r*sin(a)),normal,Color.WHITE)
				if j: join(first+(j-1)*7,7,false)
		var mesh=bake()
		var shade=ShaderMaterial.new()
		shade.shader=preload("res://shaders/rain_paper.gdshader")
		shade.set_shader_parameter("fibre",preload("res://assets/fieldwork/carriage_condensation.png"))
		mesh.surface_set_material(0,shade)
		return mesh

var stock=MeshLibrary.new()
var order=0

func add(label: String,mesh: ArrayMesh):
	stock.create_item(order)
	stock.set_item_name(order,label)
	stock.set_item_mesh(order,mesh)
	order+=1

func _initialize():
	for pale in [false,true]:
		var code="Ash" if pale else "Ink"
		for cut in ["coat","tails","veil","upper","lower"]:
			var b=Cut.new()
			match cut:
				"coat": b.coat(pale)
				"tails": b.tails(pale)
				"veil": b.veil(pale)
				"upper","lower": b.sleeve(pale,cut=="lower")
			add(code+cut,b.bake())
	for cut in ["Glove","Trouser","Shin","Boot"]:
		var b=Uniform.new(); b.sew(cut,"stalker"); add(cut,b.bake())
	for cut in ["grip","bamboo","bell"]:
		var b=Cut.new(); b.call(cut); add(cut,b.bake())
	add("canopy",Cut.new().canopy())
	var status=ResourceSaver.save(stock,DEST,ResourceSaver.FLAG_COMPRESS)
	print("RAIN tailored ",order," pieces: ",error_string(status))
	quit(0 if status==OK else 1)
