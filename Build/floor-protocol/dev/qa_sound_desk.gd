extends SceneTree
## Use --headless --audio-qa or Forward+ --desk-audio in an isolated user directory.
## Keep the graphical desk on the same background path as a player. Exercise the real boot,
## menu selection and Escape handlers, not a mock of the sound catalogue.
class Pointer extends "res://scripts/pointer_policy.gd":
	func owns_focus(): return true
	func _desktop_capture_allowed(): return false

var failures=0
var checks=0
var ui_events=[]
var room
var game

func _initialize(): run.call_deferred()

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		push_error(what)
		failures+=1

func physical(id: String,expected: String):
	var audio=game.sound
	var serial=audio.voice_serial
	ui_events.clear()
	room.choose(id,game.hud)
	var voices=audio.voices.filter(func(v): return v.get_meta("sfx_serial",0)>serial)
	check(voices.size()==1 and voices[0].stream==audio.samples[expected] and voices[0].bus=="SFX","wrong prop contact: "+id)
	check(ui_events.is_empty(),"generic click on top of "+id)
	room.choose(id,game.hud)
	check(audio.voice_serial==serial+1,"repeat during cooldown: "+id)

func run():
	var args=OS.get_cmdline_user_args()
	var desk="--desk-audio" in args and DisplayServer.get_name()!="headless"
	if (not desk and not "--audio-qa" in args) or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty(): quit(2); return
	root.unfocusable=true
	Engine.max_fps=90
	var boot=load("res://scenes/startup.tscn").instantiate()
	root.add_child(boot); current_scene=boot
	game=await boot.completed
	game.pointer=Pointer.new(); game.pointer.setup(game)
	room=game.menu_stage
	if desk:
		check(not game.campaign and not game.sound.samples.has("roomtone"),"desk buttons precede field streams")
		check(game.sound.samples.has_all(game.sound.DESK_CUES),"all physical prop cues at handoff")
	game.sound.ui_audio.cue_played.connect(func(key): ui_events.append(key))
	room.navigation.set_exploring(true)
	await create_timer(.85).timeout
	check(room.room_interactive(),"room is ready for input")
	var cache=load("res://scripts/prepared_interactions.gd")
	if "--prepared" in OS.get_cmdline_user_args():
		check(cache.available() and cache.hits>0,"menu used its prepared picking meshes")
	physical("cabinet","drawer_open")
	check(room.drawer_inspecting and room.props.drawer_open,"drawer opens")
	await create_timer(.75).timeout
	var cancel=InputEventAction.new(); cancel.action="pause"; cancel.pressed=true
	var serial=game.sound.voice_serial
	check(room.input(cancel) and not room.drawer_inspecting,"Escape closes drawer")
	check(game.sound.voice_serial==serial+1 and game.sound.voices.back().stream==game.sound.samples.drawer_close,"close drawer, not a door")
	room.finish_drawer_return()
	check(game.sound.voice_serial==serial+1,"snap to rest is silent")
	await create_timer(.75).timeout
	for key in ["mug","pen","desk","clock","lamp"]:
		var cue={"desk":"desk_knock","clock":"bell","lamp":"switch"}.get(key,"desk_"+key)
		physical(key,cue)
		await create_timer(.25).timeout
	room.choose("keys",game.hud)
	check(room.horror_audio.latch.playing and room.horror_audio.latch.stream.resource_path.ends_with("/latch.ogg"),"key rack uses the recorded chain")
	print("SOUND_DESK checks=",checks," failures=",failures," prepared_hits=",cache.hits)
	game.request_quit()
