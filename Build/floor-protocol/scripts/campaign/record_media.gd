extends Control
## Original covers for material without a local photograph. Actual photos,
## camera frames and session-specific TV artwork are never re-created.
const Ink=preload("res://scripts/registry_skin.gd")
const Pass=preload("res://scripts/campaign/shelter_pass.gd")
const Print=preload("res://scripts/campaign/archive_print.gd")
const Backline=preload("res://scripts/campaign/backline_sheet.gd")
var insert
const PAPER=Color("e3dcc7")
const DARK=Color("171b1b")
const TEAL=Color("92cbbd")
const RUST=Color("eb9262")
var still: Texture2D
var negative: Texture2D
var film: Control
var work_order
var item: Dictionary
var caption=""
var serial=""
var resident_name=""
var shelter_art: Texture2D
var crop=Rect2()
var photo=false
const RECEIVERS=["five_wire_notice","five_radio_standby","five_dawn_broadcast","five_correction"]
var inbox=[]
var sleeve: TextureRect
var equipment
var elapsed=-1.
var broadcast=""
const Film=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const CLIPS={"five_wire_notice":"night","five_dawn_broadcast":"morning","five_correction":"correction"}
var rotation_phase=0.:
	set(value):
		rotation_phase=value
		if sleeve: sleeve.material.set_shader_parameter("run",value*.435)

static func cutting(key: String) -> Texture2D:
	return preload("res://scripts/campaign/safe07_notices.gd").cutting(key)

func prepare(c,row: Dictionary,picture: Texture2D):
	item=row
	name="RecordMedia"
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_horizontal=SIZE_EXPAND_FILL
	if row.has("work_order"):
		work_order=preload("res://scripts/campaign/repair_ticket.gd").new()
		add_child(work_order)
		work_order.setup(row.work_order)
		work_order.size=Vector2(408,work_order.custom_minimum_size.y)
	elif row.entry.has("cutting"):
		still=picture
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	elif row.fact.begins_with("carbon:"):
		var ticket=preload("res://scripts/campaign/carbon_ticket.gd")
		var site=row.fact.trim_prefix(ticket.NAME)
		if ticket.SITES.has(site):
			still=ticket.print_for(site)
	elif row.has("plate"):
		photo=true; still=picture; caption="07 号   /   槐荫照相馆"
	elif row.entry.has("registration"):
		# The two negatives belong to the same admission number for every viewer.
		var projection=c.game.field_devices.seal.projection
		negative=projection.source.texture
		if row.entry.exposed: still=projection.get_texture()
	elif row.has("frame") and (not picture or picture==row.frame):
		still=row.frame # keep the tape's timecode clear of discovery captions
	elif picture:
		photo=true; still=picture
		caption="现场近照" if row.reel.kind=="照片" else "发现时的视角"
	elif row.fact in Backline.KEYS:
		insert=Backline.new()
		insert.prepare(row.fact,c.public,c.game.state)
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		accessibility_name=row.entry.text
	else:
		var f=c.public.get("five_day",{})
		var index=preload("res://scripts/campaign/record_index.gd")
		if row.fact in index.PAPERS or row.fact in index.MARKS:
			serial=str(c.public.get("code",""))
			resident_name=c.public.get("replacement",{}).get("name","")
			if not serial.is_empty() and SHELTER_COPIES.has(row.fact):
				shelter_art=load("res://assets/safe07/printing/reception/archive.png")
				texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				var copy=SHELTER_COPIES[row.fact]
				accessibility_name="SAFE-07  "+copy[1]+("  "+resident_name+"  S-"+serial if copy[2] else "")
		elif row.fact in ["exchange_carbon","exchange_101"]:
			still=preload("res://assets/switchboard/extension07.png")
			caption="分机  /  07" if row.fact=="exchange_carbon" else "分机  /  101"
		elif row.fact=="switchboard_leak":
			still=preload("res://assets/fieldwork/exchange_night.png")
			caption="串音  /  印象"
		elif row.fact=="line_brake":
			var motif=AtlasTexture.new()
			motif.atlas=preload("res://assets/fieldwork/returning_swallow.png")
			var tile=motif.atlas.get_size()*.5
			motif.region=Rect2(Vector2(tile.x,0),tile)
			motif.filter_clip=true; still=motif
			caption="07 回线  /  印象"
		elif row.reel.kind=="底带":
			var number=int(preload("res://scripts/campaign/night_line.gd").ROLLS[row.fact.trim_prefix("line_")][0])
			still=preload("res://scripts/campaign/operator_controls.gd").crop(number-1)
			caption="07 回线  /  印象"
		elif row.fact=="five_blueprint":
			still=Print.plan_print()
		elif row.fact=="five_group_camera":
			var clip=f.get("world",{}).get("group_visit",{})
			still=Print.recorded_frame(clip)
			if still:
				caption="门前  /  录像定格"
				var take=preload("res://scripts/campaign/porch_motion.gd").selected(clip)
				var frame=clip.frames[take]
				if frame.get("subjects",[]).size()==3:
					var motion=preload("res://scripts/campaign/porch_motion.gd")
					crop=motion.framing(motion.area(frame),90.)
					caption="门前  /  异常定格" if clip.has("scan") else "门前  /  局部放大"
		elif row.fact=="five_tv_baseline" and f.get("world",{}).has("broadcast"):
			film=Print.Screen.new(); add_child(film)
			film.size=Vector2(1024,768)
			film.present(0,f.codes,false)
		elif row.fact=="five_aunt_sms":
			inbox=f.get("messages",[]).filter(func(msg): return msg.get("from","")=="张阿姨 · 通讯录" and msg.has("text") and msg.has("time"))
		elif row.fact in RECEIVERS:
			var radio=row.fact!="five_wire_notice"
			equipment=preload("res://scripts/campaign/listening_prop.gd").new()
			add_child(equipment)
			equipment.prepare(radio)
			if radio: equipment.turn_to(50,false,0.)
			equipment.inspect(1.,Vector2.ZERO,0.)
			equipment.studio.render_target_update_mode=SubViewport.UPDATE_ONCE
			if row.fact in CLIPS and Film.matches(f.get("codes",{})):
				broadcast=CLIPS[row.fact]
		elif row.reel.mode=="speech" or row.reel.kind in ["电话","录音","广播","录像"]:
			cassette()
	resized.connect(layout)
	layout()

