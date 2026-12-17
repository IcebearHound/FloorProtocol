extends RefCounted
## All display entry points share the same persisted mode and window size.
const MODES=["全屏","窗口化","窗口化全屏"]
const SIZES=[Vector2i(1280,720),Vector2i(1440,900),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
signal mode_changed(value: int)
var mode=1:
	set(value):
		if value==mode: return
		mode=value
		mode_changed.emit(mode)
var resolution=Vector2i(1440,900)
func read(config: ConfigFile,window: Window):
	mode=clampi(int(config.get_value("display","mode",1)),0,2)
	var saved=config.get_value("display","resolution",Vector2i(1440,900))
	if saved is Vector2i and saved.x>=640 and saved.y>=480: resolution=saved
	apply(window)
func write(config: ConfigFile):
	config.set_value("display","mode",mode); config.set_value("display","resolution",resolution)
func apply(window: Window):
	# Expand the viewport to the actual screen aspect, including ultrawide.
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	if DisplayServer.get_name()=="headless" or window!=window.get_tree().root: return
	# Background probes and embedded captures own their viewport. Reading
	# player preferences must not restore or centre that native window.
	if window.unfocusable or window.mode==Window.MODE_MINIMIZED: return
	window.mode=Window.MODE_WINDOWED
	window.borderless=mode==2
	if mode==2:
		var screen=DisplayServer.window_get_current_screen()
		window.position=DisplayServer.screen_get_position(screen)
		window.size=DisplayServer.screen_get_size(screen)
	elif mode==0:
		window.size=resolution; window.mode=Window.MODE_EXCLUSIVE_FULLSCREEN
	else:
		var area=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var factor=minf(1.0,minf(float(area.size.x)/resolution.x,float(area.size.y)/resolution.y))
		window.size=Vector2i(Vector2(resolution)*factor)
		window.position=area.position+(area.size-window.size)/2
func toggle(window: Window):
	mode=0 if mode==1 else 1; apply(window)
func options() -> Array:
	var values=SIZES.duplicate()
	var native=DisplayServer.screen_get_size(DisplayServer.window_get_current_screen()) if DisplayServer.get_name()!="headless" else resolution
	for value in [native,resolution]:
		if value.x>0 and value.y>0 and value not in values: values.append(value)
	values.sort_custom(func(a,b): return a.x<b.x or a.x==b.x and a.y<b.y)
	return values
