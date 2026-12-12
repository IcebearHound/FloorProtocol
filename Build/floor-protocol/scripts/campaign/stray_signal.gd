extends TextureRect
## A second, unregistered viewpoint, seen only by a witness to the crash.
## It belongs to this one open screen, never the robot, host or CCTV archive.
const WINDOW=8.0
var sensor: SubViewport
var lens: Camera3D
var station
var phone
var shutter
var origin: Vector3
var subject: Vector3
var began: float
var saved=false
var quiet=false

func tune(console,device,reduced: bool,now: float) -> bool:
	var p=device.c.game.local_player
	if not is_instance_valid(p) or not p.avatar.is_visible_in_tree() or p.downed or p.captured: return false
	station=console; phone=device
	subject=p.global_position+Vector3.UP*1.28
	# Choose clear space in the actual room. The near end of the move is
	# always on that same sight line, even if another bedroom was assigned.
	var space=p.get_world_3d().direct_space_state
	var best=.8
	for i in [2,-2,3,-3,1,-1,4,-4,0,5,-5,6]:
		var offset=(-p.global_basis.z).rotated(Vector3.UP,i*PI/6)*2.65+Vector3.UP*.95
		var ray=PhysicsRayQueryParameters3D.create(subject,subject+offset,9,[p.get_rid()])
		var wall=space.intersect_ray(ray)
		var distance=offset.length() if wall.is_empty() else subject.distance_to(wall.position)-.16
		if distance<=best: continue
		best=distance; origin=subject+offset.normalized()*distance
		if best>2.25: break
	if best<=.8: return false
	name="UnlistedLens"; began=now; quiet=reduced
	station.feed.add_child(self); set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE; mouse_filter=MOUSE_FILTER_IGNORE
	sensor=SubViewport.new(); sensor.size=Vector2i(960,448)
	sensor.world_3d=p.get_world_3d(); sensor.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(sensor)
	lens=Camera3D.new(); lens.near=.025; lens.far=24; lens.cull_mask=5
	lens.fov=clampf(rad_to_deg(2.*atan(.98/best)),40.,78.)
	lens.environment=phone.c.device_optical_environment()
	sensor.add_child(lens); lens.global_position=origin; lens.look_at(subject)
	var grade=ColorRect.new(); grade.mouse_filter=MOUSE_FILTER_IGNORE
	var shader=Shader.new()
	shader.code="""shader_type canvas_item;
	uniform sampler2D scene : hint_screen_texture, filter_linear;
	void fragment() {
		vec2 p = SCREEN_UV;
		float l = dot(texture(scene,p).rgb,vec3(.24,.66,.10));
		float dust = fract(sin(dot(floor(p*vec2(960.,448.)),vec2(38.13,65.71))+floor(TIME*14.))*357.1);
		float falloff = 1.0 - smoothstep(.16,.75,length(p-.5))*.82;
		l = smoothstep(.02,.8,l)*falloff + (dust-.5)*.065;
		COLOR=vec4(vec3(.74,.95,.94)*l+vec3(.008,.015,.021),1.);
	}"""
	var grade_fx=ShaderMaterial.new(); grade_fx.shader=shader; grade.material=grade_fx
	sensor.add_child(grade); grade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture=sensor.get_texture()
	station.readout(self,"CH    – –     /     未登记",Vector2(32,18),360,19,station.AMBER)
	station.badge.text="机器狗已断线。这个镜头在我房间里。"
	shutter=station.add_key("E","存下画面","save",keep)
	shutter.name="SaveStraySignal"; shutter.disabled=true
	visibility_changed.connect(suspend)
	phone.c.game.sound.effect("attack_breath",-25)
	return true

func suspend():
	# Closing a phone hides the panel; rebuilding its children can come much
	# later. Never render the private lens behind the player's normal view.
	if not is_visible_in_tree() and is_instance_valid(sensor):
		sensor.render_target_update_mode=SubViewport.UPDATE_DISABLED

func tick(now: float,reduced: bool):
	var t=now-began
	if t>=WINDOW or not is_visible_in_tree():
		station.badge.text="北巷尽头    /    最后电量 %d%%"%int(phone.c.public.spiderbot.battery)
		station.buttons.erase("save"); shutter.queue_free()
		station.echo=null; sensor.render_target_update_mode=SubViewport.UPDATE_DISABLED
		queue_free()
		return
	if t>.15 and not saved: shutter.disabled=false
	if reduced: quiet=true
	if not quiet:
		lens.global_position=origin.lerp(subject,smoothstep(.6,WINDOW-.4,t)*.48)

func keep():
	if saved or shutter.disabled or not is_visible_in_tree() or not phone.c.spiderbot.viewing(): return
	if DisplayServer.get_name()=="headless": return
	var error=phone.camera_app.store_picture(sensor.get_texture().get_image(),"未登记镜头")
	if not error.is_empty():
		station.badge.text=error; phone.c.game.sound.ui("error"); return
	saved=true; shutter.hide()
	station.badge.text="已存入相册    /    未登记镜头"
	phone.c.game.sound.ui("confirm")
