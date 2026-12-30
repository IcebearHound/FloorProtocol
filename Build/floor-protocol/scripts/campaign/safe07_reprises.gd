extends RefCounted
## Seekable presentation on both the host and witnesses. Observe the
## round clock: pausing, resuming, late entry and retries never queue SFX.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Foot=preload("res://shaders/check_tracks.gdshader")
const Wash=preload("res://assets/fieldwork/carriage_condensation.png")
const FOOTFALL=[
	Vector3(-.066,.026,2.535),Vector3(.147,.026,3.032),Vector3(.074,.026,3.558),
	Vector3(.39,.026,4.022),Vector3(.487,.026,4.588),Vector3(.939,.026,4.815),
	Vector3(1.38,.473,4.961),Vector3(1.498,1.14,4.753),
	Vector3(1.498,1.49,4.956),Vector3(1.498,1.871,4.748)]
const PACE=[.064,.373,.654,.931,1.175,1.397,1.671,1.906,2.141,2.424]
var copies=preload("res://scripts/campaign/safe07_correspondence.gd").new()
var staff=preload("res://scripts/campaign/safe07_nightstaff.gd").new()
var filing=preload("res://scripts/campaign/safe07_filestore.gd").new()
var pressure=preload("res://scripts/campaign/safe07_pressure.gd").new()
var clinical=preload("res://scripts/campaign/safe07_clinical.gd").new()
var blind: Node3D
var carbon: Node3D
var mist: ShaderMaterial
var tracks=[]
var chair: Node3D
var well: Node3D
var blades=[]
var drawers=[]
var copy: Node3D
var screen: Node3D
var applicant
var previous=-INF
var out_of_sight=false

func fit_tracks(parent: Node3D,passage: Node3D):
	# Do not condense every pane sharing this stock finish.
	var glass=passage.find_child("LS_Glass",true,false)
	mist=glass.material_override.duplicate()
	glass.material_override=mist
	var quad=QuadMesh.new()
	quad.size=Vector2(.222,.339)
	for i in FOOTFALL.size():
		var wet=MeshInstance3D.new()
		wet.name="Watermark"
		wet.mesh=quad
		wet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wet.visibility_range_end=12.
		var skin=ShaderMaterial.new()
		skin.shader=Foot
		skin.set_shader_parameter("beads",Wash)
		skin.set_shader_parameter("side",1. if i%2 else -1.)
		skin.set_shader_parameter("pane",1. if i>5 else 0.)
		skin.render_priority=2
		wet.material_override=skin
		parent.add_child(wet)
		wet.hide()
		tracks.append(wet)

func tick(game):
	Cues.tick(game)
	clinical.tick(game)
	pressure.tick(game)
	filing.tick(game)
	staff.tick(game)
	copies.tick(game)

func play(game,at: float,sound: String,pos: Vector3,gain: float):
	var now=game.state.elapsed
	if previous<at and at<=now and now-previous<.47 and game.phase=="playing":
		game.sound.spatial(sound,pos,gain)

func present(game):
	var s=game.state
	var now=float(s.elapsed)
	if previous==now:
		if out_of_sight: game.world.reception_npc.hide()
		return
	if game.world.depth: game.world.depth.display(game)
	var book=s.get("imprints",{})
	repeat_visit(game,s.get("double_entry",{}))
	condensation(game,book)
	game.world.checkpoint.census.present(game)
	lantern(game,book)
	files(game,book)
	clinical.present(game,book)
	pressure.present(game,book)
	filing.present(game,book)
	staff.present(game,book)
	copies.present(game,book)
	previous=now

func repeat_visit(game,pair: Dictionary):
	var start=pair.get("echo_at",INF)
	var t=game.state.elapsed-start
	out_of_sight=false
	var ongoing=t>=0. and t<1.88 and not pair.get("spoken",false) and not game.state.reception_done
	blind.visible=ongoing
	if ongoing:
		var close=smoothstep(.08,.526,t)-smoothstep(.966,1.874,t)
		blind.scale.y=.013+1.249*close
		out_of_sight=t>.523 and t<.948
		if out_of_sight: game.world.reception_npc.hide()
		play(game,start+.391,"drawer_catch",blind.global_position,-9.)
		play(game,start+.987,"desk_knock",blind.global_position+Vector3.DOWN*.709,-7.)
	carbon.visible=t>=.39
	if carbon.visible:
		carbon.scale=Vector3.ONE*maxf(.01,smoothstep(.39,.875,t))
		play(game,start+.436,"desk_paper",carbon.global_position,-12.)

