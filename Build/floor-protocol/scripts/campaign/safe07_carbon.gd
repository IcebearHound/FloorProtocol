extends "res://scripts/campaign/safe07_stairs.gd"
## The masonry, mullions and safety lines belong to B3. Everything
## beyond the glass, including lamps, clocks and their occupants, travels.
## In the lower gallery the same 4580 mm offices index vertically instead.
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Cues=preload("res://scripts/campaign/safe07_imprints.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const Walk=preload("res://scripts/campaign/safe07_walk.gd")
const Station=preload("res://scripts/campaign/october88_station.gd")
const Shears=preload("res://scripts/campaign/october88_shears.gd")
const Admission=preload("res://scripts/campaign/replacement.gd")
const Cuff=preload("res://scripts/campaign/ward_band.gd")
const PITCH=Walk.GLASS
const FLOOR=-12.6
const DESK=Vector3(-30.36,FLOOR,-31.14)
const WEST=Vector3(-21.4,-8.4,-60.)
const LEDGE=Vector3(-15.63,-8.4,-64.4)
const GALLERY=Walk.INLET
const BAYS=Walk.BLOCKS
const GIRO=7.32
var panel: Node3D
var notice: MeshInstance3D
var cars: Node3D
var curtains=[]
var shafts=[]
var windows=[]
var frames=[]
var keys=[]
var trays=[]
var slip: MeshInstance3D
var cancelled: MeshInstance3D
var clerk_plate: MeshInstance3D
var machines=[]
var release=Shears.new()
var glass=preload("res://scripts/campaign/october88_glass.gd").new()
var tea=preload("res://scripts/campaign/relief_desk.gd").new()
var worker
var duplicate
var visible_notice=-1
var shown=-1

func install(map: Node3D,world):
	var metal={}
	stock=world.checkpoint.stock
	begin(map,"SurveyReturn",metal)
	baffle()
	travelling()
	finish()
	var lower=new()
	lower.stock=stock
	lower.begin(map,"Counterfoils",metal)
	lower.undercroft()
	lower.reclaim(world)
	lower.finish()
	shafts=lower.shafts; windows=lower.windows; frames=lower.frames
	keys=lower.keys; trays=lower.trays; slip=lower.slip
	clerk_plate=lower.clerk_plate; cancelled=lower.cancelled
	machines=Station.assemble(map,world)
	release.install(lower.room,world,DESK)
	glass.install(lower.room,world,DESK,panel)
	tea.install(lower.room,DESK)
	# Do not let a thin ray skirt one side of the automatic machinery.
	# These shells deliberately carry no public plan marks.
	for bay in [room,lower.room]:
		for mesh in bay.find_children("*","MeshInstance3D",true,false):
			if mesh.name.begins_with("LS_"): mesh.visibility_range_end=24.

static func clipping(index: int) -> Rect2i:
	return Press.tile([0,768,1536],[0,173,343,513,683,844,1024],index)

static func sign_face(parent: Node3D,at: Vector3,angle: float,index: int,w: float):
	return Press.face(parent,at,Vector2(w,w*202./1012.),"transom",clipping(index),Basis(Vector3.UP,angle),.41)

func baffle():
	var pivot=Basis(Vector3.UP,PI*.5)
	panel=stock.piece("check_panel",room,WEST)
	panel.basis=pivot
	var body=StaticBody3D.new()
	body.collision_layer=1; body.collision_mask=2
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(3.1,2.857,.239)
	col.position=Vector3.UP*1.421
	body.add_child(col); panel.add_child(body)
	notice=sign_face(panel,Vector3(0,1.718,.166),0.,4,1.856)
	for s in [-1,1]:
		box(WEST+Vector3(.073,1.421,1.533*s),Vector3(.278,2.864,.13),OXIDE,BRUSH)
		box(WEST+Vector3(.14,1.416,1.468*s),Vector3(.064,2.831,.037),ALLOY,BRUSH)
		box(WEST+Vector3(.166,.853,1.531*s),Vector3(.039,1.598,.075),GOLD,GLAZED)
	box(WEST+Vector3(.106,2.727,0),Vector3(.313,.248,3.224),OXIDE,BRUSH)
	box(WEST+Vector3(.245,2.597,0),Vector3(.072,.023,2.49),MILK,STRIP)
	box(WEST+Vector3(.034,.006,0),Vector3(.329,.012,2.978),ALLOY,BRUSH)
	plaque_at(WEST+Vector3(.157,2.256,.562),PI*.5,3,4,.735)
	plaque_at(WEST+Vector3(.157,2.256,-.428),PI*.5,2,4,1.082)
	task_light(room,WEST+Vector3(.633,2.475,0),3.36,1.649)

func module(parent: Node3D,at: Vector3,angle: float,index: int,reverse:=false) -> Node3D:
	var space=stock.piece("check_bay",parent,at)
	space.basis=Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI if reverse else 0.)
	# The room designation rides a thin cassette behind the immobile glass.
	var cassette=sign_face(space,Vector3(-.278,2.104,-.155),0.,index,1.871)
	if index==11: clerk_plate=cassette
	var cover=BoxMesh.new(); cover.size=Vector3(1.931,.427,.047)
	var frame=MeshInstance3D.new()
	frame.mesh=cover; frame.material_override=surface(BRUSH)
	frame.position=Vector3(-.278,2.104,-.181)
	space.add_child(frame)
	var lamp=OmniLight3D.new()
	lamp.position=Vector3(0,2.22,-1.88); lamp.omni_range=3.98
	lamp.light_color=Color("ffeacc") if index in [1,2,3,9] else Color("ebf3ff")
	lamp.light_energy=1.72 if RenderingServer.get_current_rendering_method()!="gl_compatibility" else 1.09
	lamp.omni_attenuation=1.11
	lamp.distance_fade_enabled=true; lamp.distance_fade_begin=10.; lamp.distance_fade_length=6.
	space.add_child(lamp)
	return space

