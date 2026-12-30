extends "res://scripts/campaign/october88_cast.gd"
## The desk has a single physical person, two independent views of the
## pane, and one pair of identical impressions visible to both parties.
const File=preload("res://scripts/campaign/safe07_underprint.gd")
const Admission=preload("res://scripts/campaign/replacement.gd")
const PALM=preload("res://assets/late_desk/palm.png")
const BREATH=preload("res://assets/late_desk/breath.png")
const MAIN=preload("res://assets/late_desk/main.png")
const PAD=Vector3(-1.531,1.708,.046)
const ROUTE=[
	Vector3(-12.,-5.894,-17.50),
	Vector3(-18.,-5.894,-17.50)
]
const COLORS=[Color("5eabff"),Color("ffb477")]
const PREVIEW=["两联一起抹掉","对方值班","只剪岗号"]
var stamps=[]
var names=[]
var mist: MeshInstance3D
var pilot: StandardMaterial3D
var action: Label3D
var plaques=[]
var lamps=[]
var blind: MeshInstance3D
var literal=""
var impression=-1
var last_caption=""
var hand
var lifted=.0
var lowered_at=-INF
var phone: Node3D
const Device=preload("res://scripts/campaign/phone_device.gd")
const Avatar=preload("res://scripts/campaign/phone_avatar.gd")
const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")

# This is a passive print on the handset. Opening the regular app would
# take focus away from the lever, releasing the co-op interlock.
func proof_phone(game,p):
	phone=Node3D.new()
	phone.name="CounterfoilPhone"
	hand.add_child(phone)
	var shell=Node3D.new()
	phone.add_child(shell)
	shell.scale=Vector3.ONE*Device.BODY_SCALE
	Device.build_handset(shell)
	var panel=shell.get_node("HandsetOLED")
	var view=SubViewport.new()
	view.size=Vector2i(242,395)
	view.disable_3d=true
	panel.add_child(view)
	var ink=ColorRect.new()
	ink.size=Vector2(view.size)
	ink.color=Glass.BACKGROUND
	view.add_child(ink)
	var photo=Avatar.add(ink,game.campaign,"peer:"+str(p.peer_id),p.name_tag,180)
	photo.size=Vector2(180,180)
	photo.position=Vector2(31,78)
	for line in [["我",25,25,Glass.BLUE],[p.name_tag,261,33,Glass.INK],[Admission.personal(game.state,p.peer_id).serial,315,30,Glass.APRICOT]]:
		var label=Label.new()
		label.position=Vector2(9,line[1])
		label.size=Vector2(224,50)
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		label.add_theme_font_override("font",TYPE)
		label.add_theme_font_size_override("font_size",line[2])
		label.add_theme_color_override("font_color",line[3])
		label.text=line[0]
		ink.add_child(label)
	panel.material_override.set_shader_parameter("work_order",view.get_texture())
	Device.set_display(shell,Device.Display.WORK_ORDER)
	hand.on_hand(phone)

func rest_on_palm():
	# Use the posed fingers, not a point in camera space. Lift the back
	# lens clear of the pads, leaving the wristband exposed at the heel.
	var arm=hand.arm
	var solver=arm.view_solver
	var basis=arm.palm_pose.basis*Basis(Vector3.RIGHT,-.28)
	var wrist=solver.world_pose(solver.chains.right.hand).origin
	var center=basis.inverse()*(arm.palm_pose.origin-wrist)+Vector3(-.014,.056,0.)
	var height=-INF
	for point in solver.palm_points("right",basis):
		if absf(point.x-center.x)<.074 and absf(point.y-center.y)<.118:
			height=maxf(height,point.z)
	if not is_finite(height):
		phone.hide()
		return
	center.z=height+.54*Device.BODY_SCALE
	phone.global_transform=Transform3D(basis,wrist+basis*center)
	phone.show()

