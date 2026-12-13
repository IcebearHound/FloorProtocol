extends Node3D
## Interior face of the moving leaf. Only the chapter clock drives sound,
## the two rows of pilot lights and the numbered carbon copy.
const Knock=preload("res://scripts/campaign/safe07_knock.gd")
var door: String
var paper: Node3D
var flap: Node3D
var feet: Node3D
var pilots=[[],[]]
var lit=[0,0]
var glow: OmniLight3D
var last_time=-1.
var runner: Node3D

func build(c,f,key: String):
	door=key; position=Vector3(-.075,.082,.008)
	var body=f.group(self,Vector3.ZERO)
	f.slab(body,Vector3.ZERO,Vector3(.745,.208,.026),"161c1e")
	f.slab(body,Vector3(0,.004,.016),Vector3(.735,.2,.018),"897f6f")
	f.slab(body,Vector3(0,.006,.026),Vector3(.719,.178,.008),"283637")
	for x in [-.332,.332]:
		for y in [-.055,.066]:
			f.slab(body,Vector3(x,y,.033),Vector3(.014,.014,.006),"c5bca8").rotation.z=.71
	f.ink(body,Vector3(-.202,.039,.034),"配  餐",.051,"e2d7b8")
	f.slab(body,Vector3(-.096,.04,.034),Vector3(.004,.072,.003),"b1905e")
	for line in 2:
		for i in Knock.LIMIT+1:
			var x=-.035+.074*i; var y=.062-.044*line
			f.slab(body,Vector3(x,y,.034),Vector3(.069,.034,.008),"0a1011")
			var lamp=f.slab(body,Vector3(x,y,.039),Vector3(.054,.019,.003),"ffc078" if line==0 else "a0ffea",true)
			lamp.hide(); pilots[line].append(lamp)
	f.slab(body,Vector3(0,-.053,.034),Vector3(.579,.059,.008),"080b0d")
	flap=f.group(body,Vector3(0,-.026,.044))
	f.slab(flap,Vector3(0,-.019,0),Vector3(.541,.039,.011),"544e43")
	f.slab(flap,Vector3(0,-.036,.005),Vector3(.541,.005,.007),"c19d6b")
	paper=f.group(self,Vector3(0,-.056,.041))
	var cream="f2dead"; var ink="301f17"
	f.slab(paper,Vector3(0,-.114,0),Vector3(.456,.228,.003),cream,true)
	f.slab(paper,Vector3(-.148,-.114,.002),Vector3(.133,.228,.001),"a73424",true)
	f.ink(paper,Vector3(-.148,-.112,.004),"13",.112,"fff0c4")
	f.ink(paper,Vector3(.061,-.058,.004),"早 餐    /    0 7",.033,ink)
	f.ink(paper,Vector3(.061,-.134,.004),"S-"+str(c.public.code),.083,ink)
	for i in 19:
		f.slab(paper,Vector3(-.209+.023*i,-.208,.003),Vector3(.014,.005,.001),"644a39",true)
	paper.hide()
	feet=f.group(self,Vector3(.075,-1.287,.002))
	for pair in [[-.59,.48],[.042,.193],[.627,.392]]:
		f.slab(feet,Vector3(pair[0],0,.002),Vector3(pair[1],.011,.002),"ffd496",true)
	feet.hide()
	glow=OmniLight3D.new(); add_child(glow)
	glow.position=Vector3(0,.044,.24); glow.omni_range=1.05; glow.light_energy=0.
	var sounds=c.game.sound.samples
	if not sounds.has("room_knock"):
		sounds.room_knock=impact(162.,.042)
		sounds.room_answer=impact(117.,.073)
		sounds.room_extra=impact(79.,.104)

# A sharp knuckle attack, followed by the hollow panel's decaying modes.
static func impact(hz: float,decay: float) -> AudioStreamWAV:
	var wave=AudioStreamWAV.new(); var bytes=PackedByteArray()
	wave.format=AudioStreamWAV.FORMAT_16_BITS; wave.mix_rate=24000
	var rng=RandomNumberGenerator.new(); rng.seed=1213
	var frames=mini(12000,ceili(7.*decay*wave.mix_rate))
	bytes.resize(2*frames)
	for i in frames:
		var t=float(i)/wave.mix_rate; var phase=TAU*t*hz
		var wood=.57*sin(phase)+.247*sin(phase*2.36)+.117*sin(phase*5.56)
		var v=wood*exp(-t/decay)+rng.randf_range(-.32,.32)*exp(-t/.005)
		bytes.encode_s16(i*2,roundi(clampf(v,-1.,1.)*31000))
	wave.data=bytes
	return wave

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
			if at<=now: lit[1]+=1; color="97f6e3"
			pulse=maxf(pulse,beat(c,t,now,0))
			pulse=maxf(pulse,beat(c,at,now,1))
		if slipped:
			if last_time<extra: c.game.sound.spatial("cloth",global_position,-8)
			pulse=maxf(pulse,beat(c,extra,now,2))
			color="ff5331"; lit[1]=taps.size()+1
			paper.show()
			var fall=smoothstep(0.,.36,now-extra)
			paper.scale.y=maxf(.001,fall)
			paper.rotation.x=-.184-.41*sin(PI*fall)
			paper.rotation.z=-.056*fall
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
		runner.build(false,0,c.game.local_player.avatar.appearance)
		runner.moving=true; runner.locomotion="run"
	var side=-1 if door.ends_with("left") else 1
	var start=Vector3(side*8.,0,-.47); var turn=Vector3(side*2.57,0,-.47)
	var end=Vector3(side*2.57,0,-3.25)
	var toward=clampf((age-.53)/1.79,0.,1.)
	runner.position=start.lerp(turn,toward) if age<2.32 else turn.lerp(end,(age-2.32)/.90)
	runner.rotation.y=-side*lerpf(PI*.5,PI,smoothstep(2.18,2.47,age))
	for step in 9:
		var at=.54+step*.30
		if before<at and at<=age: c.game.sound.spatial("step_heavy",runner.global_position,-13-step*.7)
