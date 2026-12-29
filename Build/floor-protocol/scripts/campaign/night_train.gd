extends "res://scripts/campaign/night_cast.gd"
## All the tells are fixtures on the actual rolling duplicate, not a
## colour filter or a correct/incorrect badge on the ticket.
var time=0.
var wave=-1
var arrival=-1
var scene={}
var claws=[]
var lamps=[]
var skin
var eel
var bulbs={}
var face
var previous=""
var entry: Vector3

func install(e):
	name="NightExpress"
	position=e.entry
	# A trapped layer of air lies between the steel doors and the glass.
	# Keep it shallow at the compact stop where there is no second screen.
	var depth=.094 if e.Space.active(e.c) else maxf(.066,(e.Station.Screens.EDGE-e.entry.z)*.51)
	entry=Vector3(0,0,depth)
	for kind in Line.CARS:
		var root=mount(self,entry)
		root.name=kind
		scene[kind]=root
		root.hide()
		var color={"hooks":"b2f7cd","veil":"ff321d","flood":"27eaff"}[kind]
		bulbs[kind]=light(root,Vector3(0,1.53,.137),Color(color),.47,3.5)
	for i in [-4,-3,-2,-1,0,1,2,3,4]:
		if i==0: continue
		var x=.32*signi(i) if absi(i)==1 else (1.09*absi(i)-.71)*signi(i)
		var arm=piece("hooks",scene.hooks,Vector3(x,2.49,.023),.84 if absi(i)==1 else 1.15)
		arm.scale.z=.44
		claws.append(arm)
		var lamp=warmth(scene.veil,Vector3(x,1.96+.146*sin(i*8.8),0),.86 if absi(i)==1 else 1.12)
		lamp.scale.z*=.52
		lamps.append(lamp)
	face=piece("bride",scene.veil,Vector3(1.93,.03,-1.526),1.14)
	piece("veil",face,Vector3(0,1.78,.09))
	skin=water(scene.flood,Vector3(0,.718,.028),Vector2(12.,1.48),true)
	eel=piece("flood",scene.flood,Vector3(0,1.496,.05),.74)
	eel.scale.z=.29

func sync(e,j: Dictionary,platform: bool,dt: float):
	visible=platform
	if not platform: return
	time+=dt
	var kind=Line.train(j)
	var g=e.c.game
	var sound=g.sound
	if wave<0: wave=int(j.wave)
	if j.wave!=wave:
		if j.delay>Line.CHANGE*.5 and previous!="": kind=previous
		else: wave=int(j.wave)
		if j.delay>Line.CHANGE*.5 and arrival!=int(j.wave):
			sound.spatial("metro_depart",e.props.to_global(e.entry),-15)
			arrival=int(j.wave)
	if previous!=kind:
		for key in scene: scene[key].visible=key==kind
		if previous!="": sound.spatial("metro_arrival",e.props.to_global(e.entry),-14)
		previous=kind
	var t=time
	pose(time*1.78,.61 if kind=="veil" else 0.)
	if kind=="hooks":
		for i in claws.size():
			claws[i].rotation.z=.13*sin(t*1.04+i*2.)
			claws[i].rotation.x=-.027*sin(t*2.37+i)
			claws[i].position.y=2.495+.066*sin(t*1.63+i*3.6)
	elif kind=="veil":
		for i in lamps.size():
			lamps[i].rotation.z=.14*sin(t*1.62+i*.6)
		bulbs.veil.light_energy=.72+.31*sin(t*2.4)
		face.rotation.y=sin(t*1.2)*.37
	elif kind=="flood":
		skin.material_override.set_shader_parameter("tide",t)
		skin.position.y=.813+.059*cos(t*.98)
		eel.position=Vector3(1.37*sin(t*1.04),1.42+.213*sin(t*2.3),.039)
		eel.rotation.z=sin(t*1.42)*.37
