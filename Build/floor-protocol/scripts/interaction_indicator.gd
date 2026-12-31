extends PanelContainer
## A passive view: progress and outcomes always come from the interaction owner.
const Chrome=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Ribbon=preload("res://scripts/field_ribbon.gd")
const Controls=preload("res://scripts/field_controls.gd")
const PAPER=Color("f1ede6")
const MUTED=Color("b7b2ad")
const AMBER=Color("e3c6a6")
const RED=Color("f07b62")
const GREEN=Color("b9cde0")
const COMPACT=["short","short_side","outlet"]
var current: Dictionary={}
var result_until=0.0
var dial: Control
var key_label: Label
var title_label: Label
var status_label: Label
var amount_label: Label
var tip_label: Label
var steps: HBoxContainer
var bar: ProgressBar
var pressure_row: HBoxContainer
var pressure_label: Label
var pressure_bar: ProgressBar
var skill_circle: Control
var card_layout="unset"
var campaign_caption: Control
var inset: MarginContainer
var shell: StyleBoxFlat
var escape_cue
var wrap_cue
var slats: Control
var packing_cue
var crossing_cue
var supply_parts=[]

func _ready():
	name="InteractionIndicator"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left=-290; offset_right=290; offset_top=-410; offset_bottom=-220
	var chrome=StyleBoxFlat.new()
	chrome.bg_color=Color("#0a0f12db")
	chrome.shadow_size=6; chrome.shadow_color=Color("#0608094a")
	add_theme_stylebox_override("panel",chrome)
	var margin=MarginContainer.new(); add_child(margin); inset=margin; shell=chrome
	for side in ["left","right"]: margin.add_theme_constant_override("margin_"+side,18)
	for side in ["top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",7); margin.add_child(body)
	var row=HBoxContainer.new(); row.add_theme_constant_override("separation",16); body.add_child(row)
	dial=Control.new(); dial.custom_minimum_size=Vector2(74,74); dial.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(dial); dial.draw.connect(draw_progress)
	key_label=make_label(dial,25,PAPER)
	key_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	key_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; key_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var description=VBoxContainer.new(); description.size_flags_horizontal=Control.SIZE_EXPAND_FILL; description.add_theme_constant_override("separation",3); row.add_child(description)
	title_label=make_label(description,20,PAPER); title_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status_label=make_label(description,16,AMBER)
	amount_label=make_label(description,14,MUTED)
	slats=Control.new()
	slats.custom_minimum_size=Vector2(62,51)
	slats.mouse_filter=Control.MOUSE_FILTER_IGNORE
	slats.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	slats.draw.connect(draw_slats)
	row.add_child(slats)
	slats.hide()
	steps=HBoxContainer.new(); steps.add_theme_constant_override("separation",8); body.add_child(steps)
	for direction in ["←","↑","→"]:
		var step=make_label(steps,18,MUTED); step.size_flags_horizontal=Control.SIZE_EXPAND_FILL; step.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; step.text=direction
	bar=make_bar(body,7)
	pressure_row=HBoxContainer.new(); pressure_row.add_theme_constant_override("separation",10); body.add_child(pressure_row)
	pressure_label=make_label(pressure_row,14,MUTED)
	pressure_bar=make_bar(pressure_row,5); pressure_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL; pressure_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	tip_label=make_label(body,14,MUTED); tip_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# Overlays must never consume mouse capture, movement or QTE input.
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	for control in find_children("*","Control",true,false): control.mouse_filter=Control.MOUSE_FILTER_IGNORE; control.focus_mode=Control.FOCUS_NONE
	skill_circle=preload("res://scripts/skill_check_indicator.gd").new(); get_parent().add_child(skill_circle)
	tree_exiting.connect(func():
		if is_instance_valid(skill_circle): skill_circle.queue_free())
	escape_cue=preload("res://scripts/hatch_escape_cue.gd").new()
	escape_cue.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(escape_cue); escape_cue.hide()
	wrap_cue=preload("res://scripts/bedside_wrap_cue.gd").new()
	wrap_cue.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(wrap_cue); wrap_cue.hide()
	packing_cue=preload("res://scripts/campaign/reserve_strip.gd").new()
	packing_cue.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(packing_cue); packing_cue.hide()
	crossing_cue=preload("res://scripts/bridge_crossing_cue.gd").new()
	crossing_cue.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(crossing_cue); crossing_cue.hide()
	draw.connect(draw_supply)
	Pad.watch(refresh_caps)
	hide()

