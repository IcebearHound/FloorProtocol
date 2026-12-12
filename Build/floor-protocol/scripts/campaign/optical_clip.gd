extends VBoxContainer
## Common transport for short, silent sequences of real saved camera frames.
## The encounter, not the transport, owns playback time and evidence credit.
const Registry=preload("res://scripts/registry_skin.gd")
const Keycap=preload("res://scripts/field_key.gd")
const TAPE=Color("eab882")
var feed: TextureRect
var caption: Label
var status: Label
var track: Control
var footer: HBoxContainer
var bindings={}
var slots=0
var progress=0.

func build(c,title: String,compact: bool):
	var box=StyleBoxFlat.new()
	box.bg_color=Color("090e10")
	box.shadow_size=24; box.shadow_color=Color("000000aa")
	box.set_content_margin_all(14.)
	c.panel.theme=Registry.THEME; c.panel.add_theme_stylebox_override("panel",box)
	c.panel.size=Vector2(784,528) if compact else Vector2(1090,704)
	var extent=c.panel.get_parent().size
	c.panel.position=Vector2((extent.x-c.panel.size.x)*.5,30 if compact else (extent.y-c.panel.size.y)*.5)
	c.panel_body.size_flags_vertical=SIZE_EXPAND_FILL; c.panel_body.add_child(self)
	size_flags_vertical=SIZE_EXPAND_FILL; add_theme_constant_override("separation",5)
	feed=TextureRect.new(); feed.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	feed.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; feed.size_flags_vertical=SIZE_EXPAND_FILL
	feed.mouse_filter=MOUSE_FILTER_IGNORE; add_child(feed)
	var plate=PanelContainer.new(); feed.add_child(plate)
	var film=StyleBoxFlat.new(); film.bg_color=Color("020a0bec")
	film.set_content_margin_all(8.)
	plate.add_theme_stylebox_override("panel",film); plate.position=Vector2(14,14)
	var marker=c.label(title,17); marker.autowrap_mode=TextServer.AUTOWRAP_OFF
	marker.add_theme_color_override("font_color",TAPE); plate.add_child(marker)
	track=Control.new(); track.custom_minimum_size.y=5; add_child(track); track.draw.connect(draw_track)
	footer=HBoxContainer.new(); add_child(footer); footer.add_theme_constant_override("separation",12)
	var notes=VBoxContainer.new(); notes.size_flags_horizontal=SIZE_EXPAND_FILL
	notes.add_theme_constant_override("separation",0); footer.add_child(notes)
	caption=c.label("",18); caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; notes.add_child(caption)
	status=c.label("",16); status.add_theme_color_override("font_color",Registry.MUTED); notes.add_child(status)
	status.visible=not compact

func action(code: Key,key: String,label: String,activate: Callable):
	var b=Keycap.new(); b.configure(key,label,activate,TAPE)
	footer.add_child(b); bindings[code]=b
	return b

func seek(count: int,position: float):
	slots=count; progress=position; track.queue_redraw()

func draw_track():
	if slots==0: return
	var stride=(track.size.x+5)/slots
	for n in slots:
		var cell=Rect2(n*stride,0,stride-5,5)
		track.draw_rect(cell,Color("354043"))
		cell.size.x*=clampf(progress-n,0.,1.)
		track.draw_rect(cell,TAPE)

func key_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey: return false
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	if not bindings.has(key) or event.is_command_or_control_pressed() or event.alt_pressed: return false
	var b=bindings[key]
	if event.pressed and not event.echo and b.visible and not b.disabled: b.pressed.emit()
	return true
