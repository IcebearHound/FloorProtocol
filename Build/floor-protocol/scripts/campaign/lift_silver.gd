extends Node3D
## One off-axis camera looks through the actual pane from the reflected
## eye. The near plane is the glass. It never draws the lift shaft behind it.
const Car=preload("res://scripts/campaign/huaiyin_car.gd")
const FRAME=Vector3(-1.254,1.387,-.26)
const SIZE=Vector2(.714,2.19)
const VISITOR="cast/psx/Character_Male_34"
const RECORD="lift_reflection"
var attention={}
var carrier
var surface
var feed: SubViewport
var camera: Camera3D
var last_eye=Vector3.INF
var refresh=0.
var passenger
var developed=false
var blackout=-1.

func mount(cabin: Node3D):
	name="BlindSpot"
	carrier=cabin
	carrier.add_child(self)
	surface=ShaderMaterial.new()
	surface.shader=preload("res://shaders/lift_mirror.gdshader")
	surface.set_shader_parameter("silver",Car.ZINC)
	var glass=Car.plate(self,FRAME,SIZE,surface)
	glass.name="HalfSilver"
	glass.rotation.y=PI*.5
	glass.layers=1<<19

func open_feed():
	feed=SubViewport.new()
	feed.size=Vector2i(232,712)
	feed.world_3d=get_world_3d()
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	feed.gui_disable_input=true
	feed.positional_shadow_atlas_size=512
	add_child(feed)
	camera=Camera3D.new()
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	# Normal world + third-person actors, excluding hand overlays and
	# this pane. No camera is added to the player's viewport.
	camera.cull_mask=5
	feed.add_child(camera)
	camera.current=true
	surface.set_shader_parameter("reflection",feed.get_texture())

func release():
	if developed:
		surface.set_shader_parameter("ready",0.)
		developed=false
	if is_instance_valid(passenger): passenger.hide()
	last_eye=Vector3.INF

func show_in_glass(eye: Vector3):
	if not is_instance_valid(passenger):
		passenger=preload("res://scripts/staff_avatar.gd").new()
		passenger.name="OneExtra"
		add_child(passenger)
		passenger.build(false,4,VISITOR)
		passenger.hide()
		for node in passenger.find_children("*","GeometryInstance3D",true,false):
			node.layers=4
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not passenger.visible or not developed:
		# Let the face appear over a shoulder. Pick a spot once, don't
		# make him slide with the player as they test the reflection.
		var dir=1. if eye.z<FRAME.z else -1.
		passenger.position=Vector3(clampf(eye.x+.62,.47,.88),0.,clampf(eye.z+dir*.56,-.93,.49))
		passenger.rotation=Vector3(-.048,-PI*.5+dir*.21,dir*.078)
		passenger.show()

func update(c,delta: float,level: int):
	var p=c.game.local_player
	var top=level==6 and c.public.elevator.phase in ["opening","idle"]
	if c.game.authority and not c.paused and not c.failure: watch(c,delta,top)
	var read=c.public.get("evidence",{}).has(RECORD)
	if not is_instance_valid(p) or not is_instance_valid(p.camera): release(); return
	var eye=to_local(p.camera.global_position)
	if absf(eye.y-1.46)>1.15 or absf(eye.x)>1.46 or eye.x<FRAME.x+.14 or absf(eye.z)>.995:
		release()
		return
	if is_instance_valid(passenger) and not top: passenger.hide()
	var sight=-p.camera.global_basis.z
	var to_glass=to_global(FRAME)-p.camera.global_position
	if sight.dot(to_glass.normalized())<.04:
		release()
		return
	if not feed: open_feed()
	if top and not read: show_in_glass(eye)
	elif is_instance_valid(passenger) and passenger.visible and blackout<0.:
		blackout=0.
		c.game.sound.spatial("switch",global_position+Vector3.UP*1.6,-12)
	if blackout>=0.:
		blackout+=delta
		var cut=smoothstep(0.,.075,blackout)*(1.-smoothstep(.29,.53,blackout))
		surface.set_shader_parameter("eclipse",cut)
		if blackout>.095: passenger.hide()
		if blackout>.54: blackout=-1.
	refresh-=delta
	if developed and last_eye.distance_squared_to(eye)<.000014 and refresh>0. and blackout<0.: return
	refresh=1./24.
	last_eye=eye
	var distance=eye.x-FRAME.x
	var virtual=Vector3(FRAME.x-distance,eye.y,eye.z)
	camera.global_transform=global_transform*Transform3D(Basis(Vector3.UP,-PI*.5),virtual)
	camera.set_frustum(SIZE.y,Vector2(FRAME.z-eye.z,FRAME.y-eye.y),distance,distance+4.4)
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE
	if not developed:
		developed=true
		surface.set_shader_parameter("ready",1.)

# A committed observation belongs to the whole party. It is derived from
# the same head direction used for play, not a "found it" client message.
static func sees_panel(p,car: Node3D) -> bool:
	var eye=car.to_local(p.global_position+Vector3.UP*(1.13 if p.crouching else 1.64))
	if absf(eye.x)>1.18 or absf(eye.z)>1. or absf(eye.y-1.48)>1.: return false
	var gaze=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var ray=car.global_basis.inverse()*gaze
	if ray.x>-.32: return false
	var hit=eye+ray*((FRAME.x-eye.x)/ray.x)
	return absf(hit.z-FRAME.z)<SIZE.x*.57 and absf(hit.y-1.55)<.46

func watch(c,delta: float,upper: bool):
	if not upper or c.model.has_fact(RECORD):
		attention.clear()
		return
	for id in c.game.players:
		var p=c.game.players[id]
		if p.hidden or p.downed or p.local and c.game.ui_block or not sees_panel(p,carrier):
			attention.erase(id)
			continue
		attention[id]=attention.get(id,0.)+delta
		if attention[id]<2.1: continue
		c.model.fact(RECORD,"空层 · 轿厢镜面","绿衣服的男人就站在我肩后。灯暗了一下，镜子里只剩下我。")
		c.model.data.revision=int(c.model.data.get("revision",0))+1
		c.public=c.model.public_view()
		c.sync_state()
		attention.clear()
		return