func refresh_caps():
	if visible and not current.is_empty(): render(current)

func supply_action(data: Dictionary) -> Array:
	match data.status:
		"blocked": return ["",data.get("status_text","暂时无法操作")]
		"failed": return ["","操作失败",RED]
	var item=str(data.get("subject",""))
	var verb=str(data.title).trim_suffix(item)
	if data.status=="complete": return ["",Ribbon.Caption.new("已"+verb,item),GREEN]
	return [data.key,Ribbon.Caption.new("按住"+verb,item)]

func draw_supply():
	if card_layout!="supply" or current.is_empty(): return
	var progress=float(current.progress) if current.status in ["active","paused"] else -1.
	Ribbon.draw_row(self,supply_parts,Rect2(Vector2.ZERO,size),progress)

func receipt(data: Dictionary) -> bool:
	return data.get("source","")=="facility" and data.get("status","") in ["blocked","complete"]

func draw_progress():
	if current.is_empty(): return
	var center=dial.size*.5
	var value=clampf(float(current.get("progress",0)),0,1)
	var color=key_label.get_theme_color("font_color")
	var radius=22 if card_layout in COMPACT else 32
	if receipt(current):
		Controls.lamp(dial,center,radius,current.status=="complete")
		return
	if current.get("source","")=="facility": Controls.lens(dial,center,radius,color)
	else: dial.draw_circle(center,radius,Color("0d1012"),true,-1,true)
	dial.draw_arc(center,radius,-PI*.5,PI*1.5,96,Color(color,.28),3,true)
	if value>0 and (amount_label.visible or card_layout in COMPACT or current.get("source","")=="facility"):
		dial.draw_arc(center,radius,-PI*.5,-PI*.5+TAU*value,96,color,4,true)
	else:
		dial.draw_circle(center+Vector2(0,-radius),2.5,color,true,-1,true)
	if not key_label.visible:
		var half=Vector2(15,13) if card_layout in COMPACT else Vector2(21,18)
		Pad.draw(dial,Rect2(center-half,half*2.),str(current.get("key","E")),color)

func make_label(parent: Node,font_size: int,color: Color) -> Label:
	var label=Label.new(); label.add_theme_font_size_override("font_size",font_size); label.add_theme_color_override("font_color",color); parent.add_child(label); return label

func make_bar(parent: Node,height: float) -> ProgressBar:
	var progress=ProgressBar.new(); progress.custom_minimum_size.y=height; progress.max_value=1; progress.show_percentage=false
	var background=StyleBoxFlat.new(); background.bg_color=Color(0.296,0.289,0.294,.45)
	var fill=StyleBoxFlat.new(); fill.bg_color=AMBER
	progress.add_theme_stylebox_override("background",background); progress.add_theme_stylebox_override("fill",fill); parent.add_child(progress); return progress

func reset():
	current={}; result_until=0; hide(); skill_circle.reset()

func present(data: Dictionary,outcome: String=""):
	var now=Time.get_ticks_msec()/1000.0
	# A bite or a nearby downed teammate needs its cue immediately, even if
	# the preceding hold just completed on the same authoritative snapshot.
	if not data.is_empty() and data.get("status","")=="active" and result_until>now and data.get("id","")!=current.get("id",""):
		result_until=0
	if not data.is_empty() and (data.get("status","")=="secured" and current.get("id","")=="press" or (data.get("kind","")=="qte" or data.get("source","")=="revive") and data.get("source","")!=current.get("source","") or not data.get("skill_check",{}).is_empty() and data.get("id","")!=current.get("id","")):
		result_until=0; current=data; render(current); return
	if not outcome.is_empty() and not current.is_empty() and result_until==0:
		current=current.duplicate(true); current.status=outcome
		current.progress=1.0 if outcome=="complete" else current.get("progress",0.0)
		current.tip="可以继续下一步" if outcome=="complete" else "按现场提示重试"
		if current.get("kind","")=="push_route" and current.get("event","")=="D3-02" and outcome=="complete":
			current.title="物资车停稳" if current.id=="trolley" else "轮椅停稳"
		result_until=now+1.0
	if result_until>now: render(current); return
	result_until=0; current=data
	if current.is_empty(): hide(); skill_circle.reset(); return
	render(current)

