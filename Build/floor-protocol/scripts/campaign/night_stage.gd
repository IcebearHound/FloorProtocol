extends "res://scripts/campaign/night_return.gd"
## One visible branch. No extra physics world, game cameras or colliders.
const Staff=preload("res://scripts/staff_avatar.gd")
const Capsize=Line.Capsize
var carriage: Node3D
var arrows=[]
var swivel=true
var striker=0
var drains=[]
var kind=""
var clinic=""
var lamps=[]
var arms=[]
var valves=[]
var gauges=[]
var marker: Node3D
var creature: Node3D
var cap: Node3D
var tide: MeshInstance3D
var glow: OmniLight3D
var alarm: OmniLight3D
var people={}
var emitters: Dictionary[Node3D,AudioStreamPlayer3D]={}
var warning: AudioStreamPlayer

# Critical contacts stay intelligible when the player turns away. This
# voice belongs to the room too, so a pause or spectator cut can stop it.
func centre(sound,cue: String,db: float,age:=0.):
	if not sound.samples.has(cue): return
	if age>=sound.samples[cue].get_length(): return
	if not warning:
		warning=AudioStreamPlayer.new()
		warning.bus=&"SFX"
		warning.max_polyphony=2 # The second furnace wave can overlap the first.
		add_child(warning)
	if warning.stream!=sound.samples[cue]: warning.stream=sound.samples[cue]
	warning.volume_db=db
	warning.play(age)

# This world has its own camera, never the character's ears back at B10.
# There is one reusable voice per physical source. A wheel stays on its
# axle when the listener turns; the same applies to the ceiling and jaws.
func foley(sound,source: Node3D,cue: String,db: float,pitch: float,height:=0.,reach:=4.3,age:=0.):
	if not sound.samples.has(cue): return
	var sample: AudioStream=sound.samples[cue]
	# A camera cut can join a turning reel halfway through its rotation.
	# Seeking in sample time keeps it out of the shutter's attack.
	if age*pitch>=sample.get_length(): return
	if not emitters.has(source):
		var speaker=AudioStreamPlayer3D.new()
		speaker.bus=&"SFX"
		speaker.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		source.add_child(speaker)
		emitters[source]=speaker
	var voice=emitters[source]
	if voice.playing and voice.stream==sample: return
	voice.position=Vector3.UP*height
	voice.unit_size=reach
	voice.volume_db=db
	# A near miss can be centimetres from the lens. Never amplify it.
	voice.max_db=db
	voice.pitch_scale=pitch
	voice.stream=sample
	# NightScore shapes the music from this room's clock. A repeating
	# suitcase must not continuously duck the whole chapter soundtrack.
	voice.play(age*pitch)

func stop_prop(source: Node3D):
	if emitters.has(source): emitters[source].stop()

func hush():
	if warning: warning.stop()
	for voice in emitters.values(): voice.stop()

