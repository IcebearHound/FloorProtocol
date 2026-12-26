extends SceneTree
## The other home. Only the house prefab and this vignette, without anyone's
## save, chat, identity, screenshots or live camera. Run in Forward+, 960x600.
const Home=preload("res://huaiyin_v6/map/prefabs/house.tscn")
const Tenant=preload("res://scripts/campaign/listener_puppet.gd")
const Paces=preload("res://scripts/campaign/listener_footfalls.gd")
var camera=Camera3D.new()
var house: Node3D
var actor=Tenant.new()
var foot=Paces.new()
var lamp=SpotLight3D.new()
var dest=""
var status=0
func _initialize(): call_deferred("run")

func bounce(at: Vector3,color: Color,energy: float,radius: float):
	var light=OmniLight3D.new()
	house.add_child(light)
	light.position=at; light.light_color=color; light.light_energy=energy
	light.omni_range=radius; light.omni_attenuation=1.36
	light.shadow_enabled=true

func render(label: String):
	await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	if image==null or image.save_webp(dest.path_join(label+".webp"),false,.955)!=OK:
		status=1
		push_error("Cannot save "+label)
		return
	print("ATTIC still ",label," ",image.get_size())

func run():
	dest=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if dest.is_empty() or DisplayServer.get_name()=="headless": quit(1); return
	house=Home.instantiate()
	root.add_child(house)
	preload("res://scripts/campaign/residential_finish.gd").living(house,house,1)
	preload("res://scripts/campaign/drawing_room.gd").fit(house,house)
	preload("res://scripts/campaign/tea_room.gd").fit(house,house,1)
	for light in house.find_children("*","Light3D",true,false): light.hide()
	root.add_child(camera)
	camera.near=.04
	camera.far=50.
	camera.current=true
	camera.fov=61.
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("03070b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("7299ad")
	env.ambient_light_energy=.061
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.ssao_enabled=true
	env.ssao_radius=.6
	env.ssao_intensity=3.
	env.adjustment_enabled=true
	env.adjustment_saturation=.66
	env.adjustment_contrast=1.15
	root.msaa_3d=Viewport.MSAA_4X
	env.fog_enabled=true
	env.fog_light_color=Color("3b484e")
	env.fog_density=.024
	camera.environment=env
	camera.add_child(lamp)
	lamp.spot_range=7.6; lamp.spot_angle=43.
	lamp.spot_angle_attenuation=1.35
	lamp.position=Vector3(.058,.024,-.06)
	lamp.light_energy=1.72; lamp.light_color=Color("b8dcd4")
	lamp.light_cull_mask=1
	lamp.shadow_enabled=true; lamp.shadow_bias=.026
	bounce(Vector3(3.95,2.,4.62),Color("fb8857"),.72,4.4)
	bounce(Vector3(5.03,1.3,-3.83),Color("82aaaa"),1.17,4.)
	bounce(Vector3(-1.12,2.,3.93),Color("7f9497"),1.8,4.5)
	root.add_child(foot)
	foot.start(house,camera)
	for mark in foot.marks:
		mark.show()
		mark.material_override.set_shader_parameter("age",.76)
	root.add_child(actor)
	var at=Vector3(4.39,2.56,-1.94)
	var target=Vector3(2.96,3.12,1.35)
	camera.global_transform=Transform3D(Basis.looking_at(target-at,Vector3.DOWN),at)
	var place=Vector3(1.07,2.31,3.22)
	actor.hang(facing(place,at),at,2.4,.31,.24,0.,0.,0.,.58)
	actor.grasp(0,Vector3(-.183,.41,0.),.47,0.,.03)
	actor.grasp(1,Vector3(.23,.07,0.),.32,.2,.11)
	await render("upstairs_01")
	lamp.light_energy=1.31
	place=camera.to_global(Vector3(-.193,.052,-.467))
	actor.hang(facing(place,at),at,2.89,.405,.88,.28,0.,.12,.52)
	actor.grasp(0,Vector3(-.183,.46,0.),.47,0.,.03)
	actor.grasp(1,Vector3(.185,.324,.076),.25,.21,.28)
	await render("upstairs_02")
	# Tear down the meshes while the renderer is still servicing frames.
	# Don't ask the scene tree to quit inside a frame_post_draw callback.
	await process_frame
	for part in [actor,foot,house,camera]: part.queue_free()
	await process_frame
	await process_frame
	print("ATTIC photo plates complete status=",status)
	quit(status)

func facing(place: Vector3,at: Vector3) -> Transform3D:
	var normal=at-place
	normal.y=0.
	return Transform3D(Basis.looking_at(-normal),place)
