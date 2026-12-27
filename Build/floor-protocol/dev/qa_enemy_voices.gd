extends SceneTree
## --headless --audio-driver Dummy --script res://dev/qa_enemy_voices.gd -- --audio-qa
## Public pose fixtures, production bank, rain signals, cupboard and SFX mixer.
const Sound=preload("res://scripts/sound.gd")
const Cast=preload("res://scripts/enemy_voices.gd")
const Hearing=preload("res://scripts/nearby_sounds.gd")
const Rain=preload("res://scripts/campaign/rain_stage.gd")
const Attic=preload("res://scripts/campaign/ceiling_listener.gd")

class Listener extends Node3D:
	var peer_id=7
	var camera=Camera3D.new()
	var hide_cabinet={"phase":"inside","key":"test"}

class Contact extends "res://scripts/encounters.gd":
	func select_target(_m): return game.local_player
	func visible_to(_m,_p) -> bool: return true

class Room extends Node3D:
	var players={}
	var nav_ready=true
	var lockers=self
	func review(_key,_at,_dt,_still,_target): return {}
	func broadcast_sound(key,at): sound.spatial(key,at)
	var local_player=Listener.new()
	var sound=Sound.new()
	var occluded=false
	var campaign_loading={"busy":false}
	var phase="playing"
	var noise_cues=false
	var campaign: Node
	var monsters={"views":{}}
	var world={}
	var state={"elapsed":0.,"monsters":[],"rules":[]}
	var monitoring=preload("res://scripts/monitor_system.gd").new()
	func clear_line(_a,_b): return not occluded

class Chapter extends Node:
	var game
	var active=true
	var paused=false
	var failure=false
	var five_day={"actors":{}}
	var public={"total_time":0.,"stage":"home","five_day":{"version":Cast.Chapter.VERSION,"world":{"actors":{}}}}

var room=Room.new()
var fx=room.sound
var c=Chapter.new()
var failures=0
var checks=0

func _initialize(): call_deferred("run")