func build(eye: Camera3D,code: String,room: Dictionary,j: Dictionary,row: Dictionary,token: String,route):
	kind=code
	if cabin: cabin.glass.set_shader_parameter("false_pane",Vector3.ZERO)
	Masks.grade(eye,kind)
	root=mount(self,Vector3.ZERO)
	if kind in Line.CARS or kind in Line.STATIONS:
		aisle(kind,room)
	match kind:
		"safe","gate":
			registry(j)
		"stop":
			clinic=Line.stop(j,int(row.cursor))
			var cursor=int(row.cursor)
			incident=Line.stop_tell(j,clinic,cursor)
			platform(clinic,Line.sign_at(j,clinic,cursor),false,Line.sign_at(j,clinic,cursor,true))
		"snatch","witness":
			var actor=null
			if code=="witness":
				var skin="cast/psx/Character_03"
				for id in route.c.game.players:
					if route.identity(id)!=j.turnback.victim: continue
					var appearance=route.c.game.players[id].avatar.appearance
					if appearance!="": skin=appearance
					break
				actor=attendant(Vector3.ZERO,skin,0,true)
			clinic=Line.stop(j,int(row.cursor))
			abduction(clinic,Line.sign_at(j,clinic,int(row.cursor)),actor)
		"call","reverse": reverse_train(j.turnback.spurs[token])
		"lock": interlock()
		"switch": crossing()
		"print": darkroom()
		"hooks":
			# Roll the steel shell, seats, racks and light sources around
			# the aisle. Crew, their names and the lens stay gravity-up.
			carriage=root
			root=mount(self,Vector3.ZERO)
			for i in Trial.ARCH.size():
				var z=-Trial.ARCH[i]
				piece("rack",carriage,Vector3(0,0,z))
				for x in Trial.LANES:
					if x==Trial.gap(room,i):
						arrows.append(piece("pilot_lane",carriage,Vector3(x,.017,z+.721),1.149))
						continue
					var arm=piece("hooks",carriage,Vector3(x,2.816,z),1.134)
					arm.set_meta("rail_x",x)
					arms.append(arm)
			if absf(arms[1].position.x-arrows[0].position.x)<1.13: striker=1
			creature=piece("hooks",root)
			glow=light(root,Vector3(0,1.531,-2.4),Color("bacfff"),.98,3.17)
			alarm=light(root,Vector3.ZERO,Color("ff582c"),1.27,2.64)
		"veil":
			for i in 9:
				for side in [-1,1]:
					lamps.append(warmth(root,Vector3(side*2.081,2.195,-i*2.687-1.37),.8 if i%2 else 1.))
			creature=piece("bride",root,Vector3(0,0,-21.),1.239)
			cap=piece("veil",creature,Vector3(0,1.819,.067))
			glow=light(root,Vector3(0,1.98,-19.87),Color("ff5434"),1.67,4.24)
		"flood":
			tide=water(root,Vector3(0,Trial.depth(room),-8.5),Vector2(4.834,21.),false)
			for v in Trial.VALVES:
				var at=Vector3(signf(v.x)*1.605,1.17,-v.y)
				var anchor=mount(root,at,-signf(v.x)*PI*.5)
				drains.append(anchor)
				piece("manifold",anchor)
				valves.append(piece("valve",anchor))
				gauges.append(light(anchor,Vector3(0,.279,.364),Color("ffd354"),1.07,2.78))
				Print.label(anchor,Vector3(0,.742,-.157),Vector2(.582,.15),Print.Plaque.DRAIN,.54)
			creature=piece("flood",root,Vector3(0,.63,-6.81))
			glow=light(root,Vector3(0,.88,-5.34),Color("54efff"),.94,3.72)
			alarm=light(root,Vector3.ZERO,Color("ff622b"),1.4,3.21)
		"ward":
			creature=piece("ward",root,Vector3(room.x,0,-room.d),1.212)
			glow=light(creature,Vector3(.284,1.806,.831),Color("ffc59e"),.86,3.1)
		"kiln":
			creature=piece("kiln",root,Vector3(0,7.291,-22.214),2.857)
			cap=piece("iris",creature,Vector3(0,0,.33))
			glow=light(root,Vector3(0,6.746,-19.627),Color("ff5f2e"),4.9,11.712)
			alarm=light(root,Vector3.ZERO,Color("ff5321"),1.,12.)
		"claim":
			var point=Trial.key_point(room)
			marker=piece("ticket",root,Vector3(point.x,1.49,-point.y))
			light(marker,Vector3.UP*.33,Color("ffcb51"),1.731,3.62)
			creature=piece("claim",root,Vector3(room.x,0,-room.d),1.172)
			glow=light(creature,Vector3(-.249,2.098,.857),Color("fbb27b"),1.16,3.7)

func attendant(at: Vector3,key: String,role: int=0,animated:=false):
	var npc=Staff.new()
	root.add_child(npc)
	npc.build(false,role,key,not animated)
	npc.remove_from_group("dialogue_actors")
	npc.position=at
	return npc

