extends Control
## Same number and colours as the wrist band and the counterfoil. The
## host's live row owns each impression. Never infer one from party flags.
const Registry=preload("res://scripts/registry_skin.gd")
const Tags=preload("res://scripts/campaign/safe07_route_tags.gd")
const Replacement=preload("res://scripts/campaign/replacement.gd")
const FACE=Registry.BODY
const DIGITS=Registry.INDEX
const PAPER=Color("f1e1bd")
const BLUE=Color("1a478b")
const INK=Color("102c55")
const FADED=Color("877d66")
const VERMILION=Color("ac3724")
# Columns: register / exam / meal / meal collected. Rows: stamped / next / later.
const SEAL_X=[7,319,624,930,1248]
const SEAL_Y=[8,426,843,1249]
const STAMPS=[["register","登记"],["medical","体检"],["meal","用餐"]]
const RECORDS=[["morning_knock","08:20  门外的声音","notifications"],["morning_echo","投递口","juxin"],["morning_list","早餐名单","tasks"],["morning_log","医务门禁","network"]]
# Only an opened pass needs these sheets; the field dial calls stamp() statically.
const STOCK=preload("res://assets/second_name/overprint.png")
var seals: Texture2D=load("res://assets/safe07/printing/reception/seals.png")
var resident={}
var holder={}
var disputed={}
var room=""
var serial=""
var repeated=false
var morning=false
var bed=-1

# The dial and the map use the same printed department symbols.
static func stamp(canvas: CanvasItem,at: Vector2,kind: String,ink: Color):
	var title="接待台" if kind=="register" else "医务台" if kind=="medical" else "配餐台"
	Tags.emblem(canvas,at,title,32,ink)

func issue(c):
	var peer=c.game.multiplayer.get_unique_id()
	resident=c.safe07.live_row(peer)
	holder=Replacement.personal(c.public,peer)
	bed=int(resident.get("bed",-1)) if resident.get("register",false) else -1
	serial=""; room=""
	if resident.get("register",false): serial=holder.serial
	if bed>=0 and bed<c.safe07.BED_POINTS.size():
		room="%s寝室  %02d 床"%["西" if c.safe07.room_for(bed)=="safe_room_left" else "东",bed+1]
	var facts=c.public.get("evidence",{})
	morning=c.public.stage=="morning"
	disputed=Replacement.public_card(c.public) if morning and facts.has("morning_list") else {}
	repeated=not disputed.is_empty() and serial==disputed.serial
	name="ResidentPass"
	custom_minimum_size.y=(108 if morning else 218)+(55 if resident.get("meal_taken",false) else 0)+(53 if not disputed.is_empty() else 0)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	accessibility_name="SAFE-07  "+("待登记" if serial.is_empty() else serial+"  "+room)
	for pair in STAMPS:
		if resident.get(pair[0],false): accessibility_name+="  "+pair[1]+"完成"
	if repeated: accessibility_name+="  被替代者，12 和 13 写的都是我的号码"
	accessibility_description="临时安置"
	if room.is_empty(): accessibility_description+="，未领腕带"
	if resident.get("meal_taken",false):
		if not resident.get("meal",false): accessibility_description+="，已领餐"
		accessibility_description+="，%02d  "%holder.portion+serial+("  已横筷" if resident.get("rested_sticks",false) else "  配餐联")
	if not disputed.is_empty(): accessibility_description+="，早餐名单 12、13  "+disputed.name+"  "+disputed.serial
	queue_redraw()

func page(apps):
	var c=apps.c
	issue(c)
	c.panel_body.add_child(self)
	var step=c.safe_guidance()
	var next=apps.row(c.panel_body)
	next.alignment=BoxContainer.ALIGNMENT_CENTER
	var pin=TextureRect.new(); pin.texture=apps.Glass.icon("terminal" if step.key.is_empty() else "map")
	pin.modulate=Color("9dcdff"); pin.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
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

# A single counterfoil on the phone. The disputed receipt is not proof
# that the observer collected dinner, or that the observer was copied.
func perforate(y: float):
	for i in range(5,int(size.x)-6,10):
		draw_line(Vector2(i,y),Vector2(i+5,y),Color(BLUE,.49),1.4)
	for x in [0.,size.x]: draw_circle(Vector2(x,y),4.,INK)

func coupons(y: float):
	if resident.get("meal_taken",false):
		perforate(y)
		print_at(18,y+36,"%02d"%holder.portion,27,BLUE,-1,DIGITS)
		print_at(81,y+36,serial,25,INK,-1,DIGITS)
		print_at(size.x-102,y+34,"已横筷" if resident.get("rested_sticks",false) else "配餐联",18,BLUE,89)
		y+=55
	if not disputed.is_empty():
		perforate(y)
		print_at(16,y+34,"12 / 13",19,VERMILION,-1,DIGITS)
		print_at(81,y+34,disputed.serial,25,VERMILION,-1,DIGITS)
		var width=size.x-181.
		var person=disputed.name
		if FACE.get_string_size(person,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x>width:
			person=person.left(maxi(1,int(width/18.)-1))+"…"
		print_at(167,y+33,person,18,VERMILION,width)

func _draw():
	var w=size.x
	draw_texture_rect(STOCK,Rect2(0,0,w,size.y),false)
	draw_string(DIGITS,Vector2(17,32),"SAFE-07",HORIZONTAL_ALIGNMENT_LEFT,-1,25,BLUE)
	print_at(w-117,31,"被替代者" if repeated else "接待副联",19,VERMILION if repeated else BLUE,104)
	draw_line(Vector2(15,41),Vector2(w-15,41),BLUE,2.)
	draw_line(Vector2(15,45),Vector2(w-15,45),BLUE)
	if serial: print_at(19,91,serial,34,INK,-1,DIGITS)
	else: Tags.tag(self,Rect2(16,60,122,34),"待登记")
	if room.is_empty():
		Tags.tag(self,Rect2(w-165,60,147,34),"未领腕带")
	else:
		Tags.tag(self,Rect2(w-172,60,108,34),room.get_slice(" ",0))
		draw_texture_rect_region(Tags.BEDS,Rect2(w-61,60,45,34),Rect2(Tags.Rooms.bedside(bed)))
	if not morning: impressions(w)
	coupons(108 if morning else 218)

func impressions(w: float):
	draw_line(Vector2(15,108),Vector2(w-15,108),Color(BLUE,.4))
	var current=true
	for i in STAMPS.size():
		var done=resident.get(STAMPS[i][0],false)
		var row=0 if done else 1 if current else 2
		var col=3 if i==2 and not done and resident.get("meal_taken",false) else i
		var src=Rect2(SEAL_X[col],SEAL_Y[row],SEAL_X[col+1]-SEAL_X[col],SEAL_Y[row+1]-SEAL_Y[row])
		draw_texture_rect_region(seals,Rect2(roundf(w*(i+.5)/3.)-34,115,68,91),src)
		if not done: current=false
