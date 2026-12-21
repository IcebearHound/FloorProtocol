extends "res://dev/qa_five_day_continuous.gd"
## A real D4-02 save after the supply drop, before the first deployment.
## No warps, owned flags, jumps in the clock or manufactured cargo.
var peak=0.
var low=0.
var sample_count=0
var first_yaw=0.
var bend=0.
var drift=0.
var edge=0.
var hold=false
var trace=false
var pulsing=0
var faded=false

func listen():
	var bot=c.spiderbot.actor
	if not is_instance_valid(bot): return
	var drive=bot.gait
	var sound=c.public.five_day.world.preparation.get("bot_alarm",false)
	var glass=drive.lenses.get_surface_override_material(drive.tail)
	if sound and glass==drive.call and glass.emission_energy_multiplier>.7: pulsing+=1
	if not sound and pulsing>0 and glass==null: faded=true

func route():
	var f=c.public.five_day
	if not check(f.event=="D4-02" and f.world.preparation.stock_received and f.done.has("power") and c.public.spiderbot.packed,"unpaired machine, delivered kit and backup power online"): return
	process_frame.connect(listen)
	var ok=await preparation_robot_route()
	process_frame.disconnect(listen)
	if not ok: return
	if not check(pulsing>6 and faded,"the rear repeater pulses with the real siren and dies on release"): return
	if not check(hold and trace,"first person, four feet and loaded cornering observed"): return
	await portrait("home-again",Vector3(-.583,.6,.542))

func capture_endpoint(tag: String="endpoint"):
	if tag=="folded-walker":
		var arms=p.arm_motion
		var held=arms.item_models.get("spiderbot")
		var carried=held.find_children("ServiceShell","MeshInstance3D",true,false) if held else []
		hold=check(carried.size()==1 and carried[0].is_visible_in_tree() and carried[0].mesh==c.spiderbot.actor.Walker.hull and arms.hand.visible() and arms.grip_error<.003,"folded body and real palm before E deployment")
	await super.capture_endpoint(tag)

func portrait(tag: String,where: Vector3):
	if DisplayServer.get_name()=="headless": return
	var bot=c.spiderbot.actor
	var eye=Camera3D.new()
	p.camera.get_parent().add_child(eye)
	eye.environment=p.camera.environment; eye.cull_mask=p.camera.cull_mask
	eye.near=.013; eye.far=p.camera.far; eye.fov=43.; eye.current=true
	c.ui.hide(); p.arm_motion.overlay.hide()
	eye.global_position=bot.to_global(where)
	eye.look_at(bot.to_global(Vector3(0,.211 if tag=="loaded" else .184,0)))
	await step(6)
	await capture_endpoint(tag)
	p.camera.current=true; eye.queue_free(); c.ui.show(); p.arm_motion.overlay.show()
	await step(3)

func open_actual_practice_robot() -> bool:
	var bot=c.spiderbot.actor
	var rig=bot.skeleton
	var hull=rig.get_node("ServiceShell")
	var deck=c.map.get_node("Buildings/HouseA/Gameplay/Dock")
	var envelope=preload("res://scripts/asset_library.gd").new().bounds(bot.visual)
	if not check(envelope.size.x<.45 and envelope.size.x>.37 and envelope.size.z<.46 and absf(envelope.position.z+.236)<.001,"fitted leg span and 9 mm camera clearance match the driving body"): return false
	var baseline=deck.global_position.y+deck.get_node("Base").position.y+.025
	var deviation=0.
	for leg in bot.gait.knees:
		var at=rig.global_transform*rig.get_bone_global_pose(leg.first+2)
		deviation=maxf(deviation,absf(at.origin.y-leg.r.y-baseline))
	print("WALKER rest_mm=",deviation*1000.," offset=",deck.to_local(bot.global_position)," surfaces=",hull.mesh.get_surface_count())
	if not check(bot.grounded() and deviation<.003 and bot.gait.knees.size()==4,"each sole settles at the real collision top above the paving"): return false
	if not check(hull.skin.get_bind_count()==rig.get_bone_count() and rig.get_bone_count()==19 and hull.mesh.get_surface_count()<=12,"all four chains on one indexed skin"): return false
	if not check(deck.get_node("EdgeLights").material_override==deck.get_node("StatusLamp").material_override,"guides follow the live charger"): return false
	await portrait("deployed",Vector3(.424,.454,-.683))
	return await super.open_actual_practice_robot()

func motion():
	var bot=c.spiderbot.actor
	if not c.public.five_day.world.preparation.get("cargo",false): return
	var pack=c.five_day.preparation.robot.item
	if pack.get_parent()!=bot: edge=INF
	var transform=bot.global_transform.affine_inverse()*pack.global_transform
	bend=maxf(bend,absf(angle_difference(first_yaw,bot.rotation.y)))
	drift=maxf(drift,transform.origin.distance_to(bot.Walker.CELL_SEAT))
	edge=maxf(edge,transform.basis.x.distance_to(Vector3.RIGHT))
	if not bot.grounded() or c.public.spiderbot.speed<.4: return
	sample_count+=1
	for leg in bot.gait.knees:
		var foot=bot.skeleton.transform*bot.skeleton.get_bone_global_pose(leg.first+2)
		var lift=foot.origin.y-leg.r.y-.01
		low=minf(lift,low); peak=maxf(peak,lift)

func robot_home(cargo: bool) -> bool:
	if not cargo: return await super.robot_home(false)
	await portrait("loaded",Vector3(.718,.569,-.538))
	first_yaw=c.spiderbot.actor.rotation.y
	physics_frame.connect(motion)
	var passed=await super.robot_home(true)
	physics_frame.disconnect(motion)
	print("WALKER travel=",sample_count," lift=",low,"/",peak," yaw=",bend," seat_mm=",drift*1000.," axis=",edge)
	if not passed: return false
	var practice=c.five_day.preparation.robot
	if not check(c.spiderbot.actor.position.distance_to(practice.DOCK)<.06,"automatic unloading stops on the induction bed, not at the manual reach limit"): return false
	if not check(sample_count>25 and peak>.023 and low>-.002,"trot clears the floor, loaded tread does not sink below the chassis base"): return false
	trace=check(bend>1. and drift<.001 and edge<.001,"loaded cell follows the deck through the turn back into the charger")
	return trace