func travelling():
	cars=Node3D.new(); cars.name="MobileOffices"; room.add_child(cars)
	# Close the reveal on all four edges. Only the guard pane has a
	# collision shape. The moving offices cannot carry the player along.
	for i in 3:
		var p=LEDGE+Vector3.RIGHT*(i*PITCH)
		stock.piece("check_sash",room,p)
		solid(p+Vector3.UP*1.42,Vector3(PITCH,2.85,.257),"")
		var lid=stock.piece("check_roll",room,p+Vector3(0,2.438,-.139))
		lid.scale=Vector3(3.891,1.493,1.)
		curtains.append(lid)
		box(p+Vector3(0,2.79,-.333),Vector3(4.58,.155,.537),INK)
		box(p+Vector3(0,.24,-.333),Vector3(4.58,.541,.537),INK)
		box(p+Vector3(0,.011,.663),Vector3(PITCH,.01,.058),GOLD,GLAZED)
		# These three numbers, unlike the department plates, cannot move.
		token(p+Vector3(0,.527,.131),.572,.258,12+i)
		for x in [-2.23,2.23]:
			box(p+Vector3(x,1.43,-.341),Vector3(.122,2.861,.541),OXIDE,SHEET)
	for j in 6:
		module(cars,LEDGE+Vector3(PITCH*j,0,-.517),0.,[0,1,2,3,0,9][j])

