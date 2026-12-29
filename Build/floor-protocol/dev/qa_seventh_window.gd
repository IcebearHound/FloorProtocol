extends "res://dev/qa_eye_focus.gd"
## Walk from the original 101 save. Do not move the apartment, tweak a
## detector, position a player, write a fact or force a camera FOV.
const Pane=preload("res://scripts/campaign/seventh_window.gd")
var room
var observed=false

func route():
	for pair in [
		[[],[0.]],[[0,700,830,1250,1650],[0.,.7,.83,1.25,1.65,2.30]],
		[[0,84],[0.]],[[0,560,395],[0.]],[[0,260],[0.,.26,.91]]]:
		var t=Pane.programme({"offsets":pair[0]})
		var correct=t.size()==pair[1].size()
		if correct:
			for i in t.size(): correct=correct and is_equal_approx(t[i],pair[1][i])
		check(correct,"one late reply for valid taps, no invented pattern otherwise "+str(t))
	room=c.map.get_node("Buildings/T08/flat_Lshape_vertical_stripes/SeventhWindow")
	if not check(room.age<0 and room.lamps.is_empty(),"no premature light in the bedroom"): return
	if not await phone("sms"): return
	if not await physical("parcel"): return
	if not check(observed,"first-person walk and examination complete"): return
	check(not is_instance_valid(room),"window gone after leaving the public lane")

func step(count: int=1):
	await super.step(count)
	if observed or not is_instance_valid(room) or room.age<0.: return
	if p.camera.global_position.z-room.global_position.z< -34.: return
	observed=true
	var forward=Input.is_action_pressed("forward")
	var sprint=Input.is_action_pressed("sprint")
	Input.action_release("forward"); Input.action_release("sprint")
	await study_room()
	if forward: Input.action_press("forward")
	if sprint: Input.action_press("sprint")

func study_room():
	var expected=Pane.programme(c.public.evidence.get(Pane.Trace.KEY,{}))
	check(room.taps==expected,"actual household intervals")
	var target=room.lamps[-1]
	await step(19)
	for i in 290:
		if room.age>room.taps[-1]+.6: break
		await step()
	print("AT_WINDOW ",p.position-c.ORIGIN," target ",target.global_position-c.ORIGIN," fov ",p.camera.fov)
	if not check(target.is_visible_in_tree() and room.watches(p,target.global_position,false) and room.vanished<0.,"unmarked apartment in the natural view"): return
	await capture_endpoint("daylight")
	var facts=c.public.evidence.duplicate(true)
	var done=c.public.five_day.done.duplicate(true)
	var previous=game.pointer
	game.pointer=LensPointer.new()
	game.pointer.game=game; game.pointer.focused=true
	lens_button(true,MOUSE_BUTTON_LEFT); await step(2); lens_button(false,MOUSE_BUTTON_LEFT); await step(4)
	var pose=p.camera.global_position
	await aim(target)
	await step(51)
	check(room.vanished<0.,"ordinary attention never triggers the reply")
	lens_button(true); await step(21)
	check(p.study.held and p.camera.fov<46. and p.camera.global_position.distance_to(pose)<.055,"ordinary lens, stationary feet")
	await capture_endpoint("visitor")
	await step(82)
	check(room.answered and room.vanished>0.4 and not room.lamps.slice(0,-1).any(func(l):return l.visible),"just the wet glass, the last knock behind us")
	await capture_endpoint("print")
	lens_button(false); await step(15)
	game.pointer=previous
	check(facts==c.public.evidence and done==c.public.five_day.done and is_equal_approx(p.camera.fov,game.walking_fov),"same household record and untouched errands")
	# Inspect the installed street at the player's feet, not a material preview.
	# The maintenance shaft cuts a hole in LevelPaving. During a shift
	# we walk on that cut copy instead of the hidden survey source.
	var original=c.map.get_node("Ground/GardenLandscape/LevelPaving")
	var path=original if original.is_visible_in_tree() else c.five_day.root.get_node_or_null("ServiceMaintenanceWell/LevelPaving")
	if not check(path is MeshInstance3D and path.is_visible_in_tree() and path.mesh!=null,"visible public lane with the local plaza surface"): return
	var tile=path.get_active_material(0)
	if not check(tile is ShaderMaterial and tile.shader==preload("res://shaders/courtyard_slab.gdshader"),"walkable cut retained the surveyed slab shader"): return
	check(tile.get_shader_parameter("aggregate")==preload("res://assets/forecourt/concrete.png") and tile.get_shader_parameter("windfall")==preload("res://assets/forecourt/sophora.png"),"installed paving has aggregate and leaf textures")
	var start_pitch=p.pitch
	p.apply_mouse_look(Vector2(0,(start_pitch+.72)/(game.sensitivity*p.study.scale)))
	await step(11)
	await capture_endpoint("stones")
	p.apply_mouse_look(Vector2(0,(p.pitch-start_pitch)/(game.sensitivity*p.study.scale)))
	await step(8)
	check(absf(p.pitch-start_pitch)<.005 and p.camera.global_position.distance_to(pose)<.09,"inspect paving with mouse look and keep both feet still")
