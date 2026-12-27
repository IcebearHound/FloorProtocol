extends SceneTree
## Campaign platform, one real StaffAvatar at a time. No private ledger,
## reading, or pilot player is supplied to the scene. Set FLOOR_PROTOCOL_QA_DIR
## on a graphical run for front and side stills of the contact.
const Actor=preload("res://scripts/staff_avatar.gd")
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const Sleeve=preload("res://scripts/campaign/pulse_sleeve.gd")
var frame=Node3D.new()
var camera=Camera3D.new()
var pulse=Pulse.new()
var m={"stage":"docked","escort":-1}
var guest={"hold_key":"","hold_progress":0.}
var a={"id":1,"mode":"waiting"}
var s={"game":{"state":{"metro":m},"players":{1:{"hold_key":"","hold_progress":0.},3:guest}}}
var actor
var hand
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var tick=0
var sample=-1
var last={}
var worst=0.
var wrist_error=0.
var clamp_error=0.
var touch_error=0.
var touches=0
var face=1.
var height=0.
var failures=0
var checks=0

func _initialize(): run.call_deferred()

func check(ok: bool,message: String):
	checks+=1
	if ok: return
	failures+=1; printerr("FAIL ",message)

func setup():
	root.add_child(frame)
	frame.position=Pulse.station(1)
	frame.rotation.y=PI*.5
	if DisplayServer.get_name()=="headless": output=""
	if output.is_empty(): return
	DirAccess.make_dir_recursive_absolute(output)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-32.,-24.,0.)
	fill.light_energy=.39
	frame.add_child(fill)
	frame.add_child(camera)
	camera.make_current()

func snap(key: String,side=false):
	if output.is_empty(): return
	camera.position=Vector3(.64,1.5,.95) if side else Vector3(0,1.64,1.76)
	camera.fov=33. if side else 46.
	camera.look_at(frame.to_global(Vector3(0,1.316,.212) if side else Vector3(0,1.35,0)))
	await RenderingServer.frame_post_draw
	var image=root.get_texture().get_image()
	check(image.save_webp(output.path_join("pulse-sleeve-"+key+".webp"),false,.95)==OK,key)

func passenger(id: int):
	last={}
	if is_instance_valid(actor): actor.free()
	a.id=id
	actor=Actor.new(); frame.add_child(actor)
	actor.build(false,3,Pulse.NURSE)
	if DisplayServer.get_name()=="headless":
		# As in staff_avatar.install_detail with a renderer: this is
		# the fitted finger mesh, not the source FBX mittens.
		actor.model.find_children("*","MeshInstance3D",true,false)[0].mesh=load("res://assets/cast_detail/24_Female_Doctor.res")
	actor.set_process(false)
	actor.animation.process_mode=Node.PROCESS_MODE_DISABLED
	pulse.present(s,a,actor,0.)
	hand=actor.skeleton.get_node("PulseSleeve")
	hand.cache_palms()
	hand.rig.skeleton_updated.connect(observe)
	var letter=Pulse.SEATS[id]
	check(hand.sleeve.get_node("Ink"+letter).text==letter and hand.sleeve.get_node("Ink102").text=="102","wrist 102 "+letter)
	check(hand.ticket.get_node("Ink07"+letter).text=="07 "+letter,"matching stub "+letter)
	check(actor.find_children("*","CollisionObject3D",true,false).is_empty(),"no new hit shapes "+letter)
	await step()

