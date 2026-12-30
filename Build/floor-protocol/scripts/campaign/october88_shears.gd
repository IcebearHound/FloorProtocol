extends "res://scripts/campaign/october88_cast.gd"
## Side returns keep the two original drawers and the egress gate free.
## Release a partial hold and the blades spring back without breaking silk.
const Case=preload("res://scripts/campaign/october88_case.gd")
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const MEMO=preload("res://assets/october88/memo.png")
const CUT=Vector3(0,.037,.201)
const RED=Color("ff3920")
var blades=[]
var cords=[]
var lamps=[]
var cards=[]
var scissors: Node3D
var grip: MeshInstance3D
var plate: MeshInstance3D
var receipt: MeshInstance3D
var status: Label3D
var last_title=""
var last_status=""
var last_lamps=-1

func install(parent: Node3D,world):
	var post=world.layout.frames.shears
	scissors=pivot(parent,"Post07",post.global_position,post.global_rotation.y)
	scissors.scale=Vector3.ONE*.696
	var at=scissors.transform*CUT
	world.target(File.KEYS[2],at,File.CAPTIONS[2]+" · 按住 E",Vector3(.29,.792,.858))
	world.targets[File.KEYS[2]]["front"]=Vector3.LEFT
	world.targets[File.KEYS[2]]["reach"]=File.REACH
	wheel()
	var meal=world.layout.frames.meal
	var altar=pivot(parent,"PlaceAtTable",meal.global_position,meal.global_rotation.y)
	altar.scale=Vector3.ONE*.744
	setting(altar)

func wheel():
	casting(Vector3(0,0,.052),Vector3(2.353,1.696,.102),.186,IRON,BLUE)
	casting(Vector3(0,0,.108),Vector3(2.30,1.653,.012),.148,COPPER)
	casting(Vector3(0,0,.117),Vector3(2.267,1.616,.012),.138,IRON,NIGHT)
	for i in 3:
		var y=.349-.34*i
		seal(scissors,Vector3(-.949,y,.146),i,.123)
		lamps.append(jewel(scissors,Vector3(-.758,y,.143),.026,GOLD))
	for n in 4:
		var at=Vector3(.936,.367-.197*n,.139)
		lamps.append(jewel(scissors,at+Vector3.LEFT*.111,.039,GOLD))
		letters(scissors,at+Vector3.RIGHT*.036,["制动","交班","早餐","门禁"][n],.067)
	for side in [-1,1]:
		for y in [-.683,.683]: stud(Vector3(side*1.043,y,.127),1.53)
	turn(Vector3(0,.04,.126),[Vector2(.412,.0),Vector2(.412,.02),Vector2(.398,.029),
		Vector2(.379,.029),Vector2(.375,.012)],Color.WHITE,COPPER,52,FACE)
	for i in 36:
		var axis=Basis(Vector3.BACK,TAU*i/36.)
		box(Vector3(0,.04,.137)+axis*Vector3(0,.356,0),Vector3(.009,.032,.01),
			GOLD if i%3==0 else BLUE,PAINT,axis)
	for side in [-1,1]:
		var clamp_pin=Vector3(.635*side,.222,.208)
		rod(clamp_pin-Vector3.BACK*.094,clamp_pin+Vector3.BACK*.047,.039,Color.WHITE,COPPER,18)
		stud(clamp_pin+Vector3.BACK*.047,1.58)
		var silk=new()
		silk.ribbon(.643,-side,.031,.008)
		var end=silk.attach(scissors,"Silk")
		end.position=clamp_pin
		cords.append(end)
		var die=new()
		die.jaw(side)
		var blade=die.attach(scissors,"Shear")
		blade.position=CUT+Vector3.BACK*.023*side
		blade.rotation.z=.492*side
		blades.append(blade)
	rod(CUT+Vector3.FORWARD*.086,CUT+Vector3.BACK*.061,.035,Color.WHITE,COPPER,24)
	stud(CUT+Vector3.BACK*.058,2.1)
	var latch=preload("res://scripts/campaign/october88_cast.gd").new()
	latch.casting(Vector3.ZERO,Vector3(.442,.055,.036),.016,COPPER)
	for x in [-.166,.166]: latch.stud(Vector3(x,0,.019))
	grip=latch.attach(scissors,"Safety")
	grip.position=Vector3(0,-.162,.271)
	plate=sign_at(scissors,Vector3(0,.625,.149),1.226,2)
	receipt=sign_at(scissors,plate.position,1.226,3); receipt.hide()
	status=letters(scissors,Vector3(0,-.463,.15),"",.093,GOLD)
	cards.append(letters(scissors,Vector3(0,-.652,.15),"",.073))
	attach(scissors,"Brake")
	pool(scissors,Vector3(0,1.002,.797),1.1)

