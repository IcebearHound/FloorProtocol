extends "res://scripts/campaign/night_scenery.gd"
## The two points of view share a single impact, a single retreat and
## the same sign. The returning train's windows have real apertures.
var inspector: Node3D
var mask: Node3D
var grips=[]
var missing: Node3D
var passing: Node3D
var warning_lamp: OmniLight3D
var shutter: Node3D
var levers=[]
var indicators=[]
var runner: Node3D
var counter: Node3D
var mandibles=[]
var rails=[]
var ghost_forms=[]
var hunter=-1
var enlarger: Node3D
var pool_mark: Node3D
var beam: SpotLight3D
var spill: OmniLight3D
var spare: Node3D
var trespasser: Node3D
var exposure_mark: MeshInstance3D
var change_arrow: Node3D

func abduction(where: String,sign: Dictionary,actor: Node3D):
	platform(where,sign)
	missing=actor
	inspector=piece("collector",root)
	contact(inspector)
	mask=piece("visor",inspector,Vector3(0,1.731,.211))
	for side in [-1,1]:
		var arm=piece("collector_arm",inspector,Vector3(.23*side,1.432,.082))
		arm.scale.x=side
		grips.append(arm)
	light(inspector,Vector3(-.297,1.752,.66),Color("ffe9bf"),.665,1.534)
	light(inspector,Vector3(.524,1.383,.127),Color("ff5437"),1.14,1.936)
	warning_lamp=light(root,Vector3(-.177,2.137,-.413),Color("ff5027"),.43,3.841)

func seize(t: float):
	var reach=smoothstep(.68,1.587,t)
	var hit=smoothstep(1.426,1.68,t)
	var drag=smoothstep(1.736,3.153,t)
	var retreat=3.371*drag
	cabin.slide(smoothstep(.053,.812,t)*(1.-smoothstep(2.77,3.37,t)))
	inspector.position=Vector3(-.127*sin(t*4.3)*(1.-reach),.036*sin(11.*t)*(1.-hit),-4.721+reach*3.452-retreat)
	mask.rotation=Vector3(.058+.186*drag,.018+.221*(1.-reach),.192-.357*drag+.047*sin(6.7*t))
	for i in grips.size():
		var s=i*2-1
		grips[i].rotation=Vector3(.962*(1.-reach),s*(.41-.464*hit)+.024*hit,-s*.088)
	warning_lamp.light_energy=.23+hit*.691+(hit-drag)*1.947
	if missing:
		# The passenger's feet leave the car after the grip closes. Keep
		# the name off the shot: it's the teammate's own coat and face.
		missing.position=Vector3(-.359+.312*reach,.039+.316*(hit-drag),-.591-retreat)
		missing.rotation=Vector3(-.36*hit+.117*drag,2.195-1.321*hit,-.134*hit-.093*drag)

func reverse_train(where: String):
	platform(where,{},true)
	passing=mount(root,Vector3(0,0,-3.079))
	for i in range(-6,2):
		piece("duct",passing,Vector3(8.*i,0,0))
	warning_lamp=light(root,Vector3(.731,1.792,-1.014),Color("ffa144"),1.312,4.485)

func journey_back(t: float):
	var travel=smoothstep(.076,4.241,t)*56.
	passing.position.x=travel
	passing.visible=travel<55.
	cabin.slide(smoothstep(4.034,4.863,t))
	warning_lamp.position.x=fposmod(travel+4.71,8.)-4.
	warning_lamp.light_energy=1.63*(1.-smoothstep(3.92,4.611,t))

func interlock():
	piece("interlock",root)
	piece("exit",root,Vector3(0,0,-Line.PASSAGE))
	exit_sign(root,Vector3(0,2.783,-Line.PASSAGE+.194))
	light(root,Vector3(.074,1.782,-Line.PASSAGE+.613),Masks.COLD,3.762,6.617)
	shutter=piece("shutter",root,Vector3(0,0,-4.094))
	Print.board(root,Vector3(0,3.055,-3.716),Vector2(3.181,.393),Print.Board.TURNBACK,.74)
	for s in [-1,1]:
		var x=s*Line.LEVER.x
		levers.append(piece("handle",shutter,Vector3(x,1.238,.416)))
		plate(shutter,Vector3(1.763*s,1.332,.104),Vector3(.533,.532,.059),INK)
		Print.seal(shutter,Vector3(1.763*s,1.332,.145),.491,Print.Seal.RELEASE,.46)
		indicators.append(lit(plate(shutter,Vector3(x,1.987,.274),Vector3(.552,.109,.022),PAPER),WIRE))
		bulbs.append(light(shutter,Vector3(x,1.985,.49),WIRE,.811,1.61))
		for z in [.31,-2.677,-5.349,-7.38]:
			light(root,Vector3(s*1.276,2.781,z),Color("ffac8b" if s<0 and z>-4. else "b2e5da"),1.733,4.788)
	Masks.drift(root,Vector3(0,1.561,-3.667),Vector3(5.244,-3.19,7.71),121,Color("d9deaf92"),.069,.021)
	Masks.cone(root,Vector3(.438,3.098,-1.141),Vector3(.963,.431,-4.127),Color("ffe7bb"),2.26,5.87,57.)

