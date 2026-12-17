extends Node3D
## The duty-room partition has no room behind it. The same door answers
## the same rhythm as the front end. The host alone accepts a real tap;
## peers receive its contact point, never an arbitrary submitted location.
const Office=preload("res://scripts/menu_office.gd")
const Door=preload("res://scripts/menu_door.gd")
const KEY="duty_partition"
const RECORD="duty_fourth"
const LAMP_STATE={"glimpse_id":-1,"foot_age":0.,"alarm":false,"power":1.}
const SURFACE=preload("res://assets/fieldwork/rain_limewash.png")
const TILE=preload("res://assets/fieldwork/jade_porcelain.png")
const BACK=preload("res://assets/fieldwork/old_zinc.png")
var door
var target
var knockers=[]
var index=0
var clock=0.
var awake=false
var linger=0.
var writing=false
var chime: AudioStreamPlayer3D
var telltales=[]
var wet: ShaderMaterial
var print_index=-1
var first_print=-10.

func install(c,landing: Node3D):
	name="NightShift"
	landing.add_child(self)
	position=Vector3(0,.018,5.35)
	rotation.y=PI
	# A single shallow, weathered wall in an otherwise empty storey.
	# Give it a solid back and both returns: players can walk all around it.
	var room=Office.new()
	add_child(room)
	var plaster=Office.finish("bbbcad")
	plaster.albedo_texture=SURFACE
	plaster.uv1_triplanar=true; plaster.uv1_scale=Vector3.ONE*.46
	for mat in [room.steel,room.enamel]:
		mat.albedo_texture=BACK
		mat.uv1_triplanar=true
	room.back=Office.box(self,Vector3(0,1.73,-1.61),Vector3(2.11,3.46,.173),plaster)
	for side in [-1,1]:
		Office.box(self,Vector3(.964*side,1.73,-.78),Vector3(.193,3.46,1.65),plaster)
		Office.box(self,Vector3(.95*side,.56,.04),Vector3(.205,1.12,.042),room.enamel)
		Office.box(self,Vector3(1.054*side,.56,-.812),Vector3(.042,1.12,1.774),room.enamel)
		Office.pipe(self,Vector3(1.065*side,0,-.5),Vector3(1.065*side,3.46,-.5),.027,room.brass)
	Office.box(self,Vector3(0,.56,-1.699),Vector3(2.129,1.12,.024),room.enamel)
	for i in 6:
		Office.box(self,Vector3(0,2.33+i*.063,-1.714),Vector3(.684,.048,.032),room.steel)
	Office.box(self,Vector3(0,3.378,-.74),Vector3(1.94,.188,1.59),plaster)
	door=Door.new()
	add_child(door)
	door.build(room)
	door.position=Vector3.ZERO
	door.rotation=Vector3.ZERO
	door.struck.connect(strike)
	fittings(room)
	# The projecting hinged leaf cannot clip a person's head, even at
	# the widest answer. Only the front face is a knock surface.
	var solid=StaticBody3D.new()
	solid.collision_layer=1
	add_child(solid)
	box(solid,Vector3(0,1.74,-.81),Vector3(2.13,3.48,1.797))
	box(solid,Vector3(0,1.255,.42),Vector3(1.21,2.51,.73))
	target=Area3D.new()
	target.name="Knocker"
	target.collision_layer=4
	target.collision_mask=0
	target.monitoring=false
	target.set_meta("campaign_target",KEY)
	target.set_meta("title","07 号门")
	add_child(target)
	target.position=Vector3(0,1.31,.843)
	box(target,Vector3.ZERO,Vector3(1.26,2.24,.128))
	c.targets[KEY]=target
	for i in 3:
		var player=AudioStreamPlayer3D.new()
		player.bus="SFX"
		player.max_distance=9.; player.unit_size=2.
		player.stream=preload("res://assets/audio/registry_rain/door.ogg")
		add_child(player)
		knockers.append(player)
	chime=AudioStreamPlayer3D.new()
	chime.bus="SFX"; chime.max_distance=9.; chime.unit_size=2.45
	chime.stream=preload("res://assets/audio/registry_rain/latch.ogg")
	chime.position=door.FAR_PIN; chime.volume_db=-6.
	add_child(chime)
	door.advance(0.,.02,LAMP_STATE,true,true,false)
	visible=false

