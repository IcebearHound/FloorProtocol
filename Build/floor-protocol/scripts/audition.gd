extends Control
## The two channels measure actual output. Audition is local and temporary;
## a channel never changes volume to play its sample.
const Glass=preload("res://assets/fieldwork/tuning_glass.png")
const Plate=preload("res://scripts/settings_skin.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const PHRASE=preload("res://assets/voice/qwen/beb317d79dec37c1d1c432b06e3d7fcc2a3c76891897e62c5bf8dfad933ffe36.wav")
# One temporary player per open settings screen. A sample never becomes
# positional audio or a signal another resident can hear.
class Bank extends AudioStreamPlayer:
	const LEVEL={"Master":-10.,"SFX":-7.,"Voice":-3.,"UI":-10.}
	const SAMPLE={
		"Master":preload("res://assets/audio/metro_chime.wav"),
		"SFX":preload("res://assets/audio/battery_insert.wav"),
		"Voice":PHRASE,
		"UI":preload("res://assets/ui/bloodlines/Audio/Click Button SFX.wav")
	}
	var trigger: Button
	var buttons={}
	func install(parent: Control):
		name="Audition"; process_mode=Node.PROCESS_MODE_ALWAYS
		parent.add_child(self)
		finished.connect(clear)
		parent.visibility_changed.connect(func():
			if not parent.is_visible_in_tree(): clear())
		tree_exiting.connect(clear)
	func clear():
		stop(); stream=null
		if is_instance_valid(trigger): trigger.text="试听"
		trigger=null
	func audition(b: Button,key: String):
		var repeat=trigger==b
		clear()
		if repeat or not b.is_visible_in_tree() or b.disabled: return
		trigger=b; b.text="停止"
		bus=key; volume_db=LEVEL[key]
		stream=SAMPLE[key]; play()
	func watch(fader: HSlider,title: String,key: String,handset=false):
		if key=="Music": return
		var row=fader.get_parent() if not handset else fader.get_parent().get_child(0)
		var b=Button.new()
		b.name="Listen_"+key; b.text="试听"; b.accessibility_name="试听"+title
		b.set_meta("ui_cue","")
		b.custom_minimum_size=Vector2(62 if handset else 76,39)
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		row.add_child(b)
		if handset:
			b.add_theme_stylebox_override("normal",preload("res://scripts/campaign/phone_glass_theme.gd").style("panel",5))
			b.add_theme_color_override("font_color",Plate.AMBER)
			b.add_theme_font_size_override("font_size",15)
		else: Plate.button(b)
		b.pressed.connect(audition.bind(b,key))
		buttons[key]=b
		fader.value_changed.connect(update_keys)
		update_keys()
	func update_keys(_v=0.):
		var master=db_to_linear(AudioServer.get_bus_volume_db(0))<.001
		for key in buttons:
			var b=buttons[key]
			if not is_instance_valid(b): continue
			var muted=master or db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(key)))<.001
			b.disabled=muted
			b.tooltip_text=("先调高主音量" if master else "先调高这一路音量") if muted else ""
			if muted and b==trigger: clear()
			if b!=trigger: b.text="静音" if muted else "试听"

var player=Bank.new()
var meter=Vector2.ZERO
var display=Vector2i.ZERO
var marks=["L","R"]

func attach(tabs: Control,audio: Control):
	name="StereoMeter"
	mouse_filter=MOUSE_FILTER_IGNORE; custom_minimum_size=Vector2(130,84)
	tabs.add_child(self)
	player.install(self)
	audio.visibility_changed.connect(sync.bind(audio))
	visibility_changed.connect(settle)
	sync(audio)

func sync(audio: Control):
	visible=audio.is_visible_in_tree()

func settle():
	var active=is_visible_in_tree()
	set_process(active)
	if not active: player.clear()

func _process(delta: float):
	var levels=Vector2(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0))
	meter=meter.lerp(Vector2.ZERO,1.-exp(-delta*8.)).max((levels+Vector2.ONE*48.).clampf(0.,48.)*.25)
	var bars=Vector2i(meter.round())
	if display!=bars:
		display=bars
		queue_redraw()

func _draw():
	var panel=Rect2(0,18,size.x,62)
	draw_texture_rect(Glass,panel,false)
	for k in 2:
		var y=33+k*20
		draw_string(Ink.INDEX,Vector2(13,y+12),marks[k],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Ink.WARM)
		var step=(size.x-42.)/12.
		for i in 12:
			var ink=Plate.MINT if i<8 else (Plate.AMBER if i<11 else Ink.RED)
			draw_rect(Rect2(28+i*step,y+2,step-1.8,10),ink if i<display[k] else Color("273833"))