func undercroft():
	var x=GALLERY.x
	var z=GALLERY.z
	var center=Vector3(-30.66,FLOOR,-42.225)
	# Hone ground around the edges, lino in the passage, tray above.
	box(center-Vector3.UP*.122,Vector3(9.88,.244,32.45),Color("b3a99e"),SHEET)
	solid(center-Vector3.UP*.122,Vector3(9.88,.244,32.45),"")
	box(center+Vector3.UP*2.931,Vector3(9.88,.162,32.45),PLASTER,SHEET)
	solid(center+Vector3.UP*2.931,Vector3(9.88,.162,32.45),"")
	for e in [-1,1]:
		partition(center+Vector3(e*4.94,1.426,0),Vector3(.163,2.879,32.45),PLASTER,"")
		box(center+Vector3(e*4.843,.497,0),Vector3(.039,.994,32.45),Color("bfaa92"),SHEET)
		box(center+Vector3(e*4.836,1.059,0),Vector3(.049,.101,32.45),CLARET,GLAZED)
		box(center+Vector3(e*4.829,.096,0),Vector3(.061,.192,32.45),OXIDE,BRUSH)
		box(Vector3(x+e*1.223,FLOOR+.004,-46.52),Vector3(.052,.009,23.788),CLARET,GLAZED)
		box(Vector3(x+e*1.128,FLOOR+.004,-46.52),Vector3(.014,.01,23.788),GOLD,GLAZED)
		for i in range(32):
			var a=Vector3(x+1.225*e,FLOOR+.009,-57.74+.718*i)
			box(a,Vector3(.149,.005,.023),CLARET,GLAZED)
	partition(center+Vector3(0,1.426,16.225),Vector3(9.88,2.88,.175),PLASTER,"")
	partition(Vector3(-28.95,FLOOR+1.43,-58.45),Vector3(6.46,2.86,.174),CONCRETE,"")
	partition(Vector3(-28.95,FLOOR+1.43,-34.59),Vector3(6.46,2.86,.174),PLASTER,"")
	partition(Vector3(-32.18,FLOOR+1.43,-57.97),Vector3(.174,2.86,.96),PLASTER,"")
	# Six identical doorframes. The original floor does not move and
	# the manual route out is always 2.94 m clear between the stiles.
	for j in BAYS+1:
		var threshold=GALLERY+Vector3.BACK*(j*PITCH)
		frames.append(stock.piece("check_turn",room,threshold))
		var lamp=task_light(room,threshold+Vector3.UP*2.263,4.09,2.39)
		lamp.spot_angle=62.
		windows.append(lamp)
		for e in [-1,1]:
			solid(threshold+Vector3(e*1.599,1.253,0),Vector3(.254,2.507,.281),"")
		for n in 6:
			var y=z+j*PITCH+.764*n
			if y> -31.19: break
			box(Vector3(x,FLOOR+2.84,y),Vector3(3.327,.025,.013),ALLOY)
			box(Vector3(x,FLOOR+.001,y),Vector3(3.327,.002,.009),Color("716759"))
		if j>=BAYS: continue
		var p=threshold+Vector3(1.71,0,PITCH*.5)
		var sash=stock.piece("check_sash",room,p)
		sash.rotation.y=-PI*.5
		solid(p+Vector3.UP*1.425,Vector3(.257,2.85,PITCH),"")
		var shaft=Node3D.new(); shaft.name="Index%d"%j; room.add_child(shaft)
		var align=p+Vector3.RIGHT*.506
		module(shaft,align,-PI*.5,[0,1,2,3,9][j])
		var inverted=module(shaft,align,-PI*.5,10,true)
		# The upside-down copy initially sits entirely BELOW the window:
		# its top (local floor) is at the original floor level.
		inverted.hide()
		shafts.append(shaft)
		for side in [-1,1]:
			box(p+Vector3(.33,1.426,PITCH*.5*side),Vector3(.492,2.865,.129),OXIDE,SHEET)
			box(p+Vector3(.33,1.426+1.421*side,0),Vector3(.495,.138,PITCH),OXIDE,SHEET)
		if j in [1,3]: continue # contact printer lighting controls
		var left=threshold+Vector3(-1.573,1.718,2.291)
		plaque_at(left,PI*.5,3,6,.776)
		# One more observation at depth than the inspection report allows.
		box(left+Vector3(0,.506,0),Vector3(.069,.051,1.214),ALLOY,BRUSH)
		for e in [-1,1]:
			rod(left+Vector3(-.011,-.31,e*.671),left+Vector3(-.011,.313,e*.671),.012,ALLOY)
	# The measuring stick has a brass foot and an actual millimetre face.
	var witness=GALLERY+Vector3(-1.592,1.662,.861)
	Press.face(room,witness,Vector2(.73,.649),"counterfoil",Rect2i(1196,1290,846,752),Basis(Vector3.UP,PI*.5),.25)
	var scale=Vector3(-35.476,FLOOR,-34.973)
	box(scale+Vector3.UP*1.18,Vector3(.05,2.36,.104),GOLD,GLAZED)
	for i in range(115):
		var width=.085 if i%5==0 else .044
		box(scale+Vector3(.031,.038+i*.02,(width-.097)*.5),Vector3(.013,.007,width),OXIDE)
	box(scale+Vector3.UP*.039,Vector3(.159,.076,.168),ALLOY,BRUSH)

