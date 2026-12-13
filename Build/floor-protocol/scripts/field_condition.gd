extends Control
## Anchored to the campaign health strip. Read the local replicated condition;
## never predict a successful use from a keystroke.
const Care=preload("res://scripts/campaign/facility_care.gd")
const Track=preload("res://scripts/campaign/snoblin_status_strip.gd")
const Icons=preload("res://scripts/item_icons.gd")
const PAPER=Color("fff1de")
const MINT=Color("87e2c5")
const WARNING=Color("ff8368")
const DIM=Color("101519ef")
var g
var prior=-1.
var last_exposure=0.
var last_serial=-1
var flash=0.
var change=0.
var identity=0.
var mode=""
var count=0
var treatment=0
var stores=0
var urgent=false

func attach(game,strip):
	g=game
	name="FieldCondition"
	mouse_filter=MOUSE_FILTER_IGNORE
	size=Vector2(242,82)
	strip.add_child(self)
	hide()

func update(p,can_show: bool,delta: float):
	if not can_show or not g.guidance.campaign_facility() or p.downed or p.captured:
		prior=-1.; flash=0.; hide(); return
	var pack=p.inventory
	if prior>=0.:
		var aid=pack.action=="aid" and last_serial!=pack.serial
		if p.health<prior or aid:
			flash=1.42
			change=p.health-prior
			identity=roundi(last_exposure-p.exposure) if aid else 0.
	last_serial=pack.serial
	prior=p.health
	last_exposure=p.exposure
	flash=maxf(0.,flash-delta)
	count=pack.amount("aid",p)
	stores=int(g.state.get("medical_uses",0))
	urgent=p.health<=p.max_health()*.35
	mode=""
	if Care.needed(p) and p.hold_key!=Care.KEY and not pack.busy(p) and not p.monitor and not p.hidden and not g.ui_block and not g.hud.rules_visible and g.pointer.gameplay():
		if count>0: mode="kit"
		elif stores>0 and g.guidance.selected==Care.KEY: mode="return"
		elif Care.available(g,p): mode="find"
		treatment=mini(Care.PACK,roundi(p.max_health()-p.health)) if p.health<p.max_health() else -mini(Care.PACK,roundi(p.exposure))
	visible=not mode.is_empty() or flash>0.
	if visible: queue_redraw()

func word(at: Vector2,text: String,ink: Color,pt: int=18,width: float=-1.):
	draw_string(g.hud.font,at,text,HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT,width,pt,ink)

func _draw():
	if flash>0.:
		var color=MINT if change>=0 else WARNING
		var fade=minf(1.,flash*3.)
		var track=Track.TRACK
		var ratio=get_parent().ratio
		var old=clampf(ratio-change/get_parent().max_value,0.,1.)
		var edge=lerpf(ratio,old,smoothstep(.2,1.,flash))
		if change!=0.:
			var start=track.position+Vector2.RIGHT*(minf(edge,ratio)*track.size.x)
			draw_rect(Rect2(start,Vector2(absf(edge-ratio)*track.size.x,track.size.y)),Color(color,fade))
		var note=("%+d"%roundi(change)) if change!=0. else "暴露 −%d"%identity
		draw_rect(Rect2(246,0,97,27),Color(DIM,DIM.a*fade))
		word(Vector2(246,20),note,Color(color,fade),17,97)
	if mode.is_empty(): return
	var ink=MINT if mode=="return" else WARNING if urgent else PAPER
	draw_rect(Rect2(0,32,242,43),DIM)
	draw_rect(Rect2(0,32,3,43),ink)
	draw_rect(Rect2(11,40,27,27),ink)
	word(Vector2(11,60),"H",DIM,17,27)
	if mode=="kit":
		Icons.draw(self,"aid",Rect2(46,35,39,36))
		word(Vector2(87,60),"×%d"%count,PAPER)
		word(Vector2(130,60),("生命 +%d"%treatment) if treatment>=0 else "暴露 %d"%treatment,MINT,18)
		return
	var sign=Vector2(60,53)
	draw_arc(sign,13,0,TAU,32,MINT,1.6,true)
	draw_line(sign-Vector2(7,0),sign+Vector2(7,0),MINT,3.)
	draw_line(sign-Vector2(0,7),sign+Vector2(0,7),MINT,3.)
	word(Vector2(84,60),"返回原路线" if mode=="return" else "追踪急救站",PAPER)
	for i in 2:
		draw_rect(Rect2(202+i*14,46,9,15),MINT if stores>i else Color("586360"))
