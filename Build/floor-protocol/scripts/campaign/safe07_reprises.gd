extends RefCounted
## Seekable presentation on both the host and witnesses. Observe the
## round clock: pausing, resuming, late entry and retries never queue SFX.
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Foot=preload("res://shaders/check_tracks.gdshader")
const Wash=preload("res://assets/fieldwork/carriage_condensation.png")
const FOOTFALL=[
	Vector3(-.056,.023,-2.12),Vector3(.188,.024,-1.564),Vector3(.129,.024,-.945),
	Vector3(.592,.025,-.521),Vector3(.736,.025,.035),Vector3(1.366,.025,.38),
	Vector3(1.895,.54,.759),Vector3(1.984,1.192,.679),
	Vector3(1.984,1.574,.84),Vector3(1.984,1.969,.704)]
const PACE=[.064,.373,.654,.931,1.175,1.397,1.671,1.906,2.141,2.424]
var copies=preload("res://scripts/campaign/safe07_correspondence.gd").new()
var staff=preload("res://scripts/campaign/safe07_nightstaff.gd").new()
var filing=preload("res://scripts/campaign/safe07_filestore.gd").new()
var pressure=preload("res://scripts/campaign/safe07_pressure.gd").new()
var clinical=preload("res://scripts/campaign/safe07_clinical.gd").new()
var blind: Node3D
var carbon: Node3D
var rest_angle=0.
var drawer_homes=[]
var curtains_up=false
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

func fit(map: Node3D,world):
	var stock=world.checkpoint.stock
	var level=map.get_node("Areas/B1")
	var room=level.get_node("Details")
	var frames=world.layout.frames
	fit_tracks(world.checkpoint.passage,level.coating("AtrBreath"))
	blind=stock.piece("check_roll",frames.registration,Vector3(0,1.37,-.055))
	blind.scale=Vector3(3.961,.019,1.)
	blind.hide()
	carbon=stock.piece("check_receipt",frames.registration,Vector3(.084,-.362,.487))
	carbon.rotation.z=-.19
	carbon.hide()
	well=frames.island
	chair=room.get_node("watch_chair")
	rest_angle=chair.rotation.y
	for i in [0,1,2,3,5,6,7]:
		var pivot=Node3D.new()
		well.add_child(pivot)
		pivot.rotation.y=i*PI*.25
		var shutter=stock.piece("check_roll",pivot,Vector3(0,2.481,2.79))
		shutter.scale=Vector3(2.258,.013,1.)
		shutter.hide()
		blades.append(shutter)
	for i in 4:
		var drawer=room.get_node("index_%d"%i)
		drawer_homes.append(drawer.position)
		drawers.append(drawer)
	var window=frames.comparison
	screen=stock.piece("check_roll",window,Vector3(0,2.477,-.111))
	screen.scale=Vector3(3.942,.018,1.)
	screen.hide()
	copy=Node3D.new()
	copy.name="RefusedApplicant"
	window.add_child(copy)
	copy.hide()
	clinical.install(map,world)
	pressure.install(map,world)
	filing.install(map,world)
	staff.install(map,world)
	copies.desks(map,world)


func fit_tracks(parent: Node3D,coating: ShaderMaterial):
	# Only the glass partition on the registration side fogs.
	mist=coating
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
	for meter in game.world.checkpoint.census.values(): meter.present(game)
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
		wet.transform=at
		wet.material_override.set_shader_parameter("wet",smoothstep(0.,.085,step)-smoothstep(12.,24.,step))
		play(game,start+PACE[i],"step_wet" if i<7 else "bed_drip",wet.global_position,-11. if i<7 else -8.)

func lantern(game,book: Dictionary):
	var start=book.get("well",INF)
	var t=game.state.elapsed-start
	if t<0. and not curtains_up: return
	# The lenses close in sequence but the northern staff opening and
	# actual counter remain usable. The opposite window opens first.
	curtains_up=t>=0.
	for i in blades.size():
		var shutter=blades[i]
		var delay=.121*mini(i,7-i)
		var close=smoothstep(.143+delay,1.157+delay,t)
		var lift=smoothstep(2.44-delay,3.762-delay,t)
		shutter.scale.y=.013+1.508*(close-lift)
		shutter.visible=shutter.scale.y>.016
		if i%2==1: play(game,start+.18+delay,"case_clasp",shutter.global_position,-12.)
	var motor=well.global_position+Vector3.UP*2.62
	play(game,start+.141,"lift_drive",motor,-8.)
	play(game,start+3.59,"lift_seal",motor,-10.)
	chair.rotation.y=rest_angle+PI if book.has("turned") else rest_angle
	play(game,book.get("turned",INF),"desk_chair",chair.global_position,-8.)

func files(game,book: Dictionary):
	var s=game.state
	var start=book.get("drawers",INF)
	if start<INF or drawers[0].position.distance_squared_to(drawer_homes[0])>.000001:
		var reverse=s.get("double_entry",{}).get("first","")=="已拒绝"
		for i in drawers.size():
			var drawer=drawers[i]
			var at=start+(3-i if reverse else i)*.583
			var t=s.elapsed-at
			var pull=smoothstep(0.,.426,t)-.024*smoothstep(.426,.543,t)
			# The third file never quite seats on a bad examination.
			var seat=.32 if s.visitor_errors>0 and i==2 else .976
			pull-=seat*smoothstep(8.36-i*.392,8.73-i*.392,t)
			drawer.position=drawer_homes[i]+drawer.basis.z*(pull*.398)
			play(game,at+.027,"drawer_slide",drawer.global_position,-12.)
			play(game,at+.423,"drawer_catch",drawer.global_position,-16.)
	start=book.get("copy",INF)
	var age=s.elapsed-start
	if age<0. and not copy.visible and not screen.visible: return
	var close=smoothstep(.027,.716,age)-smoothstep(1.463,2.41,age)
	screen.scale.y=.018+1.429*close
	screen.visible=close>.001
	copy.visible=age>=.751
	play(game,start+.338,"lift_seal",Cues.WINDOW+Vector3.UP*2.41,-11.)
	if not copy.visible: return
	play(game,start+2.311,"desk_knock",Cues.WINDOW+Vector3.UP*1.55,-10.)
	var pair=s.get("double_entry",{})
	if pair.is_empty(): return
	if not applicant:
		applicant=preload("res://scripts/staff_avatar.gd").new()
		copy.add_child(applicant)
		applicant.build(false,0,pair.face,true)
		applicant.rotation.y=0.
	elif applicant.appearance!=pair.face: applicant.change_appearance(pair.face)
	# The clerk has left the middle chair in place. The rejected face
	# stands behind the public grille, between the desk and the return.
	var close_to_glass=book.has("closer")
	applicant.position=Vector3(.667,0.,-1.211) if close_to_glass else Vector3(.741 if pair.first=="已拒绝" else -.572,0.,-2.689)
	applicant.scale=Vector3.ONE*(1. if close_to_glass else .94)
	play(game,book.get("closer",INF),"case_clasp",Cues.WINDOW+Vector3.UP*1.55,-10.)