func check(ok: bool,why: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func body(x: float) -> Node3D:
	var node=Node3D.new()
	room.add_child(node)
	node.position=Vector3(x,0,-1.)
	return node

func advance(dt: float,sim: bool=true):
	fx.clock+=dt
	if sim:
		c.public.total_time+=dt
		room.state.elapsed+=dt
	fx.enemies.update(fx)

func playing(code: String) -> bool:
	return fx.voices.any(func(p): return p.playing and p.get_meta("sfx_key")=="enemy_"+code and p.stream==fx.samples["enemy_"+code] and p.bus=="SFX")

func stop():
	for p in fx.voices.duplicate():
		p.stop()
		fx.finish_effect_voice(p)

func catalogue():
	var files=Cast.paths()
	var seen={}
	for key in files:
		var clip=fx.samples.get(key)
		check(clip is AudioStreamWAV and not clip.stereo and clip.mix_rate==48000 and clip.loop_mode==AudioStreamWAV.LOOP_DISABLED and clip.resource_path==files[key] and not seen.has(clip),"one mono voice: "+key)
		seen[clip]=true
		check(Hearing.kind(key)==Hearing.VOICE and clip.get_length()>.26 and clip.get_length()<2.3,"cue bounds: "+key)
	for code in ["brute_strike","keeper_rush","attic_dart","umbrella_draw"]:
		check(Sound.effect_priority("enemy_"+code)==2,"protect "+code)
	check(fx.samples.enemy_umbrella_draw.get_length()/.966<.86 and fx.samples.enemy_keeper_listen.get_length()<1.,"leave time to react before the rush / listen to the bell")

func residents():
	var rows=c.public.five_day.world.actors
	var actors=c.five_day.actors
	var actor=body(-3.)
	actors.aunt=actor
	var row={"phase":"waiting","chasing":false,"target":7}
	rows.aunt=row
	advance(2.)
	check(fx.voices.is_empty(),"no spoilers from neutral visitors")
	row.chasing=true
	room.campaign_loading.busy=true
	advance(.1)
	check(fx.voices.is_empty(),"a live snapshot during load does not give the actor away")
	room.campaign_loading.busy=false
	advance(.1)
	check(playing("visitor_find"),"resident turns hostile")
	var count=fx.voice_serial
	advance(14.,false)
	check(fx.voice_serial==count,"do not repeat the last packet")
	actor.position=Vector3(3,0,-1)
	advance(.15)
	check(fx.voices.back().global_position.is_equal_approx(actor.global_position+Cast.HEIGHT),"the sound moves with the visitor")
	room.occluded=true
	row.listening=true; advance(.2)
	check(fx.voice_serial==count,"shoe scrape first")
	advance(.38)
	check(playing("visitor_breath") and not playing("visitor_find"),"one mouth, one searching whisper")
	check(fx.voices.back().volume_db< -20.,"a wall softens the whisper")
	room.occluded=false
	row.tell={"phase":"windup","id":7,"end":c.public.total_time+.58}
	advance(.1)
	check(playing("visitor_strike"),"danger can interrupt a breath")
	count=fx.voice_serial
	advance(.03); advance(.09)
	check(count==fx.voice_serial,"no second windup on interpolation")
	row.phase="left"; actor.hide()
	advance(.01)
	check(fx.enemies.attached.is_empty(),"departed visitor goes silent")
	rows.clear(); actors.clear()
	for key in ["group_1","group_2","fake_courier"]:
		actors[key]=body(4. if key=="fake_courier" else 1.)
		rows[key]={"phase":"entering","target":7 if key=="fake_courier" else 1,"chasing":true}
	count=fx.voice_serial; advance(4.)
	check(fx.voice_serial==count+1 and playing("borrower_find"),"one foreground pursuit, local target first")
	c.paused=true; advance(.1)
	check(fx.voices.is_empty(),"no voices in pause")
	c.paused=false
	rows.clear(); actors.clear()
	actors.alley_figure=body(2.)
	rows.alley_figure={"phase":"pursuit","target":7,"chasing":false}
	advance(5.)
	check(playing("alley_find"),"alley has its own pursuit phase")
	rows.clear(); actors.clear(); stop()
	var distant=body(26.)
	actors.far=distant
	rows.far={"phase":"waiting","chasing":true}
	count=fx.voice_serial; advance(5.)
	distant.position.x=1.; advance(.05)
	check(fx.voice_serial==count,"no out-of-range or queued call")
	rows.clear(); actors.clear()

func windups():
	# Only sight and the target are fixed. The host enters its actual
	# windup, with separate warnings for uniform and classic attackers.
	var duel=Contact.new(); duel.game=room
	var s=room.state; s.monster_rotation_at=1000.
	var at=Vector3(0,0,-1.2)
	for uniform in [false,true]:
		s.campaign_mode=uniform
		for kind in ["brute","listener","stalker","watcher","borrower"]:
			var m={"kind":kind,"mode":"walk","pos":at,"target":7,"serial":1,"disguise_target":7}
			s.monsters=[m]
			duel.tick(.016)
			var key="enemy_brute_draw" if kind=="brute" else "enemy_"+kind+"_strike"
			if uniform and kind!="borrower": key="porter_"+kind
			check(m.mode=="windup" and fx.voices.size()==1 and fx.voices.back().stream==fx.samples[key],"one committed warning: "+key)
			stop()
	duel.free()

func ward():
	c.active=false
	var s=room.state
	windups()
	var v=body(-3.)
	room.monsters.views["0"]=v
	var m={"mode":"walk","kind":"listener","home":0,"serial":2,"target":0}
	s.monsters=[m]
	s.campaign_mode=true
	s.elapsed=10.
	advance(.1); advance(1.4)
	check(playing("listener_breath"),"the patrol clicks before contact")
	m.mode="run"; m.target=7; advance(.3)
	check(playing("listener_find"),"an acquisition cuts in")
	m.mode="windup"; advance(.3)
	var count=fx.voice_serial
	advance(.2)
	check(count==fx.voice_serial,"no extra layers over the uniform tell")
	m.mode="attack"; advance(.15)
	check(playing("listener_strike"),"uniform melee follows its tell")
	stop()
	m.kind="brute"; m.serial=3; m.mode="charge"; advance(.5)
	check(playing("brute_strike"),"rotation starts a different throat")
	var roar=fx.voices.back()
	for i in 24: fx.spatial("step_scrape",v.position)
	check(roar.playing and roar.stream==fx.samples.enemy_brute_strike,"feet cannot steal the charge")
	stop()
	s.campaign_mode=false
	s.rules=["bell"]; s.elapsed=40.
	m.kind="watcher"; m.mode="run"
	advance(.5)
	check(fx.voices.is_empty(),"respect the second bell")
	s.rules=[]
	m.kind="borrower"; m.mode="run"; advance(7.)
	check(fx.voices.is_empty(),"do not reveal the borrowed face")
	m.kind="watcher"; m.serial=4; advance(3.)
	check(playing("watcher_find"),"watcher tracks light")
	stop()
	s.monsters=[]; advance(3.5)
	room.world.mimic=body(1.)
	s.mimic_active=true; s.mimic_started=s.elapsed-5.; s.mimic_watched=true
	advance(.1); advance(.52)
	check(fx.voices.is_empty(),"a cloaked mimic stays hidden")
	s.mimic_reveal_until=s.elapsed+6.
	advance(.1); advance(.46)
	check(playing("gaze_breath"),"a revealed mimic answers eye contact")
	s.grip={7:.1}; advance(.1)
	check(playing("gaze_strike"),"close grip")
	room.phase="menu"; advance(.1)
	check(fx.voices.is_empty() and fx.enemies.cast.is_empty(),"clean return to menu")
	room.phase="playing"; c.active=true

func weather():
	var rain=Rain.new()
	room.add_child(rain); rain.c=c
	rain.coat=Rain.Keeper.new(); rain.add_child(rain.coat)
	rain.coat.head=Node3D.new(); rain.coat.add_child(rain.coat.head)
	rain.coat.head.position=Cast.HEIGHT
	rain.coat.chime=MeshInstance3D.new(); rain.coat.add_child(rain.coat.chime)
	rain.coat.position=Vector3(-2,0,-3)
	rain.bronze=AudioStreamPlayer3D.new(); rain.bronze.bus="SFX"
	rain.bronze.stream=Rain.BELL; rain.add_child(rain.bronze)
	rain.mode="held"; rain.signal_mode({})
	check(playing("umbrella_hold"),"the gaze catches a breath")
	rain.mode="snatch"; rain.signal_mode({})
	check(playing("umbrella_draw") and not playing("umbrella_hold"),"red umbrella windup")
	rain.mode="rush"; rain.signal_mode({})
	rain.coat.position.x=2.; advance(.05)
	check(playing("umbrella_rush") and fx.voices.back().global_position==rain.coat.head.global_position,"roar stays at the moving hood")
	rain.white=true; rain.mode="call"; rain.signal_mode({})
	check(rain.bronze.playing and rain.bronze.stream==Rain.BELL,"the real bell remains independent")
	rain.mode="listen"; rain.signal_mode({})
	check(playing("keeper_listen"),"the white hood listens")
	rain.mode="snatch"; rain.signal_mode({})
	check(fx.voices.back().stream==fx.samples.porter_stalker,"keep the white coat warning")
	rain.mode="rush"; rain.signal_mode({})
	check(playing("keeper_rush"),"white coat charge")
	rain.free(); advance(.1)
	check(fx.enemies.attached.is_empty(),"no emitter follows a freed coat")
	stop()
	var attic=Attic.new(); room.add_child(attic); attic.set_process(false)
	attic.puppet=Attic.Puppet.new(); attic.add_child(attic.puppet)
	attic.c=c; attic.gap="test"; attic.anchor=Transform3D(Basis(),Vector3(1,1.5,-1))
	attic.before=4.02; attic.age=4.05; attic.slit(room.local_player)
	check(playing("attic_slit") and fx.voices.back().global_position==attic.anchor.origin,"a whisper at the cabinet seam")
	attic.free()
	stop()

func sample(tap: AudioEffectCapture,seconds: float) -> Vector2:
	var end=Time.get_ticks_msec()+4000
	while tap.get_frames_available()<AudioServer.get_mix_rate()*seconds and Time.get_ticks_msec()<end:
		await process_frame
	var frames=tap.get_buffer(tap.get_frames_available())
	var power=Vector2.ZERO
	var peak=0.
	for f in frames:
		power+=f*f
		peak=maxf(peak,maxf(absf(f.x),absf(f.y)))
	check(frames.size()>1000 and tap.get_discarded_frames()==0 and peak<.97,"unclipped, complete mixer output")
	return power/maxi(1,frames.size())

func motion():
	var tap=AudioEffectCapture.new()
	tap.buffer_length=3.
	var bus=AudioServer.get_bus_index("SFX")
	var slot=AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus,tap)
	await sample(tap,.1)
	var source=body(-2.6)
	fx.spatial("enemy_brute_strike",source.global_position+Cast.HEIGHT,-9.,source)
	var left=await sample(tap,.32)
	source.position.x=2.6; advance(.25)
	await sample(tap,.09)
	var right=await sample(tap,.28)
	AudioServer.remove_bus_effect(bus,slot)
	check(left.x>.000001 and left.x>left.y*1.75 and right.y>.000001 and right.y>right.x*1.75,"real left to right motion across the listener")
	print("ENEMY_MIX channel power left=",left," right=",right)
	stop()