func fittings(room):
	# Two exposed feeds terminate here, not at the walls of an
	# apartment. There's just enough clearance to walk behind the box.
	for x in [-.854,.854]:
		var high=Vector3(x,3.301,.022)
		var far=high+Vector3.BACK*4.966
		Office.pipe(self,high,far,.038,room.steel)
		for d in [.16,2.33,4.67]:
			var clip=high+Vector3.BACK*d
			Office.pipe(self,clip,clip+Vector3.BACK*.068,.055,room.brass)
			Office.pipe(self,clip,clip+Vector3.UP*.278,.011,room.steel)
	# Ceramic returns at boot height catch the spill of the emergency lamp.
	var tiles=Office.finish("98a79d",.13,.36)
	tiles.albedo_texture=TILE
	tiles.uv1_triplanar=true
	tiles.uv1_scale=Vector3.ONE*.45
	tiles.uv1_offset=Vector3(0.,.008,0.)
	for s in [-1.,1.]:
		Office.box(self,Vector3(.954*s,.55,.059),Vector3(.214,1.1,.039),tiles)
		Office.box(self,Vector3(1.062*s,.55,-.809),Vector3(.038,1.1,1.78),tiles)
		Office.box(self,Vector3(.954*s,1.101,.066),Vector3(.222,.022,.041),room.brass)
		Office.box(self,Vector3(1.067*s,1.101,-.809),Vector3(.041,.022,1.796),room.brass)
	# Three worn rounds on the door are also the input feedback.
	var base=Vector3(.59,1.517,.061)
	Office.box(door.hinge,base,Vector3(.304,.095,.024),room.black)
	for i in 3:
		var pin=base+Vector3.RIGHT*(i-1)*.091
		var lens=Office.finish("897144",.47,.32)
		lens.emission_enabled=true; lens.emission=Color("ff9a38")
		lens.emission_energy_multiplier=0.
		Office.pipe(door.hinge,pin,pin+Vector3.BACK*.027,.032,room.brass)
		Office.pipe(door.hinge,pin+Vector3.BACK*.024,pin+Vector3.BACK*.03,.021,lens)
		telltales.append(lens)
	wet=ShaderMaterial.new()
	wet.shader=preload("res://shaders/wet_landing.gdshader")
	wet.set_shader_parameter("dirt",BACK)
	var floor_wash=Office.front(self,Vector3(0.,-.012,2.55),Vector2(5.4,5.1),wet)
	floor_wash.name="Condensation"
	floor_wash.rotation.x=-PI*.5

func box(parent: CollisionObject3D,at: Vector3,span: Vector3):
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=span
	shape.position=at
	parent.add_child(shape)

func ready_for_tap() -> bool:
	return door.answer<0 and door.reply_age>4.2 and door.taps.size()<7

func reachable(c,p) -> bool:
	if not is_instance_valid(p) or p.hidden or p.downed or p.traversing: return false
	return ready_for_tap() and to_local(p.global_position).z>.79 and c.Reach.accessible(p,target,2.6)

func accept(c,id: int):
	if c.public.stage!="home" or c.paused or c.failure: return
	var p=c.game.players.get(id)
	if not reachable(c,p) or clock-door.last_hit.z<.128: return
	var eye=to_local(p.global_position+Vector3.UP*(1.13 if p.crouching else 1.64))
	var sight=global_basis.inverse()*Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	if eye.z<=.79 or sight.z>=-.18: return
	var hit=eye+sight*((target.position.z-eye.z)/sight.z)
	if absf(hit.x)>.74 or absf(hit.y-1.31)>1.23: return
	var uv=Vector2(hit.x/1.176+.5,(2.429-hit.y)/2.374).clamp(Vector2.ZERO,Vector2.ONE)
	tap(uv)
	if c.game.multiplayer.has_multiplayer_peer() and not c.game.practice:
		c._seventh_tap.rpc(uv)

func tap(uv: Vector2):
	linger=9.
	door.knock(clock,uv)

func strike(uv: Vector2,answering: bool,extra: bool):
	var n=3 if extra else door.answer+1 if answering else door.taps.size()
	for i in telltales.size():
		telltales[i].emission_energy_multiplier=2.4 if i<n and n<=3 and not extra else 0.
	var voice=knockers[index]
	index=(index+1)%knockers.size()
	voice.position=door.point_at(uv)
	voice.pitch_scale=.77 if extra else .92 if answering else 1.19
	voice.volume_db=-6. if extra else -8. if answering else -6.5
	if extra and door.response:
		door.rattle(clock)
		chime.play()
		writing=true
		first_print=clock+.48
		print_index=-1
		# On this side of the partition the final tap comes from the
		# empty lift, not from the gap which has everyone's attention.
		voice.position=Vector3(0,1.73,5.25)
		voice.unit_size=5.5
	else: voice.unit_size=2.
	voice.play()

func tick(c,delta: float):
	if c.paused or c.failure: return
	clock+=delta
	linger=maxf(0.,linger-delta)
	var player=c.game.local_player
	var near=is_instance_valid(player) and absf(player.global_position.y-global_position.y)<3.75
	if near!=awake:
		awake=near
		visible=near
	if not awake and linger<=0.: return
	door.advance(clock,delta,LAMP_STATE,true,true,true)
	var age=clock-first_print
	if awake:
		wet.set_shader_parameter("spill",door.alarm.light_energy)
	if age>=0. and age<10.:
		var step=age/.387
		wet.set_shader_parameter("reached",step)
		wet.set_shader_parameter("linger",1.-smoothstep(6.2,9.,age))
		if floori(step)>print_index and step<7.:
			print_index=floori(step)
			# Walk back to the empty car one wet print at a time.
			var x=.105*(1 if print_index%2 else -1)+smoothstep(2.,6.,print_index)*.29
			var at=to_global(Vector3(x,.04,.53+print_index*.589))
			c.game.sound.spatial("step_metal" if print_index==6 else "step_scrape" if print_index==3 else "step_heavy",at,-13.)
	if writing and door.reply_age>2.8:
		writing=false
		if c.game.authority and not c.model.has_fact(RECORD):
			c.model.fact(RECORD,"07 号门 · 第四声","三声从门缝里回了过来。第四声，是空轿厢在敲。门后只有一堵薄墙。")
			c.model.data.revision=int(c.model.data.get("revision",0))+1
			c.public=c.model.public_view()
			c.sync_state()
