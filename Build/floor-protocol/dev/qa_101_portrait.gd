extends SceneTree
## Use the campaign's real model, bones, hand modifier and skin. Compare the
## same action at the distance of the handoff and at eyelid resolution.
const Staff=preload("res://scripts/staff_avatar.gd")
const Welcome=preload("res://scripts/campaign/welcome_at_101.gd")
const Residents=preload("res://scripts/campaign/residential_cast.gd")
const Speech=preload("res://scripts/campaign/dialogue_audio.gd")
const Lines=preload("res://scripts/campaign/five_day_story_feedback.gd")
class Actions extends RefCounted:
	var textbox
	var transcript_until=0
	var talking=""
	func transcript(_entry): pass

class Context extends Node:
	const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	var map
	var map_kind="intake"
	var actions=Actions.new()
	var game={}
	var five_day={"actors":{}}

var failures=[]
var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
var camera: Camera3D
var view: SubViewport
var actor
var hand
var pose={}
var head=-1

func _initialize():
	call_deferred("run")

func photo(label: String):
	for i in 4: await RenderingServer.frame_post_draw
	if folder!="":
		var frame=view.get_texture().get_image()
		if frame.save_webp(folder.path_join(label+".webp"),true,.97)!=OK: push_error("capture "+label)

func observe():
	pose.head=hand.world_pose(head)*actor.detailed_face.mesh.get_meta("lip_socket")
	for side in hand.chains:
		var chain=hand.chains[side]
		pose[side]=hand.world_pose(chain.hand)

func check(ok: bool, title: String):
	print("PASS " if ok else "FAIL ",title)
	if not ok: failures.append(title)

func dialogue():
	var c=Context.new()
	view.add_child(c)
	var peer=root.multiplayer.get_unique_id()
	c.game={"multiplayer":root.multiplayer,"players":{peer:camera}}
	c.five_day.actors.aunt=actor
	var audio=Speech.new(); audio.c=c
	var line=Lines.SPOKEN["D1-02/question"][0]
	var zhou=Lines.SPOKEN["D1-01/ask"][0]
	for row in [line,zhou,Lines.SPOKEN["D1-02/parcel"][0],Lines.SPOKEN["D1-05/flashlight"][0]]:
		var clip=Speech.Voice.lookup(row[0],row[1])
		var curves=audio.articulation.Curves
		var encoded=curves.CLIPS.get(clip.get("file",""),"")
		var length=Marshalls.base64_to_raw(encoded).size()/float(curves.HZ)
		check(length>0. and absf(length-float(clip.get("seconds",0)))<.09,"clock coverage for "+row[0])
	var entry={"id":31,"speaker":line[0],"text":line[1],"actor":peer,"voice_source":"actor","source_key":"aunt","station":"five_aunt","kind":"dialogue"}
	audio.play(entry)
	for i in 180:
		await process_frame
		if is_instance_valid(audio.current_voice) and audio.current_voice.player.playing: break
	if is_instance_valid(audio.current_voice) and audio.current_voice.player.playing:
		var player=audio.current_voice.player
		var count=0
		var peak=Vector2.ZERO
		var still=0
		for i in 400:
			await RenderingServer.frame_post_draw
			audio.update_origin()
			var sample=actor.detailed_face.get_instance_shader_parameter(&"speech")
			if sample is Vector2:
				if sample.x>.17: count+=1
				if sample.x<.06: still+=1
				if peak.x<.55 and sample.x>.55: await photo("line")
				peak=peak.max(sample)
			if player.get_playback_position()>1.9 or not player.playing: break
		print("VOICE ",player.get_playback_position()," peak ",peak," moving ",count," still ",still)
		check(count>2 and still>0 and peak.x>.5 and peak.y>.1,"recording drives lips through syllables and pauses")
	else:
		check(false,"actual voice starts")
	audio.interrupt_presentation()
	check(actor.detailed_face.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"interruption releases the same jaw")
	entry.voice_source="phone"; entry.source_key="phone"
	audio.play(entry)
	for i in 12:
		await process_frame
		audio.update_origin()
	check(audio.articulation.track.is_empty() and actor.detailed_face.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"same recorded line over a phone leaves the body still")
	audio.interrupt_presentation()
	# Exercise the old transcript path (station and peer, no voice_source).
	# The registration playlist contains a prefix, three digit clips and a suffix.
	c.map=view
	actor.set_meta("resident_index",0)
	var number=Speech.Voice.Sequences.sentence("safe07_registration","107")
	audio.play({"id":32,"speaker":"接待员","text":number,"actor":peer,"station":"register","kind":"dialogue"})
	check(audio.articulation.current==actor.detailed_face and audio.articulation.pieces.size()==5,"station binds the five S-107 pieces to its own clerk")
	var opened=false
	for i in 300:
		await process_frame
		audio.update_origin()
		var sample=actor.detailed_face.get_instance_shader_parameter(&"speech")
		if sample is Vector2 and sample.x>.16:
			opened=true
			break
	check(opened,"station voice reaches the displayed face")
	audio.interrupt_presentation()
	check(audio.articulation.pieces.is_empty() and actor.detailed_face.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"counter cancellation releases every segment")
	actor.remove_meta("resident_index")
	audio.reset()
	for i in 6: await process_frame
	c.free()

