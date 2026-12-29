extends "res://scripts/campaign/night_cast.gd"
## One visible branch. No extra physics world, game cameras or colliders.
const SetPiece=preload("res://scripts/campaign/night_scenery.gd")
const Staff=preload("res://scripts/staff_avatar.gd")
const COLORS={"hooks":"60857a","veil":"924739","flood":"357988","ward":"69928a","kiln":"ae5337","claim":"ae8a55","stop":"668987","gate":"88b9ad","safe":"88b9ad"}
var kind=""
var clinic=""
var root: Node3D
var doors=[]
var lamps=[]
var arms=[]
var bulbs=[]
var coils=[]
var valves=[]
var marker: MeshInstance3D
var creature: MeshInstance3D
var cap: MeshInstance3D
var tide: MeshInstance3D
var glow: OmniLight3D
var alarm: OmniLight3D
var locked: Node3D
var people={}
var lantern_cell: StandardMaterial3D

func environment(eye: Camera3D):
	var env=eye.environment
	var cold=kind in ["gate","safe"]
	var tint=Color(COLORS[kind])
	env.ambient_light_color=Color("adc9c1") if cold else Color("7e8f92")
	env.ambient_light_energy=.75 if cold else .396 if kind=="stop" else .287
	env.background_color=tint.darkened(.93)
	env.fog_enabled=true
	env.fog_light_color=tint
	env.fog_light_energy=.23 if cold else .073
	env.fog_density=.026 if cold else .065 if kind in ["ward","flood"] else .032
	env.fog_sky_affect=0.
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.11
	env.tonemap_white=4.1

func build(eye: Camera3D,code: String,room: Dictionary,j: Dictionary,row: Dictionary):
	kind=code
	environment(eye)
	root=mount(self,Vector3.ZERO)
	var shell=SetPiece.new()
	shell.construct(kind,{"kind":Line.stop(j,int(row.cursor))} if kind=="stop" else room)
	shell.attach(root,kind)
	if kind in Line.CARS or kind in Line.STATIONS:
		var end=Trial.LENGTH[kind]
		exit_sign(root,Vector3(0,2.774,-end+.168),"出 口   》")
		light(root,Vector3(0,1.947,-end+.546),Color("68dfef"),2.6,5.45)
		if kind in ["claim","flood"]:
			locked=mount(root,Vector3(0,1.145,-end+.171))
			for side in [-1,1]:
				lit(plate(locked,Vector3.ZERO,Vector3(.076,2.813,.032),WIRE),WIRE).emission_energy_multiplier=2.
				locked.get_child(-1).rotation.z=side*.709
		if kind in Line.CARS:
			for n in ceili(end/4.):
				bulbs.append(light(root,Vector3(.54*(1 if n%2 else -1),2.661,-n*4.-1.),Color("a7d3cb"),1.49,5.28))
	if kind in ["safe","gate"]:
		registry(j)
	elif kind=="stop":
		stopping(j,row)
	elif kind=="hooks":
		for i in Trial.ARCH.size():
			for x in Trial.LANES:
				if x==Trial.gap(room,i): continue
				var hand=piece("hooks",root,Vector3(x,2.816,-Trial.ARCH[i]),1.134)
				arms.append(hand)
		glow=light(root,Vector3(0,1.531,-2.4),Color("caffca"),.7,3.17)
	elif kind=="veil":
		for i in 9:
			for s in [-1,1]:
				lamps.append(warmth(root,Vector3(s*1.307,2.186,-i*2.687-1.37),.8 if i%2 else 1.))
		# Only the paper glows red at the bell, not the frames, the
		# embroidered characters or the bulbs on the physical platform.
		lantern_cell=lamps[0].mesh.surface_get_material(0).duplicate()
		for lamp in lamps: lamp.set_surface_override_material(0,lantern_cell)
		creature=piece("bride",root,Vector3(0,0,-21.),1.239)
		cap=piece("veil",creature,Vector3(0,1.819,.067))
		glow=light(root,Vector3(0,1.98,-19.87),Color("ff4831"),1.67,4.24)
	elif kind=="flood":
		tide=water(root,Vector3(0,.27,-8.5),Vector2(4.83,21.),false)
		for v in Trial.VALVES:
			var wheel=piece("valve",root,Vector3(signf(v.x)*1.605,1.17,-v.y))
			wheel.rotation.y=-signf(v.x)*PI*.5
			valves.append(wheel)
			light(wheel,Vector3(0,.169,.347),Color("ffd354"),1.07,2.78)
			print_on(wheel,Vector3(0,.549,0),"泄 水",.146,Masks.LEMON)
		creature=piece("flood",root,Vector3(0,.63,-6.81))
		for i in 8: coils.append(piece("coil",root,Vector3.ZERO,1.-i*.081))
		glow=light(root,Vector3(0,.88,-5.34),Color("54efff"),.86,3.72)
	elif kind=="ward":
		for i in 8:
			var z=4.2-3.106*i
			if i%3!=0: bulbs.append(light(root,Vector3(0,2.94,z),Color("ace2c9"),1.94,5.9))
			for s in [-1,1]:
				print_on(root,Vector3(s*2.22,2.04,z+.937),"07-%02d"%[8-i],.119,Masks.BRIGHT).rotation.y=-s*1.27
		creature=piece("ward",root,Vector3(0,0,4.45),1.212)
		glow=light(creature,Vector3(.35,1.87,.647),Color("ffaf92"),1.12,3.7)
	elif kind=="kiln":
		for i in Trial.COVERS.size():
			var x=Trial.shade(room,i)
			light(root,Vector3(x,1.257,-Trial.COVERS[i]),Color("47d5ff"),4.731,3.31)
			print_on(root,Vector3(x,2.401,-Trial.COVERS[i]),"0%d"%(i+1),.368,Color("84d8f8"))
		creature=piece("kiln",root,Vector3(0,4.912,-22.496),1.414)
		cap=piece("iris",creature,Vector3(0,0,.226))
		glow=light(root,Vector3(0,3.96,-20.361),Color("ff5f2e"),4.9,9.31)
		alarm=light(root,Vector3.ZERO,Color("ff5321"),1.,12.)
		for n in 6: bulbs.append(light(root,Vector3(0,3.371,1.-n*4.2),Color("ff9e57"),2.116,6.76))
	elif kind=="claim":
		for n in 6: bulbs.append(light(root,Vector3(0,3.267,-n*3.24-.032),Color("ffbc61"),2.069,5.81))
		var point=Trial.key_point(room)
		marker=piece("ticket",root,Vector3(point.x,1.49,-point.y))
		light(marker,Vector3.UP*.33,Color("ffcb51"),2.19,3.62)
		creature=piece("claim",root,Vector3(0,0,-13.),1.172)
		glow=light(creature,Vector3(-.233,1.83,.664),Color("fba47b"),1.067,3.86)