# No inventory/roster mutation. The disappearing number is on the
# wearer's actual inspection rig, not the receipt used for verification.
func try_cuff(game,pending: Dictionary,t: float):
	var p=game.local_player
	var local=is_instance_valid(p) and fearful(game) and not game.ui_block and game.phase=="playing"
	var show_band=local and not p.dev_third_person and p.camera.current and not p.monitor and not p.hidden and not p.downed and not p.captured and File.at_counter(p.position)
	var pressure=File.trial_pressure(game) if show_band else .0
	if pressure>0.:
		lifted=smoothstep(.04,.4,pressure)
		lowered_at=t
	# The face and number come back immediately, before the hand drops.
	var lift=lifted*(1.-smoothstep(.085,.31,t-lowered_at)) if show_band and t>=lowered_at else .0
	if lift<=.0:
		if is_instance_valid(hand) and hand.cuff.visible: hand.hide_view()
		if is_instance_valid(phone):
			phone.hide()
			phone.queue_free()
			phone=null
		lifted=.0
		return
	if not is_instance_valid(hand):
		hand=preload("res://scripts/campaign/intake_band.gd").new()
		mist.get_parent().add_child(hand)
		hand.setup_hand(game.campaign)
		hand.comparing=1.
	hand.raise_evidence(game.campaign,p.camera,lift,false)
	var power=game.campaign.phone_power
	if not hand.fitted: hand.hide_view()
	if hand.cuff.visible and power.carried() and power.level()>0.:
		if not is_instance_valid(phone): proof_phone(game,p)
		rest_on_palm()
	elif is_instance_valid(phone): phone.hide()
	var drained=smoothstep(.35,1.,pressure)
	if pressure==1. and pending.has("at"): drained*=.95+.04*sin((t-pending.at)*13.)
	hand.number.modulate=Color("092654").lerp(Color("ac28110a"),drained)


