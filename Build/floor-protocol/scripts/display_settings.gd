extends RefCounted
## All display entry points share the same persisted mode and window size.
const MODES=["全屏","窗口化","窗口化全屏"]
const SIZES=[Vector2i(1280,720),Vector2i(1440,900),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
const LIMITS=[0,30,40,45,60,72,75,90,120,144,165,180,240]
var fps=0
var vsync=true
var contrast=1.
var saturation=1.
var defer_window=false
signal mode_changed(value: int)
var mode=1:
	set(value):
		if value==mode: return
		mode=value
		mode_changed.emit(mode)
var resolution=Vector2i(1440,900)
func read(config: ConfigFile,window: Window):
	fps=int(config.get_value("display","fps",0))
	if fps not in LIMITS: fps=0
	vsync=bool(config.get_value("display","vsync",true))
	contrast=clampf(float(config.get_value("display","contrast",1.)),.7,1.3)
	saturation=clampf(float(config.get_value("display","saturation",1.)),0.,1.5)
	mode=clampi(int(config.get_value("display","mode",1)),0,2)
	var saved=config.get_value("display","resolution",Vector2i(1440,900))
	if saved is Vector2i and saved.x>=640 and saved.y>=480: resolution=saved
	apply(window)
	# Do not replace a harness or command-line cap with a missing preference.
	if config.has_section_key("display","fps"): Engine.max_fps=fps
	if config.has_section_key("display","vsync"): sync_window(window)

func sync_window(window: Window):
	if DisplayServer.get_name()=="headless" or window!=window.get_tree().root: return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED,window.get_window_id())

func write(config: ConfigFile):
	for key in ["fps","vsync","contrast","saturation"]: config.set_value("display",key,get(key))
	config.set_value("display","mode",mode); config.set_value("display","resolution",resolution)
func apply(window: Window):
	# Expand the viewport to the actual screen aspect, including ultrawide.
	window.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_EXPAND
	if DisplayServer.get_name()=="headless" or window!=window.get_tree().root: return
	if defer_window: return
	if window.transparent: window.transparent=false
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
