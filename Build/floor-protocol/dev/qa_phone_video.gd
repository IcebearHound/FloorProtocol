extends "res://dev/qa_registry_entry.gd"
## Same isolated --development --camera fixture as qa_album_detail.
## Do not grant progress to the running chapter to exercise archive gates.
const Media=preload("res://scripts/campaign/phone_media_catalog.gd")

func gates():
	var story={"codes":Media.Film.codes(),"branches":{},"history":[],"event":"D1-01"}
	var view={"five_day":story,"stage":"home","evidence":{}}
	var films=[]
	Media.broadcasts(films,view,false)
	check(films.size()==6 and films.all(func(it): return it.is_empty()),"no title or playable reference before discovery")
	story.branches.network_repaired=true
	story.correction_published=true
	view.evidence.five_tv_baseline={}
	films.clear()
	Media.broadcasts(films,view,false)
	check(films[0].value=="cctv" and films[1].value=="main" and films.slice(2).all(func(it): return it.is_empty()),"only the two received films, not the published correction")
	story.history.append("E-02")
	view.stage="intake"
	films.clear()
	Media.broadcasts(films,view,false)
	check(films.back().kind=="arrival","the actual train transfer opens the film")
	var tracks=[]
	view.evidence.five_aunt_sms={}
	view.evidence.line_parcel={}
	story.night_line={"parcel":"B"}
	var before=view.duplicate(true)
	Media.audio_rows(tracks,view,["tape_3"])
	var lines=tracks.filter(func(it): return it.get("kind")=="line")
	var originals=tracks.filter(func(it): return it.get("kind")=="original")
	check(lines.size()==1 and lines.front().value==["parcel","B"],"no discarded A track")
	check(originals.size()==1 and originals.front().value==3,"originals require possession")
	check(view==before,"reading the catalogue is not evidence")
	story.codes.notice="legacy"
	films.clear()
	Media.broadcasts(films,view,false)
	check(films[1].kind=="legacy","old numbers never select the new master")

func optical_snapshots():
	# Exercise the disposable player without granting a chapter receipt.
	var surface=Control.new(); root.add_child(surface); surface.size=Vector2(720,450)
	var transport=preload("res://scripts/campaign/phone_media_player.gd")
	var still=Image.create_empty(320,180,false,Image.FORMAT_RGB8)
	var hits=[]
	var player=transport.new(); surface.add_child(player)
	player.picked.connect(func(box): hits.append(box.subject))
	var frames=[{"image":still},{"image":still,"targets":{"intruder_0":Rect2(.2,.3,.15,.33)}}]
	player.setup(null,{"kind":"frames","lens":"garage","value":frames},"")
	player.seek(1.)
	check(player.markers.size()==1 and player.markers[0].visible and hits.is_empty(),"video seek exposes a garage box without submitting a sighting")
	player.markers[0].pressed.emit()
	check(hits==["intruder_0"],"one press identifies the recorded visitor")
	player.seek(0.)
	check(not player.markers[0].visible,"an empty snapshot removes the old target")
	player.free()
	player=transport.new(); surface.add_child(player)
	var reel=[{"jpeg":Marshalls.raw_to_base64(still.save_jpg_to_buffer()),"subjects":[[80,83],[152,98],[250,100]]}]
	player.setup(null,{"kind":"frames","reel":"group_visit","value":reel},"")
	check(player.markers.size()==3 and player.markers[2].subject=="2","saved porch JPEG uses measured points on the video page")
	surface.free()

func preview_timing():
	var lens=preload("res://scripts/campaign/phone_camera.gd").new()
	for tier in 3:
		lens.quality_seen=tier
		for refresh in [60,75,90,144]:
			lens.preview_clock=0.
			var draws=0
			for i in refresh:
				if lens.preview_due(1./refresh): draws+=1
			check(draws==[24,30,60][tier],"sensor cadence at tier %d on %d Hz"%[tier,refresh])
		check(lens.preview_due(.4) and not lens.preview_due(.001),"a stall schedules one real exposure without a burst")
	lens.free()

