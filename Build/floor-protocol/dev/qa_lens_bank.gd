extends SceneTree
## Real handset controls with one static optical source. No home, driver,
## capture loop or save. Set FLOOR_PROTOCOL_QA_DIR for graphical inspection.
const Board=preload("res://scripts/campaign/camera_switchboard.gd")
const Archive=preload("res://scripts/campaign/optical_archive.gd")
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Receiver=preload("res://scripts/campaign/refuge_receiver.gd")
const ORDER=["entry","backyard","yard","garage","room0","room1","room2","south","west","living","elevator"]
var checks=0
var failed=0
var c
var board
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")

class Handset extends Node:
	const Household=preload("res://scripts/campaign/household_tasks.gd")
	const Layout=preload("res://scripts/campaign/neighborhood_layout.gd")
	var game=self
	var map=self
	var map_kind="home"
	var modal_key="handbook"
	var handbook=self
	var five_day=self
	var lure=preload("res://scripts/campaign/five_day_lure.gd").new()
	var switchboard
	var phone_power=self
	var preparation=self
	var surveillance=self
	var spiderbot=self
	var robot=self
	var pointer={"focused":true}
	var paused=false
	var failure=false
	var opened=[]
	var requests=[]
	var observed=""
	var public={"stage":"home","day":4,"power":0,"total_time":123.,"cameras":{},"spiderbot":{"inputs":{}},"five_day":{"event":"","done":{},"world":{
		"preparation":{"backup_connected":true,"backup_seconds":1022.,"viewed":["entry"],"alarm_on":true,"alarm_energy":96.},
		"intrusion":{"viewed":["room0"]},"lure":{"clear_views":["room0"]},"refuge_pressure":{"viewed":["entry"]},"well_aid":{"alarm_on":false}}}}
	var channel=""
	var camera_feed: TextureRect
	var status: Label
	var optical_samples={}
	var optical_views={}
	var optical_archive=Archive.new()
	var still: ImageTexture
	func get_texture(): return still
	func enabled(): return true
	func level(): return 80.
	func link_ready(): return true
	func usable(_id): return true
	func live_channel(_chapter): return channel if optical_archive.selected<0 and camera_feed.is_visible_in_tree() else ""
	func request(verb,action,value):
		requests.append([verb,action])
		if verb=="five_view": observed=value
	func open(page,sound): opened.append([page,sound,channel])
	func backup_load(s): return 0. if s.get("care_camera_paused",false) else .3+.08*public.cameras.size()
	func label(value,px):
		var l=Label.new(); l.text=value; l.add_theme_font_size_override("font_size",px)
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		return l

func _initialize(): call_deferred("run")
func check(ok: bool,message: String):
	checks+=1
	if not ok:
		failed+=1; printerr("FAIL ",message)

func photo(id: String):
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp(output.path_join("lens-"+id+".webp"),false,.98)==OK,"photo "+id)

func key(code: Key,echo=false):
	var event=InputEventKey.new(); event.physical_keycode=code; event.pressed=true; event.echo=echo
	return board.input(event)

func click(target: Control,down: bool):
	var position=target.get_global_rect().get_center()
	var move=InputEventMouseMotion.new(); move.position=position; move.global_position=position; root.push_input(move,true)
	var event=InputEventMouseButton.new(); event.button_index=MOUSE_BUTTON_LEFT
	event.position=position; event.global_position=position; event.pressed=down; root.push_input(event,true)