func layout():
	if work_order:
		var fit=minf(1.,minf(size.x/work_order.size.x,size.y/work_order.size.y))
		work_order.scale=Vector2.ONE*fit
		work_order.position=((size-work_order.size*fit)*.5).round()
	if equipment:
		var pixels=Vector2(equipment.studio.size)
		var usable=Vector2(size.x,maxf(0.,size.y-65.))
		equipment.scale=Vector2.ONE*minf(usable.x/pixels.x,usable.y/pixels.y)
		equipment.position=.5*(usable-equipment.scale*pixels)
	if sleeve:
		var fit=minf(size.x/526.,size.y/354.)
		sleeve.scale=Vector2.ONE*fit
		sleeve.position=size*.5-(sleeve.size*.5*fit).rotated(sleeve.rotation)
	if film:
		var k=minf(size.x/1024.,size.y/550.)
		film.scale=Vector2.ONE*k
		film.position=(size-Vector2(1024,550)*k)*.5
	queue_redraw()

func slab(r: Rect2,color: Color,radius: int=5):
	var shape=StyleBoxFlat.new()
	shape.bg_color=color; shape.set_corner_radius_all(radius)
	draw_style_box(shape,r)

func cassette():
	var tape=AtlasTexture.new()
	tape.atlas=preload("res://assets/fieldwork/operator_deck.png")
	# Import limits may downsample the negative differently on each axis.
	var ratio=tape.atlas.get_size()/Vector2(1122,1402)
	tape.region=Rect2(Vector2(128,433)*ratio,Vector2(922,608)*ratio)
	tape.filter_clip=true
	sleeve=TextureRect.new(); add_child(sleeve)
	sleeve.mouse_filter=MOUSE_FILTER_IGNORE
	sleeve.texture=tape
	sleeve.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	sleeve.size=Vector2(461,304)
	sleeve.rotation=-.041
	sleeve.material=ShaderMaterial.new()
	sleeve.material.shader=preload("res://shaders/operator_deck.gdshader")
	var label=Control.new(); sleeve.add_child(label)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	label.position=Vector2(107,31)
	label.rotation=-.054
	label.size=Vector2(253,57)
	label.draw.connect(inscribe.bind(label))

