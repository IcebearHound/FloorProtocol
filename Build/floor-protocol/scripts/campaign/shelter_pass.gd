extends Control
## Same number and colours as the wrist band and the counterfoil. The
## host's live row owns each impression. Never infer one from party flags.
const Registry=preload("res://scripts/registry_skin.gd")
const FACE=Registry.BODY
const DIGITS=Registry.INDEX
const PAPER=Color("f1e1bd")
const JADE=Color("175550")
const INK=Color("203b39")
const FADED=Color("877d66")
const VERMILION=Color("ac3724")
# Columns: register / exam / meal / meal collected. Rows: stamped / next / later.
const SEAL_X=[7,319,624,930,1248]
const SEAL_Y=[8,426,843,1249]
const STAMPS=[["register","登记"],["medical","体检"],["meal","用餐"]]
const RECORDS=[["morning_knock","08:20  门外的声音","notifications"],["morning_echo","投递口","juxin"],["morning_list","早餐名单","tasks"],["morning_log","医务门禁","network"]]
# Only an opened pass needs these sheets; the field dial calls stamp() statically.
var stock: Texture2D=load("res://assets/safe07/printing/reception/pass.png")
var seals: Texture2D=load("res://assets/safe07/printing/reception/seals.png")
var resident={}
var room=""
var serial=""
var repeated=false
var morning=false
var bed=-1

# The field dial still needs a tintable, unlabelled mark inside its progress arc.
static func stamp(canvas: CanvasItem,at: Vector2,kind: String,ink: Color):
	canvas.draw_set_transform(at)
	match kind:
		"register":
			canvas.draw_rect(Rect2(-12,-15,24,31),ink,false,2.3,true)
			canvas.draw_rect(Rect2(-6,-18,12,6),ink)
			canvas.draw_polyline(PackedVector2Array([Vector2(-7,2),Vector2(-2,7),Vector2(8,-4)]),ink,2.6,true)
		"medical":
			canvas.draw_polyline(PackedVector2Array([Vector2(-20,0),Vector2(-12,0),Vector2(-7,-9),Vector2(0,15),Vector2(6,-15),Vector2(11,0),Vector2(20,0)]),ink,2.6,true)
		"take","eat","meal":
			canvas.draw_arc(Vector2(0,-3),16,0,PI,28,ink,2.4,true)
			canvas.draw_line(Vector2(-19,-3),Vector2(19,-3),ink,2.4,true)
			canvas.draw_line(Vector2(-7,15),Vector2(7,15),ink,2.4,true)
			for i in [0,6]: canvas.draw_line(Vector2(-5,-4),Vector2(13+i,-18+i),ink,2.2,true)
	canvas.draw_set_transform(Vector2.ZERO)

func issue(c):
	resident=c.safe07.live_row(c.game.multiplayer.get_unique_id())
	bed=int(resident.get("bed",-1)) if resident.get("register",false) else -1
	serial=""; room=""
	if resident.get("register",false): serial="S-"+str(c.public.code)
	if bed>=0 and bed<c.safe07.BED_POINTS.size():
		room="%s寝室  %02d 床"%["西" if c.safe07.BED_POINTS[bed].x<0 else "东",bed+1]
	var facts=c.public.get("evidence",{})
	morning=c.public.stage=="morning"
	repeated=morning and resident.get("meal_taken",false) and facts.has("morning_list")
	name="ResidentPass"
	custom_minimum_size.y=(108 if morning else 218)+(55 if resident.get("meal_taken",false) else 0)+(46 if repeated else 0)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name="SAFE-07  "+("待登记" if serial.is_empty() else serial+"  "+room)
	for pair in STAMPS:
		if resident.get(pair[0],false): accessibility_name+="  "+pair[1]+"完成"
	if repeated: accessibility_name+="  12 和 13 的登记号相同"
	accessibility_description="临时安置"
	if room.is_empty(): accessibility_description+="，未领腕带"
	if resident.get("meal_taken",false):
		if not resident.get("meal",false): accessibility_description+="，已领餐"
		accessibility_description+="，12  "+serial+("  已横筷" if resident.get("rested_sticks",false) else "  配餐联")
		if repeated: accessibility_description+="，13  "+serial+"  早餐名单"
	queue_redraw()

