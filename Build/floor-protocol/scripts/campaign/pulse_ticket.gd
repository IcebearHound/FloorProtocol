extends RefCounted
## Double-entry ticket, shared by both exits. The punched cells and samples
## are drawn exclusively from the team's observations, not the host ledger.
const Pass=preload("res://scripts/boarding_pass.gd")
const Pulse=preload("res://scripts/campaign/pulse_platform.gd")
const Dial=preload("res://scripts/facility_dial.gd")
const Index=preload("res://scripts/registry_skin.gd").INDEX
const Night=Color("0b1317ec")
const Milk=Color("fff5de")
const Dim=Color("afc0bc")
const Mint=Color("87e4c6")
const Sun=Color("ffbf75")
const Red=Color("ff8063")
const Stock=Color("eee1c0")
const Ink=Color("203638")
const Pine=Color("1f5656")
const Stamp=Color("a03828")
const Rule=Color("998f72")
const Circle=Color("0b0e0e")
const WHY="脉搏完全重合的，不是林护士。"

static func center(h,at: Vector2,t: String,size: int,c: Color,number=false):
	h.canvas.draw_string(Index if number else h.font,at-Vector2(225,0),t,HORIZONTAL_ALIGNMENT_CENTER,450,size,c)

static func cap(h,x,y,k: String,c: Color):
	h.rect(Rect2(x,y,28,28),c)
	center(h,Vector2(x+14,y+21),k,18,Night)

static func samples(h,a: Vector2,width: float,peaks: Array,ink: Color,height: float):
	var points=PackedVector2Array([a])
	for j in peaks.size():
		var x=float(peaks[j])
		var top=a+Vector2(x*.01*width,0)
		var step=width*.01
		var size=height*(.75 if j==3 else 1.)
		for offset in [Vector2(-4,0),Vector2(-3,-.13),Vector2(-2,0),Vector2(-.9,.22),Vector2(0,-1),Vector2(.85,.53),Vector2(1.8,0),Vector2(3,-.24),Vector2(4,0)]:
			points.append(top+Vector2(offset.x*step,offset.y*size))
	points.append(a+Vector2.RIGHT*width)
	h.canvas.draw_polyline(points,ink,1.85,true)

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

static func boarding(h,s,m):
	h.rect(Rect2(0,0,1440,900),Color("00060895"))
	var offset=Vector2(9,13)
	for r in [Rect2(199,205,713,484),Rect2(916,205,325,484)]:
		h.rect(Rect2(r.position+offset,r.size),Color("04040364"))
		h.rect(r,Stock)
	for end in [199,1241]:
		for i in 32:
			h.canvas.draw_circle(Vector2(end,215+i*15),3.,Night)
	for y in [205,689]: h.canvas.draw_circle(Vector2(914,y),13.,Night)
	h.rect(Rect2(211,218,687,458),Color.TRANSPARENT,Pine)
	h.rect(Rect2(927,218,302,458),Color.TRANSPARENT,Pine)
	h.rect(Rect2(211,218,687,45),Pine)
	h.text(Vector2(235,249),"槐荫里    /    夜间转乘",20,Stock)
	h.text(Vector2(676,248),"07    LAST  SERVICE     %02d"%m.cycle,17,Stock)
	train(h,Vector2(241,289),Pine)
	h.text(Vector2(315,328),"07 层",34,Ink)
	h.line(Vector2(442,310),Vector2(560,310),Pine,3)
	h.line(Vector2(540,298),Vector2(560,310),Pine,3)
	h.text(Vector2(592,329),"南 出 口",38,Ink,true)
	for i in 3:
		var word=Pass.observed(m,Pass.FIELDS[i])
		var x=334+218*i
		var good=word==Pass.VALID[i]
		var colour=Rule if word.is_empty() else Pine if good else Stamp
		if i>0:
			for j in 12: h.rect(Rect2(x-108,371+j*13,1,7),Rule)
		icon(h,i,Vector2(x,391),Pine)
		center(h,Vector2(x,441),Pass.VALID[i],23,Ink)
		h.rect(Rect2(x-83,467,166,48),Color.TRANSPARENT,colour)
		if word.is_empty():
			center(h,Vector2(x,498),"未核对",18,Ink)
		else:
			h.canvas.draw_circle(Vector2(x-62,491),8,colour)
			h.canvas.draw_circle(Vector2(x-62,491),5,Circle)
			center(h,Vector2(x+12,498),word,21,colour)
	h.rect(Rect2(233,355,643,2),Pine)
	h.rect(Rect2(233,539,643,1),Rule)
	var info="对准车头、灯组和空车窗，等票孔打穿。"
	if Pass.mismatch(m): info="有一处对不上。回调度台换车。"
	elif m.inspected.size()==3: info="三处都对。把副票交给林护士。" if m.escort<0 else "三处都对。带林护士上车。"
	center(h,Vector2(557,582),info,22,Stamp if Pass.mismatch(m) else Pine)
	for j in 72:
		h.rect(Rect2(240+j*5,611,1+(j*j+3*j+7)%3,40 if j%11 else 47),Ink)
	var signed_in=Pulse.signed_in(m,s.game.local_player)
	var origin=Vector2(802,312)
	for r in [48,53]: h.canvas.draw_arc(origin,r,0,TAU,66,Stamp,2.,true)
	for y in [-21,21]: h.line(origin+Vector2(-36,y),origin+Vector2(36,y),Stamp,1.4)
	center(h,origin+Vector2(0,8),"已登记" if signed_in else "待登记",21,Stamp)
	center(h,Vector2(738,643),"凭本人签章乘车",18,Ink)
	h.rect(Rect2(927,218,302,45),Stamp)
	center(h,Vector2(1078,249),"同行副票     /     限一人",20,Stock)
	h.text(Vector2(947,301),"登记样本",17,Pine)
	if signed_in:
		for peak in m.reference:
			var x=roundf(986.+2.19*peak)
			for j in 2+m.actors.size()*5: h.rect(Rect2(x,318+j*10,1,6),Color("ad956d91"))
		samples(h,Vector2(986,340),219,m.reference,Pine,17)
	else: center(h,Vector2(1078,345),"去电梯旁登记",19,Ink)
	for a in m.actors:
		var y=386+a.id*50
		if a.id==m.escort: h.rect(Rect2(941,y-21,274,42),Pine)
		var color=Stock if a.id==m.escort else Ink
		center(h,Vector2(960,y+8),Pulse.SEATS[a.id],22,color,true)
		if a.sample.is_empty(): center(h,Vector2(1094,y+6),"未采样",17,Rule)
		else: samples(h,Vector2(986,y),219,a.sample,color,15.)
	h.rect(Rect2(943,568,270,1),Rule)
	center(h,Vector2(1078,608),WHY,17,Stamp)
	center(h,Vector2(1078,650),"未交票" if m.escort<0 else "同行   林护士  "+Pulse.SEATS[m.escort],21,Pine)
	cap(h,663,716,"R",Stock)
	h.text(Vector2(702,738),"收起车票",18,Milk)

