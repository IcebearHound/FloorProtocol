extends Node3D
## A living wiring diagram underneath the plaster. The destination is
## always an actual control, including the remaining individual catches.
## A light recoils only for the observer who tries to examine it.
const PARTS=preload("res://assets/inhale/filament_lamp.res")
const GRAIN=preload("res://assets/fieldwork/old_zinc.png")
const VEINS=preload("res://shaders/building_skin.gdshader")
const Fog=preload("res://scripts/campaign/rain_in_reverse.gd")
const PERIOD=1.58
var lamps={}
var field: ShaderMaterial
var housing: Node3D
var panel: MeshInstance3D
var mark=""
var lived=0.
var flinch=0.
var last_beat=-1
var last_joist=-1
var clock=0.
var age=0.

static func active(f) -> bool:
	return f.event=="D5-02" and f.done.has("folder") and not f.done.has("lock") and not f.get("failed",false)

static func destination(w) -> String:
	var f=w.c.public.five_day
	if not f.done.has("indicator"): return w.physical_key("bypass_indicator")
	if not f.done.has("route"): return w.physical_key("hatch")
	for i in w.underground.lock_anchors.size():
		if i not in f.world.underground.locks: return w.underground.lock_anchors[i]
	return ""

func part(parent: Node3D,key: String,at:=Vector3.ZERO) -> MeshInstance3D:
	var piece=MeshInstance3D.new()
	piece.name=key.capitalize()
	piece.position=at
	piece.mesh=PARTS.get_item_mesh(PARTS.find_item_by_name(key))
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	piece.set_meta("optical_only",true)
	parent.add_child(piece)
	return piece

func lamp(c,key: String,at: Vector3):
	var stem=Node3D.new()
	stem.name=key
	add_child(stem)
	stem.global_position=at
	var chain=part(stem,"braid")
	var socket=part(stem,"socket")
	var heart=part(socket,"opal",Vector3.DOWN*.256)
	var glass=heart.get_active_material(0).duplicate()
	heart.set_surface_override_material(0,glass)
	var petals=[]
	for i in 5:
		var rotation_y=TAU*i/5.
		petals.append(part(socket,"tine",Vector3(.08*sin(rotation_y),-.137,.08*cos(rotation_y))))
	var flame=OmniLight3D.new()
	flame.light_cull_mask=c.home_lighting.LAYER|1
	flame.shadow_enabled=false
	flame.light_bake_mode=Light3D.BAKE_DISABLED
	flame.light_specular=.62
	flame.omni_range=1.82
	flame.omni_attenuation=1.9
	flame.light_size=.1
	heart.add_child(flame)
	lamps[key]={"stem":stem,"chain":chain,"socket":socket,"heart":heart,"glass":glass,"petals":petals,"flame":flame,"stage":lamps.size()*1.661,"opened":0.,"withdraw":0.,"spooked":0.,"reach":Vector3.DOWN*.12}

func mount(w):
	var c=w.c
	name="WiringUnderTheSkin"
	housing=c.Layout.house_node(c)
	global_transform=housing.global_transform
	var room: AABB=housing.get_meta("home_bounds",AABB(Vector3(-7.6,-.2,-9.85),Vector3(15.2,3.7,19.65)))
	for key in ["garage","living","kitchen","bath"]:
		var fixture=c.home_lighting.fixtures.get("home_light_"+key)
		if fixture: lamp(c,key,fixture.rig.global_position)
	panel=MeshInstance3D.new()
	var card=QuadMesh.new()
	card.size=Vector2(2,2)
	panel.mesh=card
	panel.extra_cull_margin=1000.
	add_child(panel)
	field=Fog.veil(panel,VEINS,1)
	field.set_shader_parameter("scuff",GRAIN)
	field.set_shader_parameter("house_frame",housing.global_transform.affine_inverse())
	field.set_shader_parameter("lower",room.position-Vector3.ONE*.12)
	field.set_shader_parameter("upper",Vector3(room.end.x,3.63,room.end.z)+Vector3.ONE*.12)

