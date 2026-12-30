extends "res://scripts/campaign/casting_surface.gd"
## A two-foot vacuum yoke and a slip joint drawn against the actual
## replacement light. Local +Z faces the room, +X runs along the sill.
const Feedback=preload("res://scripts/world_interaction_audio.gd")
const LINER=Color("c2cfc6")
const INWARD=Basis(Vector3.UP,-PI*.5)
const GRIP=Vector3(0,0,.137)
const UPPER=Vector3(.468,.013,.023)
const CLOSE=.89

static func words(progress: float) -> String:
	if progress<=0.: return "拆板换窗"
	if progress<.14: return "松开固定扣"
	if progress<.43: return "收起木板"
	if progress<.72: return "扶正新玻璃"
	if progress<CLOSE: return "压紧密封边"
	return "卸下吸盘"

func yoke():
	# Concentric rubber skirts meet the room-facing glass, including
	# the compression ring under the metal plunger and the inlet valve.
	for s in [-1.,1.]:
		var foot=Vector3(.159*s,0,0)
		turn(foot,[Vector2(.101,0),Vector2(.102,.006),Vector2(.094,.013),
			Vector2(.072,.018),Vector2(.065,.029),Vector2(.02,.033)],Color.WHITE,RUBBER,40,FACE)
		turn(foot,[Vector2(.071,.02),Vector2(.071,.029),Vector2(.06,.034),
			Vector2(.05,.038),Vector2(.043,.063),Vector2(.034,.066),Vector2(.027,.066)],Color.WHITE,ORANGE,36,FACE)
		rod(foot+Vector3.BACK*.032,foot+Vector3.BACK*.079,.027,Color.WHITE,ZINC,24)
		for k in 6:
			var radial=Vector3(cos(TAU*k/6.),sin(TAU*k/6.),0)
			stud(foot+radial*.055+Vector3.BACK*.034,.43)
		casting(foot+Vector3.BACK*.079,Vector3(.074,.066,.028),.023,JADE)
		rod(foot+Vector3.BACK*.079,Vector3(.119*s,0,.137),.023,Color.WHITE,ORANGE,22)
		rod(foot+Vector3(-.037,0,.088),foot+Vector3(.037,0,.088),.009,Color.WHITE,ZINC,18)
		casting(foot+Vector3(.028*s,0,.094),Vector3(.091,.037,.019),.012,IRON)
		for k in 3:
			casting(foot+Vector3((.031+k*.011)*s,0,.105),Vector3(.005,.026,.004),.002,ZINC)
		rod(Vector3(.111*s,0,.137),Vector3(.129*s,0,.137),.026,Color.WHITE,ZINC,20)
		rod(Vector3(.114*s,0,.137),Vector3(.127*s,0,.137),.027,Color.WHITE,ORANGE,24)
	turn(GRIP,[Vector2(.023,-.117),Vector2(.026,-.109),Vector2(.026,-.101),Vector2(.021,-.097),
		Vector2(.021,.097),Vector2(.026,.101),Vector2(.026,.109),Vector2(.023,.117)],Color.WHITE,RUBBER,28,AXLE)
	for k in range(-9,10):
		var h=float(k)*.0096
		turn(GRIP,[Vector2(.02,h-.0034),Vector2(.022,h-.002),Vector2(.022,h+.002),Vector2(.02,h+.0034)],Color.WHITE,RUBBER,20,AXLE)

func base_plate():
	casting(Vector3.ZERO,Vector3(.196,.171,.014),.015,IRON)
	for v in [-.065,.065]:
		casting(Vector3(0,v,.01),Vector3(.208,.031,.016),.006,ZINC)
		for sign_x in [-1.,1.]:
			var x=.086*sign_x
			stud(Vector3(x,v,.019),.56)
			casting(Vector3(x,.043,.021),Vector3(.034,.038,.041),.007,JADE)
	for s in [-1,1]:
		rod(Vector3(.078*s,.043,.029),Vector3(.11*s,.043,.029),.014,Color.WHITE,ZINC,18)
		casting(Vector3(.087*s,-.021,.021),Vector3(.021,.037,.026),.006,JADE)
		casting(Vector3(.087*s,-.023,.036),Vector3(.014,.006,.005),.002,ORANGE)

func clip():
	# Only this bail moves, about the axle, not the seat with its screws.
	for x in [-.068,.068]:
		rod(Vector3(x,0,0),Vector3(x,-.064,.034),.012,Color.WHITE,ORANGE,16)
		rod(Vector3(x-.014,0,0),Vector3(x+.014,0,0),.016,Color.WHITE,ZINC,18)
	rod(Vector3(-.089,-.064,.034),Vector3(.089,-.064,.034),.016,Color.WHITE,ORANGE,22)
	for side in [-1.,1.]:
		for k in 3:
			var x=(.052+.009*k)*side
			rod(Vector3(x-.002,-.064,.034),Vector3(x+.002,-.064,.034),.0168,SHADE,ZINC,18)

func seal(span: Vector2):
	for side in [-1.,1.]:
		# Soft return on the gasket, edge of the slip sheet and a slim
		# removable zinc corner on each of the four vulnerable tips.
		var edge_x=Vector3(side*(span.x-.008),0,.005)
		var edge_y=Vector3(0,side*(span.y-.008),.005)
		box(edge_x,Vector3(.035,span.y*2.,.045),LINER,RUBBER)
		box(edge_y,Vector3(span.x*2.,.035,.045),LINER,RUBBER)
		box(edge_x+Vector3.BACK*.024,Vector3(.011,span.y*2.,.006),Color.WHITE,ZINC)
		box(edge_y+Vector3.BACK*.024,Vector3(span.x*2.,.011,.006),Color.WHITE,ZINC)
		for x in [-1.,1.]:
			var corner=Vector3(x*(span.x-.095),side*(span.y-.095),.03)
			casting(corner+Vector3(.088*x,0,0),Vector3(.034,.204,.016),.007,ORANGE)
			casting(corner+Vector3(0,.088*side,0),Vector3(.2,.034,.016),.007,ORANGE)
			for k in 2: stud(corner+Vector3((.088-k*.131)*x,(k*.131-.043)*side,.007),.58)