func condensation(game,book: Dictionary):
	var start=book.get("tracks",INF)
	var t=game.state.elapsed-start
	if t<0. or t>27.:
		if tracks[0].visible or tracks[-1].visible:
			mist.set_shader_parameter("breath",0.)
			for wet in tracks: wet.hide()
		return
	mist.set_shader_parameter("breath",.87*(smoothstep(0.,1.651,t)-smoothstep(4.31,9.2,t)))
	var reverse=book.reverse
	for i in tracks.size():
		var wet=tracks[i]
		var step=t-PACE[i]
		wet.visible=step>=0. and step<24.
		if not wet.visible: continue
		var point=FOOTFALL[i]
		var normal=Vector3.UP if i<6 else Vector3.LEFT
		var toe=Vector3.UP if i>=6 else Vector3.BACK.rotated(Vector3.UP,[.05,.16,.21,.31,.79,1.368][i])
		var at=Transform3D(Basis(toe.cross(normal),toe,normal),point)
		if reverse:
			at=at.rotated(Vector3.UP,PI)
			at.origin.z+=8.672
		wet.transform=at
		wet.material_override.set_shader_parameter("wet",smoothstep(0.,.085,step)-smoothstep(12.,24.,step))
		play(game,start+PACE[i],"step_wet" if i<7 else "bed_drip",at.origin,-11. if i<7 else -8.)

func lantern(game,book: Dictionary):
	var start=book.get("well",INF)
	var t=game.state.elapsed-start
	if t<0. and not well.visible: return
	well.visible=t>=0.
	# Fold about each axle before parking the banks behind the octagon.
	for i in blades.size():
		var blade=blades[i]
		var d=i-5.5
		var movement=t-.072*absf(d)
		var withdraw=smoothstep(.984,3.38,movement)
		blade.rotation.x=-signf(d)*1.431*smoothstep(.139,1.175,movement)
		blade.position.z=lerpf(.58*d,signf(d)*(3.132+absf(d)*.068),withdraw)
		blade.position.y=.311+withdraw*.123
		if i%3==1: play(game,start+.18+i*.056,"case_clasp",blade.global_position,-12.)
	play(game,start+.809,"lift_drive",Vector3(-1.,4.48,-6.),-8.)
	play(game,start+3.549,"lift_seal",Vector3(-1.,4.38,-6.),-10.)
	if chair:
		chair.rotation.y=0. if book.has("turned") else PI
		play(game,book.get("turned",INF),"desk_chair",chair.global_position,-8.)

func files(game,book: Dictionary):
	var s=game.state
	var start=book.get("drawers",INF)
	if start<INF or drawers[0].position.z>.033:
		var reverse=s.get("double_entry",{}).get("first","")=="已拒绝"
		for i in drawers.size():
			var drawer=drawers[i]
			var at=start+(3-i if reverse else i)*.583
			var t=s.elapsed-at
			var pull=smoothstep(0.,.426,t)-.024*smoothstep(.426,.543,t)
			# The third file never quite seats on a bad examination.
			var seat=.32 if s.visitor_errors>0 and i==2 else .976
			pull-=seat*smoothstep(8.36-i*.392,8.73-i*.392,t)
			drawer.position.z=.032+pull*.398
			play(game,at+.027,"drawer_slide",drawer.global_position,-12.)
			play(game,at+.423,"drawer_catch",drawer.global_position,-16.)
	start=book.get("copy",INF)
	var age=s.elapsed-start
	if age<0. and not copy.visible: return
	copy.visible=age>=0.
	screen.scale.y=1.697-1.672*smoothstep(.351,2.41,age)
	if not copy.visible: return
	play(game,start+.338,"lift_seal",Cues.WINDOW+Vector3.UP*2.41,-11.)
	play(game,start+2.311,"desk_knock",Cues.WINDOW+Vector3.UP*1.55,-10.)
	var pair=s.get("double_entry",{})
	if pair.is_empty(): return
	if not applicant:
		applicant=preload("res://scripts/staff_avatar.gd").new()
		copy.add_child(applicant)
		applicant.build(false,0,pair.face,true)
		applicant.rotation.y=-PI*.5
	elif applicant.appearance!=pair.face: applicant.change_appearance(pair.face)
	# If the first face was turned away it stands on the PUBLIC side.
	# Once nobody is watching, even the admitted one is against the glass.
	var close=book.has("closer")
	applicant.position=Vector3(-11.607,0.,-16.411) if close else Vector3(-10.659 if pair.first=="已拒绝" else -8.271,0,-16.566)
	applicant.scale=Vector3.ONE*(1. if close else .872)
	play(game,book.get("closer",INF),"case_clasp",Cues.WINDOW+Vector3.UP*1.55,-10.)
