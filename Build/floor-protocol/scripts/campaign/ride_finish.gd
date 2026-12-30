extends VBoxContainer
## A paint job is quoted against one registration, not one model. Nothing
## touches the network or live car while trying swatches or turning the model.
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
const Round=preload("res://scripts/campaign/watch_round.gd")
const Paint=Round.Paint
const Booth=preload("res://scripts/campaign/ride_turntable.gd")
const PALETTE=["ff8015","cb2244","8d4cbb","2946c6","3186cd","23847b","a6c752","f6ca43","c68e54","edf1ec","97a4ba","262d34"]
const TONES=["日落橙","朱砂","藤花","群青","滨海蓝","孔雀青","青柠","麦浪","铜金","瓷白","钛银","玄灰"]
var desk
var apps
var key=""
var original={}
var draft={}
var region=0
var color_key="body"
var coat_key="finish"
var preview
var surfaces=[]
var stock: Button
var swatches=[]
var finishes=[]
var field: LineEdit
var save: Button
var info: Label
var waiting=false
var changed_at=0

func button(parent: Control,title: String,action: Callable) -> Button:
	var b=apps.action(parent,title,action)
	b.add_theme_font_size_override("font_size",16)
	b.custom_minimum_size.y=37
	b.autowrap_mode=TextServer.AUTOWRAP_OFF
	return b

func compact(parent):
	var row=apps.row(parent)
	row.add_theme_constant_override("separation",6)
	return row

func setup(owner_desk,unit: String):
	desk=owner_desk; apps=desk.apps; key=unit
	original=desk.c.public.watch_round[key].get("paint",{}).duplicate()
	draft=original.duplicate()
	name="RideFinish"
	add_theme_constant_override("separation",6)
	var title=compact(self)
	var close=button(title,"‹ 车库",desk.workshop.bind(""))
	close.name="ClosePaint"; close.theme_type_variation=&"PhoneQuiet"
	close.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	var heading=apps.text(title,Round.label(unit),18)
	heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var floor_panel=PanelContainer.new()
	floor_panel.add_theme_stylebox_override("panel",Glass.plate(Glass.SURFACE,18,4))
	add_child(floor_panel)
	var stage=compact(floor_panel)
	preview=Booth.new()
	var left=button(stage,"‹",preview.orbit.bind(-PI*.25))
	stage.add_child(preview)
	preview.setup(Round.kind(key),draft)
	preview.custom_minimum_size.y=142
	var right=button(stage,"›",preview.orbit.bind(PI*.25))
	for b in [left,right]:
		b.custom_minimum_size.x=33
		b.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size",30)
		b.theme_type_variation=&"PhoneQuiet"
	left.accessibility_name="向左旋转"; right.accessibility_name="向右旋转"
	var parts=compact(self)
	for i in 2:
		var b=button(parts,["车身","轮毂"][i],target.bind(i))
		b.name=["PaintBody","PaintRim"][i]
		surfaces.append(b)
	stock=button(parts,"还原车身",factory)
	stock.name="PaintStock"; stock.tooltip_text="只还原当前部位"
	var rack=GridContainer.new()
	rack.columns=6; rack.add_theme_constant_override("h_separation",7); rack.add_theme_constant_override("v_separation",6)
	add_child(rack)
	for i in PALETTE.size():
		var b=button(rack,"",choose.bind(PALETTE[i]))
		b.name="Swatch_"+PALETTE[i]
		b.custom_minimum_size=Vector2(34,32)
		b.accessibility_name=TONES[i]; b.tooltip_text=TONES[i]+"  #"+PALETTE[i].to_upper()
		swatches.append(b)
	var pigment=compact(self)
	var tag=apps.text(pigment,"自选色号",16,Glass.MUTED)
	tag.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	field=LineEdit.new(); field.name="PaintRGB"
	field.placeholder_text="#RRGGBB"; field.max_length=7
	field.custom_minimum_size.x=127; field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.text_changed.connect(entered)
	field.text_submitted.connect(func(_t):field.release_focus())
	field.accessibility_name="十六进制颜色"
	pigment.add_child(field)
	var reset=button(pigment,"全部还原",reset_all)
	reset.name="PaintReset"
	for row in 2:
		var strip=compact(self)
		for i in 3:
			var index=row*3+i
			var b=button(strip,Paint.NAMES[index],finish.bind(index))
			b.name="Finish_"+Paint.FINISHES[index]
			finishes.append(b)
	info=apps.text(self,"",15,Glass.MUTED)
	save=button(self,"确认喷漆",submit)
	save.name="ApplyPaint"; save.theme_type_variation=&"PhoneMint"
	target(0)