func visitor_desk():
	# The night desk speaks directly through a positional voice. A reply
	# from the register uses the same emitter but never the visitor's jaw.
	var voice=Speech.Voice.new()
	voice.positional=true
	voice.emitter=weakref(actor)
	voice.voice_position=actor.global_position+Vector3.UP*1.5
	view.add_child(voice)
	var greeting="你好，我来赴约。证件放这儿吗？"
	var names=[]
	for skin in [Residents.SKINS[2],Residents.SKINS[1],Residents.SKINS[5],Residents.SKINS[0]]:
		var variant=Speech.Voice.name_for_skin("来访员工",skin)
		var clip=Speech.Voice.lookup(variant,greeting)
		check(clip.get("name")==variant and voice.play_line(variant,greeting),"visitor voice "+variant)
		check(voice.visitor_lips and voice.visitor_lips.current==actor.detailed_face,"visitor skin "+skin)
		if variant not in names: names.append(variant)
	check(names.size()==4,"four distinct visitor voices")
	var opened=false
	for i in 300:
		await process_frame
		var sample=actor.detailed_face.get_instance_shader_parameter(&"speech")
		if sample is Vector2 and sample.x>.16:
			opened=true
			break
	check(opened,"night greeting follows its own playback head")
	check(voice.play_line("值班登记","登记册记载：041 / 配电检修；本班有效尾号为偶数。"),"register recording exists")
	check(not voice.visitor_lips and actor.detailed_face.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"register never borrows the visitor's face")
	# play_line accepts a threaded request. Wait for the real recording,
	# including the previous three cancelled voice choices in the loader.
	var loader=Speech.Voice.loader
	for i in 300:
		await process_frame
		if voice.player.playing and voice.player.get_playback_position()>0. and loader.waiting.is_empty(): break
	check(voice.player.playing and voice.player.get_playback_position()>0.,"register playback actually starts")
	check(not voice.visitor_lips and actor.detailed_face.get_instance_shader_parameter(&"speech")==Vector2.ZERO,"register stays off the face during playback")
	check(is_instance_valid(loader) and loader.waiting.is_empty(),"all threaded speech reads collected")
	voice.stop()
	check(Speech.Voice.active_players==0 and voice.player.stream==null,"no speech player or stream left behind")
	voice.queue_free()
	await process_frame