func animate(c,r: Dictionary,eye: Vector3,facing: Vector3,flash: bool,beat: float,dt: float) -> float:
	var at=r.stem.global_position
	var diff=eye-at
	var d=diff.length()
	r.stem.visible=d<15.5
	if not r.stem.visible: return INF
	var bulb=r.heart.global_position
	var line=bulb-eye
	var beam=flash and d<7. and facing.dot(line.normalized())>.949 and c.game.clear_line(eye,bulb)
	r.spooked=maxf(0.,r.spooked-dt)
	if beam and r.spooked<.46:
		if r.withdraw<.26 and flinch<=0.:
			c.game.sound.spatial("lung_filament",bulb,-18.)
			flinch=.68
		r.spooked=1.17
	r.withdraw=move_toward(r.withdraw,1. if r.spooked>0. else 0.,dt*(5.2 if r.spooked>0. else .64))
	var t=clock*.97-r.stage
	var draw=.5+.5*sin(1.4*t)
	var jerk=pow(maxf(0.,sin(2.21*t)),13.)
	var level=1.-smoothstep(3.,7.8,d)
	var lift=clampf(1.-r.withdraw,.03,1.)*lived
	var drift=Vector3(.094*sin(t*2.01),0,.104*sin(t*2.42+.11))
	var away=Vector3(diff.x,0.,diff.z)
	var reach=away.normalized()*clampf(away.length()-1.18,0.,.58)*level
	var target=Vector3.DOWN*(.16+(.25+.51*draw+.084*jerk+.087*beat)*lift)
	target+=(reach+drift)*lift
	# The fixture never becomes a wall or swings through a closed door.
	if away.length()<1.45:
		target.y=minf(-.13,maxf(target.y,diff.y+.83-.91*smoothstep(.48,1.45,away.length())))
	if not c.game.clear_line(at+Vector3.DOWN*.125,at+target+Vector3.DOWN*.41):
		target=Vector3.DOWN*.14
	r.reach=r.reach.lerp(target,1.-exp(-dt*(16. if r.spooked>0. else 6.)))
	r.chain.basis=Basis(Quaternion(Vector3.DOWN,r.reach.normalized())).scaled_local(Vector3(1,r.reach.length(),1))
	r.socket.position=r.reach
	r.socket.rotation=Vector3(.084*draw+.071*beat+jerk*.13,.82*sin(t)+r.stage,.092*sin(t*2.582)+r.withdraw*.13)
	r.opened=clampf(.33*draw+.54*beat+.91*r.withdraw,.018,1.)
	for i in r.petals.size():
		var finger=r.petals[i]
		finger.basis=Basis(Vector3.UP,i*TAU/5.)*Basis(Vector3.RIGHT,.08-.59*r.opened-.088*sin(i*2.1+t*7.1))
		finger.scale=Vector3.ONE*(.94+.1*sin(i*1.7))
	r.heart.scale=Vector3(1.+.126*beat,1.-.13*beat,1.+.17*beat)
	var color=Color("f6572d").lerp(Color("8defef"),r.withdraw)
	r.glass.emission=color
	r.glass.emission_energy_multiplier=.23+1.21*beat+.21*draw+.46*r.withdraw
	r.flame.light_color=color
	r.flame.light_energy=(.051+.39*beat+.136*r.withdraw)*level
	return d

func present(w,dt: float):
	var c=w.c
	var p=c.game.local_player
	var eye=p.camera.global_position
	var facing=-p.camera.global_basis.z
	var flash=p.effective_flashlight()
	var now=float(c.public.total_time)
	clock=now if c.game.authority else clampf(clock+dt,now,now+.16)
	lived=minf(1.,lived+dt*.73)
	flinch-=dt
	age+=dt
	var phase=fposmod(clock,PERIOD)
	var beat=exp(-pow((phase-.108)/.088,2.))+.71*exp(-pow((phase-.339)/.104,2.))
	var closest=""
	var nearest=INF
	var cold=0.
	for key in lamps:
		var r=lamps[key]
		var d=animate(c,r,eye,facing,flash,beat,dt)
		if d<nearest:
			closest=key
			nearest=d
		cold=maxf(cold,r.withdraw*(1.-smoothstep(3.,7.,d)))
	var target=destination(w)
	if target!=mark:
		age=0.
		mark=target
	panel.visible=c.targets.has(mark) and nearest<12. and housing.to_local(eye).y<3.95
	if not panel.visible: return
	var to=c.targets[mark].global_position
	field.set_shader_parameter("outlet",to)
	field.set_shader_parameter("time",fposmod(clock,PERIOD*64.))
	field.set_shader_parameter("beat",beat)
	field.set_shader_parameter("inspection",cold)
	field.set_shader_parameter("weight",smoothstep(0.,.48,age)*lived*(1.-smoothstep(8.,12.,nearest)))
	var cycle=floori(clock/PERIOD)
	if last_beat!=cycle:
		last_beat=cycle
		var sound=lamps[closest].heart.global_position
		if nearest<6.6 and phase<.27: c.game.sound.spatial("lung_chest",sound,-15.+cold*2.)
	var groan=floori(clock/(PERIOD*5.))
	if last_joist!=groan:
		last_joist=groan
		c.game.sound.spatial("lung_joists",to.lerp(eye,.42),-19.5)