# Captured in the original skeleton's final-pose callback; reading the
# bones after the frame would measure the restored source motion.
func observe():
	if sample==tick: return
	sample=tick
	var left=hand.chains.left
	var wrist=hand.world_pose(left.hand).origin
	var elbow=hand.world_pose(left.forearm).origin
	wrist_error=maxf(wrist_error,hand.hand_error)
	wrist_error=maxf(wrist_error,wrist.distance_to(hand.sleeve.global_position))
	wrist_error=maxf(wrist_error,(wrist-elbow).distance_to(hand.sleeve.global_basis.y*.24242))
	height=actor.to_local(wrist).y
	for arm in hand.chains.values():
		for i in [arm.arm,arm.forearm,arm.hand]:
			var q=hand.world_pose(i).basis.orthonormalized().get_rotation_quaternion()
			if last.has(i): worst=maxf(worst,rad_to_deg(q.angle_to(last[i])))
			last[i]=q
	var jaw=hand.sleeve.global_transform*Sleeve.PANEL
	if hand.lifted>.99:
		var eye=actor.to_global(Vector3(0,1.64,1.76))
		face=minf(face,jaw.basis.z.dot(jaw.origin.direction_to(eye)))
	if not hand.ticket.visible: return
	var paper=jaw.affine_inverse()*hand.ticket.global_transform
	var corner=paper*Vector3(-.0515,0,.0009)
	clamp_error=maxf(clamp_error,absf(corner.z-.0056))
	if corner.x<.028 or corner.x>.035 or absf(corner.y)>.002: clamp_error=1.
	if hand.press<.999: return
	touches+=1
	var offset=jaw.affine_inverse()*hand.world_pose(hand.chains.right.hand).origin
	var nearest=1.
	for v in hand.palm_points("right",jaw.basis):
		var point=v+offset
		var on_jaw=point.clamp(Vector3(.024,-.017,.0076),Vector3(.042,.017,.0076))
		nearest=minf(nearest,point.distance_to(on_jaw))
	touch_error=maxf(touch_error,nearest)

func step():
	tick+=1
	actor.clock=tick*.02
	actor.animation.seek(fposmod(actor.clock,actor.animation.current_animation_length),true)
	pulse.present(s,a,actor,.02)
	hand.rig.advance(.02)
	await process_frame

func run():
	setup()
	await passenger(1)
	await snap("waiting")
	guest.hold_key=Pulse.key(0)
	guest.hold_progress=.4
	await step()
	check(hand.lifted==0. and not hand.ticket.visible,"holding another target")
	guest.hold_key=Pulse.key(1)
	for i in 9: await step()
	check(hand.lifted>.2 and hand.lifted<.8,"raising, not snapping")
	guest.hold_progress=0.
	for i in 12: await step()
	check(hand.lifted==0. and height<1.18,"interrupted hold returns to rest")
	for i in 62:
		guest.hold_progress=.02*(i+1)
		await step()
		if i==34: await snap("reading")
	check(hand.lifted==1. and height>1.33 and face>.90 and not hand.ticket.visible,"guest sees a front-facing band, no auto selection")
	guest.hold_progress=0.; guest.hold_key=""
	for i in 24: await step()
	check(hand.lifted==0. and height<1.18,"finished hold returns to rest")
	m.escort=1
	for i in 64:
		await step()
		if i==24:
			await snap("clip")
			await snap("contact",true)
	check(hand.ticket.visible and hand.press==0. and touches>=7,"the chosen nurse seats the stub")
	await snap("issued")
	print("PULSE_CONTACT skin %.3f mm, wrist %.3f mm, jaw %.3f mm, face %.3f, peak %.2f deg/20ms"%[1000.*touch_error,1000.*wrist_error,1000.*clamp_error,face,worst])
	check(touch_error<.002,"real finger meets the clip")
	check(worst<18.,"no snap in either arm")
	m.escort=0; await step()
	check(not hand.ticket.visible,"reissued; previous stub is gone")
	m.escort=1
	for i in 24: await step()
	m.escort=0; await step()
	check(not hand.ticket.visible and hand.press>0. and hand.press<1.,"a reissue in mid-press releases the old arm, not a second paper")
	for i in 24: await step()
	check(hand.press==0. and worst<18.,"reissue settles without a jump")
	for i in [0,2,3]:
		await passenger(i)
		check(hand.ticket.visible==(i==0),"correct holder, including late join")
	m.escort=1; a.mode="boarding"
	await passenger(1)
	check(hand.press==0. and hand.ticket.visible,"no replay when already aboard")
	actor.animation.play("motion/walk")
	for i in 44: await step()
	await snap("walking")
	a.mode="boarded"; m.stage="departing"
	actor.play_action("offer",2.45)
	for i in 12: await step()
	check(actor.action=="offer" and hand.ticket.visible,"existing close-up action")
	m.stage="ambush"
	await step()
	check(hand.lamp.light_color==Color("fc503c"),"existing ambush light")
	check(wrist_error<.002 and clamp_error<.0005,"cuff and paper stay attached, including the walk")
	check(m=={"stage":"ambush","escort":1} and a=={"mode":"boarded","id":1},"no actor or station writes")
	if not camera.is_inside_tree(): camera.free()
	frame.free()
	print("PULSE_SLEEVE %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)
