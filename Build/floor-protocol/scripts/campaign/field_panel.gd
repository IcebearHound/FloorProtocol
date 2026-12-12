extends RefCounted
## Grounded, short decisions. Long records, video, phone and inventory own
## their own layout. Never register shortcuts on the phone or on hidden pages.
const Ink=preload("res://scripts/registry_skin.gd")
const TITLES={
	"five_medical_power":"备用电源","five_patient":"床边","bath":"守夜交接",
	"five_medical_lamp":"应急灯","five_medical_surface":"操作台","five_medical_card":"伤情卡",
	"five_extra_pickup":"自提柜台","five_extra_package":"门外的包裹",
	"five_false_retry":"回到广播前？","five_fixed_alarm":"固定警报"
}
var keys={}
var owner=""

func clear():
	keys.clear(); owner=""

static func casing(c,width: float,height: float):
	var surface=StyleBoxFlat.new()
	surface.bg_color=Color("101417f5")
	surface.border_color=Color("ba9b74")
	surface.border_width_top=2
	surface.shadow_color=Color("00000080"); surface.shadow_size=22
	c.panel.theme=Ink.THEME
	c.panel.add_theme_stylebox_override("panel",surface)
	c.panel.size=Vector2(width,height)
	var extent=c.panel.get_parent().size
	c.panel.position=Vector2(extent.x-width-64,maxf(24,(extent.y-height)*.5))

func begin(c,key: String):
	var base=c.Layout.base_key(key)
	if key=="five_archive":
		owner=key; casing(c,942,662)
		c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		return
	if key=="five_well_watch":
		owner=key; casing(c,1020,750)
		c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		return
	if key=="five_evac_record" and c.five_day.evacuation.record_key!="pipe":
		owner=key
		if c.five_day.evacuation.record_key=="five_evac_view":
			casing(c,1080,498)
			c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		else: casing(c,592,450)
		return
	if not TITLES.has(base): return
	owner=key
	casing(c,548,420)
	var title=c.label(TITLES[base],34)
	Ink.type(title,Ink.DISPLAY,35,Color("ffcc96"))
	c.panel_body.add_child(title)

func verb(c,caption: String,action: String,callback: Callable,container: Container=null):
	var binding=""
	if action in ["five_archive","five_act"] and c.modal_key=="cabinet_housea_tools": owner=c.modal_key
	if owner==c.modal_key and not owner.is_empty():
		if action=="close": binding="Esc"
		elif keys.size()<9 and action!="five_false_platform": binding=str(keys.size()+1)
	var b=preload("res://scripts/verb_button.gd").new()
	b.setup(caption,binding)
	b.pressed.connect(callback)
	(container if container else c.panel_body).add_child(b)
	if binding.is_valid_int(): keys[KEY_1+int(binding)-1]=b

func finish(c):
	if owner=="" or owner!=c.modal_key or owner=="cabinet_housea_tools": return
	if owner!="five_false_retry":
		var back=preload("res://scripts/field_key.gd").new()
		back.configure("Esc","返回",c.close_panel)
		back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		c.panel_body.add_child(back)
	# Text and item counts can change while the panel is open. Refit after
	# wrapping; cap height so even a long delivery queue remains scrollable.
	var body=c.panel_body
	var panel=c.panel
	var fit=func():
		if owner=="" or not panel.is_visible_in_tree(): return
		var extent=panel.get_parent().size
		panel.size.y=clampf(body.get_combined_minimum_size().y+54,174,extent.y-96)
		panel.position.y=roundf((extent.y-panel.size.y)*.5)
	body.minimum_size_changed.connect(fit)
	body.child_exiting_tree.connect(func(_node):
		if body.minimum_size_changed.is_connected(fit): body.minimum_size_changed.disconnect(fit),CONNECT_ONE_SHOT)
	fit.call_deferred()

func input(c,event: InputEvent) -> bool:
	if owner.is_empty() or c.modal_key!=owner or not event is InputEventKey or not event.pressed: return false
	var code=event.physical_keycode if event.physical_keycode else event.keycode
	if not keys.has(code) or event.alt_pressed or event.is_command_or_control_pressed(): return false
	var b=keys[code]
	if not event.echo and is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled:
		c.game.sound.ui("confirm")
		b.pressed.emit()
	return true