func reclaim(world):
	var desk=stock.piece("check_return",room,DESK)
	desk.rotation.y=PI
	solid(DESK+Vector3(0,.523,-.111),Vector3(4.583,1.046,1.007),"")
	solid(DESK+Vector3(0,1.967,.097),Vector3(4.583,1.894,.19),"")
	for i in 2:
		var e=i*2-1
		var x=.724*e
		var at=DESK+Vector3(-x,1.355,-.454)
		var control=stock.piece("check_button",desk,Vector3(x,1.279,.36))
		keys.append(control)
		var key=File.KEYS[i]
		world.target(key,at,File.CAPTIONS[i]+" · 按住 E",Vector3(.845,.68,.422))
		world.targets[key]["reach"]=File.REACH
		world.targets[key]["front"]=Vector3.FORWARD
		var tray=stock.piece("check_receipt",desk,Vector3(x,1.299,.238),1.48)
		trays.append(tray)
		var end=DESK+Vector3(2.29*e,1.425,0.)
		var span=3.069 if e<0 else 2.35
		partition(end+Vector3(e*span*.5,0,0),Vector3(span,2.85,.188),Color("bca995"),"")
		var steel=end+Vector3(e*span*.5,0,-.117)
		box(steel,Vector3(span-.14,1.781,.058),MILK,SHEET)
		if e>0:
			plaque_at(steel+Vector3(0,.527,-.067),PI,2,6,1.506)
			solid(DESK+Shears.DRESS+Vector3(0,-.317,-.248),Vector3(1.724,.107,.49),"")
		var light=task_light(room,DESK+Vector3(e*1.409,2.481,-1.537),4.75,2.26)
		light.light_color=Color("fff4de")
		box(DESK+Vector3(e*1.409,2.796,-1.537),Vector3(1.559,.079,.402),OXIDE,BRUSH)
		box(DESK+Vector3(e*1.409,2.742,-1.537),Vector3(1.512,.03,.357),MILK,STRIP)
	# The return arrow points through the last stile, including after
	# an early departure with neither a signature nor a cut.
	var exit_sign=GALLERY+Vector3(0,2.602,BAYS*PITCH+.214)
	plaque_at(exit_sign,0.,2,7,1.451)
	Station.letters(room,exit_sign+Vector3.FORWARD*.025,"←   旧案复核",.164,Station.NIGHT).rotation.y=PI
	for side in [-1,1]:
		var bolt=exit_sign+Vector3(side*.529,.179,0)
		rod(bolt,bolt+Vector3.UP*.083,.014,ALLOY,BRUSH)
	module(room,DESK+Vector3.BACK*.516,PI,11)
	slip=sign_face(desk,Vector3(0,2.692,.193),0.,3,1.485)
	cancelled=Station.sign_at(desk,slip.position,1.275,3)
	cancelled.hide()

func tick(game):
	var s=game.state
	var b=s.imprints
	var file=s.get("section_file",{})
	if file.has("matched") and not file.has("opened") and not file.has("beckon"):
		for p in game.players.values():
			if Cues.awake(s,p) and absf(p.position.y-WEST.y)<1.4 and Rect2(-18.8,-64.4,18.6,5.).has_point(Vector2(p.position.x,p.position.z)):
				file["beckon"]=s.elapsed
				break
	if s.get("elevator_called",false) or s.elapsed<b.get("until",0.) or b.has("train"): return
	for p in game.players.values():
		if not Rect2(-18.617,-64.344,15.124,3.783).has_point(Vector2(p.position.x,p.position.z)): continue
		if not Cues.awake(s,p) or not Cues.calm(s,p): continue
		# Listen for the relays even if approaching from the opposite end.
		var x=clampf(p.position.x,-16.91,-5.25)
		if not game.director.observing(p,Vector3(x,-8.332,-64.235)) and absf(p.velocity.x)<.73: continue
		b["clerk"]=Admission.likeness(s,s.get("double_entry",{}).get("face",p.avatar.appearance))
		Cues.enter(s,p,"train",GIRO+.71)
		game.log_event("通风检修廊","过了三间办公室，叫号灯都写着 07。窗口在向西走。")
		return

