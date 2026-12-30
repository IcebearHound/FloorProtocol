extends SceneTree
## Production animation and the same receiver as the street, without sunlight
## or contact AO from the renderer. Both renderers should ground a shoe.
const A=preload("res://scripts/staff_avatar.gd")
const D=preload("res://scripts/campaign/second_stride.gd")
const M=preload("res://scripts/campaign/moving_receivers.gd")
var path=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failures=0
var cam=Camera3D.new()
var map=Node3D.new()
var receiver=M.new()
var game={"players":{},"local_player":null}

func _initialize(): run.call_deferred()

func check(ok: bool,what: String):
	if not ok:
		failures+=1
		push_error("FAIL "+what)
	else: print("PASS ",what)

func capture(tag: String) -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var data=root.get_texture().get_image()
	data.save_webp(path.path_join(tag+".webp"),false,.96)
	print("CAPTURE ",tag," ",receiver.used)
	return data

func darkened(before: Image,after: Image,from_y:=.38):
	var pixels=0
	var w=before.get_width(); var h=before.get_height()
	for y in range(roundi(h*from_y),roundi(.81*h),2):
		for x in range(roundi(w*.22),roundi(w*.78),2):
			if before.get_pixel(x,y).g-after.get_pixel(x,y).g>.05: pixels+=1
	return pixels
# Mimic a mechanic stepping into an Ik pose without changing the
# navigation root. The unmodified idle clip must not leave a second pair.
class StepAside extends SkeletonModifier3D:
	var offset=Vector3.ZERO
	func _process_modification_with_delta(_delta: float):
		var skin=get_skeleton()
		var pose=skin.get_bone_global_pose(0)
		pose.origin+=offset
		skin.set_bone_global_pose(0,pose)

func play(who,key: String,t: float):
	who.animation.play("motion/"+key,0.)
	who.animation.seek(t,true)
	who.animation.pause()
	var s=who.skeleton
	var positions=[]
	for j in s.get_bone_count():
		if A.Motion.tag(s.get_bone_name(j)).ends_with("_foot"):
			positions.append(who.to_local(s.global_transform*s.get_bone_global_pose(j).origin))
	print("SOLES ",who.appearance," ",key," ",positions)
	return positions

# Keep the two classes of runner on the same receiver: a resident who
# continues towards the gate, and a single-take extra who leaves on the cut.
func runners():
	var crowd=load("res://scripts/campaign/east_arrivals.gd")
	var extra=load(crowd.costume("31")).instantiate()
	map.add_child(extra)
	extra.animation.play("motion/run")
	var period=extra.animation.current_animation_length
	extra.animation.seek(period*.30,true)
	extra.rotation.y+=1.03
	var resident=load("res://scripts/campaign/five_day_actor.gd").new()
	map.add_child(resident)
	var role=crowd.Street.STREET[0]
	resident.build_resident(crowd.Street.CAST+role.skin,role)
	resident.avatar.set_process(false)
	resident.avatar.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	resident.avatar.animation.play("motion/run")
	resident.avatar.animation.seek(role.take.period*.32,true)
	resident.position=Vector3(-.43,0,-.53)
	resident.rotation.y=1.03
	cam.position=Vector3(.35,.68,2.26)
	cam.look_at(map.global_position+Vector3.UP*.31)
	receiver.hide()
	var clear=await capture("runners-plain")
	receiver.show()
	var marked=await capture("runners")
	check(receiver.used==6 and receiver.shapes.slice(0,6)==[M.BODY,M.SOLE,M.SOLE,M.BODY,M.SOLE,M.SOLE],"one shared contact batch for both running rigs")
	check(darkened(clear,marked)>400,"visible steps in the street shot without light shadows")
	resident.hide()
	extra.animation.seek(period*.5,true)
	await capture("push-off")
	var first=receiver.marks[1].origin
	var other=receiver.marks[2].origin
	var rig: Skeleton3D=extra.skeleton
	var joint=M.pair(rig).x
	var ankle=map.to_local(rig.global_transform*rig.get_bone_global_pose(joint).origin)
	var toe=map.to_local(rig.global_transform*rig.get_bone_global_pose(rig.get_bone_children(joint)[0]).origin)
	check(ankle.y>.12 and first.distance_to(toe)<.06 and first.distance_to(ankle)>.12,"patch leaves the heel as it rises")
	check(receiver.used==3 and first.y<.035 and other.y>.10,"push-off rests on the toe while the opposite shoe lifts clear")
	extra.animation.seek(0.,true)
	await capture("opposite")
	check(receiver.marks[2].origin.y<.035 and receiver.marks[1].origin.y>.10,"opposite sole follows the next half-cycle")
	extra.free()
	resident.free()
	await capture("cut")
	check(receiver.used==0 and not has_group(M.RUNNERS),"cut and departure clear the entire batch")

