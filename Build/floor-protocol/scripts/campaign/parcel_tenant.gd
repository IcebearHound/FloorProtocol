extends "res://scripts/campaign/guest_stage.gd"
## There is no G prompt for the passenger. The normal handoff itself is
## the decision. A closed 101 carton stays one physical item throughout.
var fingers=[]
var tears=[]
var chit: Node3D
var pool: OmniLight3D
var last_cue=""
var opened=0.
var read_by
var reading=0.
var skip_until=-1.

static func active(f) -> bool:
	var cargo=f.world.get("cargo",{})
	return not cargo.is_empty() and not cargo.get("stored",false)

func tick(w,delta: float):
	var c=w.c
	var f=c.model.data.five_day
	var cargo=f.world.cargo
	var holder=int(cargo.holder)
	if holder!=shared.get("carrier",-1):
		var issued=shared.get("carrier",-1)==0 and f.event_seconds-shared.at>1.
		# Receipt grants custody, not a lift. Prime the mesh now but keep
		# the lid sealed while the clerk is still offering it. The host
		# starts one clock for all witnesses when the holder draws it.
		var offered=shared.is_empty() and holder>0
		shared={"carrier":holder,"at":-1. if offered else f.event_seconds,"issued":issued}
		read_by=null
		reading=0.
	if shared.at<0.:
		var carrier=c.game.players.get(holder)
		if is_instance_valid(carrier) and carrier.inventory.equipped=="parcel":
			shared.at=f.event_seconds
		return
	if holder!=0 or f.event_seconds-shared.at<1.14 or c.model.has_fact("five_box_guest"): return
	var at=c.ORIGIN+Vector3(cargo.position[0],cargo.position[1]+.22,cargo.position[2])
	if not is_instance_valid(read_by) or c.game.players.get(read_by.peer_id)!=read_by or not sees(c,read_by,at,2.5,.911):
		read_by=null
		reading=0.
		for p in c.game.players.values():
			if sees(c,p,at,2.5,.911):
				read_by=p
				break
	if not read_by: return
	reading+=delta
	if reading>.48:
		remember(w,"box_guest","101 包裹 · 第二联","放在地上才看清，胶带下还压着一张单子。寄件人和收件人都没填，随行人数写了个壹。")

# Local stock, in millimetres on the lid. Use one PAINT surface for the
# torn edge, its kick of fluting and the few strands still attached to it.
# X is distance from the centre seam; the left cut mirrors at placement.
static func chip(b,a: Vector3,u: Vector3,v: Vector3,dye: Color):
	var start=b.count
	var normal=(v-a).cross(u-a).normalized()
	var reverse=normal.y<0.
	if reverse: normal=-normal
	b.point(a,normal,dye)
	b.point(u,normal,dye)
	b.point(v,normal,dye)
	if reverse: b.tri(start,start+2,start+1)
	else: b.tri(start,start+1,start+2)

# A folded tongue: hinge, sprung crease, a hooked raw edge with a
# dark flute under the lighter liner. The torn tips don't share a pitch.
static func peel(b,a: Vector3,end: Vector3,ridge: Vector3,lip: Vector3,cuts: Array,dye: Color,fibre: Array=[]):
	var last=[]
	for i in cuts.size():
		var u=float(i)/(cuts.size()-1)
		var base=a.lerp(end,u)
		var bend=base+ridge*(.54+.46*sin(PI*u))
		var tip=bend+lip*cuts[i]+Vector3.UP*(cuts[i]-.6)*3.
		var edge=Vector3.DOWN*(1.6+.7*cuts[i])
		var now=[base,bend,bend.lerp(tip,.82),tip,tip+edge*.27,tip+edge]
		if i:
			var tones=[dye,dye.lightened(.12),Color("d5ab77"),Color("efd199"),Color("5e391d") if i%3 else Color("946138")]
			for j in 5:
				chip(b,last[j],now[j],now[j+1],tones[j])
				chip(b,last[j],now[j+1],last[j+1],tones[j])
		if not fibre.is_empty() and i==fibre[0]:
			b.sweep(PackedVector3Array([tip,tip+fibre[1],tip+fibre[2]]),.54,Color("eac38e"),b.PAINT,4)
		last=now

