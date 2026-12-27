extends Control
## A local tape under glass. Use the real dialogue renderer, but no campaign
## transcript, progress, world sound emitter or switchboard command.
const Photo=preload("res://assets/fieldwork/exchange_night.png")
const AudioCuts=preload("res://scripts/dialogue/after_hours.gd")
const WHO="披萨店主"
const WORDS="喂？……你说谁进去了？"
const Textbox=preload("res://scripts/dialogue/ev_textbox.gd")
var sample: AudioStreamPlayer
var caption
var key: Button
var cue=0
var mark: Label

func mount(game,trigger: Button):
	name="MonitorCaption"
	key=trigger
	key.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	key.offset_left=-121; key.offset_right=-14
	key.offset_top=12; key.offset_bottom=68
	key.name="HearCaption"
	key.accessibility_name="试听字幕"
	key.set_meta("ui_cue","")
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=324
	clip_contents=true
	caption=Textbox.new()
	caption.name="SubtitleSample"
	caption.field_subtitles=true; caption.silent=true; caption.voiced=false
	add_child(caption)
	caption.listen_to(game)
	caption.present(WHO,WORDS,"still",false)
	caption.minimum_size_changed.connect(place)
	resized.connect(place)
	mark=Label.new()
	mark.text="07    /    留言"
	mark.add_theme_color_override("font_color",Color("e8d4b6"))
	mark.add_theme_font_size_override("font_size",22)
	mark.position=Vector2(37,17)
	add_child(mark)
	sample=AudioStreamPlayer.new(); sample.name="Line"; sample.bus="Voice"; sample.volume_db=-3.
	sample.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(sample)
	sample.finished.connect(clear)
	visibility_changed.connect(func():
		if not is_visible_in_tree(): clear())
	place()

func listen():
	if sample.playing:
		clear(); return
	if not is_visible_in_tree(): return
	sample.stream=load(AudioCuts.DIRECTORY+AudioCuts.get_cut(WHO,WORDS).file)
	sample.play()
	key.text="停止"
	mark.text="07    /    播放中"
	cue+=1
	caption.present(WHO,WORDS,str(cue),true)
	queue_redraw()

func clear():
	sample.stop()
	key.text="试听"
	mark.text="07    /    留言"
	caption.complete(false)
	queue_redraw()

func place():
	if not is_instance_valid(caption) or size.x<1.: return
	caption.size=Vector2(size.x-20,caption.get_combined_minimum_size().y)
	caption.position=Vector2(10,size.y-caption.size.y-12)
	queue_redraw()

func _draw():
	if size.x<1: return
	var face=Rect2(Vector2.ZERO,size)
	var cell=Photo.get_size()*.5
	var height=minf(cell.y,cell.x*size.y/size.x)
	draw_rect(face,Color("100f0f"))
	draw_texture_rect_region(Photo,face.grow(-2),Rect2(cell+Vector2(0,(cell.y-height)*.41),Vector2(cell.x,height)),Color("cfced4"))
	for i in range(3,int(size.y-1),4):
		draw_line(Vector2(2,i),Vector2(size.x-2,i),Color("130f141f"),1.)
	draw_rect(face.grow(-1),Color("83654e"),false,1.)
	draw_circle(Vector2(22,34),4.,Color("ff8b67") if is_instance_valid(sample) and sample.playing else Color("9c674e"))
