extends SceneTree
## Look at both sides of the production packed mesh. The clock and battery
## are supplied by a small fixture; scan bounds and surfaces are the real ones.
const Phone=preload("res://scripts/campaign/phone_device.gd")
const QR=preload("res://scripts/campaign/phone_qr.gd")
var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=[]
var count=0
var power=64.
var clock="08:04"
func level_for(_id): return power
func time_text(): return clock
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	count+=1
	if not ok: failures.append(label); push_error(label)
func snap(key: String):
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(key+".png"))

func run():
	if dir.is_empty(): quit(2); return
	root.unfocusable=true
	root.msaa_3d=Viewport.MSAA_4X
	var cam=Camera3D.new(); root.add_child(cam)
	cam.fov=23.; cam.position=Vector3(0,0,25); cam.current=true
	var env=Environment.new(); cam.environment=env
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("181c24")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_energy=.57; env.ambient_light_color=Color("cad5ef")
	for side in [-1,1]:
		var light=DirectionalLight3D.new(); root.add_child(light)
		light.rotation_degrees=Vector3(-34,side*39.,0.)
		light.light_energy=.87; light.light_color=Color("ffe0cc") if side==1 else Color("d8ecff")
	var sample=Node3D.new(); root.add_child(sample)
	var qr=Phone.build_portable(sample,"PhoneItemScreen")
	sample.scale=Vector3.ONE/Phone.BODY_SCALE
	sample.position=Vector3(-3.22,.0,0); sample.rotation=Vector3(-.07,-.27,-.08)
	var other=Node3D.new(); root.add_child(other)
	other.rotation=Vector3(.05,PI+.31,.13); other.position=Vector3(3.22,0,0)
	Phone.build_handset(other)
	var fresh=Node3D.new(); Phone.generate_handset(fresh)
	for part in fresh.get_children():
		var cached=other.get_node_or_null(NodePath(part.name))
		check(is_instance_valid(cached) and cached.mesh.get_faces()==part.mesh.get_faces() and cached.transform==part.transform,"packed "+str(part.name)+" matches source")
	fresh.free()
	var c={"phone_power":self,"handbook":{"phone":self},"social":self}
	var oled=sample.get_node("PhoneShell/HandsetOLED").material_override
	var label=sample.get_node("PhoneShell/StandbyClock")
	check(oled!=other.get_node("HandsetOLED").material_override,"power state is local to each screen")
	Phone.sync_portable(qr,c,1,"")
	check(not qr.visible and label.visible and label.text==clock,"standby without a QR square")
	await snap("handset")
	clock="23:07"; power=13.
	Phone.sync_portable(qr,c,1,"")
	check(label.text==clock and is_equal_approx(oled.get_shader_parameter("charge"),.13),"clock and battery follow state")
	other.rotation=Vector3(0,.17,.05)
	Phone.set_display(other,Phone.Display.CHARGE,.78*100)
	Phone.sync_portable(qr,c,1,"07:431627")
	check(qr.visible and qr.material_override.albedo_texture!=null and not label.visible,"actual QR replaces standby")
	await snap("sharing")
	power=0.; Phone.sync_portable(qr,c,1,"")
	check(not qr.visible and not label.visible and oled.get_shader_parameter("mode")==Phone.Display.SLEEP,"unpowered display really sleeps")
	other.rotation=Vector3(-.84,.3,-.07)
	await snap("power")
	print("HANDSET ",count," checks, failures ",failures)
	sample.queue_free(); other.queue_free()
	await process_frame; await process_frame
	quit(0 if failures.is_empty() else 1)