static func trace(h,s,m,a,p):
	var signed_in=Pulse.signed_in(m,p)
	var selected=m.escort==a.id
	var read=not a.sample.is_empty()
	var press=p.hold_key==Pulse.key(a.id) and p.hold_progress>0.
	var ink=Mint if selected else Sun
	var x=456
	h.rect(Rect2(x,557,528,192),Night,Color("59655e"))
	h.rect(Rect2(x,557,4,192),ink)
	h.text(Vector2(x+20,589),"林护士   /   "+Pulse.SEATS[a.id],22,Milk)
	h.text(Vector2(x+394,587),"同行票已交" if selected else "腕带   102",17,ink)
	if not signed_in:
		center(h,Vector2(720,655),"先到电梯旁登记脉搏",20,Milk)
	else:
		for j in 21:
			h.rect(Rect2(x+116+19*j,605,1,92),Color("29413e"))
		for row in 2:
			var y=630+48*row
			var c=Mint if row==0 else Sun
			h.text(Vector2(x+21,y+6),"登记样本" if row==0 else "腕带读数",18,c)
			var start=Vector2(x+116,y)
			if row==0 or read:
				samples(h,start,380,m.reference if row==0 else a.sample,c,20)
			else:
				h.line(start,start+Vector2.RIGHT*380,Dim)
				if press:
					var tip=start+Vector2.RIGHT*380*clampf(p.hold_progress/Pulse.SAMPLE,0.,1.)
					h.line(start,tip,c,3.)
					h.rect(Rect2(tip-Vector2(1,25),Vector2(2,41)),c)
					for r in [15,9,4]: h.canvas.draw_circle(tip,r,Color(c,.1 if r>5 else 1.))
		var pos=fmod(s.game.state.elapsed,3.)/3.
		h.rect(Rect2(x+116+pos*380,605,2,92),Color("b5ead789"))
		center(h,Vector2(720,733),WHY,18,Milk)
	var key=Pulse.key(a.id)
	if not signed_in or selected: return
	if not s.game._near(p,key,Pulse.RANGE):
		center(h,Vector2(720,790),"靠近她",20,Milk)
	elif not read: preload("res://scripts/field_prompt.gd").aim(h.canvas,"E","按住测脉搏",758)
	elif a.mode!="waiting" or Pulse.boarded(s): center(h,Vector2(720,790),"全员退回站台可改签",18,Milk)
	else: preload("res://scripts/field_prompt.gd").aim(h.canvas,"Q","递同行票" if m.escort<0 else "改签给她",758)

