extends RefCounted
## Double-entry ticket, shared by both exits. The punched cells and samples
## are drawn exclusively from the team's observations, not the host ledger.
const Pass=preload("res://scripts/boarding_pass.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const Dial=preload("res://scripts/facility_dial.gd")
const Index=preload("res://scripts/registry_skin.gd").INDEX
const Night=Color("07152aec")
const Milk=Color("fff5de")
const Dim=Color("c8d5ec")
const Mint=Color("8ecbff")
const Sun=Color("ffbf75")
const Red=Color("ff8063")
const Stock=Color("fcf3df")
const Ink=Color("142c56")
const Pine=Color("173f85")
const Stamp=Color("a03828")
const Rule=Color("998f72")
const Circle=Color("0b0e0e")
const WHY="和重号逐拍重合的，不是林护士。"
static var lens: StyleBoxFlat

static func glass() -> StyleBoxFlat:
	if not lens:
		lens=StyleBoxFlat.new()
		lens.bg_color=Night
		lens.set_corner_radius_all(29)
		lens.set_border_width_all(2)
		lens.border_color=Color("5378b4")
		lens.shadow_color=Color("01081b75")
		lens.shadow_size=8
		lens.shadow_offset=Vector2(1,6)
	return lens

static func center(h,at: Vector2,t: String,size: int,c: Color,number=false):
	h.canvas.draw_string(Index if number else h.font,at-Vector2(225,0),t,HORIZONTAL_ALIGNMENT_CENTER,450,size,c)

static func cap(h,x,y,k: String,c: Color):
	if k=="R" and Pad.glyph(h.canvas,Rect2(x,y,28,28),Pass.ticket_button(h.rules_visible),c): return
	h.rect(Rect2(x,y,28,28),c)
	center(h,Vector2(x+14,y+21),k,18,Night)

static func samples(h,a: Vector2,width: float,peaks: Array,ink: Color,height: float,weight: float=1.85):
	var points=PackedVector2Array([a])
	for j in peaks.size():
		var x=float(peaks[j])
		var top=a+Vector2(x*.01*width,0)
		var step=width*.01
		var size=height*(.75 if j==3 else 1.)
		for offset in [Vector2(-4,0),Vector2(-3,-.13),Vector2(-2,0),Vector2(-.9,.22),Vector2(0,-1),Vector2(.85,.53),Vector2(1.8,0),Vector2(3,-.24),Vector2(4,0)]:
			points.append(top+Vector2(offset.x*step,offset.y*size))
	points.append(a+Vector2.RIGHT*width)
	h.canvas.draw_polyline(points,ink,weight,true)

static func icon(h,i: int,at: Vector2,c: Color):
	if i==0:
		h.canvas.draw_arc(at+Vector2.UP*4,8,0,TAU,26,c,2,true)
		h.canvas.draw_circle(at+Vector2.UP*4,2.7,c)
		for dx in [-1,1]: h.line(at+Vector2(7*dx,0),at+Vector2.DOWN*12,c,2)
	elif i==1:
		for dx in [-1,0,1]:
			var mid=at+Vector2(dx*11,0)
			h.canvas.draw_arc(mid,4,0,TAU,16,c,2,true)
			h.line(mid+Vector2.UP*8,mid+Vector2.UP*11,c,1.5)
			h.line(mid+Vector2.DOWN*8,mid+Vector2.DOWN*11,c,1.5)
	else:
		h.rect(Rect2(at-Vector2(13,10),Vector2(26,20)),Color.TRANSPARENT,c)
		h.line(at+Vector2.UP*10,at+Vector2.DOWN*10,c,2)
		h.line(at+Vector2(-13,-6),at+Vector2(13,-6),c,1.5)

static func train(h,at: Vector2,c: Color):
	h.rect(Rect2(at,Vector2(51,42)),c)
	h.rect(Rect2(at+Vector2(5,9),Vector2(41,17)),Stock)
	h.rect(Rect2(at+Vector2(17,3),Vector2(17,3)),Stock)
	for x in [9,42]:
		h.canvas.draw_circle(at+Vector2(x,34),3.5,Stock)
		h.line(at+Vector2(x,42),at+Vector2(x+(-6 if x<15 else 6),49),c,4.)

const Foil=preload("res://scripts/campaign/ticket_foil.gd")
const TICKET=preload("res://assets/second_name/overprint.png")
const SLIP=preload("res://assets/pulse_foil/strip.png")
const Sea=Color("163d83")
const Cinnabar=Color("ab3423")
const Perf=Color("27241b8f")

# Draw one continuous watermark through both halves. The die cuts are
# transparent: the station, not a row of dark dots, shows through.
static func sheet(h,r: Rect2,offset: Vector2,shade: Color,printed=true):
	var left=r.position.x
	var top=r.position.y
	var right=r.end.x
	var bottom=r.end.y
	var points=PackedVector2Array([Vector2(left,top),Vector2(right,top)])
	var dz=r.size.y/31.
	for i in 31:
		var y=top+(i+.5)*dz
		points.append(Vector2(right,y-3))
		points.append(Vector2(right-3,y))
		points.append(Vector2(right,y+3))
	points.append(Vector2(right,bottom))
	points.append(Vector2(left,bottom))
	for i in 31:
		var y=bottom-(i+.5)*dz
		points.append(Vector2(left,y+3))
		points.append(Vector2(left+3,y))
		points.append(Vector2(left,y-3))
	var uv=PackedVector2Array()
	for i in points.size():
		if printed: uv.append((points[i]-Vector2(170,182))/Vector2(1100,511))
		points[i]+=offset
	h.canvas.draw_colored_polygon(points,shade,uv,TICKET if printed else null)

static func imprint(h,at: Vector2,tilt: float,word: String,signed_in: bool,peaks: Array):
	var ink=Color(Cinnabar,.90) if signed_in else Color(Sea,.48)
	h.canvas.draw_set_transform(at,tilt)
	for r in [46.,41.]:
		h.canvas.draw_arc(Vector2.ZERO,r,.19,TAU+.09,72,ink,2.4 if r>45. else 1.2,true)
	for dy in [-15,15]: h.line(Vector2(-40,dy),Vector2(40,dy),ink,1.35)
	for sign in [-1,1]:
		h.canvas.draw_circle(Vector2(sign*30,0),2.,ink)
	center(h,Vector2(0,-21),"0 7",15,ink,true)
	center(h,Vector2(0,7),word,21,ink)
	if signed_in:
		samples(h,Vector2(-21,28),42,peaks,ink,8)
	else:
		h.line(Vector2(-21,26),Vector2(21,26),ink,1.)
	h.canvas.draw_set_transform(Vector2.ZERO)

static func route(h,x: int,y: int):
	# Inset printer's mark: a narrow-body coach on twin rails.
	var at=Vector2(x,y)
	for i in 2:
		var shift=at+Vector2(10+37*i,45)
		h.line(shift,shift+Vector2(12 if i else -12,17),Sea,4)
	h.rect(Rect2(x-1,y+56,60,3),Sea)
	h.rect(Rect2(x+8,y,41,49),Sea)
	h.rect(Rect2(x,y+7,57,41),Sea)
	h.rect(Rect2(x+5,y+2,47,45),Sea)
	h.rect(Rect2(x+19,y+4,19,4),Stock)
	for j in 2:
		h.rect(Rect2(x+5+25*j,y+12,22,18),Stock)
		h.canvas.draw_circle(at+Vector2(11+j*35,39),4.,Stock)
	h.rect(Rect2(x+23,y+37,11,4),Stock)

static func punch(h,m,i: int,x: int):
	var word=Pass.observed(m,Pass.FIELDS[i])
	var good=word==Pass.VALID[i]
	var ink=Sea if word.is_empty() or good else Cinnabar
	var at=Vector2(x,411)
	icon(h,i,at,ink)
	center(h,Vector2(x,465),Pass.VALID[i],22,Ink)
	var hole=Vector2(x,510)
	if word.is_empty():
		for t in 13:
			h.canvas.draw_arc(hole,14.,t*TAU/13.,(t+.56)*TAU/13.,4,Color(Sea,.7),1.1,true)
		for dx in [-1,1]: h.line(hole+Vector2(21*dx,0),hole+Vector2(34*dx,0),Rule,1.2)
		return
	# The punch has physical depth. An invalid observation leaves the
	# printed condition legible, with the actual reading across its stub.
	if good:
		h.canvas.draw_circle(hole+Vector2(0,1.8),15,Color("fffae6"))
		h.canvas.draw_circle(hole,15,Color("92784e"))
		h.canvas.draw_circle(hole+Vector2(0,-1),13.5,Circle)
		h.line(hole+Vector2(-6,0),hole+Vector2(-1,5),Mint,2)
		h.line(hole+Vector2(-1,5),hole+Vector2(7,-5),Mint,2)
	else:
		h.canvas.draw_set_transform(hole,-.092)
		h.rect(Rect2(-74,-20,148,40),Color("efbc8d4a"),Cinnabar)
		h.rect(Rect2(-71,-17,142,34),Color.TRANSPARENT,Cinnabar)
		center(h,Vector2(0,7),word,21,Cinnabar)
		h.canvas.draw_set_transform(Vector2.ZERO)

static func main_section(h,m,signed_in: bool,holder: Dictionary):
	h.rect(Rect2(185,197,633,481),Color.TRANSPARENT,Sea)
	h.rect(Rect2(185,197,633,47),Sea)
	h.text(Vector2(202,229),"槐荫里    夜间转乘券",21,Stock)
	h.canvas.draw_string(Index,Vector2(583,228),"LAST  SERVICE     /     %02d"%m.cycle,HORIZONTAL_ALIGNMENT_RIGHT,218,20,Stock)
	route(h,211,277)
	h.canvas.draw_string(Index,Vector2(292,326),"07",HORIZONTAL_ALIGNMENT_LEFT,-1,48,Ink)
	h.text(Vector2(345,323),"层",29,Ink)
	h.line(Vector2(400,303),Vector2(491,303),Sea,2.8)
	h.line(Vector2(472,292),Vector2(491,303),Sea,2.8)
	h.text(Vector2(514,324),"南出口",42,Ink)
	imprint(h,Vector2(745,306),-.157 if signed_in else 0.,"登记" if signed_in else "待签",signed_in,holder.sample)
	h.rect(Rect2(204,366,594,2),Sea)
	for i in 3:
		var x=303+i*198
		if i>0:
			for j in 14: h.rect(Rect2(x-99,384+11*j,1,6),Perf)
		punch(h,m,i,x)
	h.rect(Rect2(204,552,594,1),Perf)
	var bad=Pass.mismatch(m)
	var advice="盯住车头、灯组和空窗，等车票打孔。"
	if bad: advice="车次不符，去调度台换车。"
	elif m.inspected.size()==3: advice="把副票交给林护士。" if m.escort<0 else "带林护士上车。"
	if not signed_in and not bad: advice="到电梯旁的登记机，留下你的脉搏。"
	center(h,Vector2(500,594),advice,22,Cinnabar if bad else Sea)
	h.rect(Rect2(204,615,594,1),Perf)
	h.text(Vector2(211,656),"本人  "+holder.serial if holder.serial!="本人" else "本人",20,Ink)
	if signed_in: samples(h,Vector2(356,648),172.,holder.sample,Sea,16.,2.)
	else: h.line(Vector2(356,648),Vector2(528,648),Rule)
	h.canvas.draw_string(Index,Vector2(671,659),"%02d  /  03"%m.inspected.size(),HORIZONTAL_ALIGNMENT_RIGHT,113,31,Sea)
	h.text(Vector2(557,657),"已核对",18,Sea)

static func ink_trace(h,at: Vector2,peaks: Array,ink: Color,thick: float):
	samples(h,at,275.,peaks,ink,17.,thick)

static func stub(h,s,m,signed_in: bool):
	var foil=s.foil
	var now=s.game.state.elapsed
	var count=m.actors.size()
	var ids=foil.ready(m,s.game.local_player)
	var active=not ids.is_empty()
	var hot=foil.focus if ids.has(foil.focus) else ids[0] if active else -1
	h.rect(Rect2(854,197,401,481),Color.TRANSPARENT,Sea)
	h.rect(Rect2(854,197,401,47),Cinnabar)
	h.text(Vector2(872,229),"同行副票",22,Stock)
	h.text(Vector2(1108,229),"102   /   林护士",17,Stock)
	var ref_y=foil.y(now)
	var reference_at=Vector2(948,Foil.REFERENCE)
	var fold=active and (foil.held or absf(ref_y-Foil.REFERENCE)>.01)
	var band=Pulse.target(m,s.game.state)
	var resident=m.get("reference_name",s.game.state.get("replacement",{}).get("name",""))
	center(h,Vector2(902,289),"重号" if band.begins_with("S-") else "留样",16,Sea)
	center(h,Vector2(902,314),band,18,Cinnabar,band.begins_with("S-"))
	h.canvas.draw_string(h.font,Vector2(947,267),resident,HORIZONTAL_ALIGNMENT_LEFT,277,17,Ink)
	if not signed_in:
		h.line(reference_at,reference_at+Vector2(275,0),Rule,1.1)
		center(h,reference_at+Vector2(136,-8),"尚未登记",17,Sea)
	elif fold:
		ink_trace(h,reference_at,m.reference,Color(Cinnabar,.28),1.7)
	h.rect(Rect2(871,340,366,1),Perf)
	for i in 29:
		var x=948.+275.*i/28.
		h.rect(Rect2(x,353,1,214),Color(Sea,.17 if i%4==0 else .065))
	for a in m.actors:
		var y=Foil.row(a.id,count)
		var selected=a.id==hot
		var sent=a.id==m.escort
		if selected:
			h.rect(Rect2(868,y-23,373,46),Color(Sea,.092))
			h.rect(Rect2(868,y-23,3,46),Sea)
		if sent:
			h.canvas.draw_circle(Vector2(901,y),20,Sea)
			h.canvas.draw_arc(Vector2(901,y),17,0.,TAU,42,Stock,1.3,true)
		center(h,Vector2(901,y+8),Pulse.SEATS[a.id],25,Stock if sent else Ink,true)
		var base=Vector2(948,y)
		if a.sample.is_empty():
			for j in 31: h.rect(Rect2(948+j*9,y,5,1),Color(Sea,.45))
			h.rect(Rect2(1041,y-14,90,28),Color("efe5c9da"))
			center(h,Vector2(1086,y+6),"待测",17,Sea)
		else:
			ink_trace(h,base,a.sample,Ink,3.55 if selected and fold else 2.2)
	if signed_in:
		var y=ref_y if active else Foil.REFERENCE
		h.rect(Rect2(933,y-22,300,48),Color("2a1b111c"))
		h.rect(Rect2(931,y-25,300,47),Color("ffbea235"),Color(Cinnabar,.63))
		h.rect(Rect2(932,y-24,298,1),Color("fffdfab4"))
		for x in [939,1225]:
			for i in [-1,1]: h.line(Vector2(x,y+10*i),Vector2(x,y+16*i),Cinnabar,1.4)
		ink_trace(h,Vector2(948,y),m.reference,Cinnabar,1.95)
	h.rect(Rect2(871,580,366,1),Perf)
	center(h,Vector2(1055,616),WHY,20,Cinnabar)
	var tip="靠近她，按住 E 测脉搏。" if not active else "副票在手"
	if Pad.active and not active: tip="靠近她，按住 RT 测脉搏。"
	if m.escort>=0: tip="已交给   "+Pulse.SEATS[m.escort]+"   号腕带"
	elif not signed_in: tip="限一人同行"
	elif active: tip="副票在手   ·   靠近后按 "+("X" if Pad.active else "左键")+" 递出"
	center(h,Vector2(1055,654),tip,17,Sea)

static func key_label(h,x,y,k: String,ink: Color):
	var box=Rect2(x,y,32,30)
	if Pad.active and Pad.glyph(h.canvas,box,k,ink): return
	h.rect(box,Color("0b1e38dc"),ink)
	center(h,box.get_center()+Vector2(0,6),k,18,ink)

static func controls(h,s,m):
	var foil=s.foil
	var finger=Pad.pointer_at(h.canvas)
	var close_ink=Sun if Foil.CLOSE.has_point(finger) else Stock
	h.rect(Foil.CLOSE,Night)
	key_label(h,1126,733,"B" if Pad.active else "R",close_ink)
	h.text(Vector2(1171,756),"收起车票",18,close_ink)
	var ready=foil.ready(m,s.game.local_player)
	if ready.is_empty(): return
	if ready.size()>1:
		h.rect(Rect2(179,721,213,53),Night)
		key_label(h,189,733,"LB" if Pad.active else "←",Sun if Foil.PREVIOUS.has_point(finger) else Stock)
		key_label(h,235,733,"RB" if Pad.active else "→",Sun if Foil.NEXT.has_point(finger) else Stock)
		h.text(Vector2(286,756),"换腕带",18,Stock)
	var ink=Sun if foil.held or Foil.COMPARE.has_point(finger) else Stock
	h.rect(Foil.COMPARE,Color("12234bf2") if not foil.held else Color("82321ef5"))
	key_label(h,668,733,"RT" if Pad.active else "E",ink)
	h.text(Vector2(714,756),"松开还原" if foil.held else "按住，重叠脉搏",18,ink)

static func boarding(h,s,m):
	h.rect(Rect2(0,0,1440,900),Color("000709a6"))
	var main=Rect2(170,182,665,511)
	var slip=Rect2(837,182,433,511)
	for r in [main,slip]:
		h.rect(Rect2(r.position+Vector2(7,11),r.size),Color("02030268"))
		sheet(h,r,Vector2.ZERO,Color.WHITE if r==main else Color("fffafa"))
	h.rect(Rect2(814,182,21,511),Color("754f2210"))
	h.rect(Rect2(837,182,10,511),Color("754f2222"))
	var signed_in=Pulse.signed_in(m,s.game.local_player)
	main_section(h,m,signed_in,Pulse.personal(s.game.state,s.game.local_player.peer_id))
	stub(h,s,m,signed_in)
	controls(h,s,m)
	var left=maxi(0,ceili(s.game.state.remaining))
	var c=Red if left<60 else Milk
	h.rect(Rect2(1099,123,170,41),Night)
	h.text(Vector2(1114,150),"末班车",17,Dim)
	h.canvas.draw_string(Index,Vector2(1190,152),"%02d:%02d"%[left/60,left%60],HORIZONTAL_ALIGNMENT_RIGHT,63,23,c)

static func trace(h,s,m,a,p):
	var signed_in=Pulse.signed_in(m,p)
	var selected=m.escort==a.id
	var read=not a.sample.is_empty()
	var press=p.hold_key==Pulse.key(a.id) and p.hold_progress>0.
	var x=456
	# The response sits directly below the recorded signature.
	# A paper pulled from the reader, not another floating dialogue window.
	var sheet_rect=Rect2(x-53,530,634,228)
	h.canvas.draw_texture_rect(SLIP,Rect2(sheet_rect.position+Vector2(5,9),sheet_rect.size),false,Color("0205148a"))
	h.canvas.draw_texture_rect(SLIP,sheet_rect,false)
	h.text(Vector2(x+20,589),"林护士   /   "+Pulse.SEATS[a.id],22,Ink)
	h.text(Vector2(x+394,587),"同行票已交" if selected else "腕带   102",17,Stamp if selected else Ink)
	if not signed_in:
		center(h,Vector2(720,655),"先到电梯旁登记脉搏",20,Ink)
	else:
		for j in 21:
			h.rect(Rect2(x+116+19*j,605,1,92),Color("3d528d35"))
		for row in 2:
			var y=630+48*row
			var c=Cinnabar if row==0 else Sea
			h.text(Vector2(x+21,y+6),Pulse.target(m,s.game.state) if row==0 else "腕带 "+Pulse.SEATS[a.id],18,c)
			var start=Vector2(x+116,y)
			if row==0 or read:
				samples(h,start,380,m.reference if row==0 else a.sample,c,20)
			else:
				h.line(start,start+Vector2.RIGHT*380,Rule)
				if press:
					var tip=start+Vector2.RIGHT*380*clampf(p.hold_progress/Pulse.SAMPLE,0.,1.)
					h.line(start,tip,c,3.)
					h.rect(Rect2(tip-Vector2(1,25),Vector2(2,41)),c)
					for r in [15,9,4]: h.canvas.draw_circle(tip,r,Color(c,.1 if r>5 else 1.))
		var pos=fmod(s.game.state.elapsed,3.)/3.
		h.rect(Rect2(x+116+pos*380,605,2,92),Color("173f8565"))
		center(h,Vector2(720,730),WHY,18,Ink)
	var key=Pulse.key(a.id)
	if not signed_in or selected: return
	if not s.game._near(p,key,Pulse.RANGE):
		center(h,Vector2(720,790),"靠近她",20,Milk)
	elif not read: preload("res://scripts/field_prompt.gd").aim(h.canvas,"E","按住测脉搏",758)
	elif a.mode!="waiting" or Pulse.boarded(s): center(h,Vector2(720,790),"全员退回站台可改签",18,Milk)
	else: preload("res://scripts/field_prompt.gd").aim(h.canvas,"左键","递同行票" if m.escort<0 else "改签给她",758)

static func strip(h,s,m,p):
	var guide=s.game.guidance
	var job=guide.current()
	var arrival=m.stage=="arriving"
	var missed=Pass.mismatch(m)
	var ink=Red if missed else Sun
	h.rect(Rect2(42,34,382,120),Night)
	h.rect(Rect2(42,34,3,120),ink)
	var directed=not arrival and not job.is_empty() and job.key!="choose_nurse"
	if directed: Dial.needle(h,guide,p,job,ink)
	elif job.get("key")=="choose_nurse":
		h.rect(Rect2(56,63,58,38),Stock)
		for j in 5: h.rect(Rect2(96,64+8*j,2,4),Night)
		samples(h,Vector2(60,84),32,[21,49,72],Stamp,11)
	else: train(h,Vector2(61,59),Sun)
	var left=maxi(0,ceili(s.game.state.remaining))
	var brief=Pass.brief(m,job.get("key",""))
	h.text(Vector2(140,63),brief[0],18,ink)
	h.text(Vector2(140,96),brief[1],16,Dim)
	h.text(Vector2(52,141),"末班车 %02d"%m.cycle,15,Dim)
	h.text(Vector2(337,64),"%02d:%02d"%[left/60,left%60],19,Red if left<60 else Milk)
	var title="退回黄线内" if arrival else job.get("label","核对车票")
	if job.get("key")=="metro_skip" and missed: title="去调度台换车"
	if job.get("key")=="metro_depart" and Pulse.boarded(s) and m.escort>=0 and m.actors[m.escort].mode!="boarded": title="等林护士上车"
	h.text(Vector2(140,132),title,19,Milk)
	if directed: h.text(Vector2(266,63),"%d m"%ceili(p.position.distance_to(job.pos)),16,Dim)
	h.rect(Rect2(1038,34,360,102),Night)
	cap(h,1053,45,"R",Stock)
	h.text(Vector2(1094,66),"车票",18,Milk)
	h.text(Vector2(1170,66),"已登记" if Pulse.signed_in(m,p) else "待登记",17,Mint if Pulse.signed_in(m,p) else Sun)
	var t=s.game.state.elapsed-s.pulse.handoff
	if s.pulse.handoff>=0. and t>=0. and t<1.25:
		h.rect(Rect2(1268,42,115,34),Pine.lerp(Color(Pine,0),smoothstep(.45,1.25,t)))
	h.text(Vector2(1282,66),"副票  —" if m.escort<0 else "同行  "+Pulse.SEATS[m.escort],17,Stock)
	h.rect(Rect2(1053,82,332,1),Color("516d9d"))
	for i in 3:
		var word=Pass.observed(m,Pass.FIELDS[i])
		var c=Dim if word.is_empty() else Mint if word==Pass.VALID[i] else Red
		var x=1068+i*119
		icon(h,i,Vector2(x,109),c)
		h.text(Vector2(x+21,115),Pass.PARTS[i] if word.is_empty() else word,16,c)
	if arrival:
		h.rect(Rect2(42,152,382*clampf((s.game.state.elapsed-m.at)/7.,0,1),2),Sun)
		if m.cycle==1:
			# The remembered voice floats over the actual platform.
			var shadow=Color("090a20")
			# The first train brought us to the shelter. This ticket is the
			# return favour, not another invitation to board the same train.
			var helped=s.game.campaign.public.get("five_day",{}).get("items",{}).get("medical_card",false)
			var memory="她去隔离区查那两张伤情卡。这次，换我们接她。" if helped else "「我只有一个人。别信另一张脸。」"
			for line in [[memory,688,20,Milk],["102   /   林护士",718,16,Mint]]:
				h.canvas.draw_string_outline(h.font,Vector2(418,line[1]),line[0],HORIZONTAL_ALIGNMENT_CENTER,604,line[2],5,shadow)
				center(h,Vector2(720,line[1]),line[0],line[2],line[3])

static func cancelled(h,m):
	var a=m.actors[m.escort]
	var echo=a.sample==m.reference
	h.rect(Rect2(786,313,494,274),Color("00000066"))
	h.canvas.draw_texture_rect(TICKET,Rect2(780,304,494,274),false)
	h.rect(Rect2(792,316,470,250),Color.TRANSPARENT,Pine)
	h.rect(Rect2(792,316,470,47),Pine)
	h.text(Vector2(813,347),"07    /    末班车    %02d"%m.cycle,19,Stock)
	h.text(Vector2(1100,347),"同行票    "+Pulse.SEATS[a.id],19,Stock)
	for i in 17:
		for x in [780,1274]: h.canvas.draw_circle(Vector2(x,313+i*16),3,Night)
	for x in [780,1274]: h.canvas.draw_circle(Vector2(x,470),9,Night)
	if echo:
		for i in 2:
			var y=404+47*i
			h.text(Vector2(814,y+5),"同行" if i else Pulse.target(m,h.game.state),18,Stamp if i else Pine)
			samples(h,Vector2(912,y),302,a.sample if i else m.reference,Stamp if i else Pine,19)
	else:
		for i in 3:
			var word=Pass.observed(m,Pass.FIELDS[i])
			var ink=Stamp if word!=Pass.VALID[i] else Pine
			var at=Vector2(878+148*i,407)
			icon(h,i,at,ink)
			center(h,at+Vector2(0,46),word,19,ink)
	for j in 44: h.rect(Rect2(805+j*10,479,6,1),Rule)
	if echo and Pass.mismatch(m):
		h.text(Vector2(814,513),"两个人，只有一个心跳。",19,Ink)
		h.text(Vector2(814,541),"车票也不符："+Pass.observed(m,Pass.discrepancy(m))+"。",18,Stamp)
	else:
		h.text(Vector2(814,531),"两个人，只有一个心跳。" if echo else "票面不符，到调度台换车。",20,Ink)
	h.rect(Rect2(1134,493,105,59),Color.TRANSPARENT,Stamp)
	h.rect(Rect2(1138,497,97,51),Color.TRANSPARENT,Stamp)
	center(h,Vector2(1186,531),"作 废",23,Stamp)

# A copied beat vanishes at the same instant. A wrong service, by contrast,
# keeps the signature intact and strikes the mismatched destination field.
static func lost(h,m,t: float):
	var a=m.actors[m.escort]
	var echo=a.sample==m.reference
	h.rect(Rect2(0,0,1440,900),Color(.042,.006,.004,.17+.78*smoothstep(2.17,2.72,t)))
	if t<.34: return
	var y=roundf(923.-smoothstep(.34,.68,t)*312.)
	h.canvas.draw_style_box(glass(),Rect2(453,y,534,179))
	if echo:
		for i in 2:
			var start=Vector2(590,y+41+53*i)
			h.text(Vector2(480,start.y+6),Pulse.target(m,h.game.state) if not i else "同行   "+Pulse.SEATS[a.id],18,Milk)
			var ink=Mint if not i else Red
			var end=smoothstep(2.13,2.63,t)
			samples(h,start,369,m.reference,ink,21*(1.-end))
			if t<2.18:
				var cursor=start+Vector2(369.*fposmod(t-.34,.62)/.62,0)
				h.line(cursor+Vector2.UP*24,cursor+Vector2.DOWN*18,ink,1.7)
		var line="「一。」" if t<.96 else "「二。」" if t<1.58 else "「三。」" if t<2.16 else "「怎么不跳了？」"
		center(h,Vector2(720,y+153),line,22,Milk)
	else:
		for i in 3:
			var observed=Pass.observed(m,Pass.FIELDS[i])
			var ink=Mint if observed==Pass.VALID[i] else Red
			icon(h,i,Vector2(556+i*164,y+42),ink)
			center(h,Vector2(556+i*164,y+92),observed,21,ink)
		center(h,Vector2(720,y+153),"「南出口？这趟车不停。」",22,Milk)

# The perforation gives way only after the doors lock. Both rhythms survive.
static func leaving(h,m,t: float):
	var rise=smoothstep(.06,.62,t)
	var split=smoothstep(1.38,2.22,t)
	var y=roundf(922.-rise*305.-split*251.)
	var x=roundf(367.-split*720.)
	h.canvas.draw_texture_rect(TICKET,Rect2(x,y,336,152),false)
	h.rect(Rect2(x+9,y+9,318,134),Color.TRANSPARENT,Pine)
	var holder=Pulse.personal(h.game.state,h.game.local_player.peer_id)
	h.text(Vector2(x+28,y+49),"07 层    /    "+holder.serial+"  签章",21,Pine)
	samples(h,Vector2(x+29,y+100),276,holder.sample,Pine,22)
	var edge=roundf(708.-split*156.)
	h.canvas.draw_texture_rect(TICKET,Rect2(edge,y,336,152),false)
	h.rect(Rect2(edge+9,y+9,318,134),Color.TRANSPARENT,Stamp)
	for i in 10:
		for side in [x+336,edge]: h.canvas.draw_circle(Vector2(side,y+9+i*15),3.,Night)
	h.text(Vector2(edge+29,y+49),"102    /    林护士",21,Stamp)
	samples(h,Vector2(edge+29,y+100),276,m.actors[m.escort].sample,Stamp,22)
	if t<2.35:
		h.canvas.draw_style_box(glass(),Rect2(510,y-72,420,55))
		var patient=h.game.state.get("replacement",{})
		var tending=patient.get("injured",false) and holder.serial==patient.get("serial","")
		center(h,Vector2(720,y-36),"「手给我。绷带松了。」" if tending else "「抓紧扶手。我在这儿。」",23,Milk)
	else:
		var ink=Color(Stock,smoothstep(2.35,2.78,t))
		h.rect(Rect2(552,y-83,336,61),Color(Night,.86*ink.a))
		center(h,Vector2(720,y-37),"下一站     /     南 出 口",26,ink)

static func draw(h,s,m):
	var g=s.game; var p=g.local_player
	if g.ui_block or p.monitor or p.captured or h.modal!="" or m.stage=="ambush": return
	if h.rules_visible:
		boarding(h,s,m); return
	strip(h,s,m,p)
	if m.stage!="docked" or not g.pointer.gameplay(): return
	var k=p.aim_target()
	var a=Pulse.passenger(m,k)
	if not a.is_empty():
		trace(h,s,m,a,p)
	elif k in Pass.FIELDS:
		var word=Pass.observed(m,k)
		var i=Pass.FIELDS.find(k)
		var c=Sun if word.is_empty() else Mint if word==Pass.VALID[i] else Red
		h.rect(Rect2(621,526,198,49),Night)
		icon(h,i,Vector2(653,551),c)
		center(h,Vector2(740,558),"保持注视" if word.is_empty() else word,20,c)
		if word.is_empty():
			var progress=s.pulse.gaze.get(p.peer_id,{}).get("time",0.)/Pulse.LOOK
			h.canvas.draw_arc(Vector2(720,450),24,-PI/2,-PI/2+TAU*clampf(progress,0.,1.),40,c,3.,true)
	elif k in ["metro_depart","metro_register","metro_skip"]:
		if k=="metro_register" and Pulse.signed_in(m,p): return
		var unavailable=Pulse.station_block(s,m,p,k)
		if not unavailable.is_empty():
			h.rect(Rect2(563,764,314,47),Night)
			center(h,Vector2(720,795),unavailable,19,Sun)
			return
		var label={"metro_depart":"按住发车","metro_skip":"按住下拉换车","metro_register":"按住登记脉搏"}[k]
		if k=="metro_depart" and Pass.mismatch(m): label="仍要发车？"
		preload("res://scripts/field_prompt.gd").aim(h.canvas,"E",label,764)
		if p.hold_key==k:
			var progress=clampf(p.hold_progress/(1.3 if k=="metro_register" else 2.),0.,1.)
			h.rect(Rect2(635,811,170,4),Night)
			h.rect(Rect2(635,811,170*progress,4),Red if k=="metro_depart" and Pass.mismatch(m) else Sun)
