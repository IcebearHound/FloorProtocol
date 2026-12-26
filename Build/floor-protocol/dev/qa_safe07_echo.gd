extends SceneTree
## Expose both versions of the local record in an empty space. The normal
## morning-to-facility route exercises the glass, report and saved choice.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Fittings=preload("res://scripts/campaign/safe07_fittings.gd")
const Intake=preload("res://scripts/campaign/safe07_intake.gd")
const PRINT=Rect2(.193*720,.108*432,.61*720,.74*432)
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var failed=0
var gap={}
var samples=0

# An exact wrist solve can still produce a floating bowl. Sample the same
# deformed hand skin as the first-person grip test, in the moving prop frame.
func contact(tape,probe):
	for side in probe.chains:
		var base=tape.item.to_local(probe.world_pose(probe.chains[side].hand).origin)
		var nearest=INF
		for point in probe.palm_points(side,tape.item.global_basis):
			var v=base+point
			if tape.left:
				var r=Vector2(v.x,v.z).length()
				var edge=maxf(absf(v.y)-.036,r-.135)
				edge=maxf(edge,.925*(r-.121)-.379*(v.y-.004))
				edge=maxf(edge,.685*(r-.102)-.729*(v.y+.014))
				edge=maxf(edge,.447*(r-.074)-.894*(v.y+.028))
				nearest=minf(nearest,edge)
			else:
				var offset=v.abs()-Vector3(.1665,.076,.0025)
				nearest=minf(nearest,offset.max(Vector3.ZERO).length())
		gap[side]=nearest
	samples+=1

func _initialize(): call_deferred("run")

func check(ok: bool,reason: String):
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",reason)

func snapshot(view,key: String) -> Image:
	var image=view.get_texture().get_image()
	if not folder.is_empty(): image.save_webp(folder.path_join(key+".webp"),true,.93)
	return image

func difference(a: Image,b: Image) -> float:
	var diff=0.
	var samples=0
	# Just the exposed area, without rolling/still overlays.
	for y in range(50,363,3):
		for x in range(140,577,3):
			diff+=absf(a.get_pixel(x,y).get_luminance()-b.get_pixel(x,y).get_luminance())
			samples+=1
	return diff/samples

func print_fits(tape) -> bool:
	var lens=tape.get_camera_3d()
	for x in [-1.,1.]:
		for y in [-1.,1.]:
			var face=tape.double.to_global(Vector3(.097*x,1.697+.137*y,.04))
			var edge=Vector3(.109*x,.021,.109*y) if tape.left else Vector3(.167*x,.077*y,0.)
			if not PRINT.has_point(lens.unproject_position(face)): return false
			if not PRINT.has_point(lens.unproject_position(tape.item.to_global(edge))): return false
	return true

func expose(c) -> SubViewport:
	var tape=Tape.new()
	root.add_child(tape)
	var fittings=Fittings.new()
	tape.prepare(c,fittings)
	fittings.free()
	return tape

func play(bowl: bool,skin: String):
	var tag="bowl" if bowl else "stub"
	var facts={"morning_list":true,"morning_log":true}
	facts["morning_bowl" if bowl else "morning_stub"]=true
	var c={"game":{"local_player":{"avatar":{"appearance":skin}}},"public":{"evidence":facts,"code":"628"},"safe07":Intake.new()}
	var groups=get_nodes_in_group("dialogue_actors").size()
	var tape=expose(c)
	var chef=tape.kitchen.server
	check(tape.own_world_3d and tape.get_world_3d()!=root.get_world_3d() and tape.find_children("*","CollisionObject3D",true,false).is_empty() and groups==get_nodes_in_group("dialogue_actors").size(),tag+" isolates both actors, geometry and dialogue")
	check(tape.double.appearance==skin and not tape.double.is_processing() and not chef.is_processing() and is_instance_valid(tape.kitchen.linen.linen) and chef.appearance==tape.kitchen.SERVER,tag+" exact local face, apron and cap")
	check(tape.left==bowl and tape.item.has_node("RiceAndStew")==bowl and is_instance_valid(tape.kitchen.steam)==bowl,tag+" only committed item; cold pan when withdrawn")
	var probe=preload("res://scripts/actor_equipment.gd").new()
	probe.actor=tape.double
	probe.rig=tape.double.skeleton
	probe.chains={"right":{"hand":tape.hands.joints.right_hand},"left":{"hand":tape.hands.joints.left_hand}}
	probe.cache_palms()
	samples=0
	gap.clear()
	var measure=contact.bind(tape,probe)
	probe.rig.skeleton_updated.connect(measure)
	var distance=0.
	var pulled={}
	var worst=0.
	var clerk=0.
	var stamps=true
	var grip=true
	for n in range(Tape.LAST+1):
		tape.rolling=false
		tape.seek(n)
		await RenderingServer.frame_post_draw
		for side in gap: distance=maxf(distance,gap[side])
		stamps=stamps and tape.frame==n and tape.code.text=="08:20:%02d  /  %02d"%[n/8,n%8]
		if tape.hands.assigned.size()!=2 or tape.hands.targets.left.x<tape.hands.targets.right.x: grip=false
		for hand in tape.kitchen.pose_driver.assigned:
			clerk=maxf(clerk,tape.kitchen.pose_driver.assigned[hand])
		for hand in tape.hands.assigned:
			worst=maxf(worst,tape.hands.assigned[hand])
		if n in [0,8,16,23,30,Tape.REVEAL,39,47]:
			var image=snapshot(tape,"%s%02d"%[tag,n])
			pulled[n]=image
			print(tag,n," nearest to prop (m) ",gap)
		if n==16: check(tape.kitchen.pose_driver.head_pitch<0 and tape.hands.head_pitch>0,tag+" server sees the lens before the double")
		if n in [Tape.REVEAL,Tape.LAST]: check(print_fits(tape),tag+" whole evidence and face at "+str(n))
	probe.rig.skeleton_updated.disconnect(measure)
	probe.free()
	check(samples>=48 and distance<.013,tag+" nearest hand skin to prop, max separation (m) "+str(distance))
	check(stamps and Tape.REVEAL==35 and not tape.rolling and tape.frame==47,tag+" clock to 08:20:05 / 07")
	check(tape.kitchen.pose_driver.assigned.size()==2 and clerk<.015,tag+" passing server wrist error (m) "+str(clerk))
	check(grip and worst<.015,tag+" both wrists on the correct side; worst IK error (m) "+str(worst))
	tape.seek(16)
	await RenderingServer.frame_post_draw
	var delta=difference(pulled[16],tape.get_texture().get_image())
	check(delta<.002,tag+" reverse to 16, mean luminance delta "+str(delta))
	tape.free()
	var fresh=expose(c)
	fresh.seek(Tape.LAST)
	for i in 3: await RenderingServer.frame_post_draw
	delta=difference(pulled[47],snapshot(fresh,tag+"-print"))
	check(delta<.002,tag+" immediate transfer print matches freeze, mean luminance delta "+str(delta))
	fresh.free()
	check(not is_instance_valid(chef) and not facts.has("morning_return"),tag+" no live server or report after playback")

func run():
	root.unfocusable=true
	root.position=Vector2i(-32000,-32000)
	await play(true,"cast/psx/Character_08")
	await play(false,"cast/psx/Character_30_Female")
	print("SAFE07_ECHO frames=96 failures=",failed)
	quit(1 if failed else 0)