func page(apps):
	var c=apps.c
	issue(c)
	c.panel_body.add_child(self)
	var step=c.safe_guidance()
	var next=apps.row(c.panel_body)
	next.alignment=BoxContainer.ALIGNMENT_CENTER
	var pin=TextureRect.new(); pin.texture=apps.Glass.icon("terminal" if step.key.is_empty() else "map")
	pin.modulate=Color("87d1bf"); pin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pin.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; pin.custom_minimum_size=Vector2(42,44)
	next.add_child(pin)
	var action=apps.text(next,step.text,21)
	action.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if not step.key.is_empty():
		var map=apps.action(c.panel_body,"查看交接区平面图",apps.phone.open.bind("map"))
		map.theme_type_variation="PhonePrimary"
		map.custom_minimum_size.y=48
	if c.public.stage=="morning":
		for entry in RECORDS:
			var record=c.public.get("evidence",{}).get(entry[0],{})
			if not record.is_empty(): add_record(apps,entry,record.text)

func add_record(apps,entry: Array,transcript: String):
	var scroll=apps.c.panel_body.get_parent()
	var column=VBoxContainer.new()
	apps.c.panel_body.add_child(column)
	var note=apps.text(column,transcript,18)
	note.hide()
	# Offer the two original documents only after both have been found.
	# Keep these actions inside the unfolded transcript, never over a scene.
	var match_key={"morning_list":"meal","morning_log":"morning_knock"}.get(entry[0],"")
	var compare: Button
	if not match_key.is_empty() and apps.c.public.evidence.has(match_key):
		var label="对照昨晚的餐票" if match_key=="meal" else "对照门外的声音"
		compare=apps.action(column,label,func():
			apps.record_target=preload("res://scripts/campaign/record_index.gd").COMPARE+"fact:"+entry[0]
			apps.phone.open("evidence"))
		compare.name="Compare_"+entry[0]
		compare.hide()
	var toggle=apps.action(column,entry[1],func():
		note.visible=not note.visible
		if compare: compare.visible=note.visible
		if note.visible:
			apps.c.services.notifications.read_transcript(entry[0])
			reveal(scroll,column,note)
	,entry[2])
	column.move_child(toggle,0)
	toggle.name=entry[0]
	toggle.toggle_mode=true
	toggle.alignment=HORIZONTAL_ALIGNMENT_LEFT

func reveal(scroll: ScrollContainer,column: Control,note: Label):
	# The scroll range only includes an unfolded transcript after relayout.
	var start=scroll.scroll_vertical
	await get_tree().process_frame
	if is_instance_valid(note) and note.is_visible_in_tree() and scroll.scroll_vertical==start:
		scroll.ensure_control_visible(column)

func print_at(x: float,y: float,text: String,height: int,color: Color,width=-1.,font=FACE):
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,height,color)

# The phone and the map give the same pass different widths. Stretch only
# the unprinted centre; both end labels and the perforations stay legible.
func strip(y: float,h: float,top: int,bottom: int,header:=false):
	var cuts=[0,353,923,1254] if header else [0,244,900,1254]
	var left=119. if header else 65.
	var right=96.
	var fit=minf(1.,size.x/(left+right+76.))
	var edges=[0.,roundf(left*fit),size.x-roundf(right*fit),size.x]
	for i in 3:
		var src=Rect2(cuts[i],top,cuts[i+1]-cuts[i],bottom-top)
		draw_texture_rect_region(stock,Rect2(edges[i],y,edges[i+1]-edges[i],h),src)

func coupons(y: float):
	strip(y,5,635,654)
	if resident.get("rested_sticks",false):
		strip(y+5,50,836,1027)
	else:
		strip(y+5,50,654,831)
	print_at(82,y+37,serial,25,JADE,-1,DIGITS)
	if repeated:
		strip(y+55,46,1032,1251)
		print_at(82,y+85,serial,25,VERMILION,-1,DIGITS)

func _draw():
	var w=size.x
	strip(0,46,1,181,true)
	draw_texture_rect_region(stock,Rect2(0,46,w,62),Rect2(1,184,1252,207))
	print_at(19,91,serial if serial else "待登记",34 if serial else 24,INK,-1,DIGITS if serial else FACE)
	print_at(w-178,89,room if room else "未领腕带",21,JADE if room else FADED,166)
	if not morning: impressions(w)
	if resident.get("meal_taken",false):
		coupons(108 if morning else 218)

func impressions(w: float):
	draw_texture_rect_region(stock,Rect2(0,108,w,110),Rect2(1,392,1252,241))
	var current=true
	for i in STAMPS.size():
		var done=resident.get(STAMPS[i][0],false)
		var row=0 if done else 1 if current else 2
		var col=3 if i==2 and not done and resident.get("meal_taken",false) else i
		var src=Rect2(SEAL_X[col],SEAL_Y[row],SEAL_X[col+1]-SEAL_X[col],SEAL_Y[row+1]-SEAL_Y[row])
		draw_texture_rect_region(seals,Rect2(roundf(w*(i+.5)/3.)-34,115,68,91),src)
		if not done: current=false
