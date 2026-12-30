extends Node3D
## The number plates face the aisle, not the camera. Only the moving half
## of the lock follows the door. The host owns both the hold and the bolt.
const Intake=preload("res://scripts/campaign/drum_intake.gd")
const Hand=preload("res://scripts/campaign/extra_hand.gd")
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const LETTERS=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const AMBER=Color("ffab53")
const READY=Color("87f4c5")
const DARK=Color("202829")
const ENAMEL=Color("33514f")
const STEEL=Color("989d96")
const WHITE=Color("f0e7d4")
var paints={}
var leaf: Node3D
var pivot: Node3D
var grip: Node3D
var bolt: Node3D
var washer: Node3D
var dryer: Node3D
var lamp_paints=[]
var dial: Label3D
var cloth: Node3D
var mouth: Node3D
var coat: Node3D
var fingers: Hand
var offering=false
var draw_at=-1.
var finger_at=0.
var spill: OmniLight3D
var motor: AudioStreamPlayer3D
var rail: AudioStreamPlayer3D
var detent: AudioStreamPlayer3D
var taps: AudioStreamPlayer3D
var loaded=-1.
var locked=false
var progress=0.
var sliding=false
var last_slide=-1.
var knocked=0
var settle=-1.
var initialized=false
var strike=-1.
var played=0
var pulsed=0
var touch: AudioStreamPlayer3D
var flash: OmniLight3D
var marks=[]
var answer=[]
var hit_at=-1.

func mount(parent: Node3D,at: Vector3,angle: float=0.) -> Node3D:
	var node=Node3D.new()
	parent.add_child(node); node.position=at; node.rotation.y=angle
	return node

func part(parent: Node3D,at: Vector3,extent: Vector3,color: Color) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	var mesh=BoxMesh.new()
	mesh.size=extent; node.mesh=mesh
	if not paints.has(color):
		var paint=StandardMaterial3D.new()
		paint.albedo_color=color
		paint.roughness=.64
		if color==STEEL: Cast.coat(paint,Cast.ZINC)
		paints[color]=paint
	node.material_override=paints[color]
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node); node.position=at
	return node

func print_on(parent: Node3D,at: Vector3,words: String,height: float,color: Color=WHITE) -> Label3D:
	var ink=Label3D.new()
	ink.text=words; ink.font=LETTERS; ink.font_size=52
	ink.pixel_size=height/52.; ink.outline_size=0; ink.modulate=color
	ink.double_sided=false
	parent.add_child(ink); ink.position=at
	return ink

func plate(parent: Node3D,words: String):
	part(parent,Vector3.ZERO,Vector3(.588,.144,.028),STEEL)
	part(parent,Vector3(0,0,.015),Vector3(.572,.131,.009),DARK)
	part(parent,Vector3(-.213,0,.02),Vector3(.123,.112,.005),WHITE)
	print_on(parent,Vector3(-.213,0,.024),"04",.081,DARK)
	print_on(parent,Vector3(-.07,0,.021),words,.058)
	var light=part(parent,Vector3(.239,0,.023),Vector3(.021,.079,.007),ENAMEL)
	light.material_override=light.material_override.duplicate()
	lamp_paints.append(light.material_override)

