extends VBoxContainer
## A pocket index of the local book. The handset owns neither a second
## collection nor a modal: power, back, scrolling and close stay with PhoneUI.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Seal=preload("res://scripts/night_seal.gd")
const GOLD=Color("ffca87")
const OPEN=Color("3d3029")
var layer
var ledger
var page=0
var selected=""
var tally: Label
var back: Button
var scroll: ScrollContainer
var grid: GridContainer
var motors: MotorTicket
var tabs=[]
var rows=[]
var detail: PanelContainer
var spread: BoxContainer
var picture: TextureButton
var magnifier: Label
var print_title: Label
var condition: Label
var note: Label
var date: Label

# The seventh section is a full-width claim ticket, not an orphaned tab
# in a new row. The printed stub stays blank for the owner's live tally.
class MotorTicket extends Button:
	const PRINT=preload("res://assets/achievements/after_keys.webp")
	var selected=false
	var tally=""

	func _init():
		custom_minimum_size.y=68
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		var clear=StyleBoxEmpty.new()
		for state in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
			add_theme_stylebox_override(state,clear)

	func _draw():
		var face=Rect2(0,362 if selected else 0,2172,362)
		var scale_to_fit=minf(size.x/face.size.x,size.y/face.size.y)
		var span=face.size*scale_to_fit
		var at=(size-span)*.5
		var ink=Color.WHITE
		if is_pressed(): ink=Color(.81,.85,.97)
		elif is_hovered() or has_focus(): ink=Color(1.16,1.16,1.16)
		draw_texture_rect_region(PRINT,Rect2(at,span),face,ink)
		var font=get_theme_font("font")
		var pen=at+span*Vector2(.78,.5)
		pen.y+=(font.get_ascent(19)-font.get_descent(19))*.5
		draw_string(font,pen.round(),tally,HORIZONTAL_ALIGNMENT_CENTER,span.x*.21,19,Color("ffdd8c") if selected else Color.WHITE)

class Stamp extends Button:
	var mark=""
	var ink=Glass.MUTED
	var expanded=false
	var status: Label

	func _draw():
		var y=size.y*.5
		Seal.stamp(self,mark,Vector2(25,y),18,ink,-.14)
		var x=size.x-18
		var dy=-3 if expanded else 3
		draw_polyline(PackedVector2Array([Vector2(x-5,y-dy),Vector2(x,y+dy),Vector2(x+5,y-dy)]),ink,2.,true)

func mount(apps,header: HBoxContainer):
	layer=apps.c.game.hud.achievements
	ledger=layer.ledger
	name="PhoneAchievements"
	add_theme_constant_override("separation",8)
	apps.c.panel_body.add_child(self)
	back=header.get_node("PhoneBack")
	scroll=apps.c.panel_body.get_parent()
	tally=apps.text(header,"",17,GOLD)
	tally.name="StampTally"
	tally.size_flags_horizontal=SIZE_SHRINK_END
	tally.autowrap_mode=TextServer.AUTOWRAP_OFF
	tally.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.move_child(tally,header.get_child_count()-2)
	var strip=Control.new()
	strip.custom_minimum_size.y=6
	strip.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(strip)
	strip.draw.connect(draw_progress.bind(strip))
	ledger.changed.connect(strip.queue_redraw)
	grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	add_child(grid)
	for i in ledger.SECTIONS.size():
		if ledger.FIRST[i]=="just_looking":
			motors=MotorTicket.new()
			motors.name="StampSection"+str(i)
			motors.pressed.connect(turn.bind(i))
			add_child(motors)
			tabs.append(motors)
			continue
		var tab=apps.action(grid,"",turn.bind(i))
		tab.name="StampSection"+str(i)
		tab.autowrap_mode=TextServer.AUTOWRAP_OFF
		tab.add_theme_font_size_override("font_size",16)
		tab.custom_minimum_size.y=44
		tabs.append(tab)
	var list=VBoxContainer.new()
	list.add_theme_constant_override("separation",3)
	add_child(list)
	for i in ledger.PER_PAGE:
		var row=Stamp.new()
		row.name="StampRow"+str(i)
		row.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		row.custom_minimum_size.y=48
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size",18)
		row.add_theme_stylebox_override("hover",row_style(Glass.LIFTED))
		row.add_theme_stylebox_override("pressed",row_style(OPEN))
		row.pressed.connect(pick.bind(i))
		list.add_child(row)
		row.status=apps.text(row,"",15)
		row.status.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.status.offset_right=-36
		row.status.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		row.status.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		row.status.autowrap_mode=TextServer.AUTOWRAP_OFF
		rows.append(row)
	detail=PanelContainer.new()
	detail.name="StampDetail"
	detail.add_theme_stylebox_override("panel",Glass.plate(OPEN,12,10))
	list.add_child(detail)
	spread=BoxContainer.new()
	spread.add_theme_constant_override("separation",12)
	detail.add_child(spread)
	picture=TextureButton.new()
	picture.name="InspectPrint"
	picture.ignore_texture_size=true
	picture.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	picture.pressed.connect(zoom)
	spread.add_child(picture)
	magnifier=Label.new()
	magnifier.add_theme_stylebox_override("normal",Glass.plate(Color("10161de0"),14))
	magnifier.add_theme_font_size_override("font_size",18)
	magnifier.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	magnifier.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	magnifier.mouse_filter=MOUSE_FILTER_IGNORE
	picture.add_child(magnifier)
	magnifier.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	magnifier.offset_left=-32; magnifier.offset_top=-32
	magnifier.offset_right=-4; magnifier.offset_bottom=-4
	var lines=VBoxContainer.new()
	lines.size_flags_horizontal=SIZE_EXPAND_FILL
	lines.add_theme_constant_override("separation",4)
	spread.add_child(lines)
	print_title=apps.text(lines,"",21)
	condition=apps.text(lines,"",17)
	note=apps.text(lines,"",17,GOLD)
	date=apps.text(lines,"",15,Color("d9c7b8"))
	selected=layer.latest
	if selected.is_empty():
		for id in ledger.unlocked:
			if selected.is_empty() or ledger.unlocked[id]>ledger.unlocked[selected]: selected=id
	if selected.is_empty(): selected=ledger.ids.front()
	page=ledger.page_for(ledger.ids.find(selected))
	set_enlarged(false)
	ledger.changed.connect(refresh)
	ledger.earned.connect(read_visible)
	refresh()
	read_visible(selected)

