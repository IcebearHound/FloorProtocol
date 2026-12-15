extends Control
## Original covers for material without a local photograph. Actual photos,
## camera frames and session-specific TV artwork are never re-created.
const Ink=preload("res://scripts/registry_skin.gd")
const Print=preload("res://scripts/campaign/archive_print.gd")
const PAPER=Color("e3dcc7")
const DARK=Color("171b1b")
const TEAL=Color("92cbbd")
const RUST=Color("eb9262")
var still: Texture2D
var negative: Texture2D
var film: Control
var item: Dictionary
var caption=""
var crop_center=Vector2.INF
var photo=false
var rotation_phase=0.

func prepare(c,row: Dictionary,picture: Texture2D):
	item=row
	name="RecordMedia"
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	size_flags_horizontal=SIZE_EXPAND_FILL
	if row.fact.begins_with("carbon:"):
		var ticket=preload("res://scripts/campaign/carbon_ticket.gd")
		var site=row.fact.trim_prefix(ticket.NAME)
		if ticket.SITES.has(site):
			still=ticket.print_for(site)
	elif row.entry.has("registration"):
		# Local identity is intentional. The person who verifies the glass
		# sees their own duplicate, even if a teammate released the latch.
		var projection=c.game.field_devices.seal.projection
		negative=projection.source.texture
		if row.entry.exposed: still=projection.get_texture()
	elif picture:
		photo=true; still=picture
		caption="现场近照" if row.reel.kind=="照片" else "发现时的视角"
	else:
		var f=c.public.get("five_day",{})
		if row.fact=="switchboard_leak":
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
				var pair=clip.get("pair",[])
				var take=int(pair[0][0]) if pair.size()==2 else 0
				var frame=clip.frames[take]
				if frame.get("subjects",[]).size()==3:
					crop_center=preload("res://scripts/campaign/optical_evidence.gd").focus(frame)
					caption="门前  /  局部放大"
		elif row.fact=="five_tv_baseline" and f.get("world",{}).has("broadcast"):
			film=Print.Screen.new(); add_child(film)
			film.size=Vector2(1024,768)
			film.present(0,f.codes,false)
	resized.connect(layout)
	layout()

func layout():
	if film:
		var k=minf(size.x/1024.,size.y/550.)
		film.scale=Vector2.ONE*k
		film.position=(size-Vector2(1024,550)*k)*.5
	queue_redraw()

func slab(r: Rect2,color: Color,radius: int=5):
	var shape=StyleBoxFlat.new()
	shape.bg_color=color; shape.set_corner_radius_all(radius)
	draw_style_box(shape,r)

func screw(at: Vector2):
	draw_circle(at,5,Color("111414"),true,-1,true)
	draw_circle(at,3.2,Color("747774"),true,-1,true)
	draw_line(at-Vector2(2,2),at+Vector2(2,2),DARK,1.8,true)

func reel(at: Vector2):
	draw_circle(at,28,DARK,true,-1,true)
	draw_circle(at,23,PAPER,true,-1,true)
	draw_circle(at,18,DARK,true,-1,true)
	for i in 6:
		var axis=Vector2.from_angle(i*TAU/6.+rotation_phase)
		draw_line(at+axis*12,at+axis*20,PAPER,5,true)

func cassette(tint: Color):
	slab(Rect2(-226,-136,452,286),Color("080a0ac0"),14)
	slab(Rect2(-225,-143,450,283),Color("676762"),12)
	slab(Rect2(-225,-141,450,280),Color("292d2d"),12)
	for i in 39:
		var y=i*6-118
		draw_line(Vector2(-223,y),Vector2(223,y),Color("faf6e510"),2)
	for x in [-208,208]:
		for y in [-126,122]: screw(Vector2(x,y))
	slab(Rect2(-192,-120,384,190),PAPER,9)
	draw_rect(Rect2(-192,-54,384,92),tint)
	draw_rect(Rect2(-192,25,384,9),DARK)
	draw_rect(Rect2(-192,41,384,4),DARK)
	var title=str(item.source if item.reel.kind=="现场" else item.reel.title).get_slice(" · ",0)
	var px=clampi(278/maxi(1,title.length()),16,26)
	draw_string(Ink.BODY,Vector2(-129,-78),title,HORIZONTAL_ALIGNMENT_LEFT,304,px,DARK)
	draw_line(Vector2(-129,-69),Vector2(176,-69),Color("816d5d"),1.5,true)
	slab(Rect2(-180,-111,40,44),DARK,3)
	draw_string(Ink.INDEX,Vector2(-180,-78),"%02d"%item.reel.day if item.reel.day else "07",HORIZONTAL_ALIGNMENT_CENTER,40,26,PAPER)
	slab(Rect2(-146,-46,292,76),DARK,36)
	slab(Rect2(-138,-39,276,62),Color("54554e"),30)
	draw_rect(Rect2(-64,-29,128,40),Color("191c1d"))
	draw_rect(Rect2(-17,-29,40,40),Color("7e786e"))
	for i in range(-5,6): draw_line(Vector2(i*11,-28),Vector2(i*11,-18 if i%5==0 else -22),Color("ede3ce"))
	reel(Vector2(-106,-8)); reel(Vector2(106,-8))
	draw_colored_polygon(PackedVector2Array([Vector2(-152,138),Vector2(-135,83),Vector2(135,83),Vector2(152,138)]),Color("414343"))
	for x in [-110,-65,65,110]: draw_circle(Vector2(x,119),8,DARK,true,-1,true)
	screw(Vector2(0,98))

