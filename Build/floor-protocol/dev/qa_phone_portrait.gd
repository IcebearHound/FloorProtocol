extends SceneTree
## The original skinned residents, portable housing and pose solver; no city.
const Sensor=preload("res://scripts/campaign/phone_camera.gd")
const Phone=preload("res://scripts/campaign/world_phone.gd")
class Resident extends CharacterBody3D:
	var avatar
	var camera: Camera3D
	var peer_id=1
	var local=true
	var game={"campaign":{"social":{"views":{}},"handbook":{"phone":{"juxin":{"world_show":false}}}}}
	var held_item={"lowered":0.}
class Housing extends Node3D:
	func front_camera_pose() -> Transform3D:
		return Transform3D(global_basis.orthonormalized()*Basis(Vector3.UP,PI),to_global(Phone.FRONT_LENS))

var checks=0
var failures=0
var shortest=INF
var worst=0.
var error=0.

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		print("FAIL ",what)
		failures+=1

func _initialize(): call_deferred("go")

func wear(p: Resident,id: String):
	var a=preload("res://scripts/staff_avatar.gd").new()
	p.add_child(a); p.avatar=a
	a.build(false,3,"cast/psx/Character_"+id)
	a.rotation.y=PI
	# The normal headless renderer skips the high-res facial fitting.
	if not is_instance_valid(a.detailed_face):
		for m in a.model.find_children("*","MeshInstance3D",true,false):
			if m.skin and m.mesh:
				m.mesh=load("res://assets/cast_detail/"+id+".res"); a.detailed_face=m; break
	var bones=a.skeleton
	var eq=preload("res://scripts/actor_equipment.gd").new()
	eq.active=false
	bones.add_child(eq); eq.build(p,bones)
	bones.skeleton_updated.disconnect(eq.capture_final_pose)
	var hand=Housing.new(); a.add_child(hand)
	eq.items["phone"]=hand; eq.current_item="phone"
	Phone.Device.build_portable(hand,"QR")
	var side=signf(a.to_local(eq.world_pose(eq.chains.right.arm).origin).x)
	var app=Sensor.new()
	var chapter=p.game.campaign
	chapter.handbook.phone.camera_app=app
	app.live=true; app.front=true
	var portrait=app.portrait
	check(eq.portrait_lens()==portrait,"local optical front lens")
	chapter.social.views[1]={"kind":"friend"}
	check(eq.portrait_lens()==null,"no turn or reach for a QR handoff")
	chapter.social.views.clear()
	p.local=false
	check(eq.portrait_lens()==null,"another resident never borrows this lens")
	p.local=true
	portrait.advance(p,.2)
	for clip in ["idle","walk","crouch_idle"]:
		a.animation.play("motion/"+clip); a.animation.seek(.27,true)
		portrait.pose(eq,Vector3(side*.23,1.08 if clip=="crouch_idle" else 1.44,.25))
		eq.sync_items(true)
		if portrait.head<0: check(false,"missing calibrated head"); break
		var lens=hand.front_camera_pose().origin
		var face=eq.world_pose(portrait.head)*a.detailed_face.mesh.get_meta("lip_socket")
		var eyes=face*portrait.EYES
		var gap=eyes.distance_to(lens)
		var off=rad_to_deg(face.basis.z.angle_to(lens-eyes))
		check(portrait.focus.distance_to(eyes)<.078 and portrait.focus.distance_to(eyes)>.02,"compose from this resident's eye line")
		check(gap>.38 and gap<.58,"arm-length portrait "+id+" "+clip+" "+str(gap))
		check(off<17.,"no stare past the glass "+id+" "+clip+" "+str(off))
		check(eq.hand_error<.003,"real wrist support "+str(eq.hand_error))
		shortest=minf(shortest,gap); worst=maxf(worst,off); error=maxf(error,eq.hand_error)
	app.front=false
	check(eq.portrait_lens()==null,"rear glass restores the reading grip")
	app.stop()
	check(portrait.head==-1 and portrait.face==null and not portrait.focus.is_finite() and portrait.reach==0.,"release all face state")
	chapter.handbook.phone.erase("camera_app")
	app.free()
	a.free()

func go():
	var p=Resident.new(); root.add_child(p); p.position=Vector3(3000,0,0)
	p.camera=Camera3D.new(); p.add_child(p.camera); p.camera.position.y=1.64
	for id in ["01","03","07","12"]: wear(p,id)
	var panel=StaticBody3D.new(); root.add_child(panel)
	var box=CollisionShape3D.new(); box.shape=BoxShape3D.new(); box.shape.size=Vector3(1,2,.04)
	panel.add_child(box); panel.position=p.position+Vector3(0,1.64,-.35)
	await physics_frame
	await physics_frame
	var portrait=preload("res://scripts/campaign/phone_portrait.gd").new()
	portrait.reach=1.; portrait.advance(p,.03)
	check(portrait.reach<.25,"a real door stops the wrist from extending beyond it")
	panel.free()
	await physics_frame
	portrait.advance(p,.02)
	check(portrait.reach>.10 and portrait.reach<.5,"ease out, never jump out")
	p.free()
	print("PORTRAIT checks=",checks," failures=",failures," eye_to_lens_min_mm=",shortest*1000.," max_off_axis_deg=",worst," wrist_mm=",error*1000.)
	quit(1 if failures else 0)