func follow_campaign_caption(box: Control):
	campaign_caption=box
	# Narrated captions can appear between successive HUD updates.
	box.visibility_changed.connect(func():
		if not current.is_empty(): layout_card(current))

# Build bottom-up in exactly the order the six physical catches engage.
func draw_slats():
	var rows=clampf(float(current.get("progress",0.)),0.,1.)*6.
	for i in 6:
		var y=42.-i*8.
		slats.draw_rect(Rect2(1,y,60,6),Color("4b4944"))
		var amount=clampf(rows-float(i),0.,1.)
		if amount<=0.: continue
		var length=60.*amount
		slats.draw_rect(Rect2(1,y,length,6),Color("dfa971") if amount==1. else PAPER)
		if length>25.: slats.draw_rect(Rect2(20,y,5,6),Color("c9572b"))
		if amount==1.:
			for x in [6.,56.]: slats.draw_circle(Vector2(x,y+3.),1.55,Color("523223"))

func layout_card(data: Dictionary):
	slats.visible=data.get("event","")=="D1-03" and data.get("id","")=="board"
	if slats.visible: slats.queue_redraw()
	var assist=data.get("source","")=="assist"
	var escape=assist or (data.get("kind","")=="qte" and data.get("source","")=="escape")
	var wrap=data.has("wrap")
	var crossing=data.has("crossing")
	escape_cue.visible=escape; wrap_cue.visible=wrap; crossing_cue.visible=crossing
	var packing=data.has("tray")
	packing_cue.visible=packing
	var supply=data.get("source","")=="facility" and str(data.get("id","")).begins_with("supply_")
	inset.visible=not (escape or wrap or crossing or packing or supply)
	if not inset.visible and card_layout=="instrument":
		add_theme_stylebox_override("panel",shell)
	# A special cue can also be a hold (e.g. helping a trapped partner).
	if not inset.visible: grow_vertical=GROW_DIRECTION_END
	shell.shadow_size=0 if not inset.visible else 6
	if supply:
		if card_layout!="supply":
			card_layout="supply"; shell.bg_color=Color.TRANSPARENT
			set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		var part=supply_action(data)
		supply_parts=[part]
		var span=Ribbon.width(supply_parts)
		offset_left=-roundf(span*.5); offset_right=offset_left+span
		offset_top=Ribbon.TOP-450.; offset_bottom=offset_top+Ribbon.HEIGHT
		accessibility_name=(Pad.label(part[0])+" "+str(part[1])).strip_edges()
		queue_redraw()
		return
	if card_layout=="supply":
		accessibility_name=""
		queue_redraw()
	if packing:
		if card_layout!="packing":
			card_layout="packing"; shell.bg_color=Color.TRANSPARENT
			set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
			offset_left=36; offset_right=376; offset_top=-64; offset_bottom=104
		return
	if crossing and data.crossing.get("solo",false):
		if card_layout!="rail":
			card_layout="rail"; shell.bg_color=Color.TRANSPARENT
			set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			offset_left=36; offset_right=350; offset_top=32; offset_bottom=123
		return
	if assist or wrap or crossing:
		var side="crossing" if crossing else "wrap" if wrap else "assist"
		if card_layout!=side:
			card_layout=side; shell.bg_color=Color.TRANSPARENT
			set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
			offset_left=36; offset_right=362; offset_top=-53; offset_bottom=62
		return
	if escape:
		if card_layout!="escape":
			card_layout="escape"; shell.bg_color=Color.TRANSPARENT
			set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
			offset_left=-222; offset_right=222; offset_top=-238; offset_bottom=-56
		return
	# Keep the nurse's demonstration and the wounded forearm visible while
	# the player works. The ordinary hold panel stays beside these actions.
	var beside_care=(data.get("event","")=="D3-02" and data.get("id","") in ["surface","supplies","record"]) or (data.get("event","")=="D5-07" and data.get("id","") in ["dress","record"])
	var push=data.get("kind","")=="push_route"
	var caption_visible=is_instance_valid(campaign_caption) and campaign_caption.is_visible_in_tree()
	var by_caption=push and caption_visible
	var simple=data.get("kind","")=="hold" and not data.has("pressure") and data.get("tip","") in ["","松键暂停 · 保持对准操作位置","可以继续下一步"] and not data.has("deadline") and str(data.get("title","")).length()<=14
	if data.get("event","")=="D3-02" and (push or beside_care) and data.get("tip","") in ["","松键暂停 · 保持对准操作位置","可以继续下一步"]:
		simple=true; beside_care=false
	var layout="short_side" if simple and (slats.visible or caption_visible or push or data.get("source","")=="ride_fuel" or data.get("event","") in ["D2-04","D3-02","D3-04","D3-06","D5-06"]) and not beside_care else "instrument" if data.get("source","")=="facility" else "push_side" if by_caption else "push" if push else "care" if beside_care else "short" if simple else ""
	# The pack itself shows percent; keep the key and release cue clear
	# of both hands. A refusal or a teammate still gets the whole explanation.
	if data.get("event","")=="D2-03" and data.get("id","")=="charge":
		if data.get("status","") in ["idle","active","paused","pending","complete"]:
			layout="outlet"
		else:
			beside_care=true
			layout="care"
	if layout!=card_layout:
		if layout=="instrument" or card_layout=="instrument":
			add_theme_stylebox_override("panel",Controls.panel() if layout=="instrument" else shell)
		card_layout=layout
		title_label.visible=layout!="outlet"
		status_label.get_parent().alignment=BoxContainer.ALIGNMENT_CENTER if layout=="outlet" else BoxContainer.ALIGNMENT_BEGIN
		dial.accessibility_name=""
		var lean=layout in COMPACT
		dial.custom_minimum_size=Vector2.ONE*(52 if lean else 74)
		for side in ["top","bottom"]: inset.add_theme_constant_override("margin_"+side,5 if lean else 12)
		shell.bg_color=Color("#0a0f12ba") if lean else Color("#0a0f12db")
		shell.set_corner_radius_all(4 if lean else 0)
		set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if beside_care or by_caption or layout=="short_side" else Control.PRESET_CENTER_BOTTOM)
		grow_vertical=GROW_DIRECTION_BEGIN if layout=="short" else GROW_DIRECTION_END
		if layout=="outlet":
			anchor_left=.295; anchor_right=.295; anchor_top=.5; anchor_bottom=.5
			offset_left=-88; offset_right=88; offset_top=-46; offset_bottom=16
		elif layout=="short_side":
			offset_left=36; offset_right=384; offset_top=-53; offset_bottom=9
		elif lean:
			offset_left=-174; offset_right=174; # Two lines of the licensed CJK font need 67 px, not 62.
			# Keep the lower edge clear of the 690 px field prompt even
			# if a wider localisation wraps onto an extra line.
			offset_top=-286; offset_bottom=-218
		elif layout=="instrument":
			offset_left=-168; offset_right=168; offset_top=-252; offset_bottom=-152
		elif by_caption:
			# Below the task list and to the left of the grip/door sightline.
			offset_left=36; offset_right=420; offset_top=-244; offset_bottom=-94
		elif push:
			# Below the hands and corridor, above the campaign notice line.
			offset_left=-220; offset_right=220; offset_top=-310; offset_bottom=-160
		else:
			var half_width=168 if simple else 246
			offset_left=18 if beside_care else -half_width; offset_right=388 if beside_care else half_width
			offset_top=-90 if beside_care else -393; offset_bottom=10 if beside_care else -293
