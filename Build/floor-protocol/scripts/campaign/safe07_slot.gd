extends Node3D
## Interior face of the moving leaf. Only the chapter clock drives sound,
## the two rows of pilot lights and the numbered carbon copy.
const Knock=preload("res://scripts/campaign/safe07_knock.gd")
const Replacement=preload("res://scripts/campaign/replacement.gd")
const Dorm=preload("res://scripts/campaign/safe07_door_cast.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
var door: String
var paper: Node3D
var flap: Node3D
var feet: MeshInstance3D
var pilots=[[],[]]
var lit=[0,0]
var glow: OmniLight3D
var last_time=-1.
var runner: Node3D

func build(c,f,key: String):
	door=key; position=Vector3(-.075,.082,.008)
	f.fit(self,"Receiver",func(die): die.hatch(true,Knock.LIMIT+1))
	Press.face(self,Vector3(-.235,.043,.033),Vector2(.137,.091),Print.TOKENS,Print.MEAL,Basis.IDENTITY,.46)
	var lens=SphereMesh.new()
	lens.radius=.0165; lens.height=.033; lens.radial_segments=16; lens.rings=6
	for line in 2:
		Press.face(self,Vector3(-.099,Dorm.pilot(line,0).y,.033),Vector2(.043,.042),Print.TOKENS,Print.TAP if not line else Print.REPLY,Basis.IDENTITY,.64)
		for i in Knock.LIMIT+1:
			var lamp=f.painted(self,Dorm.pilot(line,i)+Vector3.BACK*.012,lens,"ffc078" if line==0 else "a0d4ff",true)
			lamp.scale.z=.45
			lamp.hide(); pilots[line].append(lamp)
	flap=f.group(self,Vector3(0,-.026,.044))
	f.fit(flap,"Shutter",func(die): die.shutter())
	paper=preload("res://scripts/campaign/breakfast_chit.gd").install(self,f.castings,str(c.public.code))
	paper.hide()
	feet=MeshInstance3D.new()
	feet.name="UnderDoor"
	feet.mesh=light_wedge()
	feet.material_override=ShaderMaterial.new()
	feet.material_override.shader=preload("res://shaders/morning_sill.gdshader")
	feet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(feet)
	feet.position=Vector3(.075,-1.302,.002)
	feet.hide()
	glow=OmniLight3D.new(); add_child(glow)
	glow.position=Vector3(0,.044,.24); glow.omni_range=1.05; glow.light_energy=0.
	var sounds=c.game.sound.samples
	sounds.room_knock=preload("res://assets/night_round/room_knock.wav")
	sounds.room_answer=preload("res://assets/night_round/room_answer.wav")
	sounds.room_extra=preload("res://assets/night_round/room_extra.wav")
	sounds.paper_throat=preload("res://assets/night_round/paper_throat.wav")

static func light_wedge() -> ArrayMesh:
	var data=[]; data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=PackedVector3Array([
		Vector3(-.643,.014,0),Vector3(.643,.014,0),
		Vector3(-.643,0,0),Vector3(.643,0,0),
		Vector3(-1.29,0,1.18),Vector3(1.29,0,1.18)])
	data[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,1,2,3,2,4,3,3,4,5])
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

func beat(c,at: float,now: float,kind: int) -> float:
	if now<at: return 0.
	if last_time<at and now-at<.29:
		c.game.sound.spatial(["room_knock","room_answer","room_extra"][kind],to_global(Vector3(0,0,.04 if kind==0 else -.22)),-5 if kind==2 else -8)
	return maxf(0.,1.-(now-at)/.22)

func sync(c):
	var view=c.public
	if view.stage!="morning": return
	var now=float(view.total_time)
	var row=view.get("safe07",{}).get("knocks",{}).get(door,{})
	var opened=float(row.get("opened",-1))
	var taps=row.get("taps",[])
	var slipped=row.get("slip",false)
	feet.visible=opened<0 and not slipped and Knock.occupied(view,door)
	if last_time<0 or now<last_time: last_time=now
	if slipped and paper.visible and last_time>Knock.last(taps)+.5: return
	if opened>=0 and not slipped: escape(c,now-opened,last_time-opened)
	var pulse=0.; var color="ffc078"
	lit[0]=0; lit[1]=0
	if not taps.is_empty() and (opened<0 or slipped):
		var answer=Knock.reply(taps); var extra=Knock.last(taps)
		for t in taps:
			var at=answer+float(t)-float(taps.front())
			if t<=now: lit[0]+=1
			if at<=now: lit[1]+=1; color="9cd4ff"
			pulse=maxf(pulse,beat(c,t,now,0))
			pulse=maxf(pulse,beat(c,at,now,1))
		if slipped:
			if last_time<extra and now-extra<.29: c.game.sound.spatial("paper_throat",global_position,-8)
			pulse=maxf(pulse,beat(c,extra,now,2))
			color="ff5331"; lit[1]=taps.size()+1
			paper.show()
			var fall=smoothstep(0.,.36,now-extra)
			paper.transform=preload("res://scripts/campaign/breakfast_chit.gd").feed(fall)
	# The figure shifts weight each time it answers. This follows the
	# recorded rhythm, including after pause, without a free-running clock.
	if feet.visible:
		var lean=.21*sin(now*1.37)
		if lit[1]>0:
			var after=now-Knock.reply(taps)-float(taps[lit[1]-1])+float(taps.front())
			lean+=(-.73 if lit[1]%2 else .73)*(1.-smoothstep(.015,.64,after))
		feet.material_override.set_shader_parameter("weight",lean)
	for line in 2:
		for i in pilots[line].size():
			var lamp=pilots[line][i]
			lamp.visible=i<lit[line]
			if slipped and line==1 and i==taps.size() and not lamp.has_meta("extra"):
				lamp.material_override=lamp.material_override.duplicate()
				lamp.material_override.albedo_color=Color("ff5138")
				lamp.set_meta("extra",true)
	glow.light_color=Color(color); glow.light_energy=.87*pulse
	flap.rotation.x=-.43*pulse-(.26 if slipped else 0.)
	last_time=now

func escape(c,age: float,before: float):
	if age>=3.22:
		if is_instance_valid(runner): runner.queue_free(); runner=null
		return
	if not is_instance_valid(runner):
		if not is_instance_valid(c.game.local_player): return
		runner=preload("res://scripts/staff_avatar.gd").new()
		c.map.add_child(runner); runner.remove_from_group("dialogue_actors")
		runner.build(false,0,Replacement.likeness(c.public,c.game.local_player.avatar.appearance))
		preload("res://scripts/campaign/ward_band.gd").wear(runner,Replacement.public_card(c.public).serial)
		runner.moving=true; runner.locomotion="run"
	# One figure in the corridor, escaping towards the other sleeping room.
	# It never crosses the check gate or runs through the lockers.
	var side=1. if door.ends_with("left") else -1.
	var x=-26. if side>0. else -10.
	runner.position=Vector3(x+side*maxf(age-.53,0.)*3.52,0,-7.739+.356*smoothstep(.53,1.,age))
	runner.rotation.y=side*lerpf(PI,PI*.5,smoothstep(.37,.71,age))
	for step in 9:
		var at=.54+step*.30
		if before<at and at<=age: c.game.sound.spatial("step_heavy",runner.global_position,-13-step*.7)