func install(parent: Node3D,world,desk: Vector3,west: Node3D):
	var glass=pivot(parent,"SamePalm",desk)
	var point=glass.transform*(PAD+Vector3.BACK*.116)
	world.target(File.PALM,point,"落印",Vector3(.64,.709,.265))
	world.targets[File.PALM]["reach"]=File.REACH
	world.targets[File.PALM]["front"]=Vector3.BACK
	# Two spring rings separated by a rubber gasket. Set the id in each
	# groove independently: the letters line up exactly under pressure.
	turn(PAD,[Vector2(.31,-.023),Vector2(.31,.009),Vector2(.298,.028),
		Vector2(.274,.028),Vector2(.262,.014),Vector2(.262,.0)],Color.WHITE,COPPER,48,FACE)
	rod(PAD-Vector3.BACK*.006,PAD+Vector3.BACK*.005,.27,NIGHT,IRON,48)
	for i in 8:
		stud(PAD+Vector3(.286*cos(i*PI*.25),.286*sin(i*PI*.25),.028))
	for i in 2:
		var contact=decal(glass,PAD+Vector3.BACK*(.016+.003*i),Vector2(.361,.391),PALM,COLORS[i],i+3)
		stamps.append(contact)
		var face=letters(glass,PAD+Vector3(0,.487,.027+.002*i),"",.046,COLORS[i])
		names.append(face)
	var plaque=PAD+Vector3.UP*.488
	casting(plaque,Vector3(.683,.244,.027),.032,COPPER)
	casting(plaque+Vector3.BACK*.015,Vector3(.652,.216,.01),.027,RUBBER,NIGHT)
	var roller=PAD+Vector3.DOWN*.369+Vector3.BACK*.067
	casting(roller,Vector3(.627,.136,.032),.049,IRON,NIGHT)
	action=letters(glass,roller+Vector3.BACK*.022,"",.064,CREAM)
	pilot=jewel(glass,PAD+Vector3.UP*.314+Vector3.BACK*.026,.027,GOLD)
	# Mist is in front of the glass but leaves the sightline to the
	# right-hand window, its intercom and both existing legends clear.
	mist=decal(glass,Vector3(.46,1.956,.033),Vector2(.908,.455),BREATH,CREAM,4)
	mist.material_override.uv1_scale=Vector3(1.,.5,1.)
	attach(glass,"Thumbwheel")
	# Mount the lamps wholly on the right-hand leaf. The plate must
	# follow the contact into the jamb rather than bridge the opening.
	var gate=world.doors.door_survey
	var panel=pivot(gate.leaves[1],"UncountedStop",Vector3(0,.638,-.005))
	panel.scale=Vector3.ONE*.675
	var scale_at=Vector3(0,1.20,.184)
	var casting_set=preload("res://scripts/campaign/october88_cast.gd").new()
	casting_set.casting(scale_at,Vector3(1.127,.312,.052),.043,IRON,NIGHT)
	for i in 4:
		var at=scale_at+Vector3((i-1.5)*.258,.042,.031)
		lamps.append(casting_set.jewel(panel,at,.051,GOLD if i<3 else SILK))
		letters(panel,at+Vector3.DOWN*.125,"B"+str(i+1),.065)
	casting_set.seal(panel,Vector3(0,1.985,.189),0,.224,MAIN,1)
	casting_set.attach(panel,"HydraulicStops")
	# Even up close there is no fourth number until the two records meet.
	var cap_plate=preload("res://scripts/campaign/october88_cast.gd").new()
	cap_plate.casting(Vector3.ZERO,Vector3(.247,.301,.02),.015,ZINC)
	for x in [-.071,.071]: cap_plate.stud(Vector3(x,.106,.011))
	blind=cap_plate.attach(panel,"BlankStop")
	blind.position=scale_at+Vector3(.387,.0,.112)
	for at in ROUTE:
		var support=pivot(west,"MainValve",at,PI*.5)
		var sign=preload("res://scripts/campaign/october88_cast.gd").new()
		sign.rod(Vector3(0,.233,-.031),Vector3(0,.435,-.031),.023,Color.WHITE,COPPER)
		sign.rod(Vector3(0,.386,-.031),Vector3(0,.421,-.031),.092,Color.WHITE,ZINC)
		sign.rod(Vector3.FORWARD*.054,Vector3.ZERO,.27,BLUE,IRON,48)
		var enamel=sign.seal(support,Vector3.ZERO,0,.243,MAIN,1)
		enamel.visibility_range_end=25.
		plaques.append(enamel.material_override)
		sign.attach(support,"Flange")

static func decal(parent: Node3D,at: Vector3,size: Vector2,texture: Texture2D,tint: Color,priority: int):
	var ink=paper(parent,at,size,texture,.69)
	var wet=ink.material_override as StandardMaterial3D
	wet.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.render_priority=priority
	wet.albedo_color=tint
	wet.emission=tint
	wet.roughness=.23
	return ink

func west(game,file: Dictionary,t: float,where: Vector3):
	var lit=file.has("matched") and not file.has("opened")
	blind.position.y=1.20-.31*smoothstep(.0,.57,t-file.get("matched",INF))
	var beat=fposmod(t-file.get("matched",0.),4.8)
	for i in 4:
		var level=i<3 or lit
		lamps[i].emission_energy_multiplier=(1.17 if i<3 else 1.61+.67*cos(beat*TAU/1.6)) if level else .012
	for i in plaques.size():
		var time=beat-i*.82
		var flare=smoothstep(.05,.26,time)-smoothstep(.46,1.03,time)
		plaques[i].emission_energy_multiplier=.18 if not lit else .46+.84*flare
	var age=t-file.get("beckon",INF)
	if not lit or age<.0 or age>4.3 or file.has("knock"): return
	var audio=game.world.imprint
	for i in ROUTE.size():
		audio.play(game,file.beckon+.82*i+.21,"case_clasp",ROUTE[i],-4.)
	audio.play(game,file.beckon+1.91,"desk_paper",where+Vector3.UP*1.352,-2.)
	audio.play(game,file.beckon+2.54,"desk_chair",where+Vector3.LEFT*1.6,-1.)