func display(game):
	var s=game.state
	var b=s.get("imprints",{})
	var file=s.get("section_file",{})
	var t=s.elapsed
	var audio=game.world.imprint
	var offset=smoothstep(.281,1.761,t-file.get("opened",INF))
	panel.position.y=WEST.y+offset*2.945
	var label=5 if file.has("knock") and not file.has("opened") else 4
	if label!=visible_notice:
		Press.change(notice,"transom",clipping(label),.31)
		visible_notice=label
	if file.has("knock"): audio.play(game,file.knock,"desk_knock",WEST+Vector3.UP*1.419,-3.)
	if file.has("opened"):
		audio.play(game,file.opened,"desk_knock",Vector3(-18.71,-6.84,-60.),-1.)
		audio.play(game,file.opened+.31,"drawer_slide",WEST+Vector3.UP*2.016,-4.)
		audio.play(game,file.opened+1.77,"lift_seal",WEST+Vector3.UP*2.319,-9.)
	glass.west(game,file,t,WEST)
	office_run(game,b,t)
	var known=b.get("notices",{})
	for machine in machines: machine.present(game,known)
	release.present(game,file)
	tea.present(game,file)
	file_lift(game,file,t)
	glass.present(game,file,t)
	desk_action(game,file,t)

func office_run(game,b: Dictionary,t: float):
	var age=t-b.get("train",INF)
	var shift=smoothstep(.943,GIRO,age)
	cars.position.x=-3.*PITCH*shift
	for i in 3:
		var open=smoothstep(.134+i*.18,1.35+i*.18,age)
		curtains[i].scale.y=1.501*maxf(1.-open,.017)
		curtains[i].visible=open<1.
	var beckon=t-game.state.get("section_file",{}).get("beckon",INF)
	var second=age>=GIRO+4.6 and beckon>=0. and beckon<4.3
	var active=(age>0. and age<GIRO+4.6) or second
	if is_instance_valid(worker): worker.visible=active
	if not active or not b.has("clerk"): return
	var audio=game.world.imprint
	for i in 3:
		var at=LEDGE+Vector3(PITCH*i,1.895,0)
		audio.play(game,b.train+.19*i,"drawer_slide",at,-8.)
		audio.play(game,b.train+1.017+1.838*(2-i),"lift_drive",at,-9.)
	audio.play(game,b.train+GIRO,"lift_seal",LEDGE+Vector3.UP*1.254,-5.)
	if DisplayServer.get_name()=="headless": return
	if not is_instance_valid(worker):
		worker=Avatar.new(); cars.add_child(worker)
		worker.build(false,0,b.clerk,true)
	elif worker.appearance!=b.clerk: worker.change_appearance(b.clerk)
	worker.position=LEDGE+Vector3(3.*PITCH,-2.37*smoothstep(GIRO+3.59,GIRO+4.54,age),-2.886)
	worker.rotation.y=lerpf(-1.17,.23,smoothstep(3.127,5.543,age))
	if second:
		worker.position=LEDGE+Vector3(3.*PITCH,-2.37*smoothstep(3.43,4.28,beckon),-2.886)
		worker.rotation.y=PI+.91*smoothstep(1.84,2.86,beckon)

func file_lift(game,file: Dictionary,t: float):
	var age=t-file.get("filed",INF)
	var retired=file.get("choice")=="retire"
	for i in BAYS:
		# On withdrawal the vacant offices arrive in reverse order;
		# signing leaves both people on the register.
		var stamp=.47+.89*(BAYS-i-1)
		var rise=.0 if retired else smoothstep(stamp,stamp+1.56,age)
		var shaft=shafts[i]
		shaft.position.y=2.85*rise
		shaft.get_child(0).visible=rise<1.
		shaft.get_child(1).visible=rise>0.
		var fade=smoothstep(stamp-.11,stamp+.176,age)-smoothstep(stamp+.411,stamp+.986,age)
		# When the post is retired the offices don't come back inverted.
		windows[i].light_energy=2.39*(1.-.96*fade)
		if file.has("filed"):
			var at=GALLERY+Vector3(1.71,1.819,PITCH*(i+.5))
			if retired:
				game.world.imprint.play(game,file.filed+stamp,"switch",at,-9.)
				continue
			game.world.imprint.play(game,file.filed+stamp,"drawer_slide",at,-6.)
			game.world.imprint.play(game,file.filed+stamp+1.434,"case_clasp",at,-5.)