func ribbon(span: float,side: int,sag: float,width: float):
	# A woven strip with two creases and a single embroidered edge.
	use(CLOTH)
	var start=count
	for i in 25:
		var f=i/24.
		for j in 5:
			var v=(j-2)*.5
			var fold=.009*sin(PI*(1.38*v+f*3.))
			var center=Vector3(side*span*f,-sag*4.*f*(1.-f),fold)
			point(center+Vector3(0,v*width*3.,0),Vector3(.05*f,-fold*38.,1.).normalized(),
				GOLD if j==4 else RED if j in [1,3] else VARNISH)
		if i>0: join(start+(i-1)*5,5,false)

func jaw(side: int):
	# Each blade narrows along its outside spine. Both ground inside
	# edges stay on the centre line as the overlapping blades close.
	var bevel=[Vector2(-1,0),Vector2(-.8,-1),Vector2(.58,-1),Vector2(1,0),Vector2(.58,1),Vector2(-.8,1)]
	use(ZINC)
	var start=count
	for ring in [Vector2(-.032,.012),Vector2(.007,.035),Vector2(.096,.028),Vector2(.242,.017),Vector2(.344,.0008)]:
		for v in bevel:
			var pos=Vector3((v.x-.76*side)*ring.y,ring.x,v.y*.009)
			point(pos,Vector3(v.x*.46,0,v.y).normalized(),Color.WHITE if v.x*side>.5 else SHADE)
		if count>start+6: join(count-12,6)
	cap(start,6,false); cap(count-6,6,true)
	box(Vector3(0,-.079,0),Vector3(.032,.163,.023),Color.WHITE,COPPER)
	var path=PackedVector3Array()
	for i in 29:
		var a=TAU*i/28.
		path.append(Vector3(.074*sin(a)-.018*side,-.211+.087*cos(a),0))
	sweep(path,.018,VARNISH,IRON,10)
	rod(Vector3(0,-.112,0),Vector3(0,-.082,0),.023,Color.WHITE,COPPER,14)

func setting(altar: Node3D):
	var china=new()
	# One empty place. The lacquered sticks balance on the blue rim.
	china.soft(Vector3(0,-.318,.252),Vector3(1.724,.08,.487),.065,NIGHT,IRON)
	china.soft(Vector3(0,-.276,.25),Vector3(1.698,.018,.466),.056,CREAM,GLAZE)
	for side in [-1,1]:
		china.rod(Vector3(.604*side,-.602,0),Vector3(.604*side,-.358,.381),.027,Color.WHITE,COPPER)
		china.rod(Vector3(.604*side,-.595,0),Vector3(.604*side,-.595,.026),.057,Color.WHITE,COPPER,18)
	var foot=Vector3(-.489,-.264,.242)
	china.turn(foot,[Vector2(.079,0),Vector2(.08,.028),Vector2(.118,.054),
		Vector2(.156,.097),Vector2(.186,.17),Vector2(.184,.18),Vector2(.173,.18),
		Vector2(.143,.104),Vector2(.089,.067),Vector2(0,.063)],Color("fffaf2"),GLAZE,40)
	for y in [.149,.16]:
		china.turn(foot,[Vector2(.182-.4*(.16-y),y),Vector2(.184-.4*(.16-y),y+.005)],BLUE,GLAZE,40)
	for side in [-1,1]:
		var tip=foot+Vector3(-.302,.191,.034*side)
		china.rod(tip,tip+Vector3.RIGHT*.61,.012,Color("613320"),WOOD)
		china.rod(tip+Vector3.RIGHT*.421,tip+Vector3.RIGHT*.616,.015,VARNISH,GLAZE)
		for x in [.432,.447,.589]:
			china.rod(tip+Vector3.RIGHT*x,tip+Vector3.RIGHT*(x+.008),.016,Color.WHITE,COPPER)
	# Fold-out brass rest with the actual handwriting, clear of both
	# chopsticks. The same original is filed with the three sightings.
	var rest=Vector3(.335,-.043,.286)
	var tilt=Basis(Vector3.RIGHT,-.205)
	china.pose=Transform3D(tilt,rest)
	china.casting(Vector3.ZERO,Vector3(.965,.464,.023),.012,COPPER)
	paper(altar,rest+tilt.z*.013,Vector2(.919,.46),MEMO,.4).basis=tilt
	china.pose=Transform3D.IDENTITY
	for x in [-.026,.709]:
		china.rod(Vector3(x,-.265,.106),Vector3(x,.091,.254),.012,Color.WHITE,COPPER)
	# The two tails and knot echo the ribbon tied at the first door.
	for side in [-1,1]:
		china.pose=Transform3D(Basis(Vector3.BACK,-side*.18),Vector3(0,.222,.065))
		china.ribbon(.858,side,.051,.016)
		china.pose=Transform3D.IDENTITY
		var path=PackedVector3Array()
		for i in 23:
			var a=TAU*i/22.
			path.append(Vector3(.109*side*(1.-cos(a)),.225+.059*sin(a),.074+.021*sin(2.*a)))
		china.sweep(path,.026,RED,CLOTH)
	china.soft(Vector3(0,.222,.087),Vector3(.103,.066,.098),.022,VARNISH,CLOTH,FACE)
	cards.append(letters(altar,Vector3(0,-.487,.047),"",.071,NIGHT))
	china.attach(altar,"LastSupper")
	pool(altar,Vector3(0,.315,.844),.85)