func registry(j: Dictionary):
	piece("intake",root)
	piece("press",root,Vector3(0,1.43,-9.864))
	Print.label(root,Vector3(0,3.124,-7.126),Vector2(2.773,.566),Print.Plaque.SAFE,.55)
	var stub=Line.sign_at(j)
	Print.destination(root,Vector3(-.279,2.694,-7.159),stub.name,Vector2(1.181,.205))
	for i in int(stub.count):
		var x=.596+(i-(stub.count-1)*.5)*.185
		piece("roundel",root,Vector3(x,2.692,-7.141),.292)
	Print.board(root,Vector3(0,2.049,-9.85),Vector2(1.216,.163),Print.Board.RECEIPT,.49)
	for s in [-1,1]:
		for i in 4: light(root,Vector3(s*1.721,3.456,.899-i*2.716),Color("cee3de"),2.44,5.371)
	Masks.cone(root,Vector3(-.216,3.341,-6.876),Vector3(.481,.152,-5.79),Color("a3eeff"),2.41,6.32,61.)
	Masks.drift(root,Vector3(0,2.08,-4.73),Vector3(5.911,-3.998,9.5),86,Color("f8db9f86"),.047,.019)
	var medic=attendant(Vector3(1.951,0,-8.52),"cast/psx/Character_24_Female_Doctor",3)
	medic.rotation.y=-.42
	contact(medic)
	var guard=attendant(Vector3(-2.344,0,-5.711),"cast/psx/Character_17_Police",1)
	guard.rotation.y=.53
	contact(guard)

func companions(route,j: Dictionary,token: String,row: Dictionary,dt: float):
	if row.phase not in ["escape","lock"]: return
	var present=[]
	for id in route.c.game.players:
		var key=route.identity(id)
		var r=j.people.get(key,{})
		if key==token or r.get("phase","")!=row.phase or r.room!=row.room: continue
		var p=route.c.game.players[id]
		present.append(key)
		var actor
		if not people.has(key):
			actor=mount(root,Vector3(r.x,0,-r.d))
			var model=attendant(Vector3.ZERO,p.avatar.appearance if p.avatar.appearance!="" else "cast/psx/Character_03",0,true)
			model.reparent(actor,false)
			var label=print_on(actor,Vector3.UP*2.114,p.name_tag.left(12),.138,Masks.BRIGHT)
			label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			label.outline_size=9
			people[key]=actor
		else: actor=people[key]
		var at=Vector3(r.x,0,-r.d)
		var body=actor.get_child(0)
		body.moving=not p.downed and at.distance_squared_to(actor.position)>.006
		actor.position=actor.position.lerp(at,minf(1.,dt*13.))
		# Centre the torso on the contact point. A fallen body stays along
		# the aisle instead of pivoting through the side wall from its feet.
		body.rotation=Vector3(-PI*.5,0,0) if p.downed else Vector3(0,r.yaw+PI,0)
		body.position=Vector3(0,.174,.931) if p.downed else Vector3.ZERO
		var tag=actor.get_child(1)
		tag.position.y=.64 if p.downed else 2.092
		tag.modulate=Masks.HONEY if p.downed else Masks.BRIGHT
		tag.text=p.name_tag.left(10)+("   +" if p.downed else "")
	for key in people.keys():
		if key not in present:
			people[key].queue_free()
			people.erase(key)