func render(data: Dictionary):
	layout_card(data)
	if card_layout=="supply":
		skill_circle.reset(); show()
		return
	if card_layout=="packing":
		packing_cue.sync(data); skill_circle.reset(); show()
		return
	if card_layout in ["crossing","rail"]:
		crossing_cue.sync(data); skill_circle.reset(); show()
		return
	if card_layout=="wrap":
		wrap_cue.sync(data); skill_circle.reset(); show()
		return
	if card_layout in ["escape","assist"]:
		escape_cue.sync(data); skill_circle.reset(); show()
		return
	var push=data.get("kind","")=="push_route"
	show()
	var status=str(data.get("status","idle"))
	var color=RED if status in ["wrong","blocked","failed","retry"] else GREEN if status in ["complete","secured"] else AMBER
	var key=str(data.get("key","E"))
	key_label.text=Pad.label(key); key_label.add_theme_color_override("font_color",color)
	key_label.visible=not receipt(data) and Pad.token(key).is_empty()
	dial.accessibility_name=key_label.text if not key_label.visible else ""
	key_label.add_theme_font_size_override("font_size",17 if key_label.text.length()>3 else 25)
	dial.queue_redraw()
	title_label.text=str(data.get("title","持续交互"))
	var names={"idle":"按住","active":"按住不放","paused":"按住继续","waiting":"同伴正在操作","wrong":"方向反了","blocked":"暂时无法操作","complete":"✓ 已完成","failed":"操作失败"}
	status_label.text=str(data.get("status_text",names.get(status,"持续操作"))) if status not in ["complete","failed"] else names[status]
	if receipt(data):
		if status=="complete": status_label.text="已完成"
		dial.accessibility_name=status_label.text
	status_label.add_theme_color_override("font_color",color)
	var progress=clampf(float(data.get("progress",0)),0,1)
	var seconds=float(data.get("seconds",0))
	amount_label.visible=card_layout not in COMPACT and bool(data.get("show_progress",not push or data.has("progress")))
	bar.visible=false # The key ring shares this value; no duplicate meter.
	if push:
		amount_label.text="路程 <1%" if progress>0 and progress<.01 else "路程 %d%%"%floori(progress*100)
	else: amount_label.text="%d%%"%roundi(progress*100)
	if seconds>0 and status not in ["complete","failed"]: amount_label.text+="  ·  还需 %.1f 秒"%maxf(0,seconds*(1-progress))
	if data.has("deadline") and status not in ["complete","failed"]: amount_label.text+="  ·  剩余 %d 秒"%ceili(maxf(0,float(data.deadline)))
	bar.value=progress; bar.get_theme_stylebox("fill").bg_color=color
	steps.visible=data.get("kind","")=="qte"
	if steps.visible:
		var phase=clampi(int(data.get("step",0)),0,3)
		var keys=data.get("step_keys",["←","↑","→"])
		for i in 3:
			var symbol=str(keys[i]); var marker="✓ " if i<phase else "▶ " if i==phase else ""
			var label=steps.get_child(i); label.text=marker+(Pad.label(symbol) if not symbol.is_empty() else "第%d段"%(i+1))
			label.add_theme_color_override("font_color",GREEN if i<phase else color if i==phase else MUTED)
	pressure_row.visible=data.has("pressure") and status not in ["complete","failed"]
	if pressure_row.visible:
		var pressure=clampf(float(data.pressure),0,100); pressure_label.text="盖板压力 %d%%"%roundi(pressure); pressure_bar.value=pressure/100
		pressure_bar.get_theme_stylebox("fill").bg_color=RED if pressure>=65 else AMBER
	tip_label.text=str(data.get("tip",""))
	tip_label.visible=not tip_label.text.is_empty() and tip_label.text not in ["松键暂停 · 保持对准操作位置","可以继续下一步"]
	if not tip_label.visible and status=="active" and not data.has("status_text"): status_label.text="松开暂停"
	if card_layout=="outlet":
		status_label.text={"idle":"按住充电","active":"松开暂停","paused":"按住继续","pending":"等待确认","complete":"已充满"}[status]
		tip_label.hide()
		if status=="complete": key_label.text="✓"; key_label.show()
		dial.accessibility_name="便携电源 %d%% · %s %s"%[floori(progress*100),key_label.text,status_label.text]
	elif card_layout in COMPACT:
		if status=="active" and not data.has("status_text"):
			status_label.text="松开暂停" if seconds<=0 else "松开暂停     %.1f 秒"%maxf(0,seconds*(1-progress))
		elif status=="paused":
			status_label.text="按住继续    %d%%"%roundi(progress*100)
	if slats.visible:
		# Match the authoritative task title; the day clock suppresses
		# a duplicate objective while this live instrument is on screen.
		var amount="%d / 6"%floori(progress*6.)
		if status=="active" and not data.has("status_text"): status_label.text=amount+"    松开暂停"
		elif status=="paused" and not data.has("status_text"): status_label.text=amount+"    按住继续"
	if Pad.active:
		status_label.text=Pad.instruction(status_label.text)
		tip_label.text=Pad.instruction(tip_label.text)
	skill_circle.present(data.get("skill_check",{}) if status not in ["complete","failed"] else {})