func stopping(j: Dictionary,row: Dictionary):
	clinic=Line.stop(j,int(row.cursor))
	for s in [-1,1]:
		var leaf=SetPiece.new()
		leaf.door(s)
		var m=leaf.attach(root,"Door")
		m.position.z=-1.573
		doors.append(m)
	light(root,Vector3(0,2.573,.254),Color("accac5"),1.13,3.48)
	var color=Color(COLORS.get(clinic,"83c9ba"))
	light(root,Vector3(0,2.957,-4.717),color.lightened(.32),2.477,5.36)
	var sign=Line.sign_at(j,clinic)
	var print=print_on(root,Vector3(0,2.076,-6.205),sign.name,.516,Color("fff4dc"))
	print.shaded=false
	var icons=SetPiece.new()
	for i in int(sign.count):
		var x=(float(i)-float(sign.count-1)*.5)*.731
		var at=Vector3(x,1.226,-6.166)
		if sign.round:
			icons.ring(at,.189,.043,Masks.LEMON,Masks.LIT,Masks.FACE,32)
		else:
			var a=at+Vector3(0,.243,0)
			var b=at+Vector3(-.233,-.161,0)
			var d=at+Vector3(.233,-.161,0)
			icons.sweep([a,b,d,a],.042,Masks.LEMON,Masks.LIT)
	icons.attach(root,"PunchedSign")
	for s in [-1,1]:
		print_on(root,Vector3(2.26*s,2.503,-1.373),"请 留 意 站 台 空 隙",.119,Masks.PARCHMENT)
		light(root,Vector3(2.77*s,1.656,-3.211),color,1.343,4.216)
		# At the edges the empty platform is already beginning to change.
		if clinic=="ward": piece("ward",root,Vector3(s*3.761,0,-5.02),1.04)
		if clinic=="kiln": piece("kiln",root,Vector3(s*4.72,1.868,-6.051),.692)
		if clinic=="claim": piece("claim",root,Vector3(s*3.811,0,-5.335))

func attendant(at: Vector3,key: String,role: int=0,animated:=false):
	var npc=Staff.new()
	root.add_child(npc)
	npc.build(false,role,key,not animated)
	npc.remove_from_group("dialogue_actors")
	npc.position=at
	return npc

func registry(j: Dictionary):
	print_on(root,Vector3(0,3.036,-7.253),"SAFE-07    /    接 应",.393,Masks.BRIGHT)
	print_on(root,Vector3(0,2.736,-7.248),Line.ticket(j),.123,Masks.PARCHMENT)
	for s in [-1,1]:
		for i in 3: light(root,Vector3(s*1.777,3.068,-3.91*i),Color("ccebe9"),2.782,6.62)
	attendant(Vector3(1.951,0,-8.52),"cast/psx/Character_24_Female_Doctor",3).rotation.y=-.42
	attendant(Vector3(-2.344,0,-5.711),"cast/psx/Character_17_Police",1).rotation.y=.53

