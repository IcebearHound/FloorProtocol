extends "res://dev/qa_sound_room.gd"
## D1 renderer, isolated profile, --audio-driver Dummy and the same flags
## as qa_sound_room. A placed visitor, real actor and public projections.
func drill():
	await super.drill()
	game.set_physics_process(false); p.set_physics_process(false)
	c.set_physics_process(false)
	if c.panel.visible: c.close_panel()
	c.paused=false; game.ui_block=false; game.noise_cues=true
	var fx=game.sound
	# Manual presentation ticks keep a short cry measurable even on a slow GPU.
	fx.set_process(false)
	var w=c.five_day
	var side=p.camera.global_basis.x.slide(Vector3.UP).normalized()
	var here=p.global_position
	var key="fake_courier"
	w.spawn_actor(key,1,here-c.ORIGIN-side*2.2,"waiting")
	var row=c.model.data.five_day.world.actors[key]
	var actor=w.actor_node(key,row)
	c.public=c.model.public_view()
	fx._process(.02)
	check(not fx.enemies.cast.has(actor.get_instance_id()),"real neutral courier has no hostile cues")
	row.chasing=true; row.target=p.peer_id
	c.model.data.total_time+=.1
	c.public=c.model.public_view()
	fx._process(.1)
	if not check(not fx.voices.is_empty() and fx.voices.back().stream==fx.samples.enemy_borrower_find,"turning hostile speaks on the actual story bus"): return
	var voice=fx.voices.back()
	var ring=fx.bearings
	if not check(is_instance_valid(ring) and ring.marks.any(func(m):return m.icon==fx.Hearing.VOICE and ring.sector(m.dir)==4),"one sound to the listener's left"): return
	var stamp=fx.voice_serial
	actor.global_position=here+side*2.
	fx._process(.07)
	check(fx.voice_serial==stamp and voice.global_position.distance_to(actor.global_position+fx.EnemyVoices.HEIGHT)<.01,"the source follows the body without replay")
	check(not ring.marks.any(func(m):return m.icon==fx.Hearing.VOICE and ring.sector(m.dir)==0),"the indicator never tracks it to the other side")
	# Stop chasing, listen at the last footprint and leave the warning lane clear.
	row.listening=true
	c.model.data.total_time+=3.4
	c.public=c.model.public_view()
	actor.pursuit.present(c,actor,c.public.five_day.world.actors[key])
	fx.clock+=3.4; fx.enemies.update(fx)
	check(fx.voices.back().stream==fx.samples.step_scrape,"the visitor stops with a scrape")
	c.model.data.total_time+=.38; c.public=c.model.public_view()
	fx.clock+=.38; fx.enemies.update(fx)
	check(fx.voices.back().stream==fx.samples.enemy_borrower_breath,"the searching whisper follows the scrape")
	row.erase("listening")
	var now=float(c.model.data.total_time)
	row.tell={"phase":"windup","id":p.peer_id,"end":now+actor.pursuit.TELL}
	c.public=c.model.public_view()
	actor.pursuit.present(c,actor,c.public.five_day.world.actors[key])
	fx._process(.05)
	check(fx.voices.any(func(v):return v.stream==fx.samples.attack_breath) and fx.voices.back().stream==fx.samples.enemy_borrower_strike,"attack breath and monster cry coexist")
	var end_stamp=fx.voice_serial
	actor.pursuit.present(c,actor,c.public.five_day.world.actors[key])
	fx._process(.05)
	check(fx.voice_serial==end_stamp,"no retrigger on a held story snapshot")
	row.phase="left"; row.chasing=false; row.erase("tell")
	c.public=c.model.public_view(); actor.hide()
	fx._process(.05)
	check(fx.enemies.attached.is_empty(),"a departed visitor has no lingering emitter")
	print("ENEMY_ROOM checks=",floor_test.checks.size()," failures=",floor_test.failed)