func hanging(row: Dictionary,r: Dictionary,t: float):
	pose(t)
	var act=r.get("act","swing")
	var beat=r.get("beat",0.)
	var flip=Capsize.inversion(r)
	if not swivel: flip=roundf(flip)
	var pivot=Vector3.UP*Capsize.ROOF*.5
	var roll=Basis(Vector3.BACK,PI*flip*r.side)
	# Give the axis room to clear the outboard passenger mid-turn.
	var room_scale=1.+.18*sin(PI*flip)
	roll=roll.scaled(Vector3(room_scale,room_scale,1.))
	carriage.transform=Transform3D(roll,pivot-roll*pivot)
	var across=-1. if flip>.5 else 1.
	var pull=Capsize.spring(r) if act=="swing" else 0.
	var gate=Capsize.arch(r)
	for i in arrows.size():
		arrows[i].position.x=Trial.gap(r,i)*across
		arrows[i].visible=i<=gate
	for i in arms.size():
		var arm=arms[i]
		var bay=i>>1
		var x=arm.get_meta("rail_x")*across
		var reach=pull if i==striker else 0.
		arm.visible=i!=striker or act=="swing"
		arm.position.x=lerpf(x,arrows[0].position.x,reach)
		# The two bodies slide across the unlit bracket while the
		# passenger is behind us. Seeing it releases the rail.
		if bay==1 and act in ["behind","roll"]:
			var close=smoothstep(0.,.48,beat) if act=="behind" else 1.-smoothstep(0.,.61,beat)
			arm.position.x=lerpf(x,arrows[1].position.x+(i%2-.5)*.72,close)
		arm.position.z=-Trial.ARCH[bay]+reach*.39
		var turn=atan2(row.x*across-x,Trial.ARCH[bay]-row.d)
		var stretch=1.09+.081*cos(i+t*2.6)
		if bay<gate: stretch=.36+.053*sin(t*4.17+i)
		if i==striker and act=="swing" and beat>0.:
			stretch-=.36*smoothstep(.03,.82,beat)*(1.-pull)
		arm.scale.y=stretch+.24*reach
		arm.rotation=Vector3(-.133*cos(t*1.433+i)-reach*.94,turn*(1.-reach),sin(t*1.87+i*.813)*.123)
	# The only loose body travels behind the runner, clamps to the new
	# ceiling, then drops through the gap as the room rights itself.
	creature.visible=act!="swing"
	creature.rotation=Vector3.ZERO
	creature.scale=Vector3.ONE
	var danger=0.
	if act=="swing":
		danger=smoothstep(.04,Capsize.SNAP,beat)*(1.-smoothstep(Capsize.SNAP+.28,Capsize.RELEASE,beat))
		alarm.position=Vector3(arrows[0].position.x,1.19,-Trial.ARCH[0]+.78+pull*.73)
	elif act in ["behind","flight","roll"]:
		var rise=smoothstep(0.,.47,beat) if act=="roll" else 0.
		creature.visible=rise<1.
		creature.position=Vector3(r.x,2.89+2.6*rise,-r.d)
		creature.rotation=Vector3(-.12+.21*sin(t*8.13),PI,.19*cos(t*5.63))
		creature.scale.y=1.11+.11*sin(t*6.23)
		alarm.position=creature.position+Vector3(0,-1.38,-.42)
		danger=(1.-rise)*(.38+.62*smoothstep(.52,Capsize.HEAR,beat))
	else:
		var at=Capsize.perch_point(Trial.gap(r,2))
		var snap=smoothstep(Capsize.REACH-.45,Capsize.REACH,beat) if act=="perch" else smoothstep(.04,Capsize.DUCK,beat) if act=="shriek" else 1.
		var drop=smoothstep(0.,.48,beat) if act=="fall" else 0.
		var target=Vector3(row.x,1.48,-row.d-.33)
		var face=at.lerp(target,snap)
		creature.position=Vector3(face.x,3.14-4.*drop,face.z-.08)
		creature.scale=Vector3(1.08,(3.14-face.y)/1.13,1.08)
		creature.rotation=Vector3(.23*(1.-snap),atan2(row.x-face.x,-row.d-face.z),.11*sin(t*4.82))
		creature.visible=drop<1.
		alarm.position=face+Vector3(0,-.24,.45)
		danger=(.37+snap*.63)*(1.-drop)
	alarm.light_energy=2.67*danger
	glow.position=Vector3(row.x,1.896,-row.d-.431)
	glow.light_energy=1.21-.72*danger
	for i in bulbs.size():
		var near=1.-smoothstep(.33,5.9,absf(i*4.-row.d))
		bulbs[i].light_energy=1.49-near*danger*.99
		bulbs[i].light_color=Color("adc6ef").lerp(Color("ef804d"),near*danger)