func companions(route,j: Dictionary,token: String,row: Dictionary,dt: float):
	if row.phase!="escape": return
	var present=[]
	for id in route.c.game.players:
		var key=route.identity(id)
		var r=j.people.get(key,{})
		if key==token or r.get("room","")!=row.room: continue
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

func tick(row: Dictionary,r: Dictionary,t: float,dt: float):
	if locked: locked.visible=not Trial.open(r)
	match kind:
		"stop":
			var travel=1.-smoothstep(.04,.63,t) if row.phase=="leaving" else smoothstep(.16,Line.OPEN,t)
			for i in 2: doors[i].position.x=(i*2-1)*travel*1.074
		"hooks":
			for i in arms.size():
				var hand=arms[i]
				hand.rotation=Vector3(-.083*cos(t*1.433+i),.11*sin(i*1.84+t),sin(t*1.87+i*.369)*.098)
				hand.scale.y=1.07+.05*cos(i+t*2.6)+.26*row.hurt
			glow.position=Vector3(row.x,1.956,-row.d-.473)
		"veil":
			var lit_up=smoothstep(2.684,3.216,Trial.lantern(r))
			lantern_cell.albedo_color=Color("541616").lerp(Color("ffecd4"),lit_up)
			var end=minf(Trial.LENGTH.veil-.92,row.d+5.72)
			creature.position=Vector3(lerpf(.533*sin(t*1.05),row.x,row.hurt),.096*lit_up-.64*row.hurt,-end+lit_up*1.744+row.hurt*3.56)
			creature.rotation.z=.052*sin(1.12*t)
			creature.visible=row.d<Trial.LENGTH.veil-1.83
			cap.position.y=1.819+lit_up*.472
			cap.rotation.z=.153*sin(t*.737)
			glow.position=creature.position+Vector3(0,2.01,1.22)
			glow.light_energy=.98+2.414*lit_up
			for i in bulbs.size():
				bulbs[i].light_color=Color("cc9978").lerp(Color("ff2017"),lit_up)
				bulbs[i].light_energy=.984+lit_up*1.976
			for i in lamps.size():
				lamps[i].rotation.z=.123*sin(t*1.67+i)
				lamps[i].scale.y=.937+.134*lit_up
		"flood":
			tide.position.y=lerpf(tide.position.y,Trial.depth(r),minf(1.,dt*11.))
			tide.material_override.set_shader_parameter("tide",t)
			for i in valves.size():
				valves[i].rotation.z=lerpf(valves[i].rotation.z,TAU if i<r.marks else 0.,minf(1.,dt*7.))
				valves[i].scale=Vector3.ONE*(.64 if i<r.marks else 1.06 if i==r.marks else .86)
			var d=row.d+2.441+1.626*cos(t*1.033)
			creature.position=Vector3(1.21*sin(t*1.78),tide.position.y+.041+.166*cos(t*2.728),-d)
			tide.material_override.set_shader_parameter("wake",Vector2(creature.position.x,creature.position.z-tide.position.z))
			creature.rotation=Vector3(-.227,.79*cos(t*1.78),.227*sin(t*2.9))
			glow.position=creature.position+Vector3(0,.65,.597)
			for i in coils.size():
				var n=float(i)+1.
				coils[i].position=Vector3(1.21*sin(t*1.78-n*.44),tide.position.y-.087+.181*cos(t*2.728-n*.57),-d-.388*n)
				coils[i].rotation.y=.776*cos(t*1.78-n*.44)
		"kiln":
			var wave=Trial.furnace(r)
			var hot=smoothstep(1.937,3.536,wave)
			var strike=smoothstep(3.54,3.61,wave)
			cap.scale=Vector3.ONE*(.423+.916*hot)
			glow.light_energy=2.38+hot*4.728
			creature.rotation.z=.071*sin(t*2.75+hot*.752)
			alarm.position=Vector3(0,2.1,-row.d-1.74)
			alarm.light_energy=1.86*hot+11.31*strike
			for bulb in bulbs: bulb.light_energy=1.344+1.36*hot+2.76*strike
		"claim","ward":
			var held=kind=="ward" and Trial.watched([row],r)
			if marker:
				marker.position.y=1.547+.129*sin(t*2.71)
				marker.rotation=Vector3(.133*sin(t*1.62),.671*sin(t*2.13),.18)
				marker.visible=not r.marks
			var where=Vector3(r.x,.031 if held else .083+.076*sin(t*5.87),-r.d)
			creature.position=creature.position.lerp(where,minf(1.,dt*16.))
			var delta=row.x-r.x
			creature.rotation.y=atan2(delta,r.d-row.d)
			creature.rotation.z=-.082 if held else -.871 if Trial.pinned(r) else .167*sin(t*3.73)
