extends "res://dev/qa_five_day_world.gd"
## Rendered fault injection, independent of the continuous player route.
## Captures a second character entering the camera field between two samples.
var u
var watch

func expose(ticks: int):
	for i in ticks:
		c.model.data.total_time+=.1
		u.repair.tick(.1)
		c.public=c.model.public_view()
		watch.visuals()
		await RenderingServer.frame_post_draw
		await process_frame

func optics():
	var p=game.local_player
	p.position=c.ORIGIN+u.repair.BENCH+Vector3(-.47,.04,-1.05)
	await frames()
	watch.open(); await expose(1)
	check(is_instance_valid(watch.viewport) and not watch.feed.texture and not watch.face.online,"no picture without power")
	if not is_instance_valid(watch.viewport): return
	var s=u.repair.state()
	s.selected=u.repair.expected(c.model.data)
	s.plate_seen=2.; s.inserted=true; s.call_sent=true
	u.state().metro_power=true
	await expose(18)
	check(not watch.feed.texture and not watch.frames.is_empty(),"restoration waits for new optics")
	await expose(11)
	check(watch.feed.texture!=null and watch.face.age>=2. and not watch.face.silhouette and not watch.face.latched,"old empty approach, live unlatched mechanism")
	game.roster[2]=game.roster[1].duplicate(true)
	game._spawn_player(2)
	var actor=game.players[2]
	actor.set_physics_process(false)
	var at=float(c.public.total_time)
	actor.position=c.ORIGIN+u.well.CENTER+Vector3(0,.04,1.3)
	await frames(); await expose(12)
	check(s.surface_people>0 and watch.frames.any(func(frame): return frame.seen),"the second body actually crosses the optical field")
	check(watch.displayed_at<=at and not watch.face.silhouette,"no advance warning over earlier footage")
	await expose(17)
	check(watch.displayed_at>at and watch.face.silhouette and watch.feed.texture!=null,"arrival and footage reach the viewer together")
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not out.is_empty(): root.get_texture().get_image().save_webp(out.path_join("arrival.webp"),true,.98)
	actor.position+=Vector3(0,0,9)
	await frames(); await expose(10)
	check(s.surface_people==0 and watch.face.silhouette,"departure also respects the delay")
	check(watch.frames.size()<=6,"only pending exposures remain queued")
	u.state().metro_power=false
	await expose(1)
	check(not watch.feed.texture and not watch.face.silhouette and watch.frames.is_empty(),"power loss drops exposures and sightings")
	u.state().metro_power=true
	await expose(8)
	check(not watch.feed.texture and not watch.face.silhouette,"no stale exposure after re-power")
	var token=c.member_tokens[1]
	c.member_tokens[1]="test-replacement"
	await expose(1)
	check(not c.panel.visible and not is_instance_valid(watch.viewport),"a new identity cannot inherit a viewer")
	c.member_tokens[1]=token
	await approach("bypass_indicator")
	watch.open(); await expose(27)
	check(is_instance_valid(watch.feed) and watch.feed.texture!=null,"home station has its own fresh delayed image")
	p.position+=Vector3(0,0,5)
	await expose(1)
	check(not c.panel.visible and not is_instance_valid(watch.viewport),"walking away closes the optical channel")

func ticket():
	var r=u.repair
	c.public.five_day.world.well_repair.latched=true
	r.visuals()
	await create_timer(.45).timeout
	check(r.paper.is_visible_in_tree() and r.paper_text.text==c.public.five_day.codes.section,"rubbing is stamped with current section")
	check(r.paper.global_position.distance_to(c.targets.five_well_rubbing.global_position)<.035,"paper feeds down to the actual pickup")
	var out=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if not out.is_empty():
		var viewport=SubViewport.new(); viewport.size=Vector2i(640,400)
		viewport.world_3d=game.get_world_3d(); root.add_child(viewport)
		var inspection=Camera3D.new(); viewport.add_child(inspection)
		inspection.global_position=r.paper.global_position+Vector3(0,.045,-.32)
		inspection.look_at(r.paper.global_position); inspection.current=true
		inspection.environment=c.environment; inspection.near=.015
		viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		viewport.get_texture().get_image().save_webp(out.path_join("section.webp"),true,.98)
		viewport.queue_free()
	c.public.five_day.items.plate_rubbing=true
	r.visuals()
	check(not r.paper.visible,"taking the print removes its physical twin")

func receipts():
	# Isolate the ordinary inventory card from actual E pickup. Only the
	# explicit stow on the moving guide may bypass the take-out question.
	var intro=c.item_intro
	var world=c.public.five_day.world
	var p=game.local_player
	world.well_tools={"mode":"taken","holder":1,"token":c.member_tokens[1]}
	world.well_repair={"selected":1,"holder":1,"inserted":false}
	var stowed={"key":"well_toolbox","count":1,"stowed":true}
	intro.pending=[stowed]; intro.tick()
	check(intro.recent.has("well_toolbox") and not c.panel.visible,"deliberately packed case uses a passive receipt")
	var normal={"key":"well_toolbox","count":1}
	var part={"key":"well_bypass","count":1}
	check(intro.first_primary([normal])=="well_toolbox","ordinary case handoff can still offer take-out")
	check(intro.first_primary([stowed,part])=="well_bypass","a packed case does not swallow a separate active choice")
	intro.pending=[normal,part]; intro.tick()
	check(c.panel.visible and intro.current.get("entries",[]).size()==2,"ordinary bundle keeps the two real item choices")
	if not c.panel.visible: return
	intro.select_item("well_bypass")
	check(not intro.equip.disabled and intro.equip.name=="TakeOut_well_bypass","owned module exposes the inventory action")
	var previous=p.inventory.equipped
	world.well_repair.holder=2
	intro.equip.pressed.emit()
	check(c.panel.visible and p.inventory.equipped==previous,"holder transfer invalidates the open action")
	world.well_repair.holder=1; world.well_repair.inserted=true
	check(not intro.can_take("well_bypass"),"seated module cannot be withdrawn through a receipt")
	c.close_panel()

func run():
	root.unfocusable=true
	game=load("res://scenes/main.tscn").instantiate(); root.add_child(game); await frames()
	c=game.campaign; c.model.save_path="user://qa-well-signal.json"
	await game.campaign_loading.begin(false); await frames()
	game.set_process(false); game.set_physics_process(false)
	c.set_process(false); game.local_player.set_physics_process(false)
	c.paused=false; c.failure=false
	c.State.FiveDay.enter(c.model,"D5-03")
	c.five_day.initialize_event()
	c.public=c.model.public_view()
	c.five_day.update_visuals(0)
	u=c.five_day.underground; watch=u.watch
	await frames()
	await optics()
	await ticket()
	receipts()
	c.active=false
	print("WELL_SIGNAL ",checks," checks ",failures.size()," failures")
	game.return_menu(); game.queue_free(); await frames()
	quit(0 if failures.is_empty() else 1)