func mount(screen: Vector2,event: String,count: int,selected: String):
	c=Handset.new(); root.add_child(c)
	c.set_meta("layout_revision",c.Layout.REVISION)
	var f=c.public.five_day; f.event=event
	var sample=preload("res://assets/fieldwork/exchange_night.png").get_image().get_region(Rect2i(784,52,736,414))
	sample.resize(320,180)
	c.still=ImageTexture.create_from_image(sample)
	for name in ORDER.slice(0,count):
		c.public.cameras[name]={"online":name!="garage"}
		c.optical_samples[name]=119.; c.optical_views[name]=c
	c.channel=selected
	var panel=PanelContainer.new(); panel.theme=Glass.create(Glass.Registry.BODY)
	panel.add_theme_stylebox_override("panel",Glass.base()); panel.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	panel.position=Vector2(32,24); panel.size=screen-2*panel.position; c.add_child(panel)
	var margins=MarginContainer.new(); panel.add_child(margins)
	for side in ["left","right","top","bottom"]:
		margins.add_theme_constant_override("margin_"+side,26 if side in ["left","right"] else 20)
	var scroll=ScrollContainer.new(); scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; margins.add_child(scroll)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",12)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL; body.size_flags_vertical=Control.SIZE_EXPAND_FILL; scroll.add_child(body)
	var header=HBoxContainer.new(); body.add_child(header)
	var back=Button.new(); Glass.circle(back,"back"); header.add_child(back)
	var title=c.label("家庭 · 监控",24); title.size_flags_horizontal=Control.SIZE_EXPAND_FILL; header.add_child(title)
	var close=Button.new(); Glass.circle(close,"close"); header.add_child(close)
	body.add_child(HSeparator.new())
	board=Board.new(); c.switchboard=board; c.lure.c=c
	body.add_child(board); board.build(c)
	var toolbar=HBoxContainer.new(); toolbar.add_theme_constant_override("separation",12); body.add_child(toolbar); toolbar.add_child(board.hint)
	board.robot_view=Button.new(); board.robot_view.text="机器狗镜头"; board.robot_view.custom_minimum_size=Vector2(174,42); toolbar.add_child(board.robot_view)
	var feed=TextureRect.new(); c.camera_feed=feed
	feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	feed.custom_minimum_size.y=220; feed.size_flags_vertical=Control.SIZE_EXPAND_FILL; board.stage.add_child(feed)
	var playback=VBoxContainer.new(); playback.add_theme_constant_override("separation",6); board.stage.add_child(playback)
	c.status=c.label("录制中",18)
	var tape=c.optical_archive; tape.chapter=c
	for name in c.public.cameras: tape.frames[name]=[{"image":sample,"total":112.},{"image":sample,"total":117.}]
	tape.build(playback,feed,c.status)
	if event=="D4-04":
		# Reopening after the all-clear uses the same alarm controls as the live transition.
		f.done.fixed=true; f.done.clear=true
		c.lure.controls(toolbar)
	elif event=="D5-04":
		var receiver=Receiver.new(); board.power.get_parent().add_child(receiver); receiver.install(feed)
		var door={"hit_at":0.,"charge":20.,"uses":1,"fraction":1.,"breached":false}
		f.world.refuge_pressure.doors={"front":door,"garage":door}
		receiver.read(f,"entry",false,123.,1.)
	elif event=="D4-03": board.hint.text="镜头通电时，会响一声。"
	for i in 5: await process_frame
	var rail=board.bank.get_parent()
	print(event," ",screen," slots=",count," rail=",rail.size," keys=",board.bank.size," feed=",feed.size)
	check(board.switches[selected].preview.image.texture==c.still and board.switches[selected].preview.mouse_filter==Control.MOUSE_FILTER_IGNORE,"the selected preview borrows the camera texture, not a second viewport")
	check(board.channels==ORDER.slice(0,count) and board.switches.size()==count,"ordered selectors")
	check(panel.get_global_rect().end.x<=screen.x and panel.get_global_rect().encloses(feed.get_global_rect()),"feed inside panel")
	check(board.size.x<=scroll.size.x and feed.size.x>=screen.x-448 and board.power.get_line_count()==1,"rail budget and power")
	if count<=7: check(board.bank.size.y<=rail.size.y,"all household lenses on the rail")
	check(board.power.bars==5 and Glass.Registry.BODY.get_string_size(board.power.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<board.power.size.x-82,"charge and clock fit")
	for name in board.channels:
		var b=panel.find_child("Lens_"+name,true,false)
		check(b is Button and b.accessibility_name==c.Layout.camera_label(name) and b.size.y>=54,"operable "+name)
		check(Glass.Registry.BODY.get_string_size(b.legend(),HORIZONTAL_ALIGNMENT_LEFT,-1,17).x<=b.size.x-108,"label fits "+name)
	check(rail.get_global_rect().encloses(board.switches[selected].get_global_rect()),"selected key in scroll clip")
	check(board.switches[selected].latched and not board.dropout.visible and feed.texture==c.still,"selected live")
	if event=="D5-04":
		var latch=board.power.get_parent().get_node("LatchMonitor")
		check(latch.size.y>=176 and board.get_global_rect().encloses(latch.get_global_rect()),"door receiver remains below rail")

func release():
	c.optical_archive.free(); c.free()

func visitor_box():
	var view=SubViewport.new(); view.size=Vector2i(384,216); view.own_world_3d=true; root.add_child(view)
	var eye=Camera3D.new(); eye.name="OpticalCamera"; view.add_child(eye)
	eye.position=Vector3(0,2.6,3); eye.look_at(Vector3.UP)
	var body=Node3D.new(); view.add_child(body)
	await physics_frame
	var bounds=Evidence.visitor_box(view,body)
	check(bounds.has_point(eye.unproject_position(Vector3.UP)/Vector2(view.size)),"the camera projects the visitor's torso")
	body.hide()
	check(not Evidence.visitor_box(view,body).has_area(),"no marker for a hidden figure")
	body.show(); body.position.x=30
	check(not Evidence.visitor_box(view,body).has_area(),"no marker outside the lens")
	body.position.x=0
	var wall=StaticBody3D.new(); view.add_child(wall); wall.position=Vector3(0,1.5,1.5)
	var slab=BoxShape3D.new(); slab.size=Vector3(3,4,.1)
	var block=CollisionShape3D.new(); block.shape=slab; wall.add_child(block)
	await physics_frame
	check(not Evidence.visitor_box(view,body).has_area(),"no target through a closed wall")
	view.free()
	if not bounds.has_area(): return
	board.track_visitors("room0",{"intruder_0":bounds})
	await process_frame
	var box=board.markers[0]
	var screen=c.camera_feed.get_global_rect()
	var video=Vector2(16,9)*minf(screen.size.x/16.,screen.size.y/9.)
	var source=screen.get_center()-video*.5+bounds.get_center()*video
	check(box.get_global_rect().has_point(source) and screen.encloses(box.get_global_rect()),"hit area follows the letterboxed video")
	click(box,true); click(box,false)
	check(c.requests==[["five_view","identify:D4-03:intruder_0:live"]] and c.observed=="room0" and box.confirmed,"one click identifies the selected visitor on the large feed")
	c.requests.clear()
	var tape=c.optical_archive
	var prior=tape.frames.room0[0]
	prior.targets={"intruder_0":Rect2(.08,.25,.13,.41)}
	prior.beat="D4-03"
	tape.frames.room0[1].image=prior.image.duplicate()
	tape.slider.value=0
	board.identify_visitor(box)
	board.refresh_signal()
	check(not box.visible and c.requests.is_empty(),"a live marker cannot identify a replay")
	board.track_visitors("room0",prior.targets,[],prior.image)
	check(not box.confirmed and not box.get_global_rect().has_point(source),"DVR uses the old position, not the current visitor")
	click(box,true); click(box,false)
	check(c.requests==[["five_view","identify:D4-03:intruder_0:"+String.num(112.,9)]] and box.confirmed,"DVR click names the exposure, not the wall clock")
	c.requests.clear()
	tape.slider.value=1
	board.identify_visitor(box)
	check(c.requests.is_empty(),"seeking rejects a marker from the previous frame")
	tape.resume_button.pressed.emit()
	board.track_visitors("room0",{"intruder_0":bounds},["intruder_0"])
	check(box.visible and box.confirmed and not box.disabled,"a recognized visitor remains clickable")
	board.track_visitors("",{})
	check(not box.visible,"no residual target after leaving the lens")

func interruption():
	await mount(Vector2(1440,900),"D4-03",5,"room0")
	var garage=board.switches.garage; var tape=c.optical_archive
	check(board.switches.room0.seen and not garage.online and not garage.seen,"host observation != circuit")
	check(garage.accessibility_description.contains("失联"),"spoken outage")
	await photo("live")
	await visitor_box()
	click(garage,true)
	check(root.gui_get_hovered_control()==garage and garage.button_pressed and c.opened.is_empty(),"physical stroke before release")
	await photo("stroke")
	click(garage,false)
	check(c.opened==[["monitor",false,"garage"]],"one quiet page change")
	board._process(.26); tape.refresh(); c.status.text="失联    /    4 秒前的画面"
	check(garage.latched and board.dropout.visible and board.dropout.frozen and board.dropout.reason=="断线","stale pixels")
	check(c.camera_feed.texture==c.still and board.dropout.mouse_filter==Control.MOUSE_FILTER_IGNORE,"no feed replacement or hitbox")
	await photo("freeze")
	tape.slider.value=0; await process_frame; await process_frame
	check(tape.replay_mark.visible and not board.dropout.visible and tape.selected==0,"archive takes precedence")
	var frame=tape.displayed("garage")
	frame.beat="D4-03"
	frame.targets={"intruder_0":Rect2(.14,.32,.12,.37),"intruder_1":Rect2(.57,.30,.12,.37)}
	board.track_visitors("garage",frame.targets,[],frame.image)
	board.refresh_signal()
	click(board.markers[1],true); click(board.markers[1],false)
	check(not board.markers[0].confirmed and board.markers[1].confirmed and c.requests==[["five_view","identify:D4-03:intruder_1:"+String.num(112.,9)]] and c.observed=="garage","offline garage replay identifies only the person clicked")
	c.requests.clear()
	board.track_visitors("",{})
	var controls=tape.controls
	check(not controls.following.disabled and not controls.play.disabled and controls.previous.disabled,"history starts at the first real exposure")
	controls.following.pressed.emit()
	check(tape.selected==1 and not controls.live.disabled and tape.replay_mark.visible,"last recorded frame is not a live watch")
	controls.previous.pressed.emit()
	controls.play.pressed.emit()
	check(controls.running and tape.selected==0,"replay starts without a live transition")
	controls.play.pressed.emit()
	check(not controls.running and tape.selected==0,"pause holds the chosen frame")
	await photo("recording")
	tape.resume_button.pressed.emit(); await process_frame; await process_frame
	check(board.dropout.visible and not tape.replay_mark.visible,"resume still disconnected")
	c.optical_samples.erase("garage"); c.status.text="失联    /    无画面"; board._process(.26)
	check(board.dropout.visible and not board.dropout.frozen,"never sampled")
	await photo("no-sample")
	c.public.cameras.garage.online=true; board._process(.26)
	check(not board.dropout.visible and garage.online,"signal restored")
	var cells=c.public.five_day.world.preparation
	cells.backup_seconds=0; board._process(.26)
	check(board.dropout.reason=="断电" and not board.switches.entry.online and board.power.bars==0,"supply cut")
	cells.backup_seconds=900; cells.care_camera_paused=true; board._process(.26)
	check(board.dropout.reason=="暂停" and board.power.text.contains("待机") and board.power.bars==4,"isolated supply")
	c.pointer.focused=false
	check(not key(KEY_1),"focus guard")
	c.pointer.focused=true
	check(key(KEY_1,true) and not key(KEY_6) and c.opened.size()==1,"ignore repeat or missing channel")
	check(key(KEY_5) and c.channel=="room0" and c.opened.size()==2,"number keys")
	# The handset can stay open when the last bedroom is confirmed.
	cells.care_camera_paused=false; cells.alarm_on=false
	c.public.five_day.event="D4-04"; board._process(.26)
	check(is_instance_valid(c.lure.fixed_alarm_switch) and c.lure.fixed_alarm_switch.is_visible_in_tree() and not board.takeover.visible,"the open monitor gains the fixed alarm before robot takeover")
	tape.slider.value=0; board._process(.26)
	check(tape.selected==0 and key(KEY_E)==false and c.requests.is_empty(),"recording cannot sound the fixed alarm")
	tape.resume_button.pressed.emit(); board._process(.26)
	check(key(KEY_E) and c.requests==[["five_lure","alarm"]],"live E starts the fixed alarm before the all-clear")
	c.requests.clear()
	cells.alarm_on=true; c.public.five_day.done.bot=true
	c.lure.press_fixed()
	check(c.requests==[["five_lure","handoff_view"]],"a close tap carries a handoff intent, never a delayed toggle")
	release()

func run():
	root.content_scale_size=Vector2i(1440,900)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	await interruption()
	await mount(Vector2(1280,720),"D4-04",7,"room0")
	check(board.switches.room0.seen and board.takeover.visible and not board.robot_view.visible,"live takeover")
	var prep=c.public.five_day.world.preparation
	check(board.reading==[96,-1] and board.receiver.accessibility_name=="楼下警报 96%","one live speaker")
	prep.bot_alarm=true; c.public.spiderbot.battery=42.4; board._process(.1)
	check(board.reading==[96,43] and board.receiver.accessibility_name=="楼下警报 96%，机器狗警报 43%","overlap separates the two batteries")
	await photo("handover")
	c.public.spiderbot.battery=18.; board._process(.1)
	check(board.reading==[96,18],"a stationary wall reading does not freeze the moving source")
	prep.alarm_on=false; c.lure.update_switch(c.public.five_day); board._process(.1)
	check(board.receiver.accessibility_name=="机器狗警报 18%","cutting the house speaker only retires that source")
	prep.bot_alarm=false; board._process(.1)
	check(not board.receiver.visible,"no source, no alarm display")
	c.optical_archive.slider.value=0; board._process(.26)
	check(not board.takeover.visible and board.robot_view.visible and key(KEY_E)==false and c.requests.is_empty(),"recording cannot take over")
	c.optical_archive.resume_button.pressed.emit(); board._process(.26)
	check(c.lure.fixed_alarm_switch.is_visible_in_tree() and board.takeover.is_visible_in_tree() and key(KEY_E,true) and c.requests.is_empty(),"holding E cannot repeat a command while both controls are visible")
	check(key(KEY_E) and c.requests==[["spider","connect"]],"live relay")
	release()
	await mount(Vector2(1440,900),"D5-04",7,"entry")
	check(board.switches.entry.seen,"pressure observation")
	await photo("refuge")
	release()
	await mount(Vector2(1440,810),"D4-02",11,"elevator")
	board.overview.pressed.emit()
	board._process(.26)
	for i in 3: await process_frame
	check(board.mosaic.visible and not c.camera_feed.is_visible_in_tree() and board.tiles.size()==11 and c.opened.is_empty(),"overview cannot register or switch a live lens")
	check(board.tiles.entry.preview.image.texture==c.still and board.tiles.garage.preview.image.texture==null,"real optical sample only on connected tile")
	await photo("overview")
	board.overview.pressed.emit()
	check(not board.mosaic.visible and c.camera_feed.is_visible_in_tree() and c.channel=="elevator","closing overview keeps the original glass")
	board.widen.pressed.emit()
	check(not board.rail.visible and c.camera_feed.texture==c.still,"collapse only the channel bank")
	board.widen.pressed.emit()
	c.public.five_day.world.watch_link={"posts":{"1":"entry"}}
	board.update_console()
	check(not board.overview.visible and board.switches.entry.preview.image.texture==null,"assigned watch never exposes another raw thumbnail")
	c.public.five_day.world.erase("watch_link")
	board.update_console()
	for i in 3: await process_frame
	check(board.switches.entry.seen and key(KEY_9) and c.channel=="west","ninth key")
	board.switches.entry.grab_focus()
	for i in 3: await process_frame
	check(board.bank.get_parent().scroll_vertical==0 and board.switches.entry.has_focus(),"focus scroll")
	release()
	await mount(Vector2(1920,1080),"D4-02",1,"entry")
	c.public.five_day.world.preparation.backup_connected=false; board._process(.26)
	check(not board.power.visible and board.power.text.is_empty(),"uninstalled supply")
	release()
	print("LENS_BANK ",checks," checks ",failed," failures")
	quit(1 if failed else 0)