func row_style(color: Color) -> StyleBoxFlat:
	var style=Glass.plate(color,12,4).duplicate()
	style.content_margin_left=52
	style.content_margin_right=108
	return style

func draw_progress(strip: Control):
	var step=strip.size.x/ledger.ids.size()
	for i in ledger.ids.size():
		var color=GOLD if ledger.unlocked.has(ledger.ids[i]) else Glass.LIFTED
		strip.draw_rect(Rect2(i*step,0,step-2,6),color)

func read_visible(id: String):
	if is_visible_in_tree() and selected==id: layer.read_stamp(id)

func zoom():
	set_enlarged(not spread.vertical)
	refresh()
	scroll.set_deferred("scroll_vertical",0)

func shrink_print() -> bool:
	if not spread.vertical: return false
	zoom()
	return true

func set_enlarged(value: bool):
	spread.vertical=value
	grid.visible=not value
	motors.visible=not value
	print_title.visible=value
	picture.custom_minimum_size=Vector2(0,366) if value else Vector2(108,108)
	picture.size_flags_vertical=SIZE_SHRINK_CENTER
	picture.accessibility_name="收起插画" if value else "放大插画"
	magnifier.text="−" if value else "+"
	back.tooltip_text="返回成就列表" if value else "主屏幕"

func turn(index: int):
	page=index
	selected=ledger.ids[ledger.first(page)]
	refresh()
	read_visible(selected)

func pick(index: int):
	var id=ledger.ids[ledger.first(page)+index]
	selected="" if selected==id else id
	refresh()
	if not selected.is_empty(): read_visible(selected)

func refresh():
	if not is_inside_tree(): return
	tally.text="已解锁   %d / %d"%[ledger.unlocked.size(),ledger.ids.size()]
	if ledger.unsaved: tally.text="未写入磁盘   %d / %d"%[ledger.unlocked.size(),ledger.ids.size()]
	for i in tabs.size():
		var tab=tabs[i]
		if tab==motors:
			motors.selected=page==i
			motors.tally="%d / %d"%[ledger.tally(i),ledger.count(i)]
			motors.accessibility_name=ledger.SECTIONS[i]+"  "+motors.tally
			motors.accessibility_description="已选中" if page==i else ""
			motors.queue_redraw()
			continue
		tab.text="%s  %d/%d"%[ledger.SECTIONS[i],ledger.tally(i),ledger.count(i)]
		tab.theme_type_variation=&"PhoneTab" if page==i else &"PhoneQuiet"
		tab.add_theme_color_override("font_color",GOLD if page==i else Glass.MUTED)
		tab.accessibility_name=tab.text
		tab.accessibility_description="已选中" if page==i else ""
	detail.visible=not selected.is_empty()
	for i in rows.size():
		var row=rows[i]
		row.visible=not spread.vertical and i<ledger.count(page)
		if i>=ledger.count(page): continue
		var n=ledger.first(page)+i
		var id=ledger.ids[n]
		var done=ledger.unlocked.has(id)
		row.expanded=id==selected
		row.mark="" if ledger.sealed(id) else id
		row.ink=GOLD if done else Glass.MUTED
		row.text="%02d   %s"%[n+1,ledger.title(id)]
		row.status.text="已解锁" if done else ledger.progress(id)
		if row.status.text.is_empty(): row.status.text="未解锁"
		row.status.add_theme_color_override("font_color",row.ink)
		row.add_theme_stylebox_override("normal",row_style(OPEN if row.expanded else Glass.SURFACE))
		row.accessibility_name=row.text+"，"+row.status.text
		row.accessibility_description="收起" if row.expanded else "查看详情"
		row.queue_redraw()
		if not row.expanded: continue
		# One detail slip moves with the selection; never rebuild the phone
		# or steal focus when a teammate adds evidence to the current page.
		detail.get_parent().move_child(detail,i+1)
		picture.texture_normal=Seal.picture(ledger,id)
		picture.visible=picture.texture_normal!=null
		print_title.text=ledger.title(id)
		condition.text=ledger.description(id).replace("\n","")
		note.visible=done
		note.text=ledger.ENTRIES[id][2].replace("\n","") if done else ""
		date.visible=done or ledger.SETS.has(id)
		date.text=ledger.unlocked[id] if done else "单卷最佳   "+ledger.progress(id)
