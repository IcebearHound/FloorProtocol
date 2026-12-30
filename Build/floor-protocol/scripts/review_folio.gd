extends Control
## The tab changes the *source* of a carbon print, never the destination.
## Timing only develops the ink. All hits are real, named focus controls.
const V=preload("res://scripts/registry_skin.gd")
const Book=preload("res://scripts/campaign/review_book.gd")
const Wallet=preload("res://scripts/campaign/ticket_wallet.gd")
const INK=Color("14294b")
const COPPER=Color("9b2919")
const GRAPHITE=Color("5c422c")
const PALE=Color("f6dfae")
const BINDING=preload("res://assets/shift_folio/folio.png")
const NEGATIVES=preload("res://assets/shift_folio/prints.png")
const PLATES=preload("res://assets/shift_folio/vignettes.png")
const TITLE=preload("res://assets/fonts/汇文明朝体.otf")
var book=Book.new()
var hud
var launch: Callable
var shut: Callable
var stamps={}
var slot=0
var rows=[]
var windows=[]
var tabs=[]
var keys=[]
var ticket_buttons=[]
var chosen=-1
var side=false
var pending=false
var stale=false
var hint=""
var enter: Button
var resume_copy: Button
var leave: Button
var replace: Button
var keep: Button
var film
var age=0.