func assemble_lock():
	var face=mount(leaf,Vector3(.043,1.325,0),PI/2)
	fingers=Hand.new()
	face.add_child(fingers)
	fingers.flesh.set_shader_parameter("cuff",-.064)
	fingers.hide()
	var steel=Cast.new()
	steel.casting(Vector3(.553,.39,.002),Vector3(.44,.166,.017),.019,Cast.ZINC)
	steel.casting(Vector3(.553,.39,.011),Vector3(.428,.155,.01),.016,Cast.JADE)
	for x in [.368,.738]: steel.stud(Vector3(x,.39,.016),.65)
	print_on(face,Vector3(.553,.39,.019),"员 工 间",.071)
	steel.casting(Vector3(.67,0,.009),Vector3(.672,.148,.024),.018,Cast.RUBBER)
	steel.casting(Vector3(.67,0,.031),Vector3(.666,.139,.028),.016,Cast.ZINC)
	steel.casting(Vector3(.67,0,.047),Vector3(.558,.081,.008),.011,Cast.IRON)
	for x in [.373,.963]:
		for y in [-.044,.044]: steel.stud(Vector3(x,y,.045),.77)
	# Two loop guides. Both still enclose the shank at the end of the throw.
	for x in [.554,.902]:
		steel.turn(Vector3(x,0,.082),[Vector2(.024,-.022),Vector2(.034,-.022),Vector2(.039,-.017),Vector2(.039,.017),Vector2(.034,.022),Vector2(.024,.022),Vector2(.024,-.022)],Color.WHITE,Cast.ZINC,20,Cast.AXLE)
		for y in [-.047,.047]:
			steel.casting(Vector3(x,y,.064),Vector3(.045,.035,.049),.008,Cast.ZINC)
			steel.stud(Vector3(x,y,.089),.69)
	steel.attach(face,"Guides")
	bolt=mount(face,Vector3(.672,0,.082))
	var slide=Cast.new()
	slide.turn(Vector3.ZERO,[Vector2(0,-.363),Vector2(.019,-.363),Vector2(.022,-.358),Vector2(.022,.253),Vector2(.018,.264),Vector2(0,.264)],Color.WHITE,Cast.COPPER,18,Cast.AXLE)
	slide.rod(Vector3(-.06,0,.005),Vector3(-.06,0,.101),.016,Color.WHITE,Cast.ZINC,14)
	slide.turn(Vector3(-.06,0,.097),[Vector2(0,-.104),Vector2(.016,-.104),Vector2(.021,-.097),Vector2(.021,.012),Vector2(.016,.021),Vector2(0,.021)],Color.WHITE,Cast.RUBBER,18)
	for i in 8:
		var point=Vector3(-.06,-.087+i*.012,.097)
		slide.rod(point,point+Vector3.UP*.0035,.022,Color.WHITE,Cast.COPPER if i in [0,7] else Cast.RUBBER,16)
	slide.attach(bolt,"ThumbTurn")
	grip=mount(bolt,Vector3(-.06,-.043,.104))
	var frame=mount(self,to_local(pivot.global_position)+Vector3(.043,1.325,-1.117),PI/2)
	var keep=Cast.new()
	keep.casting(Vector3(0,0,.022),Vector3(.115,.183,.046),.014,Cast.IRON)
	for side in [-1,1]:
		keep.casting(Vector3(0,side*.047,.082),Vector3(.101,.032,.079),.006,Cast.ZINC)
		keep.stud(Vector3(0,side*.076,.045),.8)
	keep.casting(Vector3(0,0,.128),Vector3(.101,.123,.026),.011,Cast.ZINC)
	keep.casting(Vector3(0,0,.141),Vector3(.071,.012,.004),.004,Cast.COPPER)
	keep.attach(frame,"Keeper")

func emitter(at: Vector3,kind: String,level: float) -> AudioStreamPlayer3D:
	var player=AudioStreamPlayer3D.new()
	player.stream=load("res://assets/five-day/authored/laundry-"+kind+".wav")
	player.bus="SFX"; player.unit_size=2.1; player.max_distance=15; player.volume_db=level
	add_child(player); player.position=at
	return player

func fill(at: Vector3,tone: Color,strength: float,reach: float) -> OmniLight3D:
	var light=OmniLight3D.new()
	add_child(light); light.position=at; light.light_color=tone
	light.light_energy=strength; light.omni_range=reach; light.omni_attenuation=1.42
	return light