func desk_action(game,file: Dictionary,t: float):
	var choice=file.get("choice","")
	var retired=choice=="retire"
	var index=8 if retired else 10 if choice=="withdraw" else 11 if choice=="sign" else 3
	if index!=shown:
		if not retired: Press.change(slip,"transom",clipping(index),.37)
		slip.visible=not retired; cancelled.visible=retired; clerk_plate.visible=not retired
		shown=index
	for i in 2:
		var progress=.0
		for p in game.players.values():
			if p.hold_key==File.KEYS[i]: progress=maxf(progress,p.hold_progress/File.HOLD)
		var stroke=smoothstep(.0,.49,t-file.get("filed",INF))
		if file.get("offer",{}).get("key")==File.KEYS[i]: progress=1.
		if choice==File.CHOICES[i]: progress=1.
		keys[i].position.y=1.279-.037*progress
		trays[i].scale.y=1.48*(1.-progress*.72)*(.067+.933*(1.-stroke))
		trays[i].visible=stroke<1.
		game.world.targets[File.KEYS[i]].title=File.STAMPS[File.CHOICES.find(choice)] if file.has("choice") else File.CAPTIONS[i]+" · 按住 E"
	var seen=file.has("at_desk") and (index not in [8,10] or t-file.filed<1.88)
	if is_instance_valid(duplicate): duplicate.visible=seen
	if not seen or not game.local_player or DisplayServer.get_name()=="headless": return
	# The display case and the person behind its glass refer to a single
	# public wristband. Earlier saves have no recorded likeness.
	var own=Admission.likeness(game.state,game.local_player.avatar.appearance)
	if not is_instance_valid(duplicate):
		duplicate=Avatar.new(); room.add_child(duplicate)
		duplicate.remove_from_group("dialogue_actors")
		duplicate.build(false,0,own)
		Cuff.wear(duplicate,File.October.band(game.state))
	elif duplicate.appearance!=own:
		duplicate.change_appearance(own)
		Cuff.wear(duplicate,File.October.band(game.state))
	var depth_in=1.-smoothstep(.0,1.78,t-file.at_desk)
	var testing=file.get("offer",{}).get("key","")
	var cutting=testing==File.KEYS[2]
	var signing=testing==File.KEYS[1]
	var pleading=(glass.fearful(game) or cutting) and choice.is_empty()
	duplicate.locomotion="offer" if signing else "stun" if pleading else "offer" if choice.is_empty() else "idle"
	if is_instance_valid(duplicate.detailed_face):
		var smile=.72 if choice.is_empty() and not pleading else .0
		duplicate.detailed_face.set_instance_shader_parameter("crooked_smile",smile)
		duplicate.detailed_face.set_instance_shader_parameter("expression",-.67-.17*sin(t*6.) if pleading else .0)
		duplicate.detailed_face.set_instance_shader_parameter("speech",Vector2(.6+.28*sin(t*5.),.4) if pleading else Vector2.ZERO)
	duplicate.position=DESK+Vector3(-1.81,-1.974*smoothstep(.85,1.877,t-file.get("filed",INF)) if index==10 else .0,.756+.67*depth_in+(.079*absf(sin(t*4.47)) if pleading else .0))
	duplicate.rotation.y=PI+.311*sin(minf(2.93,t-file.at_desk))
	# No per-viewer impostor. From across the room a witness can watch
	# both copies turn towards one another, even if the host is elsewhere.
	var target=game.players.get(Admission.holder(game.state))
	if choice.is_empty() and target and not target.hidden and not target.captured:
		var toward=target.global_position-duplicate.global_position
		if toward.z<-.14 and absf(toward.y)<1.9 and toward.length_squared()<28.:
			var turn=clampf(wrapf(atan2(toward.x,toward.z)-PI,-PI,PI),-.94,.94)
			duplicate.rotation.y=lerp_angle(duplicate.rotation.y,PI+turn,smoothstep(.88,2.14,t-file.at_desk))
	if signing:
		var writing=t-file.offer.at
		duplicate.position+=Vector3(.084*sin(18.*writing),-.057*absf(sin(8.1*writing)),-.097)*smoothstep(.0,.26,writing)
	if retired:
		var depart=smoothstep(.23,1.86,t-file.filed)
		duplicate.position+=Vector3(1.916,0,1.091)*depart
		duplicate.rotation.y-=1.989*smoothstep(.0,.61,t-file.filed)
