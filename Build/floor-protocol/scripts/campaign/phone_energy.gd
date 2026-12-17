extends Control
## The two small cards quote the power at home and in the player's bag.
## An estimate never starts a transfer. The physical E/F input still owns it.
const Art=preload("res://scripts/item_icons.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const MINT=Color("8bd7ba")
const GOLD=Color("f5c083")
const DARK=Color("16201d")
var power
var bank_art: Texture2D
var backup_art: Texture2D
var take: Button
var previous=[]
var at_home=false
var amount=0
var status=""
var saving=false
var source=""
var pad=""
var bank=""
var destination=""
var available=false
var chip=StyleBoxFlat.new()

func mount(parent: Control,p):
	power=p
	name="EnergyGauge"; set_meta("setting_title","电池"); mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_horizontal=SIZE_EXPAND_FILL
	parent.add_child(self)
	chip.bg_color=MINT
	chip.set_corner_radius_all(9)
	bank_art=Art.field_texture("powerbank")
	backup_art=Art.field_texture("portable_power")
	take=Button.new(); take.name="EquipPowerbank"; take.text="拿出"
	take.accessibility_name="拿出充电宝，按 E 连接"
	take.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	take.add_theme_font_size_override("font_size",16)
	take.add_theme_stylebox_override("normal",chip)
	var light=chip.duplicate(); light.bg_color=Ink.INK
	for state in ["hover","pressed","hover_pressed"]: take.add_theme_stylebox_override(state,light)
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]: take.add_theme_color_override(state,DARK)
	add_child(take)
	take.set_anchors_preset(PRESET_TOP_RIGHT)
	take.offset_left=-78; take.offset_right=-6
	take.pressed.connect(equip_bank)
	pull()

func pull():
	var c=power.c
	var p=c.game.local_player
	if not is_instance_valid(p): return
	var view=c.public; var s=power.state()
	saving=bool(power.preference("low_power"))
	source=str(s.get("source",""))
	var charging=source=="bank"
	var level=float(s.level)
	amount=power.shown_percent()
	var left=power.remaining_uses(p)
	status="约 %d 秒充满"%ceili((100.-level)/power.BANK_RATE) if charging else ("已充满" if level>=99.9 else "省电中" if saving else "使用中")
	at_home=c.active and c.map_kind=="home" and view.get("stage")=="home"
	pad=""; destination=""
	if at_home:
		if power.mains(view):
			pad="床头 / 餐桌" if c.Layout.contains_home(c,p.global_position) else "住宅 · 床头 / 餐桌"
			destination="底座待机" if charging or level>=99.9 else "无线充电  ·  约 %d 秒充满"%ceili((100.-level)/power.MAINS_RATE)
		elif not power.chargers_powered(view):
			pad="无线底座"; destination="停电"
		else:
			var cap=power.boost_ceiling(view,level)
			pad="备用供电"
			destination="底座慢充"
			if charging or level>=99.9:
				destination="底座待机"
			elif cap>=level+1.:
				destination="应急快充至 %d%%"%floori(cap)
	bank="可充 %d 次"%left if left else ("本次用完" if charging else "未携带")
	available=c.active and left>0 and level<99.9 and source.is_empty() and not (p.captured or p.hidden or p.downed or p.carrying_cargo() or p.traversing or c.failure or c.paused)
	var snapshot=[amount,saving,status,source,at_home,pad,destination,bank,available]
	if snapshot==previous: return
	previous=snapshot
	custom_minimum_size.y=256. if at_home else 183.
	take.visible=available
	take.offset_top=custom_minimum_size.y-58; take.offset_bottom=custom_minimum_size.y-14
	accessibility_name="电量 %d%%，%s。%s %s。充电宝 %s。"%[amount,status,pad,destination,bank]
	queue_redraw()

func equip_bank():
	if not is_visible_in_tree() or not is_instance_valid(power) or not is_instance_valid(power.c): return
	var c=power.c
	if c.modal_key!="handbook" or c.handbook.page!="settings" or not c.panel.visible or not is_instance_valid(c.game.local_player): return
	pull()
	if available: c.campaign_inventory.equip("powerbank")

func ink(at: Vector2,words: String,px: int,color: Color=Ink.INK):
	draw_string(Ink.BODY,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func line(y: float):
	draw_line(Vector2(6,y),Vector2(size.x-6,y),Color("ffffff1f"),1.)

func _draw():
	var tone=MINT if source=="bank" else (Ink.RED if amount<16 else GOLD if saving else Color("bbd4ed"))
	draw_string(Ink.INDEX,Vector2(6,46),str(amount)+"%",HORIZONTAL_ALIGNMENT_LEFT,-1,42,tone)
	draw_string(Ink.BODY,Vector2(4,41),status,HORIZONTAL_ALIGNMENT_RIGHT,size.x-13,16,Ink.INK)
	var width=(size.x-24.)/20.
	for i in 20:
		var band=Rect2(6+i*width,65,width-2.5,22)
		draw_rect(band,Color("40474b"))
		band.size.x*=clampf(amount*.2-i,0.,1.)
		if band.size.x>0.: draw_rect(band,tone)
	draw_rect(Rect2(size.x-17.,70.,6,12),tone)
	line(108.)
	if at_home:
		if pad=="备用供电":
			draw_texture_rect(backup_art,Rect2(5,116,56,56),false)
		else:
			var at=Vector2(34,144)
			draw_circle(at,24,Color("333a3d"))
			draw_circle(at,20,tone,false,2.,true)
			draw_colored_polygon([at+Vector2(3,-15),at+Vector2(-10,2),at+Vector2(-2,2),at+Vector2(-5,15),at+Vector2(10,-3),at+Vector2(2,-3)],tone)
		ink(Vector2(73,140),pad,17)
		ink(Vector2(73,164),destination,15,Ink.RED if destination=="停电" else Ink.MUTED)
		line(181.)
	var y=custom_minimum_size.y-74
	draw_texture_rect(bank_art,Rect2(4,y+9,56,56),false)
	ink(Vector2(73,y+31),"充电宝",17)
	ink(Vector2(73,y+55),bank,15,Ink.MUTED)