func setup(c,door: Node3D):
	pivot=door; leaf=mount(self,Vector3.ZERO)
	assemble_lock()
	var wash=to_local(c.targets.five_laundry_washer.global_position)
	var dry=to_local(c.targets.five_laundry_dryer.global_position)
	var stations=c.five_day.laundry.machines.stations
	washer=mount(self,Vector3.ZERO)
	washer.transform=stations.washer.translated_local(Vector3(0,.392,.035))
	dryer=mount(self,Vector3.ZERO)
	dryer.transform=stations.dryer.translated_local(Vector3(0,.552,.047))
	mouth=mount(self,Vector3.ZERO)
	mouth.transform=c.five_day.laundry.machines.socket()
	var rim=Cast.new()
	rim.turn(Vector3.ZERO,[Vector2(.242,.016),Vector2(.222,.021),Vector2(.213,.025),Vector2(0.,.025)],Color("142123"),Cast.RUBBER,48,Cast.FACE)
	rim.attach(mouth,"Aperture")
	coat=Intake.Coat.create(true,"04")
	mouth.add_child(coat)
	mouth.hide()
	plate(washer,"洗衣"); plate(dryer,"烘干")
	dial=print_on(washer,Vector3(.116,0,.022),"待机",.056,AMBER)
	print_on(dryer,Vector3(.116,0,.022),"取衣口",.039)
	# The same tagged, folded linen that will be in hand. The door
	# conceals it until the drum is still; no second floating pickup.
	cloth=mount(self,dry+Vector3(0,-.056,.055))
	cloth.add_child(preload("res://scripts/linen_bundle.gd").create())
	part(cloth,Vector3(0,-.055,-.066),Vector3(.348,.019,.339),STEEL)
	part(cloth,Vector3(0,-.046,.109),Vector3(.352,.035,.014),DARK)
	cloth.hide()
	var jamb=to_local(door.global_position)
	fill(wash+Vector3(-.7,1.45,-1.),Color("ddf5ff"),1.14,3.1)
	fill(to_local(c.targets.laundry_service.global_position)+Vector3(-1.06,1.,-.46),Color("fff1cd"),.84,2.5)
	spill=fill(jamb+Vector3(.77,1.87,-.92),Color("ffe0ae"),.93,1.84)
	# Three small sockets in the dryer trim catch the rhythm, not a HUD timer.
	for i in 3:
		var dot=part(dryer,Vector3(.054+.061*i,-.05,.027),Vector3(.046,.012,.006),DARK)
		dot.material_override=dot.material_override.duplicate()
		dot.material_override.emission=AMBER; dot.material_override.emission_enabled=true
		marks.append(dot.material_override)
	touch=emitter(dry,"knuckle",-8.); touch.max_polyphony=3; touch.pitch_scale=1.28
	flash=fill(dry+Vector3(.03,.24,.19),AMBER,0.,.66)
	motor=emitter(wash,"drum",-16.)
	rail=emitter(jamb+Vector3(.09,1.31,-.7),"rail",-18.)
	detent=emitter(rail.position,"bolt",-12.)
	taps=emitter(rail.position,"knuckle",-10.); taps.max_polyphony=3

func show_coat(c,f: Dictionary,state: Dictionary):
	var local=c.game.local_player
	var air=c.five_day.air
	var owner=air.drawing_id()
	var draw=air.drawing()
	var pending=f.event=="D2-02" and state.collected and not f.done.has("coat")
	var waiting=c.five_day.laundry.Rhythm.claimed(c.public,local.peer_id) or air.drums.has(local.peer_id)
	var open=pending and (owner!=0 or not waiting)
	if open and not offering and initialized and owner==0:
		c.game.sound.spatial("lung_shutter",mouth.global_position,-17.)
	offering=open
	mouth.visible=open and draw<1.1
	if mouth.visible:
		var reader=c.game.players.get(owner,local)
		Intake.Coat.stitch(coat.get_node("Owner"),reader.name_tag)
		Intake.pull(coat,maxf(0.,draw))
	if pending:
		dial.text="脱水" if owner!=0 else "已取" if waiting else "取衣"
		dial.modulate=AMBER if owner!=0 else READY
		signal_lamp(1,AMBER if owner!=0 else READY,1.8 if open else .04)
	elif f.event=="D2-02" and f.done.has("coat") and not state.latched:
		# One item remains, even when every resident is standing here.
		dial.text="余 1 件"
		dial.modulate=AMBER
		signal_lamp(1,AMBER,1.35)
	if owner!=0 and owner!=local.peer_id:
		if draw_at<.61 and draw>=.61: c.game.sound.spatial("lung_drag",mouth.global_position,-14.)
		if draw_at<1.09 and draw>=1.09: c.game.sound.spatial("lung_shutter",mouth.global_position,-11.)
	draw_at=draw

func signal_lamp(index: int,color: Color,strength: float):
	var material=lamp_paints[index]
	material.emission_enabled=true
	material.emission=color
	material.emission_energy_multiplier=strength

