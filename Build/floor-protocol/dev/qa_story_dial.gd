extends "./qa_home_lighting.gd"
## Use a fresh user directory. --script res://dev/qa_story_dial.gd -- --development --five-day-dev
const Clock=preload("res://scripts/campaign/phone_clock.gd")
const Rules=preload("res://scripts/campaign/five_day_rules.gd")

func snapshot(event: String,day: int,history: Array=[]) -> Dictionary:
	return {"stage":"home","day":day,"five_day":{"version":Rules.VERSION,"event":event,"history":history,"done":{},"codes":{}}}

func check_edges():
	var dial=Clock.new()
	var meal=snapshot("D3-03",3,["D3-02"])
	dial.observe(meal)
	check(not dial.moving and dial.minute_now()==1020,"joining mid-story starts at the saved minute")
	meal.five_day.done.share=true
	dial.observe(meal)
	dial.advance(.55)
	var at=dial.shown
	meal.five_day.done.pack=true
	dial.observe(meal)
	check(dial.moving and dial.shown==at and dial.minute_now()>1020 and dial.minute_now()<1138,"packing does not restart the sunset after standing")
	dial.advance(3.)
	check(dial.minute_now()==1139 and not dial.moving,"small correction lands on the committed minute")
	dial.observe(snapshot("D5-05",5))
	var next=snapshot("D5-06",6,["D5-05"])
	dial.observe(next)
	dial.advance(.45)
	check(dial.shown/1440==6 and dial.minute_now()<32 and dial.night_now(next),"the date turns at midnight, without showing a second noon")
	dial.observe(snapshot("D1-05",1))
	check(not dial.moving and dial.minute_now()==1140,"rewind cancels a live sweep")
	dial.observe(snapshot("D2-01",2,["D1-05"]))
	check(not dial.moving and dial.minute_now()==480,"the existing sleep shot owns the night")

func check_heading():
	var gauge=preload("res://scripts/campaign/field_instrument.gd").new()
	var bar=HBoxContainer.new()
	bar.size.x=253.
	root.add_child(bar)
	var heading=Label.new()
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.add_child(heading)
	var title=Label.new()
	title.add_theme_font_override("font",gauge.TYPE)
	title.add_theme_font_size_override("font_size",17)
	bar.add_child(title)
	var dial=Clock.new()
	var data=snapshot("D1-01",1)
	dial.observe(data)
	var chapter={"title":title,"field_heading":heading,"field_reason":heading,"objective":heading,"task_progress":heading,"public":data,"home_lighting":{"dial":dial},"phone_power":null}
	gauge.context(chapter,true,false,{},true)
	var stops=[]
	for time in ["08:00","11:11","17:19","18:00","19:00"]:
		title.text="DAY 01    "+time
		await process_frame
		stops.append(title.position.x)
	check(stops.min()==stops.max(),"the changing digits do not move DAY or resize the heading")
	gauge.via.free()
	gauge.scale_bar.free()
	gauge.free()
	bar.free()

func finish(event: String,task: String):
	# Set the prerequisites, then let the real task and event paths commit.
	var f=c.model.data.five_day
	for row in Rules.current(c.model.data).tasks:
		if row.id!=task: f.done[row.id]=true
	var station=Rules.find_task(c.model.data,task).station
	var result=Rules.act(c.model,event,task,{"id":1,"station":station,"online":[1]})
	check(result.ok and f.event!=event,event+"/"+task+" advances the story")
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.update_stage()

func capture(tag: String):
	if DisplayServer.get_name()=="headless" or output.is_empty(): return
	for i in 3: await process_frame
	draw()
	root.get_texture().get_image().save_png(output.path_join(tag+".png"))

func run():
	check_edges()
	root.unfocusable=true
	root.mode=Window.MODE_MINIMIZED
	await check_heading()
	if "--dial-only" in OS.get_cmdline_user_args():
		quit(0 if failures.is_empty() else 1)
		return
	process_frame.connect(draw)
	root.size=Vector2i(1280,800)
	output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames()
	game.pointer=load("res://dev/pointer_benchmark_input.gd").new()
	game.pointer.setup(game)
	c=game.campaign
	c.model.save_path="user://qa-story-dial.json"
	await game.campaign_loading.begin(false)
	await frames()
	game.set_process(false)
	game.set_physics_process(false)
	c.set_process(false)
	p=game.local_player
	p.set_physics_process(false)
	c.close_panel()
	c.actions.finish(true)
	var lighting=c.home_lighting
	var dial=lighting.dial
	var phone=c.handbook.phone
	var room=lighting.memory
	var sky=c.neighborhood_environment
	var sun=c.map.get_node("Sun")
	finish("D1-01","close")
	check(dial.moving and phone.time_text()=="08:00" and phone.story_time()=="11:00","departure keeps the visible dial at 08:00 but commits 11:00")
	var before=dial.duration
	c._process(before*.5)
	check(c.title.text.ends_with("09:30") and c.instrument.minutes==570 and phone.time_text()=="09:30" and room.kitchen.text=="09:30" and sky.last_minute==570,"HUD, phone, room and sun share the halfway minute")
	check(c.public.five_day.messages.back().time=="11:02" and c.public.five_day.event=="D1-02" and not game.ui_block,"the next objective and original message are live during the sweep")
	c.paused=true
	c._process(.5)
	c.paused=false
	check(dial.minute_now()==570,"pause does not consume the transition")
	c._process(before*.5)
	check(not dial.moving and phone.time_text()=="11:00","settles without overshooting")
	Rules.enter(c.model,"D1-04")
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.update_stage()
	check(not dial.moving and sky.last_minute==1020,"direct entry skips the sweep")
	p.avatar.hide()
	p.camera.global_position=c.ORIGIN+Vector3(-131.3,1.72,-53.02)
	p.camera.look_at(c.ORIGIN+Vector3(-105.3,3.72,-53.02))
	p.camera.current=true
	c.refresh_objective_hud()
	await capture("before")
	var start_energy=c.environment.ambient_light_energy
	finish("D1-04","checkout")
	check(sky.last_minute==1020 and is_equal_approx(start_energy,c.environment.ambient_light_energy) and not room.kitchen.visible,"blackout cuts power without a one-frame jump to the night sky")
	var last=dial.shown
	var monotone=true
	for i in range(1,41):
		c._process(dial.duration/40.)
		monotone=monotone and dial.shown>=last and sky.last_minute==dial.minute_now() and phone.time_text()==room.kitchen.text
		last=dial.shown
		if i==20:
			check(dial.minute_now()==1080 and is_zero_approx(sun.light_energy) and is_equal_approx(sky.weather.rain,.265),"at 18:00 the sun yields to the moon and the rain is halfway in")
		if i in [10,20,30,40]: await capture("dusk-%02d"%i)
	check(monotone and not dial.moving and sky.last_minute==1140 and sky.last_night and sun.light_energy>0. and sun.light_energy<.1 and is_equal_approx(sky.weather.rain,.53),"every rendered minute advances together to the original wet 19:00")
	print("STORY_DIAL checks=",checks," failures=",failures," morning=",before," dusk=",dial.duration)
	game.return_menu()
	await game.campaign_loading.drain_requests()
	await process_frame
	await physics_frame
	game.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)