func target(i: int):
	region=i
	stock.text="还原车身" if i==0 else "还原轮毂"
	color_key="body" if i==0 else "rim"
	coat_key="finish" if i==0 else "rim_finish"
	for k in surfaces.size():
		surfaces[k].theme_type_variation=&"PhonePrimary" if k==region else &"PhoneQuiet"
	refresh()

func stock_code() -> String:
	return Paint.SAMPLES[Round.kind(key)][region]

func choose(code: String):
	draft[color_key]=code
	if not draft.has(coat_key): draft[coat_key]="metallic" if region else "pearl"
	refresh()

func finish(i: int):
	draft[coat_key]=Paint.FINISHES[i]
	choose(draft.get(color_key,stock_code()))

func factory():
	draft.erase(color_key); draft.erase(coat_key)
	refresh()

func reset_all():
	draft.clear()
	refresh()

func entered(value: String):
	var code=value.trim_prefix("#").to_lower()
	if not Paint.pigment_code(code):
		info.text="请输入六位色号，例如 23847B"
		info.add_theme_color_override("font_color",Glass.APRICOT)
		save.disabled=true
		return
	draft[color_key]=code
	if not draft.has(coat_key): draft[coat_key]="metallic" if region else "pearl"
	refresh(false)

func description(part: String,coat: String) -> String:
	if not draft.has(part): return "原厂"
	return Paint.NAMES[Paint.FINISHES.find(draft[coat])]+" #"+draft[part].to_upper()

func refresh(rewrite=true):
	var hex=draft.get(color_key,"")
	if rewrite: field.text="#"+hex.to_upper() if hex!="" else ""
	field.placeholder_text="#"+stock_code().to_upper()
	for i in PALETTE.size():
		var color=Color(PALETTE[i])
		var b=swatches[i]
		var selected=PALETTE[i]==hex
		b.text="✓" if selected else ""
		var ink=Glass.BACKGROUND if color.get_luminance()>.51 else Color.WHITE
		for state in ["normal","hover","pressed"]:
			var box=Glass.plate(color,10,2)
			box.border_color=Color.WHITE if state!="normal" or selected else Glass.RULE
			box.set_border_width_all(2 if selected else 1)
			b.add_theme_stylebox_override(state,box)
			b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink)
	for i in finishes.size():
		finishes[i].theme_type_variation=&"PhonePrimary" if draft.get(coat_key)==Paint.FINISHES[i] else &"PhoneTab"
	preview.set_coat(draft)
	info.add_theme_color_override("font_color",Glass.MUTED)
	info.text="车身 "+description("body","finish")+"  ·  轮毂 "+description("rim","rim_finish")
	save.text="恢复整车原厂涂装" if draft.is_empty() and original!=draft else "确认喷漆" if original!=draft else "当前涂装"
	save.disabled=original==draft or waiting

func submit():
	if save.disabled or waiting or not Paint.valid(draft): return
	waiting=true; changed_at=Time.get_ticks_msec()
	save.disabled=true; save.text="正在登记…"
	desk.c.request("ride_paint",key,Paint.encode(original)+":"+Paint.encode(draft))

func _process(_dt):
	if not is_visible_in_tree(): return
	var data=desk.c.public.watch_round.get(key,{})
	var active=data.get("paint",{})
	if data.is_empty():
		desk.workshop(""); return
	if active!=original:
		var applied=waiting and active==draft
		waiting=false; original=active.duplicate(); draft=original.duplicate()
		refresh()
		info.text="已登记新涂装" if applied else "车漆已更新，请按新涂装重新预览"
		info.add_theme_color_override("font_color",Glass.GREEN if applied else Glass.APRICOT)
	elif waiting and Time.get_ticks_msec()-changed_at>3000:
		waiting=false; refresh()
		info.text="未登记，请确认车辆空闲且手机有信号"
		info.add_theme_color_override("font_color",Glass.APRICOT)