func tear(parent: Node3D,sign_x: float):
	var b=Meshwork.new()
	b.use(b.PAINT)
	var first=sign_x<0.
	var at=Vector3(196,0,64) if first else Vector3(194,0,127)
	b.pose=Transform3D(Basis.from_scale(Vector3.ONE*.001),-at*.001)
	# A split along the tape on the left, a diagonal bite on the right.
	# Neither opening extends under the original adhesive waybill.
	var outline=[
		Vector2(165,49),Vector2(173,50),Vector2(180,34),Vector2(186,40),Vector2(207,37),
		Vector2(211,26),Vector2(218,43),Vector2(231,48),Vector2(235,58),Vector2(242,68),
		Vector2(240,86),Vector2(242,104),Vector2(234,100),Vector2(229,111),Vector2(219,107),
		Vector2(209,117),Vector2(196,111),Vector2(175,116),Vector2(170,101),Vector2(159,97),
		Vector2(162,79),Vector2(160,72)] if first else [
		Vector2(161,84),Vector2(168,79),Vector2(175,70),Vector2(185,78),Vector2(194,63),
		Vector2(205,67),Vector2(219,62),Vector2(215,76),Vector2(233,87),Vector2(237,111),
		Vector2(233,114),Vector2(240,124),Vector2(225,132),Vector2(222,150),Vector2(209,148),
		Vector2(200,156),Vector2(180,150),Vector2(167,154),Vector2(169,143),Vector2(158,135),
		Vector2(159,125),Vector2(160,108)]
	var heart=Vector3(198,0,79 if first else 111)
	b.point(heart,Vector3.UP,Color("100e10"))
	for pt in outline:
		var edge=Vector3(pt.x,0,pt.y)
		b.point(edge.lerp(heart,.12),Vector3.UP,Color("281b14"))
		b.point(edge,Vector3.UP,Color("55361e"))
	for i in outline.size():
		var j=1+2*i
		var k=1+2*((i+1)%outline.size())
		b.tri(0,j,k)
		b.tri(j,j+1,k+1)
		b.tri(j,k+1,k)
	if first:
		peel(b,Vector3(230,0,49),Vector3(234,0,100),Vector3(3,18,-3),Vector3(8,-4,3),
			[.16,.48,.42,.89,.74,.35,1.1,.81,.13],Color("bf894f"),[4,Vector3(1,4,-5),Vector3(4,5,-11)])
		peel(b,Vector3(173,0,114),Vector3(220,0,109),Vector3(0,5,6),Vector3(-4,-2,9),
			[.37,1.2,.73,.85,.23,.6,.08],Color("a26a3b"),[1,Vector3(-4,2,3),Vector3(-11,-1,6)])
		peel(b,Vector3(179,0,37),Vector3(203,0,38),Vector3(-3,8,-3),Vector3(-2,3,-10),
			[.08,.75,.39,.6,.06],Color("c4945f"))
	else:
		peel(b,Vector3(166,0,150),Vector3(221,0,149),Vector3(-2,18,5),Vector3(5,-5,12),
			[.24,.5,1.1,.96,.3,.63,.5,.73,.08],Color("9a6131"),[5,Vector3(4,5,5),Vector3(11,4,8)])
		peel(b,Vector3(174,0,80),Vector3(213,0,71),Vector3(1,8,-4),Vector3(7,2,-12),
			[.07,.27,.9,.53,1.1,.2],Color("c69a63"),[4,Vector3(4,2,2),Vector3(6,-2,8)])
	var slit=prop(b,parent,"Fibres")
	slit.mesh.surface_get_material(0).cull_mode=BaseMaterial3D.CULL_DISABLED
	slit.position=Vector3(sign_x*at.x*.001,.1532,at.z*.001)
	tears.append(slit)

func manifest():
	chit=branch(self,Vector3(0,.156,.119))
	chit.rotation=Vector3(-1.17,.023,-.09)
	var b=Meshwork.new()
	var dye=Color("801e1b")
	b.box(Vector3(0,.084,0),Vector3(.18,.172,.002),Color("e4d6ab"))
	for h in [.018,.04,.047,.136,.157]:
		b.box(Vector3(0,h,.0012),Vector3(.158,.0018,.0007),dye)
	for side in [-1,1]:
		b.box(Vector3(side*.08,.088,.0014),Vector3(.002,.139,.0006),dye)
		for i in 12:
			b.box(Vector3(side*.085,.01+i*.0125,.0014),Vector3(.003,.005,.0006),Color("63473b"))
	for i in 34:
		b.box(Vector3(-.069+i*.0042,.029,.0013),Vector3(.001+.002*absf(sin(i*3.72)),.014,.0006),Color("1e1919"))
	prop(b,chit,"CarbonCopy")
	var kit=Fit.new()
	kit.print_on(chit,Vector3(0,.146,.0021),"槐 荫 驿 站  /  存 根",.014,dye)
	kit.print_on(chit,Vector3(0,.094,.0022),"随  行\n壹  人",.036,dye)
	kit.free()