func capsized(r: Dictionary,t: float,dt: float):
	var act=r.get("act","lure")
	var reverse=Capsize.from_roof(r)
	var high=r.marks==1
	var charging=Capsize.charging(r)
	# The end of the car sinks with the first drain. The door, sign and
	# wall rise as a single piece after the last mouth has passed.
	portal.position.y=-4.38*Capsize.gate_dive(r)
	var dash=Capsize.rush(r)
	var flare=smoothstep(0.,Capsize.wind(r),r.beat)*(1.-smoothstep(.82,1.,dash)) if charging else 0.
	pose(t*1.78,flare)
	spray.material_override.set_shader_parameter("rise",lerpf(-3.48,3.48,reverse))
	var level=lerpf(Trial.depth(r),Capsize.ROOF-Trial.depth(r),reverse)
	tide.position.y=lerpf(tide.position.y,level,minf(1.,dt*11.))
	var skin=tide.material_override
	skin.set_shader_parameter("tide",t)
	skin.set_shader_parameter("inversion",reverse)
	skin.set_shader_parameter("pressure",flare)
	skin.set_shader_parameter("impact",Vector2(r.x,-r.d))
	var at=Capsize.mouth(r)
	var under=act in ["reverse","gone","last"] or (charging and dash>=1.)
	var surge=sin(dash*PI)
	var rest=2.49 if high else tide.position.y+.16+.11*sin(t*3.7)
	var y=lerpf(rest,1.53,.21+.71*surge+.27*flare)
	creature.visible=not under
	creature.position=Vector3(at.x,y,-at.y)
	creature.rotation=Vector3((1. if high else -1.)*(.21+.12*sin(t*2.2)),PI if high else 0.,reverse*PI+.13*sin(t*2.9))
	creature.scale=Vector3(1.767,1.273,1.292)*(1.+flare*.24) if Capsize.breaking(r) else Vector3.ONE*(1.+flare*.24)
	skin.set_shader_parameter("wake",Vector2(20.,20.) if under else Vector2(at.x,-at.y))
	glow.position=creature.position+Vector3(0,.22 if not high else -.22,-.67 if high else .67)
	glow.visible=not under
	glow.light_energy=1.17+flare*1.82
	glow.light_color=Color("54ceff").lerp(Color("ff6433"),flare)
	alarm.position=Vector3(r.x,1.26,-r.d)
	alarm.light_energy=flare*2.3
	for i in valves.size():
		var torn=i<r.marks or (i==r.marks and act=="ram" and dash>=1.)
		if i==1:
			var up=1. if r.marks==2 else reverse
			drains[i].position.y=1.17+.8*up
			drains[i].rotation.z=PI*up
		valves[i].rotation.z=lerpf(valves[i].rotation.z,TAU*1.42 if torn else 0.,minf(1.,dt*7.))
		valves[i].rotation.x=lerpf(valves[i].rotation.x,.83 if torn else 0.,minf(1.,dt*7.))
		gauges[i].light_color=Masks.COLD if torn else Masks.LEMON
		gauges[i].light_energy=.49 if torn else 1.38+.42*sin(t*3.31) if i==r.marks else .173