static func fearful(game) -> bool:
	return game.local_player!=null and Admission.holder(game.state)==game.local_player.peer_id

func present(game,file: Dictionary,t: float):
	var s=game.state
	var awake=file.has("at_desk")
	var age=t-file.get("at_desk",INF)
	var since=t-file.get("filed",INF)
	var pending=file.get("offer",{})
	var choice=file.get("choice","")
	var sign=choice=="sign"
	var erased=choice=="withdraw"
	if DisplayServer.get_name()!="headless": try_cuff(game,pending,t)
	var testing=pending.get("key","")
	var offered=t-pending.get("at",INF)
	var blanch=.81*smoothstep(.04,.83,offered) if testing==File.KEYS[0] else .0
	var skin=1 if fearful(game) else 0
	if impression!=skin:
		impression=skin
		mist.material_override.uv1_offset=Vector3(.0,.0 if skin==1 else .5,.0)
		mist.material_override.emission=Color("ffad87") if skin==1 else Color("fff5c5")
	# On withdrawal BOTH names go. Signing leaves the second print and
	# the second name. Cutting retires the post, not the two names.
	var close=smoothstep(.07,1.58,since)
	var align=t-file.get("compared",INF)
	var pressure=smoothstep(.0,.49,align)-smoothstep(2.4,3.15,align)
	if not pending.is_empty():
		pressure=.44*smoothstep(.0,File.SETTLE,t-pending.at)
		for actor in game.players.values():
			if actor.hold_key==File.PALM:
				pressure=maxf(pressure,.44+.56*clampf(actor.hold_progress/File.CONFIRM,.0,1.))
	pressure=clampf(pressure,.0,1.)
	var sheet=File.October.resident(s)
	if literal!=sheet:
		literal=sheet
		for label in names:
			label.pixel_size=minf(.053,.59/maxi(1,sheet.length()))/56.
	var caption="落   印"
	if not pending.is_empty(): caption=PREVIEW[File.KEYS.find(pending.key)]
	if not choice.is_empty(): caption="已注销" if erased else "两班在岗" if sign else "已下班"
	if caption!=last_caption:
		last_caption=caption
		action.text=caption
		game.world.targets[File.PALM].title=caption
	pilot.emission_energy_multiplier=.09 if pending.is_empty() else 1.4+.47*sin(t*5.86)
	for i in 2:
		var side=i*2.-1.
		var separate=1.-pressure
		var fade=1.-close if not sign else 1.
		var mark=stamps[i]
		mark.position.x=PAD.x+side*.038*separate
		mark.position.y=PAD.y+side*.017*separate-.11*close*(1. if erased else .0)
		mark.rotation.z=.076*side*separate
		mark.transparency=1.-(.91 if i==0 else .66)*fade*(1.-blanch)
		mark.visible=awake and fade>.01
		names[i].position.y=PAD.y+.487+side*.046*separate
		# The other hand writes first, while the decision is still reversible.
		var visible_name=sheet
		if testing==File.KEYS[1] and i==1: visible_name=sheet.left(ceili(sheet.length()*smoothstep(.04,.94,offered)))
		if names[i].text!=visible_name: names[i].text=visible_name
		names[i].transparency=close if erased else blanch
		names[i].visible=awake and (not erased or close<1.)
	mist.visible=awake and age>=1.18 and close<1.
	if not mist.visible: return
	mist.transparency=1.-smoothstep(1.18,2.39,age)*(1.-close)*(.88+.084*cos(age*3.1))
	var audio=game.world.imprint
	if skin==1:
		for beat in [1.31,1.54,2.09]:
			audio.play(game,file.at_desk+beat,"desk_knock",mist.global_position,-7.)
	else:
		audio.play(game,file.at_desk+1.51,"desk_paper",mist.global_position,-6.)