func replay_power(c):
	# The same panel can belong to a phone or the independent computer.
	var power=c.phone_power
	var cell=power.state()
	var initial=cell.level
	c.five_day.group_visit.open_replay("phone")
	power._process(0.)
	check(power.mode=="screen" and c.modal_key=="five_group_replay","standalone motion evidence uses the phone screen")
	cell.level=0.
	power._process(0.)
	check(c.modal_key=="handbook" and c.handbook.page=="home","a depleted phone retires the standalone replay")
	c.five_day.group_visit.open_replay("computer")
	power._process(0.)
	check(power.mode=="standby" and c.modal_key=="five_group_replay","computer playback needs no phone power")
	c.close_panel()
	cell.level=initial
	c.five_day.intrusion.open_replay()
	power._process(0.)
	check(power.mode=="screen" and c.modal_key=="five_intrusion_replay","garage recording uses the phone screen")
	var replay=c.five_day.intrusion
	var image=Image.create_empty(384,216,false,Image.FORMAT_RGB8)
	var tape={"frames":[{"jpeg":Marshalls.raw_to_base64(image.save_jpg_to_buffer()),"camera":"garage","phase":"inner"}]}
	replay.tick_replay(tape,.2)
	game.pointer.lose_focus()
	replay.tick_replay(tape,2.)
	check(is_equal_approx(replay.replay_deck.watched,.2),"unfocused playback accrues no evidence time")
	game.pointer.focused=true
	replay.tick_replay(tape,.1)
	check(is_equal_approx(replay.replay_deck.watched,.3),"the visible recording resumes at the same frame")
	cell.on_ground=c.map_kind
	power._process(0.)
	check(power.mode=="standby" and not c.panel.visible,"a late drop receipt closes the garage recording")
	cell.erase("on_ground")

func lens_edge(button: Button,down: bool):
	var at=button.get_global_transform_with_canvas()*(button.size*.5)
	if down: motion(at)
	var edge=InputEventMouseButton.new()
	edge.button_index=MOUSE_BUTTON_LEFT; edge.position=at; edge.global_position=at; edge.pressed=down
	root.push_input(edge,true)

func interrupted_shutter(c,sensor,count: int):
	var shutter=sensor.finder.buttons[KEY_P]
	lens_edge(shutter,true)
	check(shutter.button_pressed,"held shutter belongs to the visible controls")
	sensor.command(KEY_Z)
	lens_edge(shutter,false)
	check(not sensor.busy and sensor.photos.size()==count,"a new focal length cannot inherit an old press")
	sensor.command(KEY_Z)
	var layer=sensor.overlay
	sensor.command(KEY_P)
	check(sensor.busy,"the current lens accepts a fresh exposure")
	var cell=c.phone_power.state()
	var before=cell.level
	cell.level=0.
	c.phone_power._process(0.)
	cell.level=before
	check(not sensor.live and not sensor.busy and not layer.visible and not root.disable_3d and c.handbook.page=="home","loss of power retires the overlay and restores world rendering immediately")
	await RenderingServer.frame_post_draw
	check(sensor.photos.size()==count,"the canceled readback never reaches the album")
	sensor.phone.open("camera",false)
	for n in 4: await process_frame

