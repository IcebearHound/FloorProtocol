extends "res://dev/qa_registry_duty.gd"
## Use an isolated profile with a rendering device and the real audio mixer.
## Only jump the clock for end-of-track checks; don't emit finished by hand.
func run():
	await open_office()
	move(Vector2(220,365)); await settle(.55)
	await shot("start")
	var music=game.sound.music_a
	var menu_stream=music.stream
	var tape=stage.props.items.tape
	var width=tape.meshes[0].get_aabb().size.x*tape.node.global_basis.x.length()
	check(absf(width-.26)<.001,"the recorder is a 26 cm desktop unit")
	check(stage.buttons.tape.visible and stage.buttons.tape.size.x<90.,"the title view uses a compact soundtrack label")
	var center=stage.camera.unproject_position(stage.props.center("tape"))
	check(stage.props.pick(center)=="tape","the physical reels take a ray from the title view")
	await tap(center); await settle(.85)
	check(game.hud.modal=="tape","the recorder opens without entering exploration")
	if game.hud.modal!="tape": quit(1); return
	var room=game.hud.modal_controls.get_node("ListeningRoom")
	check(room.player.playing and room.seconds>0. and room.player.bus=="Music","the first song advances through the music bus")
	check(music.stream_paused and not stage.horror_audio.active,"no menu underscore or ghost cues under the album")
	await shot("open")
	check(room.choices.size()==6,"the printed insert has all six cuts")
	for i in room.choices.size():
		await click(room.choices[i]); await frames()
		var key_name=room.Wall.THEMES[i]
		var source=game.sound.music_streams[key_name]
		check(room.track==i and room.player.playing and room.player.stream==room.tracks[i],key_name+" plays on selection")
		check(source.loop and not room.player.stream.loop and source!=room.player.stream,key_name+" keeps its in-game loop")
	await click(room.get_node("Next"))
	check(room.track==0,"Next wraps around the insert")
	await click(room.get_node("Previous"))
	check(room.track==5,"Previous wraps in reverse")
	await key(KEY_LEFT)
	check(room.track==4,"Left selects the previous song")
	await key(KEY_RIGHT)
	check(room.track==5,"Right selects the next song")
	await click(room.get_node("Play"))
	var bar=room.seek.get_global_rect()
	await tap(bar.get_center()); await frames()
	check(room.player.stream_paused and absf(room.seconds/room.player.stream.get_length()-.5)<.02,"scrubbing a paused tape keeps it paused")
	var level=room.player.volume_db
	await click(room.volume)
	check(room.player.volume_db<level and music.stream_paused,"the dial controls only the listening player")
	await key(KEY_SPACE); await settle(.24)
	check(not room.player.stream_paused and room.seconds>room.player.stream.get_length()*.48,"Space resumes at the selected time")
	await click(room.get_node("Repeat"))
	await end_of_cut(room)
	check(room.repeat_one and room.track==5 and room.player.playing and room.seconds<4.,"the single cut starts again")
	await click(room.get_node("Repeat"))
	await end_of_cut(room)
	check(not room.repeat_one and room.track==0 and room.player.playing,"the album restarts after the last cut")
	for dimensions in [Vector2i(1024,768),Vector2i(1280,720)]:
		root.size=dimensions; await frames()
		var aspect=room.get_global_transform().get_scale()
		check(absf(aspect.x-aspect.y)<.01 and root.get_visible_rect().encloses(room.get_global_rect()),"reels are round and all six titles fit at "+str(dimensions))
		await click(room.choices[2])
		check(room.track==2,"resized row matches the printed insert")
		await shot("player-"+str(dimensions.x))
	await key(KEY_ESCAPE); await settle(.34)
	check(game.hud.modal=="" and not is_instance_valid(room) and stage.horror_audio.active,"Escape releases the preview and returns room ambience")
	check(music.playing and music.stream==menu_stream and not music.stream_paused,"the menu recording resumes")
	root.size=Vector2i(1440,900); await frames()
	await key(KEY_V); await settle(.84)
	await shot("wide")
	await click(stage.buttons.tape); await settle(.45)
	check(game.hud.modal=="tape","the wide-view title opens the same player")
	if game.hud.modal=="tape":
		await click(game.hud.modal_controls.get_node("ListeningRoom/Back")); await settle(.36)
		check(stage.navigation.exploring and game.hud.modal=="" and not music.stream_paused,"Back preserves the wide view and restores the mix")
	print("LISTEN_RESULT checks=",checks.size()," failures=",failures)
	if not failures.is_empty(): quit(1); return
	game.request_quit()

func end_of_cut(room):
	room.player.seek(room.player.stream.get_length()-.20)
	await create_timer(.75).timeout
	await frames()