func mount(_w):
	for sign_x in [-1,1]:
		tear(self,sign_x)
		var hand=Hand.new()
		add_child(hand)
		hand.flesh.set_shader_parameter("ambient",.21)
		hand.flesh.set_shader_parameter("cuff",-.052)
		fingers.append(hand)
	manifest()
	var kit=Fit.new()
	pool=kit.light(self,Vector3(0,.379,.129),Color("ffe0bb"),.18,.55)
	kit.free()

func sample(w,s: Dictionary,delta: float):
	if s.at<0. or not is_instance_valid(w.parcel) or not w.parcel.visible:
		hide()
		return
	if get_parent()!=w.parcel: reparent(w.parcel,false)
	var age=maxf(0,time-s.at)
	var p=w.c.game.players.get(int(s.carrier))
	var down=s.carrier==0
	var round_no=floori(age/14.69)
	var beat=fposmod(age,14.69)-1.37
	var target=smoothstep(.54,1.61,beat)*(1.-smoothstep(5.23,6.79,beat))
	var cue=""
	if down:
		target=smoothstep(.12,.76,age)
		if age<.47: cue="peel"
	elif beat>=0. and beat<.5: cue="inside"
	var stamp=cue+":"+str(s.at)+":"+str(round_no)
	if cue!="" and stamp!=last_cue and time>skip_until:
		w.c.game.sound.spatial("other_"+cue,global_position,-16 if down else (-19 if round_no==0 else -24))
		last_cue=stamp
		skip_until=time+.71
	opened=move_toward(opened,target,delta*(4.7 if target>opened else 3.3))
	chit.visible=(down and age>.58) or (s.issued and age<2.26)
	if chit.visible:
		var length=smoothstep(.58,1.21,age) if down else 1.-smoothstep(1.61,2.26,age)
		chit.scale=Vector3(1.16,lerpf(.04,1.23,length),1.)
		chit.rotation.x=-1.19+.05*sin(age*6.4)
	pool.light_energy=(.097 if down else .046)*opened
	for i in 2:
		var sign_x=-1. if i==0 else 1.
		var hand=fingers[i]
		var part=smoothstep(i*.19,.96,opened)
		tears[i].visible=part>.02
		hand.visible=part>.02
		if not hand.visible: continue
		# The split widens before fingers can reach the surface. The left
		# knuckles break through first, then fold onto the near torn lip.
		# The other hand comes up diagonally and feels along the tape.
		var wide=smoothstep(.01,.28,part)
		tears[i].basis=Basis.from_scale(Vector3(sign_x*wide,smoothstep(.0,.66,part),smoothstep(.0,.22,part)))
		var reach=smoothstep(.04+.13*i,.67+.16*i,part)
		var grip=smoothstep(.46+.14*i,.94+.06*i,part)
		var paw=time*(3.2-.5*i)+i*2.14
		var tug=sin(paw)+.18*sin(paw*3.5)
		var rise=-.0075+.0015*tug if i==0 else -.016+.0028*tug
		var pitch=-.619+.021*tug if i==0 else -.289-.048*tug
		var yaw=3.01+.036*tug if i==0 else -.45+.023*tug
		var roll=.065 if i==0 else .06
		var factor=(.74 if i==0 else .70)*lerpf(.85,1.,grip)
		var turn=Basis.from_euler(Vector3(lerpf(.12,pitch,grip),yaw,roll))
		var wrist=tears[i].position+Vector3.UP*lerpf(-.154,rise,reach)
		hand.transform=Transform3D(Basis.from_scale(Vector3(sign_x,1.,1.)*factor)*turn,wrist)
		var curl=.932+.021*tug if i==0 else .895+.022*tug
		var point=0.
		if i==1:
			if down: point=.93*smoothstep(.7,1.49,age)
			elif is_instance_valid(p):
				var stopped=1.-smoothstep(.08,.45,Vector2(p.velocity.x,p.velocity.z).length())
				point=.14+.31*smoothstep(.16,.53,-p.pitch)+.18*stopped+.13*tug
		hand.reach(time+i,lerpf(.51,curl,grip),(.51 if i==0 else .48)*grip,point*grip)