func inscribe(label: Control):
	var title=str(item.source if item.reel.kind=="现场" else item.reel.title).get_slice(" · ",0)
	var stock=preload("res://assets/fieldwork/waybill.png")
	var note=Rect2(Vector2.ZERO,label.size)
	label.draw_rect(Rect2(0,3,253,58),Color("191409a0"))
	label.draw_texture_rect_region(stock,note,Rect2(stock.get_size()*Vector2(.23,.44),stock.get_size()*Vector2(.62,.17)),Color("e2c997"))
	label.draw_rect(Rect2(9,10,39,36),Color("934126"),false,2)
	label.draw_string(Ink.INDEX,Vector2(9,37),"%02d"%item.reel.day if item.reel.day else "07",HORIZONTAL_ALIGNMENT_CENTER,39,25,Color("8b3214"))
	var px=clampi(183/maxi(1,title.length()),14,24)
	label.draw_string(Ink.BODY,Vector2(54,28+px*.34),title,HORIZONTAL_ALIGNMENT_CENTER,190,px,Color("1c3044"))

func thread_print():
	# Use the three incoming messages, including this run's actual pickup code.
	slab(Rect2(-222,-160,444,328),Color("00000085"),21)
	slab(Rect2(-222,-165,444,328),Color("70807a"),21)
	slab(Rect2(-220,-163,440,324),Color("141d21"),20)
	draw_circle(Vector2(-179,-126),20,Color("b8cbbb"),true,-1,true)
	draw_string(Ink.BODY,Vector2(-199,-118),"张",HORIZONTAL_ALIGNMENT_CENTER,40,21,DARK)
	draw_string(Ink.BODY,Vector2(-148,-118),str(inbox[0].from),HORIZONTAL_ALIGNMENT_LEFT,308,19,PAPER)
	draw_line(Vector2(-204,-94),Vector2(204,-94),Color("64756f"),1.)
	var y=-82
	for msg in inbox:
		var words=str(msg.text)
		var width=Ink.BODY.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		var tall=width>300
		var height=73 if tall else 47
		var code=words.begins_with("取件码")
		slab(Rect2(-199,y,minf(width,300)+29,height),Color("d4b385") if code else Color("29413f"),11)
		draw_multiline_string(Ink.BODY,Vector2(-185,y+30),words,HORIZONTAL_ALIGNMENT_LEFT,300,20,2,DARK if code else Color("edf4e9"))
		draw_string(Ink.INDEX,Vector2(137,y+height-12),str(msg.time),HORIZONTAL_ALIGNMENT_RIGHT,60,18,Color("94a09e"))
		y+=height+11

func listen(t: float):
	elapsed=t
	queue_redraw()

func transmission():
	var active=elapsed>=0.
	var text="有线扩音端" if item.fact=="five_wire_notice" else "独立电池收音机"
	var ink=RUST if item.fact=="five_wire_notice" else TEAL
	var bar=Rect2(14,size.y-62,size.x-28,58)
	if bar.size.x<20: return
	draw_texture_rect(preload("res://assets/fieldwork/tuning_glass.png"),bar,false)
	if active and broadcast!="":
		var recording=Film.manifest().clips[broadcast]
		text=""
		for cue in recording.cues:
			if elapsed>=float(cue[0]) and elapsed<float(cue[1]):
				text=cue[2]; break
		var fraction=clampf(elapsed/float(recording.duration),0.,1.)
		draw_rect(Rect2(22,bar.end.y-7,(bar.size.x-16)*fraction,3),ink)
	var px=clampi(int((bar.size.x-29)/maxi(text.length(),1)),15,20)
	var lines=Ink.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>bar.size.x-24.
	draw_multiline_string(Ink.BODY,bar.position+Vector2(12,24 if lines else 35),text,HORIZONTAL_ALIGNMENT_CENTER,bar.size.x-24,px,2,ink)