func lift_gate(turn: Dictionary,t: float):
	var share=smoothstep(.0,.271,turn.lift)
	var alert=smoothstep(Line.BELL-.41,Line.BELL,turn.bell)
	var tint=GREEN if share>.01 else Masks.COLD if alert>.01 else Color("ec4123")
	shutter.position.y=smoothstep(.187,Line.LIFT,turn.lift)*2.961
	for i in levers.size():
		var side=turn.victim==turn.get("opened_by") if share>0. else turn.victim==turn.get("rang")
		var pull=(2.141*share if share>0. else 1.14*alert) if (i==0)==side else 0.
		levers[i].rotation.x=.222+pull
		indicators[i].emission=tint
		indicators[i].albedo_color=tint
		bulbs[i].light_color=tint
		bulbs[i].light_energy=1.167+.312*sin(t*4.)+alert*4.52

func crossing():
	bays("span_switch",root,13,12.)
	for i in 7:
		var z=-i*4.
		light(root,Vector3(0,3.546,z+.31),Color("b1cffa"),2.118,6.007)
		for s in [-1,1]:
			light(root,Vector3(3.172*s,1.524,z-.109),Color("ff6d36"),.982,3.976)
	for s in [-1,1]:
		rails.append(bays("slide_rails",root,13,12.))
		piece("block_signal",root,Vector3(s*3.926,0,-Signals.SIGNAL_GATE))
	runner=engine()
	counter=engine()
	Masks.drift(root,Vector3(0,2.369,-11.542),Vector3(6.112,-4.712,23.9),486,Color("b7c4ec87"),2.718,.009,13.)

func engine() -> Node3D:
	var car=piece("runaway",root)
	mandibles.append(fit_engine(car,not mandibles.is_empty()))
	for s in [-1,1]:
		light(car,Vector3(s*.967,.946,.068),Color("ffdcaf"),2.837,4.396)
		var headlight=Masks.cone(car,Vector3(s*.967,1.1,.11),Vector3(s*.967,.019,4.1),Color("ffdfa8"),5.142,10.789,33.)
		headlight.shadow_enabled=false
	light(car,Vector3(.063,2.889,1.742),Color("b7d5d4"),1.402,4.6)
	return car

func oncoming(r: Dictionary):
	var leg=Signals.run(r)
	var spread=1. if leg==3 else smoothstep(.09,1.087,Signals.run_time(r)) if leg==2 else 0.
	var track=lerpf(Signals.TRACK,Signals.SPLIT,spread)
	rails[0].position.x=-track
	rails[1].position.x=track
	runner.position=Vector3(track*(1. if leg==2 else Trial.rail_side(r)),0,-Trial.train_front(r))
	runner.rotation.y=PI if leg==1 else 0.
	runner.visible=leg<3
	counter.position=Vector3(-track,0,runner.position.z)
	counter.visible=leg==2
	var bite=smoothstep(1.256,1.93,Signals.run_time(r))
	for jaw in mandibles: gape(jaw,bite)
	# The whole exit hangs over the active gauge. Land it only after
	# the two tails have cleared the opening, not through the train.
	portal.position.y=0. if leg==3 else 4.26*(1.-smoothstep(6.75,16.,Signals.car_offset(r,24.))) if leg==2 else 4.26