func tick(j: Dictionary,row: Dictionary,r: Dictionary,t: float,dt: float):
	if gallery: gallery.animate(r,t)
	if kind=="flood": capsized(r,t,dt)
	if machinery: machinery.animate(row,r,t,tide)
	if locked: locked.visible=not Trial.open(r)
	for i in stack_tags.size():
		stack_tags[i].rotation.z=.067*sin(t*1.547+i*1.606)
	if finder: finder.position.z=clampf(-row.d+.38,-Trial.LENGTH[kind]+1.2,.71)
	match kind:
		"snatch","witness": seize(t)
		"call","reverse": journey_back(t if kind=="reverse" else 0.)
		"lock": lift_gate(j.turnback,t)
		"switch": oncoming(r)
		"print": expose(row,r,t,dt)
		"stop":
			var travel=1.-smoothstep(.04,.63,t) if row.phase=="leaving" else smoothstep(.16,Line.OPEN,t)
			cabin.slide(travel)
			if row.phase=="stop" and t>=.58: recheck_stop(row,t)
		"hooks":
			hanging(row,r,t)
		"veil":
			var age=Trial.lantern(r)
			var lit_up=smoothstep(Signals.BELL,Signals.STILL,age)*(1.-smoothstep(5.141,Signals.SEDAN,age))
			pose(t,lit_up)
			var end=minf(Trial.LENGTH.veil-.92,row.d+5.72)
			# The aisle bride is hoisted into the dark as her miniature
			# takes her place inside the oncoming palanquin.
			var pull=smoothstep(1.084,1.727,age)*(1.-smoothstep(4.987,5.396,age))
			creature.position=Vector3(lerpf(.457*sin(t*1.05),row.x,row.hurt),3.409*pull-.58*row.hurt,-end+row.hurt*3.56)
			creature.rotation.z=.031*sin(1.12*t)
			creature.visible=row.d<Trial.LENGTH.veil-1.83 and pull<.942
			cap.position.y=1.819+lit_up*.464
			cap.rotation.z=.135*sin(t*.737)
			glow.position=creature.position+Vector3(0,2.01,1.22)
			glow.light_energy=1.27+1.747*lit_up
			for bulb in bulbs:
				bulb.light_color=Color("cd916c").lerp(Color("ff3424"),lit_up)
				bulb.light_energy=1.09+lit_up*1.51
			for i in lamps.size():
				lamps[i].rotation.z=.123*sin(t*1.67+i)
		"kiln":
			var wave=Trial.furnace(r)
			var hot=smoothstep(Signals.POUR-1.13,Signals.POUR,wave)*(1.-smoothstep(.39,1.12,Signals.resonance(r,23.)))
			var delay=Signals.wave(r,row.d)
			var near=absf(delay)
			if Signals.double_bell(r): near=minf(near,absf(delay-Signals.ECHO))
			var strike=1.-smoothstep(.021,.31,near)
			pose(t,hot)
			cap.scale=Vector3.ONE*(.46+.853*hot)
			cap.rotation.z=-.67*hot
			glow.light_energy=2.38+hot*4.728
			creature.rotation.z=.071*sin(t*2.75+hot*.752)
			alarm.position=Vector3(0,2.1,-row.d-1.74)
			alarm.light_energy=1.86*hot+6.31*strike
			for bulb in bulbs: bulb.light_energy=2.12+1.41*hot+2.76*strike
		"claim","ward":
			var held=kind=="ward" and Trial.watched([row],r)
			pose(t,1. if held else 0.)
			if marker:
				marker.position.y=1.547+.129*sin(t*2.71)
				marker.rotation=Vector3(.133*sin(t*1.62),.671*sin(t*2.13),.18)
				marker.visible=not r.marks
			else:
				room_glint.light_energy=1.478+.461*cos(3.51*t)
			var h=.014 if kind=="ward" else .087+.047*sin(t*4.765)
			if kind=="claim":
				# The same porter is dragged under the clamp. His body folds
				# with the die and inflates as the lock comes free.
				var stamp=Signals.ram_height(r)
				h=lerpf(h,.017,stamp)
				creature.scale.y=1.172*(1.-.984*stamp)
			creature.position=creature.position.lerp(Vector3(r.x,h,-r.d),minf(1.,dt*16.))
			creature.rotation.y=atan2(row.x-r.x,r.d-row.d)
			if kind=="ward": creature.rotation.z=(.014 if held else .031)*sin(t*4.77)
			elif Signals.pressing(r): creature.rotation.z=.141*cos(t*12.65)*(1.-Signals.ram_height(r))
			else: creature.rotation.z=-.871 if Trial.pinned(r) else .103*sin(t*3.73)
			finder.position.z=clampf(creature.position.z+(.971 if kind=="claim" else -.921),-17.92,4.78)
			finder.look_at(creature.position+Vector3.UP*1.207)