func run():
	if path.is_empty(): quit(2); return
	DirAccess.make_dir_recursive_absolute(path)
	root.unfocusable=true
	map.position=Vector3(853.,-12.75,-423.)
	root.add_child(map)
	var sun=DirectionalLight3D.new(); sun.name="Sun"; sun.rotation_degrees=Vector3(-61,-18,0)
	sun.shadow_enabled=false; sun.light_energy=.75; map.add_child(sun)
	var home=Node3D.new(); home.position=Vector3(20.,0.,0.)
	home.set_meta("home_bounds",AABB(Vector3(-3,-2,-3),Vector3(6,6,6)))
	map.add_child(home)
	cam.fov=48.; cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_energy=.53
	cam.environment.ambient_light_color=Color("acc1d3")
	map.add_child(cam); cam.current=true
	cam.position=Vector3(1.1,.71,1.4); cam.look_at(map.global_position+Vector3.UP*.32)
	var floor_mesh=MeshInstance3D.new(); floor_mesh.mesh=BoxMesh.new()
	floor_mesh.mesh.size=Vector3(12,.06,12)
	var surface=StandardMaterial3D.new(); surface.albedo_color=Color("aeaaa2")
	floor_mesh.material_override=surface
	map.add_child(floor_mesh); floor_mesh.position.y=-.03
	receiver.install({"game":game,"map":map},home,2,AABB())
	var guest=A.new(); map.add_child(guest)
	guest.build(false,3,D.COAT); guest.set_process(false)
	guest.remove_from_group("dialogue_actors")
	guest.scale=Vector3(.99,1.095,.99)
	play(guest,"idle",0.)
	var clear=await capture("blank")
	check(receiver.used==0,"untracked figure has no projection")
	guest.add_to_group(M.GHOST)
	var shade=await capture("idle")
	check(receiver.used==3 and receiver.shapes[0]==M.BODY and receiver.shapes[2]==M.SOLE,"silent visitor uses the shared batch but not the dialogue group")
	check(darkened(clear,shade)>400,"shoes visibly darken their support with every light shadow disabled")
	var stance=receiver.marks[1].origin
	var waist=receiver.marks[0].origin
	var lean=StepAside.new()
	var shift=Vector3(-.47,0,.13)
	lean.offset=guest.skeleton.global_basis.inverse()*shift
	guest.skeleton.add_child(lean)
	await capture("lean")
	check((receiver.marks[1].origin-stance).distance_to(shift)<.003 and (receiver.marks[0].origin-waist).distance_to(shift)<.003,"contact follows the submitted pose, not the navigation root or restored clip")
	lean.active=false
	await capture("release")
	check(receiver.marks[1].origin.distance_to(stance)<.003,"leaving the modified pose returns to the same shoe print")
	lean.queue_free()
	var prior=receiver.marks[2]
	guest.remove_from_group(M.GHOST); guest.add_to_group("dialogue_actors")
	play(guest,"walk",.17)
	await capture("stride")
	check(receiver.used==3 and receiver.marks[2].origin.distance_to(prior.origin)>.19,"moving shoe follows the ankle, not the original planted footprint")
	cam.position=Vector3(2.7,1.1,.54)
	cam.look_at(map.global_position+Vector3.UP*.92)
	for clip in ["crouch","crouch_idle","run","carry","carry_idle","walk"]:
		play(guest,clip,guest.Motion.DURATIONS[clip]*.207)
		await capture(clip)
	cam.position=Vector3(1.1,.71,1.4)
	cam.look_at(map.global_position+Vector3.UP*.32)
	guest.position.y=1.
	var lifted=await capture("lifted")
	guest.hide()
	var clear_floor=await capture("empty")
	check(receiver.used==0 and darkened(clear_floor,lifted,2./3.)==0,"no ghost on the pavement after lifting the actor")
	var parcel=Node3D.new(); map.add_child(parcel); parcel.add_to_group(M.PROP)
	parcel.set_meta("contact_size",Vector3(.62,.28,.48))
	parcel.position=Vector3.UP*.28
	var square=await capture("carton")
	check(receiver.used==1 and receiver.shapes[0]==M.PARCEL and darkened(clear_floor,square)>250,"carton still uses a square patch")
	parcel.position.y+=.56
	var up=await capture("carried")
	check(darkened(clear_floor,up)==0,"carried carton casts no floating square")
	parcel.free()
	guest.queue_free()
	for look in ["cast/psx/Character_30","cast/psx/Character_24_Female_Doctor","cast/psx/Character_03","characters/security"]:
		var actor=A.new(); map.add_child(actor)
		actor.build(false,3,look); actor.set_process(false)
		play(actor,"idle",0.)
		for i in 3: await process_frame
		check(receiver.used==3 and receiver.shapes[1]==M.SOLE and M.pair(actor.skeleton).x>=0,look+" uses anatomical contacts")
		actor.queue_free(); await process_frame
	await process_frame
	await runners()
	print("FOOTING_QA failures=",failures)
	quit(0 if failures==0 else 1)