func darkroom():
	bays("span_print",root,6)
	for i in 6:
		var z=-4.*i
		light(root,Vector3(0,2.838,z+1.441),Color("ff472f"),1.79,5.634)
		for s in [-1,1]:
			light(root,Vector3(s*2.463,1.621,z),Color("fc481e"),.84,3.42)
			if i%3==1:
				piece("drying",root,Vector3(s*3.187,0,z)).rotation.y=-s*PI*.5
	for i in 6:
		var shade=piece("emulsion",root)
		contact(shade)
		ghost_forms.append(shade)
	enlarger=projector()
	spare=projector()
	trespasser=piece("emulsion",root)
	change_arrow=piece("pilot_lane",root)
	change_arrow.scale=Vector3.ONE*1.26
	exposure_mark=Gallery.projection(enlarger,Vector3.UP*.054,Vector2.ONE*Trial.LIT_RADIUS*2.14,2,Gallery.RED)
	pool_mark=piece("halo",enlarger,Vector3(0,.038,0),Trial.LIT_RADIUS)
	piece("halo",spare,Vector3(0,.038,0),Trial.LIT_RADIUS)
	beam=pool_light(enlarger,Color("e5f4ff"))
	beam.spot_angle_attenuation=.25
	pool_light(spare,Color("addfff")).spot_angle_attenuation=.25
	spill=light(enlarger,Vector3(0,.478,0),Color("b2d6ef"),2.334,2.585)
	light(spare,Vector3(0,.513,0),Color("78cdff"),3.7,3.19)

func pool_light(host: Node3D,tint: Color) -> SpotLight3D:
	return Masks.cone(host,Vector3(0,2.766,0),Vector3.ZERO,tint,6.277,4.142,rad_to_deg(atan(Trial.LIT_RADIUS/2.766)))

func projector() -> Node3D:
	var unit=mount(root,Vector3.ZERO)
	piece("enlarger",unit,Vector3(0,3.268,0))
	piece("sling",unit,Vector3(0,8.851,0),1.472)
	Masks.drift(unit,Vector3(0,1.42,0),Vector3(1.729,2.84,1.723),106,Color("fcf1ce8a"),.179,.016)
	return unit

func expose(row: Dictionary,r: Dictionary,t: float,dt: float):
	var centre=Trial.pool(r)
	enlarger.position=Vector3(centre.x,0,-centre.y)
	var age=Signals.exposure(r)
	var second=Signals.second_pool(r)
	spare.visible=age>=0.
	spare.position=Vector3(second.x,0,-second.y)
	change_arrow.visible=spare.visible and age<Signals.SHUTTER
	if change_arrow.visible:
		var mid=centre.lerp(second,.5)
		change_arrow.position=Vector3(mid.x,.037,-mid.y)
		change_arrow.rotation.y=-atan2(second.x-centre.x,second.y-centre.y)
	trespasser.visible=spare.visible
	exposure_mark.visible=spare.visible
	var arrival=smoothstep(0.,.793,age)
	trespasser.position=enlarger.position+Vector3(signf(centre.x)*(.309+1.717*(1.-arrival)),0,-1.124)
	trespasser.rotation.y=atan2(row.x-trespasser.position.x,-row.d-trespasser.position.z)
	Gallery.cue(exposure_mark,t,1.53,age/Signals.SHUTTER)
	beam.light_color=Color("e5f4ff").lerp(Gallery.RED,arrival)
	spill.light_color=Color("b2d6ef").lerp(Gallery.RED,arrival)
	pool_mark.visible=age<Signals.SHUTTER
	pool_mark.rotation.y=t*.36
	var burn=smoothstep(.591 if spare.visible else .093,1.124,row.noise)
	pose(t)
	if burn<=0.: hunter=-1
	elif hunter<0: hunter=clampi(roundi((row.d-3.361)/3.138),0,ghost_forms.size()-1)
	for i in ghost_forms.size():
		var s=1 if i%2 else -1
		var ghost=ghost_forms[i]
		var depth=3.361+i*3.138
		# Edge figures step away from BOTH lamps. A safe circle with an
		# idle silhouette already standing inside would lie to the player.
		var separation=absf(depth-centre.y)
		if spare.visible: separation=minf(separation,absf(depth-second.y))
		var clear=1.-smoothstep(1.536,2.741,separation)
		var at=Vector3(s*lerpf(2.561-.217*sin(i+t*1.791),3.632,clear),0,-depth)
		# Only the closest silhouette comes off the wall on a bad exposure.
		if i==hunter:
			var nose=Vector3(row.x,0,-row.d)-Vector3(sin(row.yaw),0,cos(row.yaw))*1.294
			at=at.lerp(nose,burn)
		ghost.position=at if ghost.position==Vector3.ZERO else ghost.position.lerp(at,minf(1.,dt*13.))
		ghost.rotation=Vector3(.033,atan2(row.x-ghost.position.x,-row.d-ghost.position.z),sin(t*1.421+i)*.083)
	spill.light_energy=2.334+burn*.67
