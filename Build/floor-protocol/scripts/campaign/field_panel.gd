extends RefCounted
## Grounded, short decisions. Long records, video, phone and inventory own
## their own layout. Never register shortcuts on the phone or on hidden pages.
const Ink=preload("res://scripts/registry_skin.gd")
const INSERTS=["field_choices","five_medical_power","five_patient","bath","five_medical_lamp","five_medical_surface","five_medical_card",
	"five_extra_pickup","five_extra_package","five_false_retry","five_fixed_alarm"]
var keys={}
var has_dock=false
var owner=""

func clear():
	keys.clear(); owner=""; has_dock=false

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
	if key=="five_broadcast_master":
		casing(c,988,836)
		c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		return
	if key in ["five_archive","five_well_watch","five_ledger","archive_loupe"]:
		owner=key; has_dock=true
		c.panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		c.panel.size=Vector2(1140,676) if key=="five_archive" else Vector2(1188,668)
		if key in ["five_ledger","archive_loupe"]: c.panel.size=Vector2(1252,754)
		c.panel.position=(c.panel.get_parent().size-c.panel.size)*.5
		return
	if key=="five_evac_record" and c.five_day.evacuation.record_key!="pipe":
		owner=key
		if c.five_day.evacuation.record_key=="five_evac_view":
			casing(c,1080,498)
			c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		else:
			casing(c,910,567)
			c.panel.position.x=(c.panel.get_parent().size.x-c.panel.size.x)*.5
		return
	if not base in INSERTS: return
	owner=key
	casing(c,676,432)

func companion(c,pet_id: String):
	# Leave the dog at the reticle visible, even while choosing a command.
	casing(c,352,380)
	var rules=c.State.Companions
	var kind=rules.species(pet_id)
	var pet=c.public.get("companions",{}).get(pet_id,{})
	var peer=c.game.multiplayer.get_unique_id()
	var eligible=rules.mine(c.public,peer).is_empty()
	var header=HBoxContainer.new()
	header.add_theme_constant_override("separation",16)
	c.panel_body.add_child(header)
	header.add_child(preload("res://scripts/campaign/phone_avatar.gd").pet_icon(kind))
	var details=VBoxContainer.new()
	details.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	details.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation",2)
	header.add_child(details)
	var nickname=c.label(rules.label(pet_id,pet,peer),27)
	Ink.type(nickname,Ink.DISPLAY,27,Ink.INK)
	details.add_child(nickname)
	var line="等待领养 · 照护费 ¥%s"%rules.PRICES[kind] if pet.is_empty() else rules.care_status(pet,c.public.day)
	if pet.is_empty() and not eligible: line="寄养屋 · 每人限领一只"
	var status=c.label(line,17)
	Ink.type(status,Ink.BODY,17,Ink.WARM)
	details.add_child(status)
	if pet.is_empty():
		c.paragraph(rules.KENNEL_NOTES[kind])
		if eligible: c.paragraph("想接它回家，去柜台找阿岚。")

func verb(c,caption: String,action: String,callback: Callable,container: Container=null):
	var binding=""
	if owner==c.modal_key and not owner.is_empty():
		if action=="close": binding="Esc"
		elif keys.size()<9 and action!="five_false_platform": binding=str(keys.size()+1)
	var b=preload("res://scripts/verb_button.gd").new()
	b.setup(caption,binding)
	b.pressed.connect(callback)
	(container if container else c.panel_body).add_child(b)
	if binding.is_valid_int(): keys[KEY_1+int(binding)-1]=b

func finish(c):
	if owner=="" or owner!=c.modal_key or owner in ["five_archive","five_well_watch","five_ledger","archive_loupe"]: return
	if not has_dock:
		var back=preload("res://scripts/field_key.gd").new()
		back.configure("Esc","返回",c.close_panel)
		back.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
		c.panel_body.add_child(back)
	# Text and item counts can change while the panel is open. Refit after
	# wrapping; cap height so even a long delivery queue remains scrollable.
	var body=c.panel_body
	var panel=c.panel
	var desk=owner=="five_evac_record" and c.five_day.evacuation.record_key!="five_evac_view"
	var fit=func():
		if owner=="" or not panel.is_visible_in_tree(): return
		var extent=panel.get_parent().size
		panel.size.y=clampf(body.get_combined_minimum_size().y+54,174,extent.y-96)
		panel.position.y=roundf((extent.y-panel.size.y)*(.30 if desk else .5))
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