func behind_the_deck():
	# Play the actual first line, not pink noise. A stereo fold-down of the
	# voice must not replace the close warning behind the right shoulder.
	var deck=preload("res://scripts/shift_recorder.gd").new()
	deck.install(c)
	var taps={}
	for name in ["Master","Voice","SFX"]:
		var bus=AudioServer.get_bus_index(name)
		var tap=AudioEffectCapture.new()
		tap.buffer_length=3.
		AudioServer.add_bus_effect(bus,tap)
		taps[name]=tap
	var source=body(1.65)
	source.position.z=1.2
	deck.load_side(0,true)
	deck.locate(.35)
	fx.spatial("enemy_listener_strike",source.global_position+Cast.HEIGHT,-10.,source)
	var both=await sample(taps.Master,.54)
	var speech=await sample(taps.Voice,.48)
	var behind=await sample(taps.SFX,.48)
	check(deck.voice.playing and speech.x>.0001 and speech.x>speech.y*.99 and speech.y>speech.x*.99,"original speech stays centered during the attack")
	check(behind.y>behind.x*1.75 and behind.y>speech.y*.0125,"near strike still carries direction over the recording")
	check(both.y>both.x and both.x>speech.x*.5,"the two signals reach the listener together")
	print("DECK_MIX original=",speech," strike=",behind," master=",both)
	for name in taps:
		var bus=AudioServer.get_bus_index(name)
		AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	deck.free()
	stop()

func run():
	Engine.max_fps=60
	root.audio_listener_enable_3d=true
	root.add_child(room)
	room.campaign=c; c.game=room; room.add_child(c)
	room.monitoring.game=room
	var p=room.local_player
	room.add_child(p); p.add_child(p.camera); p.camera.make_current()
	var ear=AudioListener3D.new(); p.add_child(ear); ear.position=Cast.HEIGHT; ear.make_current()
	fx.game=room; room.add_child(fx); fx.set_process(false)
	if not is_instance_valid(fx.drone): check(false,"pass -- --audio-qa")
	else:
		fx.drone.stop()
		catalogue()
		residents()
		ward()
		weather()
		await motion()
		await behind_the_deck()
	room.monitoring.free()
	room.free()
	await process_frame
	print("ENEMY_VOICES checks=",checks," failures=",failures)
	quit(1 if failures else 0)