func update(c,f: Dictionary,state: Dictionary,now: float):
	leaf.global_transform=pivot.global_transform
	var start=float(state.loaded_at)
	var remaining=maxf(0,float(state.ready_at)-now)
	var running=remaining>0.
	var done=bool(state.collected)
	var open_for=now-float(state.ready_at)
	cloth.visible=start>=0. and not done and open_for>.21
	if cloth.visible:
		cloth.position.z=dryer.position.z+lerpf(-.08,.065,smoothstep(.21,.45,open_for))
	var beats: Array=state.get("beats",[])
	if start!=loaded:
		played=beats.size(); pulsed=played; strike=-1.
		motor.stop()
		if running and now>=start and now-start<motor.stream.get_length(): motor.play(now-start)
		loaded=start
	if not running and motor.playing: motor.stop()
	if beats.size()>pulsed:
		pulsed=beats.size()
		if now-start-float(beats.back())*.001<.48: strike=now
		else: played=pulsed
	var age=now-strike-.1
	if played<pulsed and age>=0.:
		touch.play(); played=pulsed
	flash.light_energy=.082*exp(-age*16.) if age>=0. and age<.42 else 0.
	for i in marks.size():
		marks[i].emission_energy_multiplier=2.6 if i<played and not done else .07
	dial.text="待机" if start<0 else "%02d 秒"%ceili(remaining) if running else "完成"
	dial.modulate=AMBER if running else READY
	signal_lamp(0,AMBER if running else READY,1.2+sin(now*9)*.6 if running else .23 if start>=0 else 1.5)
	signal_lamp(1,READY,1.65 if start>=0 and not running and not done else .04)
	show_coat(c,f,state)
	var shut=absf(pivot.rotation.y)<.06
	var hold=f.holds.get("latch",{}) if f.event=="D2-02" else {}
	var travel=clampf(float(hold.get("progress",0))/2.,0,1) if shut else 0.
	if initialized and travel>progress and not locked:
		if not sliding: rail.play()
		sliding=true; last_slide=now
	if sliding and (travel<=0. or now-last_slide>.15):
		sliding=false; rail.stop()
	if state.latched and not locked and initialized:
		detent.play(); settle=now; answer=preload("res://scripts/campaign/drum_rhythm.gd").reply(state)
	if not state.latched: settle=-1.; knocked=0
	locked=state.latched
	progress=travel
	var slide=1. if locked and shut else travel
	bolt.position.x=.672+.204*smoothstep(.04,.96,slide)
	bolt.rotation.x=sin(slide*PI)*-.45
	var echo_age=now-float(state.get("echo_at",-1.))
	var echoing=float(state.get("echo_at",-1.))>=0 and not locked and echo_age<2.3
	# The sleeve stays behind the jamb. The hand feels its way along the
	# opposite face of the same bolt the resident is trying to push home.
	var feel=smoothstep(.12,.69,echo_age)*(1.-smoothstep(1.47,2.17,echo_age)) if echoing else 0.
	var grab=smoothstep(.035,.38,travel)*(1.-smoothstep(.8,.98,travel))
	var reach=maxf(feel*.67,grab) if shut and not locked else 0.
	fingers.visible=reach>.01
	if fingers.visible:
		if finger_at<=.01: c.game.sound.spatial("step_scrape",grip.global_position,-18.)
		fingers.position=Vector3(1.105-.108*reach,-.133+.044*reach,-.18+.32*reach)
		fingers.rotation=Vector3(.15,.09,1.21+.19*reach)
		fingers.reach(now*1.85,.12+.8*smoothstep(.39,.93,reach),1.1-.57*reach,feel*.65)
	finger_at=reach
	spill.light_energy=.36 if echoing else .93
	if settle>=0. and f.event=="D2-02" and knocked<answer.size() and now-settle>=answer[knocked]:
		taps.position.y=[1.48,1.28,.19][knocked]
		taps.pitch_scale=[.99,1.12,.59][knocked]
		taps.play(); knocked+=1; hit_at=now
	var impact=now-hit_at
	if locked and impact>=0. and impact<.32:
		# The light and the seated rail answer together. Never move collision.
		bolt.rotation.x+=sin(impact*68.)*exp(-impact*12.)*.39
		spill.light_energy*=1.-.83*exp(-impact*13.)
	initialized=true
