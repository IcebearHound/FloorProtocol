extends SceneTree
## Run --headless --script res://dev/qa_street_rain_audio.gd
## Use the district's actual roof collisions and a translated map origin.
const Weather=preload("res://scripts/campaign/street_weather.gd")
const ROAD=Vector3(-13,0,-53)
const LAWN=Vector3(-20.75,.04,-32.75)
const WALL=Vector3(-20,.03,-24)
const EAVE=Vector3(-19,.03,-24)
const ROOM=Vector3(-8,.51,-20)
var map: Node3D
var map_kind="home"
var failure=false
var game={"graphics_quality":1,"local_player":Node3D.new()}
var weather=Weather.new()
var failed=false

func _initialize(): call_deferred("run")

func check(ok: bool,label: String):
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed=true

func level(at: Vector3,ticks=210) -> float:
	game.local_player.global_position=map.to_global(at)
	for i in ticks: weather._physics_process(1./60.)
	return weather.patter.volume_db

func run():
	map=load("res://scenes/neighborhood/huaiyin_v6.scn").instantiate()
	map.position=Vector3(1500,30,1500)
	root.add_child(map)
	root.add_child(game.local_player)
	weather.mount(self)
	await physics_frame
	await physics_frame
	AudioServer.add_bus()
	var bus=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"SFX")
	var air=ShaderMaterial.new()
	var lights={"road":[],"garden":[]}
	weather.set_front(air,lights,Weather.FRONT["D1-05"],.7)
	var voice=weather.patter
	var playback=voice.get_stream_playback()
	var road=level(ROAD)
	check(voice.playing and voice.stream.loop and road< -24. and road> -30.,"moderate street rain starts quietly")
	check(absf(level(LAWN)-road)<.2 and absf(level(WALL)-road)<1.1,"lawn and open sky beside A02 keep the street ambience")
	var edge=level(EAVE)
	var room=level(ROOM)
	check(room>road-7. and room<edge-.5 and edge<road-.5,"eaves soften the sound, with rain still audible indoors")
	var first=level(LAWN,12)
	check(first>room and first<road-2. and absf(level(LAWN)-road)<.2,"leaving cover fades back up")
	check(level(ROOM,12)>room+2. and absf(level(ROOM)-room)<.2,"entering cover fades down")
	weather.set_front(air,lights,Weather.FRONT["D2-04"],1.)
	var heavy=level(LAWN)
	check(heavy>road and heavy<=-23. and playback==voice.get_stream_playback(),"heavier rain keeps the same bounded loop")
	print("RAIN_DB road=",road," eave=",edge," room=",room," heavy=",heavy)
	var tap=AudioEffectCapture.new()
	tap.buffer_length=1.
	AudioServer.add_bus_effect(bus,tap)
	var end=Time.get_ticks_msec()+3000
	while tap.get_frames_available()<AudioServer.get_mix_rate()*.35 and Time.get_ticks_msec()<end:
		await physics_frame
	var frames=tap.get_buffer(tap.get_frames_available())
	var peak=0.
	for frame in frames: peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	check(frames.size()>1000 and peak>.001 and peak<.09,"the SFX bus mixes audible rain on the lawn with headroom")
	check(level(Vector3(-10,-6,-76))< -69. and level(ROAD)> -24.,"underground silence and street recovery")
	failure=true
	check(level(ROAD)< -69.,"failure silences the loop")
	weather.set_front(air,lights,Vector2.ZERO,0.)
	check(not voice.playing and not weather.is_physics_processing(),"dry weather stops playback and roof probes")
	AudioServer.remove_bus(bus)
	game.local_player.queue_free(); map.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