func run():
	preload("res://scripts/sound.gd").ensure_buses()
	root.unfocusable=true
	root.position=Vector2i(-32000,-32000)
	if folder!="": DirAccess.make_dir_recursive_absolute(folder)
	view=SubViewport.new(); view.own_world_3d=true; view.size=Vector2i(1200,900)
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	camera=Camera3D.new()
	view.add_child(camera)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("273033")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dae6ff"); env.ambient_light_energy=.48
	camera.environment=env
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-31,-38,0); light.light_energy=1.35
	view.add_child(light)
	var rim=DirectionalLight3D.new()
	rim.rotation_degrees=Vector3(-12,139,0); rim.light_energy=1.62; rim.light_color=Color("c9d8f3")
	view.add_child(rim)
	camera.position=Vector3(0,1.65,1.38)
	camera.look_at(Vector3(0,1.44,.14)); camera.fov=39.
	actor=Staff.new(); view.add_child(actor)
	actor.build(false,3,Residents.SKINS[0])
	actor.set_process(false); actor.animation.pause()
	hand=Welcome.new()
	hand.attach(actor); hand.set_process(false)
	hand.cue(1.,false,true,"idle",Vector3(0,1.61,1.38),Vector3(.04,1.13,.88))
	hand._process(.82)
	for i in hand.rig.get_bone_count():
		var label=hand.rig.get_bone_name(i)
		if actor.Motion.tag(label)=="head": head=i
	hand.rig.skeleton_updated.connect(observe)
	await photo("address")
	var looking=actor.detailed_face.get_instance_shader_parameter(&"offer")
	hand._process(.9)
	await photo("offer")
	var focus=actor.detailed_face.get_instance_shader_parameter(&"offer")
	print("GAZE ",looking," -> ",focus)
	check(looking is Vector4 and focus is Vector4 and focus.y>looking.y+1. and focus.z>.5,"reads parcel then looks up and smiles")
	check(pose.right.origin.y>pose.left.origin.y+.024 and pose.right.origin.z>pose.left.origin.z+.021,"right hand leads, left palm supports")
	print("WRIST_ERROR_MM ",hand.hand_error*1000.)
	check(hand.hand_error<.001,"both wrist targets reachable")
	for side in hand.chains:
		check(hand.chains[side].get("digits",[]).size()==3,"three real finger hinges on "+side)
	print("Rendered lip and wrist sockets ",pose)
	camera.position=Vector3(0,1.69,.84)
	camera.look_at(Vector3(0,1.662,.13)); camera.fov=25.
	await photo("eyes")
	actor.detailed_face.set_instance_shader_parameter("blink",1.)
	await photo("closed")
	actor.detailed_face.set_instance_shader_parameter("blink",0.)
	actor.detailed_face.set_instance_shader_parameter("expression",-1.)
	await photo("mouth")
	actor.detailed_face.set_instance_shader_parameter("expression",1.)
	await photo("smile")
	camera.position=Vector3(.78,1.69,.55)
	camera.look_at(Vector3(0,1.65,.04))
	await photo("profile")
	camera.position=Vector3(-.71,1.6,.98)
	camera.look_at(Vector3(.0,1.41,.25)); camera.fov=47.
	await photo("hands")
	actor.detailed_face.set_instance_shader_parameter("expression",0.)
	hand.cue(0.,true,true,"idle")
	hand._process(.24)
	actor.animation.seek(0,true)
	hand.rig.advance(0.)
	check(hand.influence==0. and actor.detailed_face.get_instance_shader_parameter(&"offer")==Vector4.ZERO,"yield to original walk and grab poses")
	camera.position=Vector3(0,1.69,.84); camera.look_at(Vector3(0,1.662,.13)); camera.fov=25.
	await photo("neutral")
	await dialogue()
	await visitor_desk()
	hand.rig.skeleton_updated.disconnect(observe)
	view.queue_free()
	await process_frame
	print("PORTRAIT_OK" if failures.is_empty() else str(failures))
	quit(0 if failures.is_empty() else 1)
