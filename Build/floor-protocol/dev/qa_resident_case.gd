extends "res://dev/qa_tuner.gd"
## Read the actual case by the door, with no quest/record changes.
func route():
	var before=c.public.five_day.done.duplicate(true)
	if not check(c.targets.has("journal"),"the front hallway case is a world target"): return
	print("REGISTER_TARGET at=",c.targets.journal.global_position-c.ORIGIN," approach=",point("journal")-c.ORIGIN)
	if not await walk_target("hallway case","journal",point("journal")): return
	# The broad upholstered corner remains usable on either side of the case.
	await aim(c.targets.journal)
	p.yaw+=.52
	await step(4)
	if not check(c.furniture.furniture.has(c.aim()),"bare cushion retains its seat interaction: "+c.aim()): return
	await aim(c.targets.journal)
	await step(7)
	await capture_endpoint("aim-case")
	if not check(c.aim()=="journal","the cover is under the crosshair: "+c.aim()): return
	key(KEY_E); key(KEY_E,false)
	await step(9)
	var desk=c.panel_body.get_node_or_null("ResidentRegister")
	if not check(is_instance_valid(desk) and desk.is_visible_in_tree() and c.modal_key=="item_intro","E opens the two-sided case in the room"): return
	var area=c.panel_body.get_parent().get_global_rect().grow(2.)
	if not check(area.encloses(desk.get_global_rect()) and desk.keys.size()==6 and desk.portrait.get_child(0).get_texture()!=null,"all six photos and the case fit without scrolling"): return
	for i in 6:
		if i%2:
			if not await opening_click(desk.keys[i],"photo "+str(i+1)): return
		else: await keypress(KEY_1+i)
		await step(5)
		if not check(desk.resident==i and desk.card.is_visible_in_tree() and desk.card.accessibility_name.contains(c.State.RESIDENTS[i][1]) and not desk.card.accessibility_name.contains(c.State.RESIDENTS[i][2]),"only the matching baseline habit: "+str(i)): return
		await capture_endpoint("card-"+str(i))
	if not await opening_click(desk.cassette,"play retained tape"): return
	if not check(desk.shown and not desk.card.visible and desk.video.playing,"live feed replaced by the resident's playback"): return
	var tape=desk.video
	await step(3)
	if not check(tape.head_bone>=0 and tape.movie.get_global_rect()==tape.get_global_rect() and not tape.movie.get_global_rect().intersects(desk.transport[KEY_SPACE].get_global_rect()),"optical frame never covers playback keys"): return
	for i in 140:
		if tape.cursor>=.89: break
		await step()
	if not check(tape.voice.playing and tape.voice.stream==tape.RESIDENT and tape.foley.playing and tape.foley.bus=="SFX" and tape.foley.stream==tape.CORRIDOR,"both the resident and the corridor are audible"): return
	await capture_endpoint("inside")
	if not await opening_click(desk.get_node("PausePicture"),"pause the frame"): return
	var cursor=tape.cursor
	await step(17)
	if not check(cursor==tape.cursor and not tape.playing and tape.voice.stream_paused and tape.foley.stream_paused,"a paused recording holds its optical frame"): return
	await capture_endpoint("locked")
	await keypress(KEY_SPACE)
	var heard=[]
	var zoom=false
	var hit=false
	for i in 60*24:
		if not tape.playing: break
		var n=tape.saying
		if n>=0 and not n in heard and tape.voice.playing and tape.voice.get_playback_position()>float(tape.VOICES[n][2])+.11:
			if not check(tape.voice.bus=="Voice" and tape.voice.stream==tape.tracks[n] and tape.subtitle.contains(tape.VOICES[n][4]),"the frame and the exact spoken take agree: "+str(n)): return
			heard.append(n)
			await capture_endpoint("voice-"+str(n))
		if tape.cursor>=11.01 and not zoom:
			zoom=true
			await capture_endpoint("gaze")
		if tape.cursor>12.45 and absf(tape.front.position.z+3.12)>.02:
			hit=true
		await step()
	if not check(heard==[0,1,2] and zoom and hit and not tape.playing and tape.cursor==tape.RUN,"one face, three voices, the outer door takes the blows"): return
	await capture_endpoint("last")
	await keypress(KEY_R)
	await keypress(KEY_RIGHT)
	if not check(tape.playing and tape.heading()==1,"rewind and step into the first voice"): return
	await keypress(KEY_V)
	if not check(not desk.shown and not tape.visible and not tape.voice.playing and not tape.foley.playing and desk.resident==5,"the same portrait returns and the deck falls silent"): return
	await keypress(KEY_V)
	await step(7)
	await keypress(KEY_ESCAPE)
	await step(6)
	if not check(not c.panel.visible and not game.ui_block and not is_instance_valid(tape) and c.public.five_day.done==before,"Escape frees even a playing subviewport without accepting tasks"): return
	key(KEY_E); key(KEY_E,false)
	await step(4)
	if not await opening_click(c.panel_body.get_node("ResidentRegister/ItemIntroDismiss"),"put away case"): return
	await step(5)
	check(not c.panel.visible and not game.ui_block,"closing the physical register restores control")
