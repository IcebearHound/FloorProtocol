extends SceneTree
## --headless --audio-driver Dummy --script res://dev/qa_player_hearing.gd
## Hold a mono level constant across each turn. Measure both channels of
## the actual mixer, not volume_db (which excludes distance and panning).
const Player=preload("res://scripts/player.gd")
const Car=preload("res://scripts/campaign/street_car.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Media=preload("res://scripts/campaign/five_day_media.gd")

class Room extends Node3D:
	var campaign
	var active=true
	var rides={"riders":{}}
	var game
	var players={}
	var root
	var c

var room=Room.new()
var p=Player.new()
var tap=AudioEffectCapture.new()
var failures=0

func _initialize(): run.call_deferred()

func check(ok: bool,label: String):
	if ok: return
	failures+=1
	push_error(label)

func probe() -> AudioStreamWAV:
	var pcm=PackedByteArray()
	pcm.resize(960)
	for i in 480: pcm.encode_s16(i*2,roundi(4000.*sin(TAU*i/48.)))
	var clip=AudioStreamWAV.new()
	clip.format=AudioStreamWAV.FORMAT_16_BITS; clip.mix_rate=48000
	clip.data=pcm; clip.loop_mode=AudioStreamWAV.LOOP_FORWARD; clip.loop_end=480
	return clip

func sample(yaw: float,offset: Vector3,pitch:=0.) -> Vector2:
	p.camera.transform=Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch),offset)
	await physics_frame
	await physics_frame
	tap.clear_buffer()
	var n=roundi(.12*AudioServer.get_mix_rate())
	var until=Time.get_ticks_msec()+4000
	while tap.get_frames_available()<2*n and Time.get_ticks_msec()<until: await process_frame
	if tap.get_frames_available()<2*n:
		check(false,"no mixer frames")
		return Vector2(-100.,-100.)
	tap.get_buffer(n) # discard the previous pan and filter ramp
	var power=Vector2.ZERO
	for frame in tap.get_buffer(n): power+=frame*frame
	check(power.x>0. and power.y>0.,"both stereo channels audible")
	return Vector2(linear_to_db(sqrt(power.x/n)),linear_to_db(sqrt(power.y/n)))

func run():
	Engine.max_fps=60
	root.audio_listener_enable_3d=true
	root.add_child(room); room.root=room; room.campaign=room
	room.game=room; room.players[room.multiplayer.get_unique_id()]=p
	p.game=room; p.local=true; room.add_child(p)
	p.set_process(false); p.set_physics_process(false); p.set_process_unhandled_input(false)
	p.camera=Camera3D.new(); p.add_child(p.camera); p.camera.make_current()
	p.hearing=Player.Hearing.new(); p.add_child(p.hearing)
	preload("res://scripts/sound.gd").ensure_buses()
	tap.buffer_length=1.
	var slot=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,tap)
	var media=Media.new(); media.setup(room)
	var speech=media.speech
	var voice=Voice.new(); voice.positional=true; room.add_child(voice)
	check(is_equal_approx(voice.player.panning_strength,speech.panning_strength),"actor and broadcast share pan")
	var head=Vector3.UP*1.64
	speech.global_position=head+Vector3(0.,-.65,-3.)
	speech.stream=probe(); speech.play()
	var front=await sample(0.,head)
	var back=await sample(PI,head,.68)
	var right=await sample(PI*.5,head)
	var left=await sample(-PI*.5,head)
	check(front.distance_to(back)<.35 and front.x> -60.,"equal front/back broadcast")
	check(right.y>right.x+.5 and left.x>left.y+.5 and right.y-right.x<2. and left.x-left.y<2.,"bounded stereo bearing")
	p.position.z=6.
	var far=await sample(0.,head)
	check(far.x<front.x-8.,"walking away still attenuates speech")
	print("HEARING_VOICE dB ",front,back,right,left,far)
	speech.stop(); p.position=Vector3.ZERO

	var car=Car.new(); car.car=true; car.model=Node3D.new(); room.add_child(car.model)
	for key in Car.LOOPS:
		var layer=AudioStreamPlayer3D.new(); car.model.add_child(layer)
		layer.position=Vector3(0.,.51,1.43); layer.unit_size=5.; layer.max_distance=49.
		layer.bus="SFX"; layer.stream=probe(); car.sound[key]=layer
	p.traversing=true
	var seat=Vector3(-.38,1.2,.2)
	room.rides.riders[p.peer_id]={"v":car,"cabin":{"eye":seat}}
	car.set_cabin_mix(true); car.loop("Low",1.,.15)
	var cabin=await sample(0.,seat)
	var chase=await sample(PI,Vector3(0.,3.,-7.),-.32)
	var dialogue=preload("res://scripts/campaign/dialogue_audio.gd").new()
	dialogue.c=room
	check(dialogue.audible({},{"available":true,"at":seat+Vector3.BACK*16.}),"boom cannot cut off an actor in earshot")
	check(not dialogue.audible({},{"available":true,"at":seat+Vector3.FORWARD*20.}),"boom cannot extend dialogue reach")
	var side=await sample(PI*.5,Vector3(5.,2.,0.))
	check(cabin.x> -60. and cabin.distance_to(chase)<.35 and cabin.distance_to(side)<.35,"steady engine through orbit and rear view")
	check(p.hearing.global_position.is_equal_approx(seat),"seat, not boom, owns distance")
	check(Player.Hearing.spatial_origin(p).is_equal_approx(seat),"effect culling stays at the seat across a camera orbit")
	print("HEARING_ENGINE dB ",cabin,chase,side)
	car.set_cabin_mix(false); p.traversing=false; room.rides.riders.clear()
	check(car.sound.Low.panning_strength>0.,"engine regains direction on exit")
	p.camera.position=head
	var observer=Camera3D.new(); room.add_child(observer)
	observer.position=Vector3(33.,1.64,-6.); observer.make_current()
	await physics_frame; await physics_frame
	check(not p.hearing.is_current(),"release to spectator camera")
	check(Player.Hearing.spatial_origin(p).is_equal_approx(observer.global_position),"effect culling follows the spectator relay")
	check(Player.Hearing.position_for(p).is_equal_approx(head),"a remote feed cannot extend physical dialogue reach")
	p.camera.make_current()
	await physics_frame; await physics_frame
	check(p.hearing.is_current() and p.hearing.global_position.is_equal_approx(head),"walking ear restored")
	check(Player.Hearing.spatial_origin(p).is_equal_approx(head),"effect range returns to the walking ear")
	AudioServer.remove_bus_effect(0,slot)
	media.restore(); room.free()
	print("PLAYER_HEARING failures=",failures)
	quit(1 if failures else 0)
