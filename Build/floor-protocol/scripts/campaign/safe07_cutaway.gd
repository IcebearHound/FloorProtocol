extends RefCounted
## The public wall plan remains three storeys. Only the glazed plate beside
## A has enough space between the ink and the glass for a fourth line.
const Levels=preload("res://scripts/campaign/safe07_levels.gd")
const Signs=preload("res://scripts/campaign/safe07_signs.gd")
const Chart=preload("res://shaders/check_sink.gdshader")
const BACK=Vector3(3.89,1.616,8.5)
const FACE=Vector3(3.695,1.616,8.579)
const TRACK=Vector3(-1.385,0.,.174)
const FLAG=Vector3(1.48,1.053,1.155)
const PITCH=2.68/1902.
const STOPS=[374.,523.,679.,793.]
const OTHER=[374.,504.,618.,736.]
const AMBER=Color("ffac38")
const RED=Color("fa3d18")
var ink=ShaderMaterial.new()
var runners=[]
var pilots=[]
var prior=-1.
var last_mask=-1
var last_power=-1.

func fit(parent: Node3D,world):
	var stock=world.checkpoint.stock
	var board=stock.piece("check_cutaway",parent,BACK)
	board.rotation.y=-PI*.5
	var leaf=board.find_child("LS_SurveyInk",true,false)
	ink.shader=Chart
	ink.set_shader_parameter("original",stock.store.fetch("res://assets/last_service/check_asbuilt.png"))
	ink.set_shader_parameter("later",stock.store.fetch("res://assets/last_service/check_asbuilt_recall.png"))
	leaf.material_override=ink
	# Northbound visitors read LEFT as west, towards the counter. The
	# opposite face belongs to staff returning to the lift, not a mirror.
	for side in [1.,-1.]:
		var at=FLAG+Vector3.RIGHT*.065*side
		Signs.place(board,at,Vector2(2.151,.389),"来访登记←" if side>0. else "07电梯",Basis(Vector3.UP,side*PI*.5))
	for i in 4:
		var unit=stock.piece("check_carrier",board,TRACK)
		var lamp=StandardMaterial3D.new()
		lamp.roughness=.194
		lamp.albedo_color=RED if i==3 else AMBER
		lamp.emission_enabled=true
		lamp.emission=lamp.albedo_color
		unit.find_child("LS_Beacon",true,false).material_override=lamp
		pilots.append(lamp)
		runners.append(unit)
	for key in ["asbuilt","asbuilt_recall"]:
		world.depth.notices.pin(key,FACE,Vector3.LEFT)
	pose(0.,1,.28)

func pose(travel: float,mask: int,glow: float):
	if prior!=travel:
		prior=travel
		ink.set_shader_parameter("travel",travel)
		for i in 4:
			var centre=lerpf(STOPS[i],OTHER[i],travel)
			runners[i].position.y=(413.5-centre)*PITCH
		runners[3].visible=travel>.075
	if glow!=last_power:
		ink.set_shader_parameter("backlight",glow)
		last_power=glow
	if mask==last_mask: return
	last_mask=mask
	for i in 4:
		var lit=(mask&(1<<i))!=0
		pilots[i].albedo_color=pilots[i].emission if lit else Color("713718")
		pilots[i].emission_energy_multiplier=2.44 if lit else .047

func display(game):
	var s=game.state
	var at=s.get("imprints",{}).get("overprint",INF)
	var t=s.elapsed-at
	var travel=.24*smoothstep(.32,.981,t)+.12*smoothstep(1.26,1.426,t)+.64*smoothstep(1.672,2.886,t)
	var signed=s.get("section_file",{}).get("choice","")=="sign"
	if not signed: travel*=1.-smoothstep(4.26,5.031,t)
	var mask=0
	for p in game.players.values():
		if not p.hidden and not p.captured: mask|=1<<(Levels.number(p.position)-1)
	if signed and t>2.66: mask|=8
	var glow=.118 if game.world.checkpoint.lost_power else .28
	if t>.0 and t<3.16: glow*=1.-.39*absf(sin(PI*travel*4.))
	pose(travel,mask,glow)
	if t<0. or t>5.2: return
	var audio=game.world.imprint
	audio.play(game,at+.32,"case_clasp",FACE,-12.)
	audio.play(game,at+1.263,"drawer_catch",FACE,-13.)
	audio.play(game,at+1.693,"drawer_slide",FACE,-9.)
	audio.play(game,at+2.875,"desk_knock",FACE+Vector3.DOWN*.45,-6.)
	if not signed: audio.play(game,at+4.261,"spindle_return",FACE,-11.)
