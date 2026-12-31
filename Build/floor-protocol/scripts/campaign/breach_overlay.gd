extends Control
## Live timing marks, not a modal choice. A shrinking ivory stroke crosses
## a fixed brass arc. The server's receipt replaces the cue on that beat.
const Beat=preload("res://scripts/campaign/breach_rhythm.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const IVORY=Color("fff3dd")
const GOLD=Color("ffc16c")
const RED=Color("ff7656")
const ICE=Color("9fdeff")
const DARK=Color("100e15ea")
var s={}
var t=0.
var id=0
var size_team=1
var action=""
var to_door=Vector2.ZERO
var to_lid=Vector2.ZERO
var players_below=false

func show_frame(owner,row: Dictionary,seconds: float):
	var p=owner.c.game.local_player
	if not is_instance_valid(p): return
	s=row; t=seconds; id=p.peer_id; size_team=owner.c.game.players.size()
	action=owner.crew.station(p,s)
	to_door=bearing(p,owner.crew.door)
	to_lid=bearing(p,owner.crew.center)
	players_below=owner.crew.below(s)
	queue_redraw()

static func bearing(p,target: Vector3) -> Vector2:
	var offset=(target-p.global_position).rotated(Vector3.UP,-p.yaw)
	return Vector2(offset.x,offset.z)

func words(point: Vector2,line: String,pt: int,tint: Color=IVORY,font=Ink.BODY):
	var x=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x*.5
	var at=(point+Vector2(-x,pt*.34)).round()
	draw_string_outline(font,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,maxi(5,pt/6),DARK)
	draw_string(font,at,line,HORIZONTAL_ALIGNMENT_LEFT,-1,pt,tint)

func circle(at: Vector2,radius: float,color: Color,width: float):
	draw_circle(at,radius,DARK,false,width+3.,true)
	draw_circle(at,radius,color,false,width,true)

func meter(middle: Vector2):
	var ratio=s.integrity/100.
	var tone=GOLD if ratio>.36 else RED
	var anchor=middle+Vector2(-135,45+Beat.impact(s,t)*4.)
	words(middle+Vector2(0,16),"门闩   %d%%   /   第 %d 次冲撞   ·   共 %d 次"%[ceili(s.integrity),mini(s.wave+1,Beat.STRIKES.size()),Beat.STRIKES.size()],19,tone)
	draw_line(anchor,anchor+Vector2(270,0),DARK,9.,true)
	draw_line(anchor,anchor+Vector2(270,0),Color("c8b8aa88"),3.,true)
	if ratio>0.: draw_line(anchor,anchor+Vector2(270*ratio,0),tone,4.,true)
	for i in 9:
		var p=anchor+Vector2(270.*i/8.,0)
		draw_line(p+Vector2(0,-5),p+Vector2(0,5),DARK,2.,true)
	if size_team>1:
		words(middle+Vector2(0,77),"%d 人抵门    ·    %d 人撤入梯井    ·    %d 人未就位"%[s.held.size(),s.runners.size(),maxi(0,size_team-s.held.size()-s.runners.size())],18)

func beat_cue(at: Vector2):
	var i=int(s.wave)
	var cue=Beat.cue(i)
	var strike=Beat.STRIKES[i]
	var last=i-1
	var grade=str(s.picks.get(id,""))
	if t<cue:
		var result=str(s.previous.get(id,""))
		if last<0 or t-Beat.STRIKES[last]>.72:
			words(at,"等它撞门",26)
			return
		words(at,"顶住了" if result=="hit" else "门松了",28,ICE if result=="hit" else RED)
		if size_team>1: words(at+Vector2(0,38),"上一次  %d / %d 人踩准"%[s.covered,s.exposed],18)
		return
	var direction=Beat.direction(s,id)
	var travel=(strike-t)/(strike-cue)
	var band=Beat.span(i)/(strike-cue)
	var ready=travel<=band and travel>=-.075/(strike-cue)
	var tint=GOLD if ready else IVORY
	var cap=Beat.ARROWS[direction] if Pad.active else Beat.KEYS[direction]
	if not grade.is_empty():
		var good=grade=="hit"
		var feedback={"hit":"发力","early":"太早","wrong":"方向错了","released":"已松手"}
		var pop=1.-smoothstep(.0,.27,absf(t-strike))
		circle(at,62.+pop*7.,ICE if good else RED,4.)
		words(at,feedback[grade],23 if grade=="wrong" else 30,ICE if good else RED)
		return
	var inner=44.
	var outer=inner+band*72.
	draw_circle(at,inner,Color("150f15a8"),true,-1,true)
	draw_circle(at,(outer+inner)*.5,Color("ffb34368") if not ready else Color("ffb343bd"),false,outer-inner,true)
	circle(at,outer,GOLD,2.)
	circle(at,inner,GOLD,1.7)
	for n in 24:
		var u=Vector2.from_angle(n*TAU/24.)
		var a=at+u*(outer+6.)
		draw_line(a,a+u*(6. if n%3==0 else 2.),Color("ffe4bbad"),1.7,true)
	circle(at,maxf(32.,inner+travel*72.),IVORY,5. if ready else 3.)
	var aim=Vector2.from_angle(PI+direction*PI*.5)
	var tip=at+aim*(outer+16.)
	var perp=aim.orthogonal()*7.
	draw_colored_polygon(PackedVector2Array([tip+aim*12.,tip-perp,tip+perp]),tint)
	words(at,cap,43,tint,Ink.BODY if Pad.active else Ink.DISPLAY)
	words(at+Vector2(0,144),"现在按！" if ready else "错过了" if travel<0 else "白圈进金环时按一下",21,tint if travel>=0. or ready else RED)

func route_hint(at: Vector2,where: Vector2,title: String,tint: Color):
	var u=where.normalized() if where.length()>.015 else Vector2.UP
	var center=at+Vector2(-94,0)
	var side=u.orthogonal()
	var arrow=PackedVector2Array([center-u*6.+side*9.,center+u*8.,center-u*6.-side*9.])
	draw_polyline(arrow,DARK,8.,true)
	draw_polyline(arrow,tint,4.,true)
	words(at+Vector2(13,0),"%s  %.1f m"%[title,where.length()],19,tint)

func _draw():
	if s.is_empty() or size.y<=0.: return
	if s.phase=="film":
		var bars=clampf((size.y-size.x/2.26)*.5,.035*size.y,.14*size.y)
		bars*=smoothstep(-Beat.FILM,-Beat.FILM+.26,t)
		draw_rect(Rect2(0,0,size.x,bars),Color.BLACK)
		draw_rect(Rect2(0,size.y-bars,size.x,bars),Color.BLACK)
		var dark=1.-smoothstep(-Beat.FILM,-Beat.FILM+.23,t)
		if dark>0.: draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,dark))
		return
	var scale_factor=minf(size.y/800.,size.x/990.)
	var height=size.y/scale_factor
	draw_set_transform(Vector2(size.x*.5,0),0,Vector2.ONE*scale_factor)
	var middle=Vector2(0,height*.475)
	var low=Vector2(0,height-114.)
	var use="RT" if Pad.active else "E"
	if s.phase=="lost":
		words(middle,"门开了",36,RED)
		draw_rect(Rect2(-size.x/scale_factor*.5,0,size.x/scale_factor,height),Color(0,0,0,smoothstep(.39,.98,t-s.changed)))
		return
	if s.phase=="quiet":
		if s.runners.has(id): words(low,"别出声" if t-s.changed<1.9 else "脚步远了，爬回去",24)
		else: words(low,"脚步远了" if t-s.changed>.85 else "听……",24)
		return
	if s.phase=="brace": meter(Vector2(0,35))
	var remaining=Beat.LAST_CHANCE-(t-s.changed)
	if s.runners.has(id):
		var waiting=s.runners[id].at>t
		words(low,"抓住梯沿，跟上同伴" if waiting else "贴紧梯子，别出声" if players_below or t-s.runners[id].at>1.7 else "滑下梯子",24,ICE)
		if size_team>1:
			var left=maxi(0,size_team-s.runners.size())
			var status="还有 %d 人没到梯口"%left if left>0 else "全员已到梯口"
			var urgent=s.phase=="last" and left>0
			if urgent: status+="   ·   %.1f 秒"%maxf(0.,remaining)
			words(low+Vector2(0,38),status,19,RED if urgent else IVORY)
	elif s.phase=="last":
		words(middle-Vector2(0,94),"门闩断了   %.1f"%maxf(0.,remaining),32,RED)
		route_hint(low,to_lid,"活地板",ICE)
		words(low+Vector2(0,40),"按 %s  逃下梯子"%use if action=="run" else "快跑到活地板！",26)
	elif s.held.has(id):
		beat_cue(middle)
		if t<Beat.cue(0):
			words(low,"按十字键对准方向，白圈进金环时发力" if Pad.active else "看准 A、W、D，白圈进金环时按一下",23,GOLD)
		words(low+Vector2(0,44),"再按 %s 松手   ·   可撤到身后的活地板"%use,19)
	else:
		route_hint(low+Vector2(-134,0),to_door,"内门",GOLD)
		route_hint(low+Vector2(134,0),to_lid,"活地板",ICE)
		var step="跑到门边抵住，或去活地板下躲避"
		if action=="brace": step="按 %s 抵门   ·   或转身跑向活地板"%use
		if action=="run": step="按 %s 躲下梯子   ·   或去门边帮忙"%use
		words(low+Vector2(0,45),step,25)
