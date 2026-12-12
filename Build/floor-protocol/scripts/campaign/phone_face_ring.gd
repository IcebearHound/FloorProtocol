extends Control
const SECTORS=24
const TICKS=96
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
var coverage=PackedFloat32Array()
var guide=Vector2.ZERO
var recording=false
var completed=false
var display_coverage=PackedFloat32Array()
var elapsed=0.0
var success_elapsed=0.0
func _ready():
	custom_minimum_size=Vector2(0,220); mouse_filter=Control.MOUSE_FILTER_IGNORE
	display_coverage.resize(SECTORS); display_coverage.fill(0)
func finish():
	completed=true; recording=false; success_elapsed=0; queue_redraw()
func _process(delta: float):
	if not is_visible_in_tree(): return
	elapsed+=delta
	if completed: success_elapsed+=delta
	for i in SECTORS:
		var target=coverage[i] if coverage.size()==SECTORS else 0.0
		display_coverage[i]=lerpf(display_coverage[i],target,1-exp(-delta*18))
	queue_redraw()
func _draw():
	var center=size*.5; var radius=minf(size.x*.30,98)
	var morph=smoothstep(0,.48,success_elapsed) if completed else 0.0
	var green=Glass.GREEN
	for i in TICKS:
		var angle=-PI*.5+TAU*i/TICKS
		var sector=posmod(roundi(float(i)*SECTORS/TICKS),SECTORS)
		var amount=display_coverage[sector] if display_coverage.size()==SECTORS else 0.0
		var direction=Vector2.from_angle(angle)
		var focus=maxf(0,direction.dot(guide.normalized())) if recording and guide.length_squared()>.000001 else 0.0
		var breath=(.5+.5*sin(elapsed*4))*pow(focus,12)*2.5
		var length=lerpf(7,16,amount)+sin(amount*PI)*4+breath*(1-amount)
		var color=Color("c4c8d0").lerp(green,amount)
		color.a=(.65+.35*amount)*(1-morph)
		draw_line(center+direction*(radius-length*.5),center+direction*(radius+length*.5),color,2.2,true)
	if completed:
		var pulse=sin(morph*PI)*3
		draw_circle(center,radius-15,Color(Glass.BACKGROUND,.92*morph),true,-1,true)
		draw_arc(center,radius+pulse,0,TAU,160,Color(green,morph),3.5,true)
		var reveal=smoothstep(.18,.62,success_elapsed)
		var start=center+Vector2(-25,0); var bend=center+Vector2(-7,18); var end=center+Vector2(29,-23)
		var first=minf(reveal/.35,1); var second=clampf((reveal-.35)/.65,0,1)
		if reveal>0: draw_line(start,start.lerp(bend,first),green,4,true)
		if second>0: draw_line(bend,bend.lerp(end,second),green,4,true)
