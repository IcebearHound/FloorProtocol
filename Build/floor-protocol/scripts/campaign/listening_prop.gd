extends SubViewportContainer
## Inspection light and equipment camera, independent of the player's view
## and of live cameras in the level. All units here are in decimetres.
const Fittings=preload("res://scripts/campaign/radio_controls.gd")
var fittings: Node3D
var tuning: MeshInstance3D
var needle: MeshInstance3D
var needle_at=50.
var body: Node3D
var lens: Camera3D
var indicator: StandardMaterial3D
var volume: Node3D
var resting: Vector3
var studio: SubViewport

func wired():
	var box=preload("res://scripts/campaign/line_cabinet.gd").new()
	body.add_child(box); box.build()
	indicator=box.indicator; volume=box.volume

func radio():
	var set=preload("res://assets/library/portable_radio/radio.tscn").instantiate()
	body.add_child(set); set.scale=Vector3.ONE*12.7; set.position.y=-.67
	fittings=Fittings.fit(set,true)
	tuning=fittings.get_node("Tuning")
	needle=fittings.get_node("Line")

func turn_to(value: int,lit: bool,dt: float):
	needle_at=lerpf(needle_at,float(value),1.-exp(-dt*22.))
	tuning.rotation.z=(.5-needle_at*.01)*TAU*1.6
	needle.visible=lit
	needle.position.y=(needle_at*.01-.5)*Fittings.TRAVEL

func knob() -> Vector2:
	return position+scale*lens.unproject_position(tuning.to_global(Vector3(0,0,12)))

func light(source: Vector3,hex: String,amount: float):
	var point=DirectionalLight3D.new(); studio.add_child(point)
	point.light_color=Color(hex); point.light_energy=amount
	point.position=source; point.look_at(Vector3.ZERO)

func prepare(battery: bool):
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	studio=SubViewport.new(); studio.size=Vector2i(736,790 if battery else 682); studio.own_world_3d=true
	studio.transparent_bg=true; preload("res://scripts/render_quality.gd").closeup(studio,Viewport.MSAA_4X)
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(studio)
	body=Node3D.new(); studio.add_child(body)
	if battery: radio()
	else: wired()
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("aab4bf"); env.ambient_light_energy=.24
	lens=Camera3D.new(); studio.add_child(lens); lens.environment=env
	lens.fov=30 if battery else 26; lens.position=Vector3(0,.13,7.52); lens.look_at(Vector3.ZERO)
	light(Vector3(-3,4,2.6),"ffdcb2",1.75)
	light(Vector3(4,3,-2),"91c5d7",1.38)
	light(Vector3(1,-1,2),"d2d9db",.27)
	resting=Vector3(.16,.38,-.04) if battery else Vector3(.152,.43,-.048)
	body.rotation=resting

func inspect(t: float,mouse: Vector2,signal_level: float):
	body.rotation=resting+Vector3(-mouse.y*.056+sin(t*.72)*.007,mouse.x*.104+.13*(1.-smoothstep(0,.52,t)),0)
	body.position.y=.015*sin(t*1.34)-.17*(1.-smoothstep(0,.44,t))
	if indicator: indicator.emission_energy_multiplier=1.6+signal_level*2.7
