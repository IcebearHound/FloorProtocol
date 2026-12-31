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

func tear(parent: Node3D,sign_x: float):
	var b=Meshwork.new()
	var rim=Color("271413")
	b.turn(Vector3.ZERO,[Vector2(.0,-.001),Vector2(.06,.001),Vector2(.05,.006),Vector2(.043,.004),Vector2(.0,.004)],rim,b.PAINT,21)
	for i in 30:
		var a=TAU*i/30.
		var dir=Vector3(cos(a),0,sin(a))
		var tall=.005+.022*absf(sin(i*24.6+sign_x))
		var rot=Basis(Vector3.UP,-a)*Basis(Vector3.BACK,.52)
		b.box(dir*.054+Vector3.UP*tall*.29,Vector3(.005,tall,.012),Color("926342") if i%3==0 else Color("cfad72"),b.PAINT,rot)
		b.box(dir*.053+Vector3.UP*tall*.33,Vector3(.007,tall*.59,.0007),Color("654524"),b.PAINT,rot)
		b.rod(dir*.042+Vector3.UP*.003,dir*(.058+tall)+Vector3.UP*.002,.0011,rim,b.PAINT,5)
	var slit=prop(b,parent,"Fibres")
	slit.position=Vector3(.147*sign_x,.154,.104)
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
	var stopped=not is_instance_valid(p) or Vector2(p.velocity.x,p.velocity.z).length()<.23
	var curious=1. if is_instance_valid(p) and p.pitch<-.28 else 0.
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
		tears[i].scale=Vector3(.9,1.,.78)*part
		var paw=time*(3.2-.5*i)+i*2.14
		var tug=sin(paw)+.18*sin(paw*3.5)
		var higher=down and i==0
		var high=(.122+.021*tug if higher else .027) if down else lerpf(-.017,.026,curious)+(.016 if stopped else 0.)
		var factor=1.15 if down else .82
		hand.position=tears[i].position+Vector3(0,lerpf(-.19,high,part),0)
		hand.scale=Vector3(sign_x,1,1)*factor
		hand.flesh.set_shader_parameter("cuff",-.157 if down else -.093)
		hand.rotation=Vector3(.04+.041*tug if higher else -.31+.119*tug,-sign_x*(.16+.24*tug),sign_x*(.12+.113*tug))
		var point=smoothstep(.7,1.49,age) if higher else (.88*smoothstep(.4,1.,tug) if i==1 else 0.)
		hand.reach(time+i,.70+.115*tug if down else .59+.14*tug,.92 if higher else .81,point)