func rubbing():
	var paper=preload("res://assets/fieldwork/frottage.png")
	draw_rect(Rect2(-231,-130,480,280),Color("03050599"))
	draw_texture_rect_region(paper,Rect2(-240,-140,480,280),Rect2(paper.get_size()*Vector2(0,.26),paper.get_size()*Vector2(1,.47)))
	var number=str(item.entry.text)
	draw_string(Ink.BODY,Vector2(-186,13),number,HORIZONTAL_ALIGNMENT_CENTER,372,clampi(349/maxi(number.length(),1),16,43),Color("3e342ac9"))

func slip():
	slab(Rect2(-180,-100,372,224),Color("06090999"))
	var stock=preload("res://assets/fieldwork/waybill.png")
	draw_texture_rect_region(stock,Rect2(-186,-112,372,224),Rect2(stock.get_size()*Vector2(.09,.32),stock.get_size()*Vector2(.83,.4)))
	for i in range(-74,102,27): draw_line(Vector2(-163,i),Vector2(163,i),Color("766c5a55"),1)
	if item.reel.kind=="短信":
		draw_polyline(PackedVector2Array([Vector2(-186,-112),Vector2(0,19),Vector2(186,-112)]),Color("867868"),3,true)
		draw_circle(Vector2.ZERO,31,Color("924037"),true,-1,true)
		draw_string(Ink.BODY,Vector2(-32,10),"信",HORIZONTAL_ALIGNMENT_CENTER,64,28,PAPER)
	else:
		draw_rect(Rect2(-158,-94,80,38),Color("904437"))
		draw_string(Ink.BODY,Vector2(-158,-67),item.reel.kind,HORIZONTAL_ALIGNMENT_CENTER,80,20,PAPER)
		var title=item.reel.title
		draw_string(Ink.BODY,Vector2(-164,16),title,HORIZONTAL_ALIGNMENT_CENTER,328,clampi(305/maxi(title.length(),1),16,32),DARK)
		slab(Rect2(-50,-131,100,35),Color("d0b885aa"),1)

# Trim, accessible transcript and whether the perforated stub takes a
# session number. The claim at the door stays a quote, not a signed entry.
const SHELTER_COPIES={
	"meal":[Rect2(5,4,618,304),"晚餐配餐联  12",true],
	"morning_list":[Rect2(631,4,618,304),"早餐名单  13",true],
	"morning_echo":[Rect2(5,317,618,304),"门下的餐票  13",true],
	"morning_stub":[Rect2(631,317,618,304),"餐票存根  13",true],
	"medic":[Rect2(5,630,618,304),"医生排班  08:00 – 09:00  隔离区 / 陈医生",false],
	"morning_knock":[Rect2(631,630,618,304),"寝室门外  08:20  「我是陈医生。」",false],
	"morning_log":[Rect2(5,943,618,304),"医务门禁  08:20  隔离区签入 / 陈医生",false],
}

func shelter_copy():
	var copy=SHELTER_COPIES[item.fact]
	slab(Rect2(-207,-116,432,252),Color("00000080"))
	draw_texture_rect_region(shelter_art,Rect2(-216,-126,432,252),copy[0])
	if copy[2]:
		if resident_name.is_empty():
			draw_string(Ink.INDEX,Vector2(-204,103),"S-"+serial,HORIZONTAL_ALIGNMENT_CENTER,408,42,Pass.INK)
		else:
			draw_string(Ink.INDEX,Vector2(-200,104),"S-"+serial,HORIZONTAL_ALIGNMENT_CENTER,143,38,Pass.INK)
			draw_string(Ink.BODY,Vector2(-50,99),resident_name,HORIZONTAL_ALIGNMENT_CENTER,234,clampi(229/resident_name.length(),14,27),Pass.INK)
		if item.fact=="morning_stub":
			draw_string(Ink.BODY,Vector2(91,10),"退 08:22",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Pass.VERMILION)

