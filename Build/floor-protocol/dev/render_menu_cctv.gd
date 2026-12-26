extends SceneTree
## Render the existing authored CCTV once, not while a player switches clips.
class FilmSound:
	extends Node
	func effect(key: String,volume: float=-15,pitch: float=1.0):
		var voice=AudioStreamPlayer.new(); add_child(voice)
		voice.stream=load("res://assets/audio/click.wav" if key=="locker_tap" else "res://assets/library/sfx/004.wav")
		voice.volume_db=volume; voice.pitch_scale=pitch; voice.finished.connect(voice.queue_free); voice.play()
var monitor
var sound
var stamp: Label
var clock=0.0
func _init():
	# MovieWriter chooses its aspect before _initialize(). The 16:10 game
	# setting otherwise crops "CAM 01" off the left edge of this 16:9 film
	# even when --resolution is passed. Apply only in this recording process.
	if not Engine.get_write_movie_path().is_empty():
		ProjectSettings.set_setting("display/window/size/window_width_override",960)
		ProjectSettings.set_setting("display/window/size/window_height_override",540)

func _initialize():
	root.content_scale_size=Vector2i(960,540)
	root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size=Vector2i(960,540)
	call_deferred("start")
func start():
	root.size=Vector2i(960,540)
	monitor=preload("res://scripts/campaign/repair_surveillance_cg.gd").new()
	monitor.view=SubViewport.new(); monitor.view.size=Vector2i(960,540); monitor.view.own_world_3d=true; monitor.view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(monitor.view); monitor.build_scene()
	var image=TextureRect.new(); image.texture=monitor.view.get_texture(); image.size=Vector2(960,540); root.add_child(image)
	monitor.material=ShaderMaterial.new(); monitor.material.shader=preload("res://shaders/repair_surveillance.gdshader"); image.material=monitor.material
	stamp=Label.new(); stamp.position=Vector2(18,12); stamp.add_theme_font_size_override("font_size",18); root.add_child(stamp)
	sound=FilmSound.new(); root.add_child(sound)
func _process(delta: float) -> bool:
	if monitor==null: return false
	var flash=monitor.performer.advance(clock,false,sound)
	monitor.material.set_shader_parameter("clock",clock); monitor.material.set_shader_parameter("dropout",flash)
	stamp.text="CAM 01  /  101 门前     23:17:%02d    ● REC"%int(24+clock)
	clock+=delta
	if clock>=12: quit()
	return false
