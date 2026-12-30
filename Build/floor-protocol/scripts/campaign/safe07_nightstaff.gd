extends RefCounted
## The evening edition is first seen from a camera on top of the set.
## Give the reader the only copy. Let a witness decide when to put it down.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Mount=preload("res://scripts/campaign/safe07_mount.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const ROOM=Rect2(18.,-8.5,10.5,7.5)
const CRT=Vector3(21.74,1.289,-2.016)
const PAGE=Vector3(20.286,1.061,-7.28)
const FOLDED=Vector3(-.085,.606,.089)
const RAISED=Vector3(-.16,1.061,.468)
var paper: Node3D
var voucher: MeshInstance3D
var cushion: Node3D
var pointer: Node3D
var glass: ShaderMaterial
var blue: OmniLight3D
var running=false

func install(map: Node3D,world):
	var stock=world.checkpoint.stock
	var room=map.get_node("Areas/B1/Details")
	var sofa=room.get_node("watch_sofa")
	cushion=room.get_node("watch_pad")
	paper=stock.piece("check_newspaper",sofa,FOLDED)
	paper.rotation=Vector3(-1.526,-.09,0.)
	voucher=Press.face(sofa,Vector3.ZERO,Vector2(.241,.115),"supper",Rect2i(546,1190,537,255))
	voucher.hide()
	pointer=room.get_node("watch_hand")
	pointer.rotation.z=-TAU/3.
	var set_frame=world.layout.frames.television
	glass=Mount.inset(set_frame,Vector3.ZERO,Vector2(.646,.476),Basis.IDENTITY,preload("res://shaders/check_latenews.gdshader"))
	glass.set_shader_parameter("occupied",preload("res://assets/last_service/atrium_reader03.png"))
	glass.set_shader_parameter("empty_room",preload("res://assets/last_service/atrium_empty03.jpg"))
	blue=Mount.light(set_frame,Vector3.BACK*.226,Color("b8ceff"),1.768,.289)
	blue.light_specular=0.
	world.display.practical(Mount.light(sofa,Vector3(0,2.582,.424),Color("ffdaaa"),3.237,1.088))

func tick(game):
	var s=game.state
	var book=s.imprints
	if book.has("last_copy") or s.get("elevator_called",false): return
	var started=book.has("edition")
	var reader=false
	for p in game.players.values():
		if not Cues.awake(s,p) or absf(p.position.y)>.7 or not ROOM.has_point(Vector2(p.position.x,p.position.z)): continue
		if not started:
			if s.elapsed<book.get("until",0.) or p.position.distance_to(CRT)>4.07: continue
			if not game.director.observing(p,CRT-Vector3.UP*1.55) or not Cues.calm(s,p): continue
			Cues.enter(s,p,"edition",3.26)
			return
		if s.elapsed-book.edition<1.89: return
		if game.director.observing(p,PAGE-Vector3.UP*1.55):
			if not book.has("headline"): book["headline"]=s.elapsed
			reader=true
	if not book.has("headline"): return
	# The page stays up while even one person is reading the back page.
	if reader: book.erase("leave_paper")
	elif not book.has("leave_paper"): book["leave_paper"]=s.elapsed
	elif s.elapsed-book.leave_paper>.343 and s.elapsed-book.headline>1.09:
		book["last_copy"]=s.elapsed

func present(game,book: Dictionary):
	var now=game.state.elapsed
	glass.set_shader_parameter("field_time",now)
	if not running and not book.has("edition"): return
	running=book.has("edition")
	var reel=book.get("edition",INF)
	var let_go=book.get("last_copy",INF)
	var t=clampf(now-reel,-1.,8.)
	var fall=clampf(now-let_go,-1.,4.)
	var raised=smoothstep(.944,1.976,t)-smoothstep(.024,.677,fall)
	var weight=smoothstep(.675,1.287,t)-smoothstep(.185,.729,fall)
	glass.set_shader_parameter("slip",t)
	blue.light_energy=.289+.393*exp(-80.*(t-1.)*(t-1.))
	pointer.rotation.z=-TAU/3.+TAU*(64./60.)*smoothstep(.925,4.911,t)
	cushion.scale.y=1.-.357*weight
	paper.position=FOLDED.lerp(RAISED,raised)
	paper.position.y+=.009*raised*sin(3.29*now)+.071*sin(raised*PI)
	paper.rotation=Vector3(-1.526+1.351*raised,-.09-.332*raised,.033*raised*cos(now*2.415))
	voucher.visible=fall>=.0
	if voucher.visible:
		var f=smoothstep(.079,1.343,fall)
		voucher.position=Vector3(.028,.992,.401).lerp(Vector3(.673,.533,.206),f)
		voucher.position.y+=.092*sin(f*PI)
		voucher.rotation=Vector3(-1.571*f+.669*sin(TAU*f),.239+TAU*f,.49*sin(f*PI))
	var show=game.world.imprint
	show.play(game,reel+.72,"switch",CRT,-9.)
	show.play(game,reel+1.089,"desk_chair",PAGE,-8.)
	show.play(game,reel+1.476,"desk_paper",PAGE,-4.)
	show.play(game,let_go+.277,"desk_paper",PAGE,-5.)
	show.play(game,let_go+1.161,"desk_mug",Vector3(21.595,.83,-4.718),-9.)
