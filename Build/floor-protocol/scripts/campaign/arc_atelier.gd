extends RefCounted
## A local draft for one SKU. Neither the quote nor the caller's choice
## changes until Apply. Reuse the garage's pigment and material vocabulary.
const Catalog=preload("res://scripts/campaign/arc_catalog.gd")
const Finish=preload("res://scripts/campaign/ride_finish.gd")
const Paint=Catalog.Round.Paint
const COLORS=Finish.PALETTE
const TONES=Finish.TONES
const PARTS=["body","rim"]
const LAYERS=["finish","rim_finish"]
var sheet
var draft: Dictionary
var part=0
var surfaces=[]
var samples=[]
var textures=[]
var field: LineEdit
var current: Label
var summary: Label
var apply_key: Button

static func tone(code: String) -> String:
	var i=COLORS.find(code)
	return TONES[i] if i>=0 else "#"+code.to_upper()

static func color_name(sku: String,coat: Dictionary,rim=false) -> String:
	if rim: return tone(coat.rim) if coat.has("rim") else "原厂"
	if coat.has("body"):
		if sku=="jade" and coat.body==Catalog.paint(sku).body: return Catalog.trim(sku)
		return tone(coat.body)
	return Catalog.trim(Catalog.model(sku))

static func surface(sku: String,coat: Dictionary,rim=false) -> String:
	var result=color_name(sku,coat,rim)
	var layer=coat.get(LAYERS[int(rim)])
	if layer: result+="·"+Paint.NAMES[Paint.FINISHES.find(layer)]
	return result

static func describe(sku: String,coat: Dictionary) -> String:
	return "车身 "+surface(sku,coat)+"    轮毂 "+surface(sku,coat,true)

func build(gallery):
	sheet=gallery
	draft=sheet.coat().duplicate()
	var mobile=sheet.mobile
	var x=17 if mobile else 702
	var width=386 if mobile else 375
	var step=(width+7.)/3.
	var y=249 if mobile else 147
	var h=36 if mobile else 45
	if mobile:
		sheet.photograph(Rect2(0,53,420,146),sheet.sku,draft)
	else:
		sheet.photograph(Rect2(25,100,636,319),sheet.sku,draft)
		sheet.caption(Rect2(31,430,626,52),Catalog.title(sheet.sku),30,sheet.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
		summary=sheet.caption(Rect2(32,484,624,39),"",19,sheet.BLUE)
		sheet.caption(Rect2(32,523,605,35),"拖动车辆查看漆面。试驾和交车都按选色配车。",17,sheet.SUB)
		sheet.press("ArcEdit",Rect2(31,572,133,46),"返回",sheet.back)
		sheet.plate(Rect2(681,99,1,520),sheet.LINE)
	current=sheet.caption(Rect2(x,203 if mobile else 92,width-130,40 if mobile else 44),"",17 if mobile else 19,sheet.INK,HORIZONTAL_ALIGNMENT_LEFT,true)
	field=LineEdit.new()
	field.name="ArcRGB"; field.max_length=7
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.accessibility_name="自选六位十六进制色号"
	field.tooltip_text="自选色号，例如 #2946C6"
	field.add_theme_font_size_override("font_size",17)
	field.add_theme_color_override("font_color",sheet.INK)
	field.add_theme_color_override("font_placeholder_color",sheet.SUB)
	field.add_theme_color_override("caret_color",sheet.BLUE)
	field.add_theme_stylebox_override("normal",sheet.finish(sheet.PURE,7,sheet.LINE))
	field.add_theme_stylebox_override("focus",sheet.finish(Color.TRANSPARENT,7,sheet.BLUE))
	sheet.place(field,Rect2(x+width-123,203 if mobile else 95,123,40))
	field.mouse_filter=Control.MOUSE_FILTER_STOP
	field.text_changed.connect(entered)
	field.text_submitted.connect(func(_text):field.release_focus())
	for i in 3:
		var b=sheet.press(["ArcBody","ArcRim","ArcFactory"][i],Rect2(x+step*i,y,step-7,h),["车身","轮毂","原厂色"][i],target.bind(i))
		if i==2: b.tooltip_text="还原当前部位的原厂色"
		surfaces.append(b)
	y+=h+(5 if mobile else 19)
	var pitch=45 if mobile else 66
	for i in COLORS.size():
		var r=Rect2(x+(i%6)*width/6.,y+i/6*pitch,width/6.,pitch-3)
		var b=sheet.press("ArcTint_"+COLORS[i],r,TONES[i],choose.bind(COLORS[i]))
		b.tooltip_text=TONES[i]+"  #"+COLORS[i].to_upper()
		samples.append(b)
	y+=2*pitch+(3 if mobile else 18)
	for i in Paint.FINISHES.size():
		var r=Rect2(x+i%3*step,y+(i/3)*(h+6),step-7,h)
		textures.append(sheet.press("ArcFinish_"+Paint.FINISHES[i],r,Paint.NAMES[i],material.bind(i)))
	if not mobile:
		sheet.caption(Rect2(x,448,width,41),"选色免费    /    可输入自选色号",17,sheet.SUB,HORIZONTAL_ALIGNMENT_CENTER)
		sheet.plate(Rect2(x,499,width,1),sheet.LINE)
	var footer=464 if mobile else 563
	var height=46 if mobile else 54
	sheet.press("ArcReset",Rect2(x,footer,149,height),"还原展车",reset)
	apply_key=sheet.press("ArcApply",Rect2(x+158,footer,width-158,height),"应用车漆",sheet.accept_color)
	update()

func target(index: int):
	if index==2:
		draft.erase(PARTS[part]); draft.erase(LAYERS[part])
	else: part=index
	update()

func reset():
	draft=Catalog.paint(sheet.sku)
	update()

func sample() -> String:
	return Paint.SAMPLES[Catalog.model(sheet.sku)][part]

func material(index: int):
	draft[LAYERS[part]]=Paint.FINISHES[index]
	choose(draft.get(PARTS[part],sample()))

func entered(value: String):
	var code=value.trim_prefix("#").to_lower()
	if not Paint.pigment_code(code):
		current.text="请填六位色号，如 FF8015"
		current.add_theme_color_override("font_color",sheet.ERROR)
		apply_key.disabled=true
		return
	choose(code,false)

func choose(code: String,rewrite=true):
	draft[PARTS[part]]=code
	if not draft.has(LAYERS[part]): draft[LAYERS[part]]="metallic" if part else "pearl"
	update(rewrite)

func update(rewrite=true):
	var code=draft.get(PARTS[part],"")
	var layer=draft.get(LAYERS[part],"")
	sheet.booth.set_coat(draft)
	field.placeholder_text="#"+sample().to_upper()
	if rewrite: field.text="#"+code.to_upper() if not code.is_empty() else ""
	current.add_theme_color_override("font_color",sheet.INK)
	current.text=("轮毂  " if part else "车身  ")+surface(sheet.sku,draft,part==1)
	if summary: summary.text=describe(sheet.sku,draft)
	for i in 3: surfaces[i].highlight(part==i or (i==2 and code.is_empty()))
	for i in COLORS.size(): samples[i].highlight(COLORS[i]==code)
	for i in textures.size(): textures[i].highlight(Paint.FINISHES[i]==layer)
	apply_key.disabled=false
