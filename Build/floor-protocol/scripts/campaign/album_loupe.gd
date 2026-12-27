extends Control
## One source rectangle for both sensors. Moving the loupe edits two atlas
## windows, never the saved image or the registration of the thermal shot.
signal touched
signal magnified
const Wipe=preload("res://scripts/campaign/photo_wipe.gd")
var picture=TextureRect.new()
var wipe=Wipe.new()
var zoom=1
var region=Rect2()
var original: Texture2D
var _other: Texture2D
var _heat=false
var _single=AtlasTexture.new()
var _pair=AtlasTexture.new()
var _hold=Timer.new()
var _start=Vector2.ZERO
var _anchor=Vector2.ZERO
var _pressed=false
var _peek=false
var _pan=false
var _on_line=false

func _init():
	name="AlbumLoupe"
	mouse_force_pass_scroll_events=false
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	picture.name="SelectedPhoto"
	picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	for layer in [picture,wipe]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.mouse_filter=MOUSE_FILTER_IGNORE
	_single.filter_clip=true; _pair.filter_clip=true
	_hold.one_shot=true
	add_child(_hold)
	_hold.timeout.connect(_enlarge)
	visibility_changed.connect(_cancel)

func _ready():
	get_window().focus_exited.connect(_cancel)

func show_photo(image: Texture2D):
	close_pair()
	original=image; _single.atlas=image
	picture.texture=image
	zoom=1
	region=Rect2(Vector2.ZERO,image.get_size()) if image else Rect2()
	magnified.emit()

func show_pair(image: Texture2D,thermal: bool):
	_cancel()
	_other=image; _pair.atlas=image
	_heat=thermal
	var second=_other if zoom==1 else _pair
	if _heat: wipe.open(second,picture.texture)
	else: wipe.open(picture.texture,second)
	picture.hide()

func close_pair():
	_cancel()
	wipe.close(); picture.show()
	_other=null; _pair.atlas=null

func bounds() -> Rect2:
	if not picture.texture: return Rect2()
	var pixels=picture.texture.get_size()
	var extent=pixels*minf(size.x/pixels.x,size.y/pixels.y)
	return Rect2((size-extent)*.5,extent)

func _crop(at: Vector2):
	region.position=at.round().clamp(Vector2.ZERO,original.get_size()-region.size)
	_single.region=region
	_pair.region=region
	picture.texture=original if zoom==1 else _single
	if wipe.visible:
		var second=_other if zoom==1 else _pair
		wipe.visible_light=second if _heat else picture.texture
		wipe.infrared=picture.texture if _heat else second
		wipe.queue_redraw()

func zoom_at(level: int,point: Vector2):
	if not original or zoom==level: return
	var rect=bounds()
	if not rect.has_area(): return
	var fraction=((point-rect.position)/rect.size).clamp(Vector2.ZERO,Vector2.ONE)
	var pixel=region.position+fraction*region.size
	zoom=level
	region.size=(original.get_size()/zoom).round().max(Vector2.ONE)
	_crop(pixel-region.size*fraction)
	magnified.emit()

func toggle():
	_cancel()
	zoom_at(2 if zoom==1 else 1,size*.5)
	if wipe.visible: wipe.grab_focus()

func _enlarge():
	if not _pressed: return
	_peek=true
	zoom_at(3,_start)
	_anchor=region.position

func _cancel():
	_hold.stop()
	if _peek: zoom_at(1,size*.5)
	_peek=false; _pressed=false; wipe.dragging=false; _pan=false

func _near_split(at: Vector2) -> bool:
	if not wipe.visible: return false
	var rect=wipe.bounds()
	var line=rect.position.x+rect.size.x*wipe.split
	var handle=clampf(line,rect.position.x+24.,rect.end.x-24.)
	return absf(at.x-line)<=20. or at.distance_to(Vector2(handle,rect.position.y+rect.size.y*.74))<26.

func _drag(at: Vector2):
	if not _pan and not wipe.dragging:
		if at.distance_to(_start)<5.: return
		_hold.stop()
		wipe.dragging=not _peek and wipe.visible and (_on_line or zoom==1)
		_pan=not wipe.dragging and zoom>1
	if wipe.dragging:
		wipe.move_to(at.x); wipe.queue_redraw()
	elif _pan:
		_crop(_anchor-((at-_start)*region.size/bounds().size))

func _gui_input(event: InputEvent):
	if not original: return
	if event is InputEventMouseMotion:
		if _pressed: _drag(event.position)
		mouse_default_cursor_shape=CURSOR_HSIZE if _near_split(event.position) else CURSOR_DRAG if zoom>1 else CURSOR_POINTING_HAND
		return
	if not event is InputEventMouseButton: return
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_cancel(); accept_event(); return
	if not event.pressed or event.canceled or not bounds().has_point(event.position): return
	touched.emit()
	if wipe.visible: wipe.grab_focus()
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			if not _pressed: zoom_at(clampi(zoom+(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1),1,4),event.position)
		MOUSE_BUTTON_LEFT:
			if event.double_click:
				_cancel()
				zoom_at(2 if zoom==1 else 1,event.position)
			else:
				_start=event.position; _anchor=region.position; _pressed=true
				_on_line=_near_split(_start)
				if zoom==1 and not _on_line: _hold.start(.28)
		MOUSE_BUTTON_RIGHT:
			_cancel(); zoom_at(1,size*.5)
		_: return
	accept_event()