static func strip(h,s,m,p):
	var guide=s.game.guidance
	var job=guide.current()
	var arrival=m.stage=="arriving"
	var missed=Pass.mismatch(m)
	var ink=Red if missed else Sun
	h.rect(Rect2(42,34,382,98),Night)
	h.rect(Rect2(42,34,3,98),ink)
	var directed=not arrival and not job.is_empty() and job.key!="choose_nurse"
	if directed: Dial.needle(h,guide,p,job,ink)
	elif job.get("key")=="choose_nurse":
		h.rect(Rect2(56,63,58,38),Stock)
		for j in 5: h.rect(Rect2(96,64+8*j,2,4),Night)
		samples(h,Vector2(60,84),32,[21,49,72],Stamp,11)
	else: train(h,Vector2(61,59),Sun)
	var left=maxi(0,ceili(s.game.state.remaining))
	h.text(Vector2(140,69),"末班车   %02d"%m.cycle,17,Dim)
	h.text(Vector2(337,70),"%02d:%02d"%[left/60,left%60],19,Red if left<60 else Milk)
	var title="进站中  ·  退回黄线内" if arrival else job.get("label","核对车票")
	if job.get("key")=="metro_depart" and Pulse.boarded(s) and m.escort>=0 and m.actors[m.escort].mode!="boarded": title="等林护士上车"
	h.text(Vector2(140,109),title,19,ink)
	if directed: h.text(Vector2(248,69),"%d m"%ceili(p.position.distance_to(job.pos)),16,Dim)
	h.rect(Rect2(1038,34,360,102),Night)
	cap(h,1053,45,"R",Stock)
	h.text(Vector2(1094,66),"车票",18,Milk)
	h.text(Vector2(1170,66),"已登记" if Pulse.signed_in(m,p) else "待登记",17,Mint if Pulse.signed_in(m,p) else Sun)
	var t=s.game.state.elapsed-s.pulse.handoff
	if s.pulse.handoff>=0. and t>=0. and t<1.25:
		h.rect(Rect2(1268,42,115,34),Pine.lerp(Color(Pine,0),smoothstep(.45,1.25,t)))
	h.text(Vector2(1282,66),"副票  —" if m.escort<0 else "同行  "+Pulse.SEATS[m.escort],17,Stock)
	h.rect(Rect2(1053,82,332,1),Color("4f5d5d"))
	for i in 3:
		var word=Pass.observed(m,Pass.FIELDS[i])
		var c=Dim if word.is_empty() else Mint if word==Pass.VALID[i] else Red
		var x=1068+i*119
		icon(h,i,Vector2(x,109),c)
		h.text(Vector2(x+21,115),Pass.PARTS[i] if word.is_empty() else word,16,c)
	if arrival:
		h.rect(Rect2(42,130,382*clampf((s.game.state.elapsed-m.at)/7.,0,1),2),Sun)
		if m.cycle==1:
			h.rect(Rect2(458,659,524,76),Night)
			center(h,Vector2(720,688),"「我只有一个人。别信另一张脸。」",20,Milk)
			center(h,Vector2(720,718),"102   /   林护士",16,Mint)

static func cancelled(h,m):
	var a=m.actors[m.escort]
	var echo=a.sample==m.reference
	h.rect(Rect2(786,313,494,274),Color("00000066"))
	h.rect(Rect2(780,304,494,274),Stock)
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
			h.text(Vector2(814,y+5),"同行" if i else "本人",18,Stamp if i else Pine)
			samples(h,Vector2(884,y),330,a.sample if i else m.reference,Stamp if i else Pine,19)
	else:
		for i in 3:
			var word=Pass.observed(m,Pass.FIELDS[i])
			var ink=Stamp if word!=Pass.VALID[i] else Pine
			var at=Vector2(878+148*i,407)
			icon(h,i,at,ink)
			center(h,at+Vector2(0,46),word,19,ink)
	for j in 44: h.rect(Rect2(805+j*10,479,6,1),Rule)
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
	h.rect(Rect2(453,y,534,179),Night,Stamp)
	h.rect(Rect2(453,y,5,179),Red)
	if echo:
		for i in 2:
			var start=Vector2(590,y+41+53*i)
			h.text(Vector2(480,start.y+6),"本人" if not i else "同行   "+Pulse.SEATS[a.id],18,Milk)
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
	h.rect(Rect2(x,y,336,152),Stock)
	h.rect(Rect2(x+9,y+9,318,134),Color.TRANSPARENT,Pine)
	h.text(Vector2(x+28,y+49),"07 层    /    本人签章",21,Pine)
	samples(h,Vector2(x+29,y+100),276,m.reference,Pine,22)
	var edge=roundf(708.-split*156.)
	h.rect(Rect2(edge,y,336,152),Stock)
	h.rect(Rect2(edge+9,y+9,318,134),Color.TRANSPARENT,Stamp)
	for i in 10:
		for side in [x+336,edge]: h.canvas.draw_circle(Vector2(side,y+9+i*15),3.,Night)
	h.text(Vector2(edge+29,y+49),"102    /    林护士",21,Stamp)
	samples(h,Vector2(edge+29,y+100),276,m.actors[m.escort].sample,Stamp,22)
	if t<2.35:
		h.rect(Rect2(510,y-72,420,55),Night)
		center(h,Vector2(720,y-36),"「手给我。绷带松了。」",23,Milk)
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