func receiver(wired: bool):
	if not wired:
		draw_line(Vector2(-155,-100),Vector2(120,-154),Color("afae9f"),5,true)
		draw_circle(Vector2(120,-154),6,PAPER,true,-1,true)
	slab(Rect2(-204,-102,408,237),Color("070909"),15)
	slab(Rect2(-204,-112,408,237),Color("a7a28c"),15)
	slab(Rect2(-200,-104,400,225),Color("656457"),12)
	slab(Rect2(-191,-98,382,209),Color("303534"),11)
	for x in [-179,179]:
		for y in [-86,99]: screw(Vector2(x,y))
	draw_circle(Vector2(-76,6),85,Color("131819"),true,-1,true)
	for i in range(-9,10):
		var span=sqrt(84.*84.-i*i*72.25)
		draw_line(Vector2(-76-span,i*8.5+6),Vector2(-76+span,i*8.5+6),Color("595b53"),5,true)
		draw_line(Vector2(-76-span,i*8.5+4),Vector2(-76+span,i*8.5+4),Color("a7a18f"),1,true)
	slab(Rect2(32,-78,127,43),PAPER,3)
	draw_string(Ink.BODY,Vector2(32,-49),"有线扩音" if wired else "收音机",HORIZONTAL_ALIGNMENT_CENTER,127,20,DARK)
	draw_circle(Vector2(94,30),46,Color("111515"),true,-1,true)
	draw_circle(Vector2(94,26),37,Color("928d7a"),true,-1,true)
	draw_circle(Vector2(94,23),32,Color("c0b8a0"),true,-1,true)
	draw_line(Vector2(104,8),Vector2(112,-3),DARK,4,true)
	draw_circle(Vector2(154,72),5,RUST if wired else TEAL,true,-1,true)

func slip():
	var plan=item.fact=="five_plate"
	slab(Rect2(-180,-100,372,224),Color("06090999"))
	draw_rect(Rect2(-186,-112,372,224),Color("b4b9ae") if plan else PAPER)
	for i in range(-74,102,27): draw_line(Vector2(-163,i),Vector2(163,i),Color("766c5a55"),1)
	if item.reel.kind=="短信":
		draw_polyline(PackedVector2Array([Vector2(-186,-112),Vector2(0,19),Vector2(186,-112)]),Color("867868"),3,true)
		draw_circle(Vector2.ZERO,31,Color("924037"),true,-1,true)
		draw_string(Ink.BODY,Vector2(-32,10),"信",HORIZONTAL_ALIGNMENT_CENTER,64,28,PAPER)
	else:
		draw_rect(Rect2(-158,-94,80,38),Color("904437"))
		draw_string(Ink.BODY,Vector2(-158,-67),item.reel.kind,HORIZONTAL_ALIGNMENT_CENTER,80,20,PAPER)
		var title=str(item.entry.text) if plan else item.reel.title
		draw_string(Ink.BODY,Vector2(-164,16),title,HORIZONTAL_ALIGNMENT_CENTER,328,clampi(305/maxi(title.length(),1),16,32),DARK)
		slab(Rect2(-50,-131,100,35),Color("d0b885aa"),1)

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
	var area=Rect2(Vector2.ZERO,size)
	var plan=not photo and item.fact=="five_blueprint"
	draw_rect(area,Color("1b3850") if plan else Color("101416"))
	if film: return
	if negative: contact_sheet(); return
	var mid=size*.5
	if not still or plan:
		for i in range(0,int(size.x),26): draw_line(Vector2(i,0),Vector2(i,size.y),Color("bccccc0c"))
		for i in range(0,int(size.y),26): draw_line(Vector2(0,i),Vector2(size.x,i),Color("bccccc0c"))
	if still:
		var dim=still.get_size()
		var extent=dim*minf(size.x/dim.x,size.y/dim.y)
		if crop_center.is_finite():
			# Magnify the very same frame selected on the monitor. Old saves
			# without optical subject coordinates retain their complete image.
			var span=size*minf(dim.x/size.x,dim.y/size.y)*.43
			var corner=(crop_center-span*.5).clamp(Vector2.ZERO,dim-span)
			draw_texture_rect_region(still,Rect2(Vector2.ZERO,size),Rect2(corner,span))
		else:
			draw_texture_rect(still,Rect2(mid-extent*.5,extent),false)
		if not caption.is_empty():
			draw_rect(Rect2(12,12,158,34),Color("0a0f10e8"))
			draw_string(Ink.BODY,Vector2(12,36),caption,HORIZONTAL_ALIGNMENT_CENTER,158,17,Ink.INK)
		return
	var k=minf(size.x/526.,size.y/354.)
	draw_set_transform(mid,-.041,Vector2.ONE*k)
	if item.fact in ["five_wire_notice","five_radio_standby","five_dawn_broadcast","five_correction"]:
		receiver(item.fact=="five_wire_notice")
	elif item.reel.mode=="speech" or item.reel.kind in ["电话","录音","广播","录像"]:
		cassette(TEAL if item.reel.kind in ["通话","电话","回拨"] else RUST)
	else: slip()
	draw_set_transform(Vector2.ZERO,0)