# Bottom view, not a second photograph. Use the bowl's actual rim colour
# and the diameter of the single pencil ring on the breakfast prop.
func bowl_mark():
	var rim=preload("res://scripts/campaign/opposite_setting.gd").RIM
	draw_circle(Vector2(10,10),145,Color("00000070"),true,-1,true)
	draw_circle(Vector2.ZERO,145,rim,true,-1,true)
	draw_arc(Vector2.ZERO,141,PI,1.83*PI,64,Color("7999dc"),2.,true)
	for i in 30:
		var t=i/29.
		draw_circle(Vector2(-8,-11)*t,134-65*t,Color("889dc6").lerp(Color("fff6de"),sqrt(t)),true,-1,true)
	var foot=Vector2(-8,-11)
	draw_circle(foot,61,Color("b2aea0"),true,-1,true)
	draw_circle(foot,56,Color("dedac8"),true,-1,true)
	draw_arc(foot,59,PI*.87,PI*1.80,48,Color("fff6e0"),3.,true)
	draw_arc(foot,44,0,TAU,96,Color("171c1b"),8.5,true)

func contact_sheet():
	var w=minf((size.x-40.)*.5,size.y-90.)
	var center=size*.5
	for side in 2:
		var origin=center+Vector2(-w-8 if side==0 else 8,-w*.5-12)
		var paper=Rect2(origin,Vector2(w,w+40))
		draw_set_transform(paper.get_center(),-.045 if side==0 else .03,Vector2.ONE)
		var local=Rect2(-paper.size*.5,paper.size)
		draw_rect(local.grow(5),PAPER if side==0 else Color("d9b68a"))
		var image=negative if side==0 else still
		var window=Rect2(local.position,Vector2(w,w))
		if image: draw_texture_rect(image,window,false)
		else:
			draw_rect(window,Color("392c23"))
			draw_string(Ink.BODY,Vector2(-w*.5,-8),"未冲印",HORIZONTAL_ALIGNMENT_CENTER,w,18,PAPER)
		draw_string(Ink.BODY,local.position+Vector2(0,w+27),("来访" if side==0 else "留样")+"    "+str(item.entry.registration),HORIZONTAL_ALIGNMENT_CENTER,w,17,DARK)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

func _draw():
	if insert:
		insert.render(self); return
	var area=Rect2(Vector2.ZERO,size)
	var plan=not photo and item.fact=="five_blueprint"
	draw_rect(area,Color("1b3850") if plan else Color("101416"))
	if film or sleeve or work_order: return
	if negative: contact_sheet(); return
	var mid=size*.5
	if not still or plan:
		for i in range(0,int(size.x),26): draw_line(Vector2(i,0),Vector2(i,size.y),Color("bccccc0c"))
		for i in range(0,int(size.y),26): draw_line(Vector2(0,i),Vector2(size.x,i),Color("bccccc0c"))
	if equipment: transmission(); return
	if still:
		var dim=still.get_size()
		var extent=dim*minf(size.x/dim.x,size.y/dim.y)
		if crop.has_area():
			# Frame the whole silhouette, including the extended head and wrists.
			var fitted=crop.size*minf(size.x/crop.size.x,size.y/crop.size.y)
			draw_texture_rect_region(still,Rect2(mid-fitted*.5,fitted),crop)
		else:
			draw_texture_rect(still,Rect2(mid-extent*.5,extent),false)
		if not caption.is_empty():
			draw_rect(Rect2(12,12,158,34),Color("0a0f10e8"))
			draw_string(Ink.BODY,Vector2(12,36),caption,HORIZONTAL_ALIGNMENT_CENTER,158,17,Ink.INK)
		return
	var k=minf(size.x/526.,size.y/354.)
	draw_set_transform(mid,-.041,Vector2.ONE*k)
	if item.fact=="morning_bowl": bowl_mark()
	elif shelter_art: shelter_copy()
	elif item.fact=="five_plate": rubbing()
	elif inbox.size()==3: thread_print()
	else: slip()
	draw_set_transform(Vector2.ZERO,0)