# A paused or resumed job reads the same hold progress on every peer.
# There is no private animation clock and no second physical inventory pane.
class Press extends Node3D:
	var previous=-1.
	var progress=0.
	var ground=0.
	var frame: Node3D
	var suction: MeshInstance3D
	var heel: MeshInstance3D
	var toggle: MeshInstance3D
	var latch: Marker3D
	var grip: Marker3D
	var fitted: MeshInstance3D
	var sealed=false

	func attached(parent: Node3D,tag: String,at: Vector3) -> Marker3D:
		var mark=Marker3D.new(); mark.name=tag
		parent.add_child(mark); mark.position=at
		return mark

	func prepare(pane: MeshInstance3D,bounds: AABB,level: float,kit: Array):
		transform=Transform3D(INWARD,bounds.get_center())
		ground=level-bounds.get_center().y
		frame=Node3D.new(); frame.name="MeasuredGlass"; add_child(frame)
		fitted=MeshInstance3D.new(); frame.add_child(fitted)
		fitted.name="Transfer"; fitted.mesh=pane.mesh; fitted.material_override=pane.material_override
		fitted.transform=transform.affine_inverse()
		fitted.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rim=kit[0].mount(frame,"Weatherstrip",1,15.)
		rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		suction=kit[1].mount(frame,"SuctionBar",1,15.)
		suction.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grip=attached(suction,"Grip",GRIP)
		heel=kit[3].mount(self,"StrapAnchor",1,15.)
		heel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		toggle=kit[2].mount(heel,"ReleaseBail",1,15.)
		toggle.position=Vector3(0,.043,.029)
		toggle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		latch=attached(toggle,"Tab",Vector3(0,-.064,.034))

	func update(c):
		var f=c.public.five_day
		if f.event=="D2-01" and f.holds.has("glass"):
			progress=clampf(float(f.holds.glass.progress)/float(c.five_day.Rules.find_task(c.public,"glass").seconds),0.,1.)
		else:
			progress=0.
		visible=progress>0.
		if previous<0. or previous!=progress:
			frame.visible=progress>.426
			heel.visible=progress<.268
			sealed=progress>=CLOSE
			if frame.visible:
				var lift=smoothstep(.426,.663,progress)
				var center=smoothstep(.408,.714,progress)
				var push=smoothstep(.646,CLOSE,progress)
				frame.position=Vector3(2.074*(1.-center),lerpf(-.04,0.,lift),lerpf(.382,0.,push))
				frame.rotation=Vector3(.052*(1.-lift),-.122*(1.-center),.075*(1.-center))
				# Break the vacuum straight out, then tip the cups and
				# lower the bar. The grip stays on screen through the pull
				# instead of diving under the lower edge of the view.
				var peel=smoothstep(CLOSE,.942,progress)
				var tip=smoothstep(.916,.977,progress)
				var off=smoothstep(.949,1.,progress)
				suction.position=UPPER+Vector3(.067*tip,-.455*off,.122*peel+.048*off)
				suction.rotation=Vector3(tip*.69,tip*-.19,off*.23)
			if previous>=0. and progress>previous:
				if previous<.112 and progress>=.112: Feedback.play(c,toggle,"lock_slide",0.,1.05)
				if previous<.31 and progress>=.31: Feedback.play(c,self,"slat_unroll",0.,.86)
				if previous<.435 and progress>=.435: Feedback.play(c,self,"cargo_place",ground+.17,.74)
				if previous<.56 and progress>=.56: Feedback.play(c,suction,"lock_cam",0.,1.09)
				if previous<CLOSE and sealed: Feedback.play(c,suction,"lock_slide",0.,.89)
				if previous<.936 and progress>=.936: Feedback.play(c,grip,"lock_cam",0.,.81)
			previous=progress

	func removing(row: int) -> float:
		var start=.126+float(row)*.037
		return smoothstep(start,start+.145,progress)

	func lower(assembled: Transform3D,row: int) -> Transform3D:
		var time=removing(row)
		if time<=0.: return assembled
		var stacked=to_global(Vector3(.004*(row%2),ground+.024+row*.044,.316))
		var result=assembled
		result.basis=assembled.basis*Basis(Vector3.RIGHT,PI*.5*smoothstep(.16,.81,time))
		result.origin=assembled.origin.lerp(stacked,time)
		result.origin.x-=sin(PI*time)*.084
		return result

	func hitch(third: Transform3D):
		if not heel.visible: return
		show()
		heel.global_transform=third*Transform3D(Basis(Vector3.UP,PI),Vector3(-.115,0,-.025))
		toggle.rotation.x=-.72*smoothstep(.036,.152,progress)

	func local_grip() -> Node3D:
		if progress<=0. or progress>.995: return null
		if progress<.243: return latch
		if progress<.526: return null
		return grip

static func fit(root: Node3D,pane: MeshInstance3D,bounds: AABB,level: float) -> Press:
	var edge=new(); edge.seal(Vector2(bounds.size.z,bounds.size.y)*.5)
	var pump=new(); pump.yoke()
	var release=new(); release.clip()
	var anchor=new(); anchor.base_plate()
	var press=Press.new(); press.name="GlassPress"
	root.add_child(press); press.prepare(pane,bounds,level,[edge,pump,release,anchor])
	return press