func press(id: String,area: Rect2,label: String,action: Callable) -> Button:
	var b=hud.button(self,area,"",action)
	b.name=id
	b.accessibility_name=label
	for state in ["normal","pressed","hover","hover_pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.focus_entered.connect(queue_redraw)
	b.focus_exited.connect(queue_redraw)
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	keys.append(b)
	return b

func install(h,records: Array,entry: Dictionary,start: Callable,close_book: Callable):
	hud=h; launch=start; shut=close_book
	name="ReviewFolio"
	size=Vector2(1440,900)
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stamps=Wallet.collect(hud.game,records)
	var second=false
	if not entry.is_empty():
		if book.open(hud.game.campaign_loading.resume_reader(),entry.path):
			slot=entry.slot
			second=book.alternatives.any(func(p): return not p.is_empty())
		else:
			stale=true
			hint=Book.STALE
	for i in 2:
		var b=press("Ink%d"%i,Rect2(431+i*106,69,109,61),["原卷","复查留底"][i],flip.bind(i>0))
		b.visible=second; tabs.append(b)
	for i in 3:
		var b=press("Negative%d"%i,Rect2(133,164+152*i,520,139),"",pick.bind(i))
		windows.append(b)
	resume_copy=press("ResumeCopy",Rect2(136,691,210,80),"继续未完的复查",resume_branch)
	enter=press("TraceHere",Rect2(389,691,260,80),"从选中的一页复查",request)
	replace=press("ReplaceReview",Rect2(136,691,253,80),"替换未完的复查纸",go.bind(true))
	keep=press("KeepReview",Rect2(414,691,235,80),"保留未完的复查纸",cancel)
	for i in Wallet.ORDER.size():
		var id=Wallet.ORDER[i]
		var caption="重看 · "+Wallet.Close.TITLES[id] if stamps.has(id) else "未剪票"
		var at=location(i)
		var b=press("Stub%d"%i,Rect2(at-Vector2(85,112),Vector2(170,224)),caption,project.bind(i))
		b.visible=stamps.has(id)
		ticket_buttons.append(b)
	leave=press("CloseFolio",Rect2(1128,695,180,79),"合上调查卷",cancel)
	fill()
	var first=resume_copy if resume_copy.visible else windows[chosen] if chosen>=0 else leave
	first.grab_focus()
	rustle(.89)

func rustle(pitch: float):
	hud.game.sound.effect("desk_paper",-17,pitch,tree_exiting)

func flip(copy: bool):
	if side==copy or pending or projecting(): return
	side=copy
	hint=""
	fill()
	rustle(1.12 if side else .93)

func fill():
	rows=[] if slot==0 else book.alternatives if side else book.primary
	chosen=-1
	for i in windows.size():
		var b=windows[i]
		b.visible=i<rows.size() and not rows[i].is_empty()
		if b.visible:
			b.accessibility_name=Book.TITLES[rows[i].mark]+"，"+rows[i].note
			if chosen<0: chosen=i
	sync()

func pick(i: int):
	if stale or pending or projecting() or i<0 or i>=rows.size() or rows[i].is_empty(): return
	if chosen!=i: rustle(1.05)
	chosen=i; hint=""
	sync()

func sync():
	for b in windows+tabs+ticket_buttons:
		b.disabled=pending or (stale and b not in ticket_buttons)
		b.focus_mode=FOCUS_NONE if b.disabled else FOCUS_ALL
		b.mouse_default_cursor_shape=CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
	replace.visible=pending; keep.visible=pending
	resume_copy.visible=slot>0 and not book.continuation.is_empty() and not pending and not stale
	enter.visible=chosen>=0 and not pending and not stale
	if enter.visible:
		enter.accessibility_name="从"+Book.TITLES[rows[chosen].mark]+"复查，原卷不变"
		if book.blocked: enter.accessibility_name+="，需确认替换复查纸"
	leave.visible=not pending
	queue_redraw()

func projecting() -> bool:
	return is_instance_valid(film) and film.playing()

func cancel() -> bool:
	if projecting(): return false
	if pending:
		pending=false
		sync()
		enter.grab_focus()
	else:
		rustle(.78)
		shut.call()
	return true

func request():
	if pending or projecting() or chosen<0 or stale: return
	hint=""
	if book.blocked:
		pending=true
		sync()
		# Opposite ends of the page. A second click here or a repeated
		# Enter lands on "keep", never on the destructive action.
		keep.grab_focus()
	else: go(false)

func go(confirmed: bool):
	if stale or chosen<0 or confirmed!=pending or projecting(): return
	if book.blocked and not confirmed: return
	use(rows[chosen],confirmed)

func resume_branch():
	if pending or stale or book.continuation.is_empty() or projecting(): return
	use(book.continuation,false)

func use(item: Dictionary,confirmed: bool):
	var issue=launch.call(book,item,confirmed)
	if issue=="": return
	pending=false; hint=issue
	stale=issue==Book.STALE
	sync()
	leave.grab_focus()

func project(i: int):
	if pending or projecting() or not stamps.has(Wallet.ORDER[i]): return
	# Use the original interactive projection, with no campaign or achievements
	# callbacks. Return focus to the perforation that launched it.
	for b in keys: b.focus_mode=FOCUS_NONE
	film=load("res://scripts/campaign/last_frame.gd").new()
	film.install(hud,self,stamps[Wallet.ORDER[i]],replace_ticket.bind(i))
	queue_redraw()

func replace_ticket(i: int):
	film=null
	for b in keys: b.focus_mode=FOCUS_ALL
	sync()
	ticket_buttons[i].grab_focus()

func _process(delta: float):
	age+=minf(delta,.1)
	queue_redraw()
	if age>=1.85: set_process(false)

func hot(b: Button) -> bool:
	return b.visible and not b.disabled and (b.has_focus() or b.is_hovered())

func write(at: Vector2,s: String,px: int,tint=INK,face=V.BODY,width=-1.,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(face,at,s,align,width,px,tint)

func stroke(a: Vector2,b: Vector2,ink: Color,weight=1.5):
	draw_line(a,b,ink,weight,true)

func command(b: Button,label: String,tone: Color):
	if not b.visible: return
	var center=b.get_rect().get_center()
	var c=COPPER if hot(b) else tone
	write(center+Vector2(-b.size.x*.5,9),label,26,c,TITLE,b.size.x,HORIZONTAL_ALIGNMENT_CENTER)
	if hot(b):
		var w=label.length()*13.
		stroke(center+Vector2(-w-5,19),center+Vector2(w+4,16),c,2.2)
		stroke(center+Vector2(-w*.66,22),center+Vector2(w*.61,18),Color(c,.57))

func rivet(at: Vector2):
	draw_circle(at+Vector2(1,2),5.5,Color("1f130b86"),true,-1,true)
	draw_circle(at,5,Color("724419"),true,-1,true)
	draw_circle(at,4.,Color("e2ab4f"),true,-1,true)
	draw_circle(at-Vector2(1.5,1.3),1.9,Color("ffe4a3"),true,-1,true)

func left_page():
	write(Vector2(144,119),"调查卷复查",39,INK,TITLE)
	if slot>0:
		draw_set_transform(Vector2(383,103),-.14)
		for radius in [23.,19.]:
			draw_arc(Vector2.ZERO,radius,.06,TAU-.034,48,Color(COPPER,.83),1.6,true)
		write(Vector2(-12,9),"%02d"%slot,23,COPPER,V.INDEX)
		draw_set_transform(Vector2.ZERO)
	for i in 2:
		var tab=tabs[i]
		if not tab.visible: continue
		var at=tab.get_rect().get_center()
		var ink=COPPER if side==(i==1) or hot(tab) else GRAPHITE
		write(at-Vector2(55,-11),tab.accessibility_name,21,ink,V.BODY,110,HORIZONTAL_ALIGNMENT_CENTER)
		if side==(i==1) or hot(tab): stroke(at+Vector2(-36,20),at+Vector2(39,18),ink,2.)
	stroke(Vector2(141,144),Vector2(647,144),Color(INK,.66))
	if slot==0:
		write(Vector2(150,330),"本机没有已交班的原卷。" if not stale else hint,24,GRAPHITE,TITLE)
		return
	for i in 3:
		var y=234.+152*i
		var b=windows[i]
		var picked=i==chosen
		var over=hot(b)
		if b.visible:
			var page=rows[i]
			draw_set_transform(Vector2(219,y-4*int(over)),[-.044,.031,-.023][i])
			var paper=Rect2(-72,-56,144,112)
			draw_rect(Rect2(paper.position+Vector2(3,5),paper.size),Color("180d0659"))
			draw_rect(paper,Color("fff3d9") if picked or over else Color("ead5b7"))
			var src=Rect2(i*512+6,[377.,462.,283.][i],500,381)
			draw_texture_rect_region(NEGATIVES,Rect2(-67,-51,134,102),src,Color.WHITE if picked or over else Color("dfc8ad"))
			rivet(Vector2(40,-51))
			draw_set_transform(Vector2.ZERO)
			write(Vector2(320,y-4),Book.TITLES[page.mark],26,COPPER if picked or over else INK,TITLE)
			write(Vector2(321,y+37),page.note,19,GRAPHITE)
			if picked or over:
				stroke(Vector2(317,y+6),Vector2(604 if picked else 405,y+4),Color(COPPER,.82),2.2)
				if picked:
					var end=Vector2(622,y-14)
					draw_polyline(PackedVector2Array([end+Vector2(-10,0),end+Vector2(-3,8),end+Vector2(14,-13)]),COPPER,3.,true)
		else:
			for side_x in [-1,1]:
				var p=Vector2(221+side_x*64,y+side_x*44)
				stroke(p,p-Vector2(36*side_x,0),Color(GRAPHITE,.58))
				stroke(p,p-Vector2(0,35*side_x),Color(GRAPHITE,.58))
			write(Vector2(205,y+11),"%02d"%(i+1),28,Color(GRAPHITE,.67),V.INDEX)
			write(Vector2(320,y+8),"未留底",22,Color(GRAPHITE,.8),TITLE)
	stroke(Vector2(141,627),Vector2(647,627),Color(GRAPHITE,.42))
	var note=hint
	if pending: note="替换未完的复查纸？原卷不动。"
	elif note=="":
		if chosen<0: note="这卷没留下可以复查的现场。"
		elif resume_copy.visible: note="上次复查还没结束。"
		else: note="另纸记录，原卷不动。"
	write(Vector2(148,674),note,20,COPPER if pending or hint!="" else GRAPHITE)
	command(enter,"从这里复查",INK)
	command(resume_copy,"继续复查",INK)
	command(replace,"替换复查纸",COPPER)
	command(keep,"保留",INK)

func location(i: int) -> Vector2:
	return Vector2(861+183*(i%3),272+246*floori(i/3.))

func stub(i: int):
	var id=Wallet.ORDER[i]
	var found=stamps.has(id)
	var on=hot(ticket_buttons[i])
	var center=location(i)
	var turn=[-.024,.018,-.016,.013,-.022,.029][i]
	draw_set_transform(center-Vector2(0,7*int(on)),turn)
	if not found:
		# Only the four old mounts remain; no future title or silhouette.
		for corner in [Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]:
			var p=Vector2(75,99)*corner
			draw_colored_polygon(PackedVector2Array([p,p-Vector2(23*corner.x,0),p-Vector2(0,23*corner.y)]),Color("56301850"))
		draw_arc(Vector2.ZERO,28,.05,TAU-.1,48,Color("59392063"),1.45,true)
		write(Vector2(-16,11),"%02d"%(i+1),31,Color("58392099"),V.INDEX)
		draw_set_transform(Vector2.ZERO)
		return
	var cut=PackedVector2Array([Vector2(-83,-108),Vector2(83,-108),Vector2(83,53),Vector2(76,60),Vector2(83,67),Vector2(83,109)])
	for j in 24: cut.append(Vector2(80-j*7,109-2.1*(j%2)))
	cut.append_array(PackedVector2Array([Vector2(-83,108),Vector2(-83,67),Vector2(-76,60),Vector2(-83,53)]))
	draw_set_transform(center+Vector2(3,5-4*int(on)),turn)
	draw_colored_polygon(cut,Color("2315096e"))
	draw_set_transform(center-Vector2(0,7*int(on)),turn)
	draw_colored_polygon(cut,Color("fff0ce") if on else PALE)
	var strength=smoothstep(.06+i*.118,1.03+i*.118,age)
	var src=Rect2(512*(i%3)+3,512*floori(i/3.)+3,506,506)
	draw_texture_rect_region(PLATES,Rect2(-76,-101,152,152),src,Color(Color.WHITE,strength))
	for j in 17:
		var at=Vector2(j*8.5-70,60)
		stroke(at,at+Vector2(4,0),Color(GRAPHITE,.62),1.)
	write(Vector2(-80,94),Wallet.Close.TITLES[id],19,Color(COPPER if on else INK,strength),TITLE,160,HORIZONTAL_ALIGNMENT_CENTER)
	draw_circle(Vector2(-60,-84),10.,Color("301d14b6"),true,-1.,true)
	draw_circle(Vector2(-60,-85),8.,Color("e4be7c"),true,-1.,true)
	if on:
		var at=Vector2(59,-88)
		draw_circle(at,15.,COPPER,true,-1.,true)
		draw_colored_polygon(PackedVector2Array([at+Vector2(-4,-7),at+Vector2(-4,7),at+Vector2(8,0)]),PALE)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if projecting(): return
	draw_texture_rect(BINDING,Rect2(Vector2.ZERO,size),false)
	left_page()
	write(Vector2(778,119),"乘车存根",39,INK,TITLE)
	write(Vector2(1196,114),"%02d   /   06"%stamps.size(),25,COPPER,V.INDEX)
	stroke(Vector2(779,144),Vector2(1307,144),Color(INK,.66))
	for i in 6: stub(i)
	stroke(Vector2(779,661),Vector2(1307,661),Color(GRAPHITE,.42))
	if not stamps.is_empty(): write(Vector2(786,743),"点车票，重看那一夜。",19,GRAPHITE)
	command(leave,"合卷",INK)
