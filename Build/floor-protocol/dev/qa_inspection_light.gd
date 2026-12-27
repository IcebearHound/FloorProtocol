extends SceneTree
## Fast rendered bench for both backends: reflector from a teammate's
## viewpoint, and the working beam falling on nearly white paint.
const Lamp=preload("res://scripts/campaign/inspection_light.gd")
const Optics=preload("res://scripts/campaign/beam_optics.gd")
const Props=preload("res://scripts/held_prop_factory.gd")
var camera=Camera3D.new()
var library=preload("res://scripts/asset_library.gd").new()
var errors=0

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	if not ok:
		errors+=1
		push_error(label)

func reading(target: Vector3,offset: Vector3,half: int) -> float:
	camera.global_position=target+offset
	camera.look_at(target)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	var at=image.get_size()/2
	var total=0.
	for y in range(at.y-half,at.y+half):
		for x in range(at.x-half,at.x+half):
			total+=image.get_pixel(x,y).get_luminance()
	return total/(4.*half*half)

func run():
	if DisplayServer.get_name()=="headless":
		push_error("This bench needs a rendering window"); quit(2); return
	root.unfocusable=true; root.size=Vector2i(640,400)
	root.add_child(camera); camera.near=.008; camera.fov=32.; camera.current=true
	var room=Environment.new()
	room.background_mode=Environment.BG_COLOR; room.background_color=Color("171b22")
	room.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color=Color("aaaebe"); room.ambient_light_energy=.09
	camera.environment=room
	var key=DirectionalLight3D.new(); root.add_child(key)
	key.light_energy=.36; key.rotation_degrees=Vector3(-39,-28,0)
	var lamp=Props.create("flashlight",library); root.add_child(lamp)
	var target=Vector3(0,0,-.093)
	var face=Vector3(.015,.02,-.26)
	var side=Vector3(-.162,.10,-.104)
	var dark=await reading(target,face,34)
	var dull=await reading(target,side,34)
	Lamp.indicate(lamp,true)
	var lit=await reading(target,face,34)
	var glint=await reading(target,side,34)
	check(lit>glint and glint>dull+.055,"a working reflector is brightest on axis and visible from the side")
	print("REFLECTOR face=",dark," -> ",lit," oblique=",dull," -> ",glint)
	lamp.hide()
	var other=Props.create("flashlight",library); root.add_child(other)
	check(absf(await reading(target,face,34)-dark)<.015,"another torch sharing the mesh stays dark")
	Lamp.indicate(other,true,620.)
	var fixed=await reading(target,side,34)
	Lamp.indicate(other,false,620.)
	check(fixed>await reading(target,side,34)+.055,"switching off does not require the charge to change")
	other.free(); key.hide()
	room.ambient_light_energy=.015
	await white_wall(lamp)
	print("INSPECTION_LIGHT ",RenderingServer.get_current_rendering_method()," failures=",errors)
	quit(1 if errors else 0)

func white_wall(model: Node3D):
	var wall=StaticBody3D.new(); root.add_child(wall)
	var panel=MeshInstance3D.new(); panel.mesh=BoxMesh.new()
	panel.mesh.size=Vector3(14.,12.,.1); wall.add_child(panel)
	var paint=StandardMaterial3D.new()
	paint.albedo_color=Color("f4efe8"); paint.roughness=.78; panel.material_override=paint
	var collision=CollisionShape3D.new(); collision.shape=BoxShape3D.new()
	collision.shape.size=panel.mesh.size; wall.add_child(collision)
	var spot=SpotLight3D.new(); root.add_child(spot)
	spot.spot_range=19.; spot.spot_angle=38.; spot.shadow_enabled=true
	Lamp.focus(spot)
	var player={"held_light":model,"lamp":spot,"flashlight":true}
	var optics=Optics.new()
	for distance in [4.6,3.08,2.36,1.35,.81,.45]:
		wall.position.z=-distance-.05
		await physics_frame
		await physics_frame
		optics.follow(player,.1,false)
		var luma=await reading(Vector3(0,0,-distance),Vector3(.158,.188,.53),6)
		print("WHITE_WALL ",distance," m reach=",optics.reach," luma=",luma)
		check(absf(optics.reach-distance)<.005,"lamp measures the actual wall")
		check(luma>.5 and luma<.98,"paper stays readable at "+str(distance)+" m")
	optics.follow(player,.1,true)
	check(optics.reach==0. and spot.light_energy<.15,"a blocked lens immediately dims")
