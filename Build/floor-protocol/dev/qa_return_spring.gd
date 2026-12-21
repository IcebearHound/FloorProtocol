extends "res://dev/qa_five_day_continuous.gd"
## Nine measured leaves, ordinary E on the west bedroom, and the real
## door-camera incident. No setting door flags, motion or time in the probe.
const Joinery=preload("res://scripts/campaign/indoor_leaf.gd")
var turn=0.
var pressure=0.
var shove=0.
var sampled=false

func record():
	if not is_instance_valid(c) or not c.active: return
	var intrusion=c.five_day.intrusion
	var leaf=c.door_pivot(intrusion.DOORS[0])
	var handle=leaf.get_node_or_null("ReturnSpring")
	if not handle: return
	var face=leaf.get_node("Muntins")
	var relative=face.to_local(handle.global_position)
	var gap=relative.distance_to(Joinery.SPINDLE)
	if gap>.0007: check(false,"handle never separates from the mortise")
	turn=maxf(turn,handle.down)
	var actor=c.public.five_day.world.actors.get("intruder_0",{})
	if actor.get("phase","")=="looking":
		pressure=maxf(pressure,handle.level)
		if not sampled and pressure>.24 and c.channel=="room0":
			sampled=true
			await capture_endpoint("spindle-camera")
	elif actor.get("phase","")=="pounding":
		shove=maxf(shove,handle.held)

func route():
	var die
	for k in Joinery.SERIES:
		var leaf=c.door_pivot(k)
		if not check(is_instance_valid(leaf) and leaf.has_node("ReturnSpring") and leaf.has_node("Cloisonne"),"true twin roses on "+k): return
		var spindle=leaf.get_node("ReturnSpring")
		if die==null: die=spindle.mesh
		check(spindle.mesh==die and spindle.layers==c.home_lighting.LAYER and absf(spindle.position.y-1.026)<.002 and leaf.get_node("Muntins").mesh.get_aabb().size.z>.08,"shared spindle on the indoor light receiver "+k)
	for i in 3:
		var intruder=c.five_day.intrusion
		var spindle=c.door_pivot(intruder.DOORS[i]).get_node("ReturnSpring")
		if not check(intruder.spindles.get(i)==spindle and intruder.door_meshes[i].any(func(item):return item.node==spindle),"door and grip bound before the first live frame of "+intruder.DOORS[i]): return
	process_frame.connect(record)
	if current_endpoint()=="D4-02":
		await fourth_day_storage_and_sleep()
		check(sampled and pressure>.326 and shove>.026,"first-person live feed sees the handle turn before the real impact")
	elif current_endpoint()=="D4-03":
		await fourth_day_intrusion_route()
		check(sampled and pressure>.326 and shove>.026,"camera tap creates a slow press and then a rebound")
	else:
		await inside()
	process_frame.disconnect(record)
	if sampled:
		check(c.five_day.intrusion.sound_marks.get("latch0")==2 and c.game.sound.samples.has("spindle_stop") and c.game.sound.samples.has("spindle_return"),"two directional clicks before the first impact")
		if OS.get_environment("FLOOR_PROTOCOL_LISTEN")=="1":
			for key_name in ["spindle_stop","spindle_return"]:
				c.game.sound.samples[key_name].save_to_wav(OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(key_name+".wav"))
	print("SPRING swing=",turn," pressure=",pressure," shake=",shove)

func fourth_day_intrusion_route():
	if not await boundary_checkpoint("D4-03"): return
	await super.fourth_day_intrusion_route()

func breakfast():
	await step(8)
	var home=c.map.get_node("Buildings/HouseA")
	var old=c.map.get_node("Buildings/A02")
	var meter=c.home_lighting.memory.kitchen
	check(home.get_node("Breakfast").is_visible_in_tree() and not old.get_node("Microwave_02").visible and not old.get_node("Stove").visible,"breakfast set stands in the existing stove notch")
	check(meter.text==preload("res://scripts/campaign/phone_clock.gd").text(c.public) and meter.is_visible_in_tree()==c.home_lighting.powered(c.public),"clock on the countertop follows the minute and the household circuit")
	var lens=p.camera
	var saved=lens.global_transform
	var mode=game.process_mode
	game.process_mode=Node.PROCESS_MODE_DISABLED
	var shell=home.get_node("HomeLighting/Lantern_Focus_02_003")
	var sibling=home.get_node("HomeLighting/Lantern_Focus_02")
	var kitchen=c.home_lighting.fixtures.home_light_kitchen
	check(shell.mesh==sibling.mesh and shell.get_surface_override_material(1)==kitchen.diffuser and shell.get_surface_override_material(1)!=sibling.get_surface_override_material(1),"fluted glass follows the right light switch without replicating the housing")
	for frame in [["opal",Vector3(3.351,2.452,-3.02),Vector3(3.445,3.421,-3.58)],
		["range",Vector3(4.122,1.742,-4.337),Vector3(5.38,1.343,-4.525)],
		["coffee",Vector3(4.858,1.977,-5.355),Vector3(5.595,1.641,-5.586)],
		["counter",Vector3(4.599,1.777,-3.751),Vector3(5.319,1.684,-3.47)],
		["clasp",Vector3(4.732,1.896,-4.877),Vector3(5.423,1.57,-4.802)],
		["timer",Vector3(3.127,1.936,-2.682),Vector3(3.506,1.559,-3.131)],
		["counter-wide",Vector3(1.47,1.839,-2.902),Vector3(4.874,1.626,-4.528)]]:
		lens.global_position=home.to_global(frame[1]); lens.look_at(home.to_global(frame[2]))
		for i in 5: await process_frame
		await capture_endpoint(frame[0])
	lens.global_transform=saved
	game.process_mode=mode

func inside():
	await breakfast()
	var bed=point("bed")
	if not await walk("west bedside",bed): return
	var name_key=c.five_day.intrusion.DOORS[0]
	var pivot=c.door_pivot(name_key)
	var target=c.targets[name_key]
	var toward=bed-target.global_position; toward.y=0.
	var at=target.global_position+toward.normalized()*.85; at.y=bed.y
	if not await walk("inside the west bedroom",at): return
	if c.model.flag(name_key+"_open"):
		await aim(target)
		key(KEY_E); key(KEY_E,false); await step(94)
	if not check(not c.model.flag(name_key+"_open") and absf(pivot.rotation.y)<.01,"shut the west room from inside"): return
	await aim(target)
	await capture_endpoint("west")
	var handle=pivot.get_node("ReturnSpring")
	await aim(handle)
	await capture_endpoint("catch")
	if not check(c.aim()==name_key,"same actionable door when aiming at the handle"): return
	turn=0.
	key(KEY_E); key(KEY_E,false)
	for i in 54:
		await step()
		if turn>.26: break
	await capture_endpoint("pressed")
	await step(94)
	check(turn>.26 and absf(pivot.rotation.y)>1.45 and handle.level<.004,"lever catches, then returns as the original door opens fully")
