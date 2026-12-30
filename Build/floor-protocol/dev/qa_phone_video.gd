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

func camera_checks(c):
	gates()
	await super.camera_checks(c)
	if not failures.is_empty(): return
	var phone=c.handbook.phone
	var sensor=phone.camera_app
	phone.lock.unlocked=true
	phone.open("camera",false)
	for n in 4: await process_frame
	var count=sensor.photos.size()
	await key(KEY_V)
	if not check(sensor.clip.output!=null,"record from the sensor"): return
	await create_timer(.7).timeout
	await shot("video-take")
	await key(KEY_V)
	if not check(not sensor.clip.output and sensor.photos.size()==count,"a clip does not consume photo slots"): return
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
