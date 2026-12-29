extends Control
## A diegetic remote feed, independent of both chapter HUDs.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const WHITE=Color("f6ead4")
const WARM=Color("ff937a")
const COLD=Color("8de6ce")
const DIM=Color("c4ccc8")
const BASE=Color("061014f3")
var watcher
var badge=""
var location=""
var instruction=""
var line=""
var target=""
var channel=""
var progress=-1.

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	hide()

func present(s):
	watcher=s
	var g=s.game
	if g.ui_block or g.campaign.paused or g.campaign.failure or g.campaign_loading.busy:
		hide(); return
	var person=g.players.get(s.target_id)
	var ids=s.candidates()
	badge="生命信号中断"
	location="等待复活"
	instruction="队友靠近你的身体，按 E 接通三环，才能把你带回。"
	line=""
	target="暂无可观战队友"
	progress=-1.
	channel="%02d / %02d"%[ids.find(s.target_id)+1,ids.size()]
	if person:
		target=person.name_tag.left(18)
		if person.fully_dead(): line="信号中断  ·  等待复活"
		elif person.downed: line="倒地  ·  还剩 %d 秒"%ceili(person.rescue_left)
		elif not person.recall_dials.is_empty():
			line="正在接通生命信号  ·  %d / 3"%person.recall_dials[3]
			progress=person.revive_progress
		elif person.revive_target:
			line="正在抢救  ·  %d%%"%roundi(person.revive_progress*100.)
			progress=person.revive_progress
	if g.local_player.rail_phase=="safe":
		var route=g.campaign.five_day.evacuation.journey
		var j=route.junction(g.campaign.public)
		if not j.is_empty():
			var n=j.people.values().filter(func(row): return row.phase=="safe").size()
			badge="已到接应闸  ·  等待队友"
			location="到站   %d / %d"%[n,j.crew.size()]
			if not person: target="等待队友重连" if g.players.size()<j.crew.size() else "接应闸正在开启"
			instruction=route.rescue_hint(j,g.local_player)
			if instruction.is_empty(): instruction="全员活着到达接应闸后，一起前往 SAFE-07。"
	var operator=g.campaign.vitals.caller(g.local_player)
	if operator and not operator.recall_dials.is_empty():
		instruction="%s 正在为你接通信号    %d / 3"%[operator.name_tag.left(12),operator.recall_dials[3]]
	show(); queue_redraw()

func words(at: Vector2,value: String,px: int,tint: Color,w: int=-1,face=Ink.BODY):
	draw_string(face,at,value,HORIZONTAL_ALIGNMENT_LEFT if w<0 else HORIZONTAL_ALIGNMENT_CENTER,w,px,tint)

func _draw():
	var w=size.x
	var h=size.y
	var accent=WARM if watcher.game.local_player.fully_dead() else COLD
	draw_rect(Rect2(0,0,w,82),BASE)
	draw_rect(Rect2(0,h-92,w,93),BASE)
	draw_circle(Vector2(46,41),6.+sin(Time.get_ticks_msec()*.004)*1.3,accent)
	words(Vector2(68,49),badge,23,WHITE)
	words(Vector2(w-350,48),location,19,accent,310)
	var x=w*.5
	var y=h-92.
	var pad=Pad.active and not Pad.cursor
	words(Vector2(0,y+39),target,23,WHITE,w)
	words(Vector2(0,y+72),instruction,17,DIM,w)
	words(Vector2(45,y+39),"观战",19,COLD)
	words(Vector2(45,y+67),channel,16,DIM,-1,Ink.INDEX)
	if not line.is_empty():
		draw_rect(Rect2(x-188,y-57,376,46),BASE)
		words(Vector2(x-188,y-28),line,18,COLD,376)
		if progress>=0.: draw_rect(Rect2(x-188,y-13,376*progress,3),COLD)
	if watcher.target_id!=0:
		words(Vector2(x-291,y+37),"◀",21,DIM,94)
		words(Vector2(x+197,y+37),"▶",21,DIM,94)
		words(Vector2(w-213,y+54),"LB / RB  切换" if pad else "←  →  切换",17,DIM,181)