func camera_checks(c):
	preview_timing()
	gates()
	optical_snapshots()
	await super.camera_checks(c)
	if not failures.is_empty(): return
	var phone=c.handbook.phone
	var sensor=phone.camera_app
	phone.lock.unlocked=true
	phone.open("camera",false)
	for n in 4: await process_frame
	var count=sensor.photos.size()
	check(root.disable_3d and not game.display_adjustment.film_layer.visible and not sensor.view.disable_3d,"viewfinder draws the sensor without the hidden room film")
	var tier=game.graphics_quality
	game.graphics_quality=1; sensor.apply_sensor_quality()
	var scale_before=sensor.view.scaling_3d_scale
	sensor.command(KEY_P); sensor.command(KEY_Z); sensor.command(KEY_P)
	check(sensor.busy and sensor.view.scaling_3d_scale==1.,"replacement shutter waits for the same full-resolution draw")
	game.pointer.lose_focus()
	await RenderingServer.frame_post_draw
	check(not sensor.busy and sensor.photos.size()==count and is_equal_approx(sensor.view.scaling_3d_scale,scale_before),"interrupted replacement restores preview scale without saving a photo")
	game.pointer.focused=true
	game.graphics_quality=tier; sensor.apply_sensor_quality(); sensor.command(KEY_Z)
	await interrupted_shutter(c,sensor,count)
	if not check(sensor.live and not game.pointer.engaged,"the camera reopens with the pointer still released"): return
	await key(KEY_V)
	if not check(sensor.clip.output!=null,"record from the sensor"): return
	await create_timer(.7).timeout
	await shot("video-take")
	var stop=sensor.finder.buttons[KEY_V]
	lens_edge(stop,true)
	check(stop.button_pressed,"holding the visible recording stop control")
	await key(KEY_V)
	lens_edge(stop,false)
	if not check(not sensor.clip.output and sensor.photos.size()==count,"releasing the stale stop cannot restart a clip or consume a photo slot"): return
	await key(KEY_ESCAPE)
	for n in 6: await process_frame
	var launcher=c.panel_body.find_child("Open_video",true,false)
	if not check(is_instance_valid(launcher) and launcher.icon and press(launcher),"launch from the actual dock"): return
	for n in 5: await process_frame
	var app=c.panel_body.get_node_or_null("PhoneVideo")
	if not check(is_instance_valid(app) and app.tab=="录像" and app.selected==0 and app.player and app.player.picture,"stored first frame, no autoplay"): return
	var path=sensor.album.path_join(app.entries[0].value.file)
	check(app.player.clip.stamps.size()>=2 and app.player.paused,"multiple indexed JPEGs")
	await shot("video-roll")
	c.paused=false
	if not check(press(app.play) and not app.player.paused,"play clip"): return
	await process_frame
	if not check(press(app.play) and app.player.paused,"hold frame"): return
	app.progress.value=app.progress.max_value*.8
	check(app.player.current_frame>0,"seek while held")
	var keys=preload("res://dev/pointer_phone_input.gd")
	root.push_input(keys.field_event(KEY_SPACE),true)
	await create_timer(1.1,true,false,true).timeout
	root.push_input(keys.field_event(KEY_SPACE,false),true)
	check(app.player.ended and app.player.paused and FileAccess.file_exists(path),"hold ends only the selected clip and preserves the file")
	c.paused=true
	if not check(press(app.tabs["游戏 CG"]),"switch to CG"): return
	for n in 3: await process_frame
	check(not app.player and app.buttons.all(func(b): return b.disabled and "未解锁" in b.accessibility_name),"new campaign locks all films")
	app.select(0)
	check(not app.player,"direct activation of a locked slot is inert")
	await shot("video-locked")
	if not check(press(app.tabs["相机照片"]),"switch to local photos"): return
	for n in 3: await process_frame
	check(app.get_node("ContactSheet").items.size()==count,"reuses the same roll")
	if not check(press(app.tabs["录像"]),"reopen the persisted clip"): return
	for n in 3: await process_frame
	if not check(press(app.erase) and press(app.erase) and FileAccess.file_exists(path),"cancel an armed deletion"): return
	if not check(press(app.erase),"ask again"): return
	for n in 2: await process_frame
	check(press(app.confirm) and not FileAccess.file_exists(path) and sensor.photos.size()==count,"remove only the selected local clip")
	c.close_panel()
	check(not c.panel_body.has_node("PhoneVideo"),"closing releases local playback")
	replay_power(c)