func present(game,file: Dictionary):
	var s=game.state
	var choice=file.get("choice","")
	var retired=choice=="retire"
	var locked=not choice.is_empty()
	var age=s.elapsed-file.get("filed",INF)
	var shown=File.STAMPS[File.CHOICES.find(choice)] if locked else File.lock_reason(s)
	var released=shown.is_empty()
	var flags=s.get("imprints",{}).get("notices",{})
	var mask=0
	for i in 3:
		if flags.has(Case.TAGS[i]): mask|=1<<i
	for i in 4:
		if file.get(["brake","receipt","meal","gate"][i],false): mask|=1<<(3+i)
	if mask!=last_lamps:
		for i in 7: lamps[i].emission_energy_multiplier=1.66 if mask&(1<<i) else .027
		last_lamps=mask
	var pending=file.get("offer",{}).get("key")==File.KEYS[2]
	if released: shown="等左窗落印" if pending else "只剪岗号   姓名留底"
	if shown!=last_status:
		last_status=shown; status.text=shown
		game.world.targets[File.KEYS[2]].title=File.CAPTIONS[2]+" · 按住 E" if released else shown
	var title=("已下班   " if retired else "当值人   ")+Case.resident(s)
	if title!=last_title:
		for label in cards:
			label.text=title
			label.pixel_size=minf(.071,1.52/maxi(1,title.length()))/56.
		last_title=title
	var progress=1. if retired else .0
	if released:
		for p in game.players.values():
			if p.hold_key==File.KEYS[2]: progress=maxf(progress,.49*p.hold_progress/File.HOLD)
		if pending: progress=.49
	for i in 2:
		var side=i*2.-1.
		blades[i].rotation.z=side*(.492-.5*smoothstep(.0,1.,progress))
		# Take the sag out of both silk halves before a single fibre is cut.
		cords[i].scale.y=1.-.82*smoothstep(.0,.49,progress) if not retired else lerpf(.18,1.,smoothstep(.0,.42,age))
		cords[i].rotation.z=side*1.48*smoothstep(.0,.684,age) if retired else .0
	grip.visible=not released and not retired
	receipt.visible=retired and age>.342
	plate.visible=not receipt.visible
	if retired and age<1.46:
		var click=file.filed
		var pos=scissors.position
		game.world.imprint.play(game,click+.035,"case_clasp",pos,-1.)
		game.world.imprint.play(game,click+.367,"drawer_catch",pos,-6.)
		game.world.imprint.play(game,click+1.102,"desk_chair",pos+Vector3.LEFT*2.97,-5.)
