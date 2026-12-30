extends "res://scripts/campaign/field_hardware.gd"
## A live identification screen inside B-07. Only the observer's camera
## sees this room. The other claimant has no world, bag or network ID.
const Tape=preload("res://scripts/campaign/safe07_echo_tape.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const IDLE=Rect2i(219,966,74,43) # dash from the B-07 plate
const DIGITS=[Rect2i(46,16,220,143),Rect2i(361,16,220,143)]
var film: ShaderMaterial
var count: MeshInstance3D
var leds=[]
var feed: SubViewport
var subject
var reflection={}
var triggered=false
var occupants=0
var elapsed=0.
var frame=-1
var gaze=0.
var answered=false
var bowl=false

func mount_lid(back,stamp: String):
	back.add_child(self)
	var glass=mount(self,Vector3(-.159,.032,.016))
	plate(glass,Vector3.ZERO,Vector3(.455,.341,.019),TRIM)
	plate(glass,Vector3(0,0,.011),Vector3(.449,.334,.012),INK)
	var screen=MeshInstance3D.new(); glass.add_child(screen)
	screen.position=Vector3(0,.009,.019)
	screen.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sheet=QuadMesh.new(); sheet.size=Vector2(.417,.271)
	screen.mesh=sheet
	film=ShaderMaterial.new()
	film.shader=preload("res://shaders/claim_glass.gdshader")
	screen.material_override=film
	Press.face(glass,Vector3(-.139,-.146,.019),Vector2(.103,.036),"records/emergency",Rect2i(516,1353,499,172))
	count=Press.face(glass,Vector3(.158,-.146,.019),Vector2(.054,.035),"records/custody",IDLE)
	for side in 2:
		var indicator=lit(plate(glass,Vector3(.057+.034*side,-.146,.018),Vector3(.023,.011,.004),Color("184184")),Color("79c3ff") if side==0 else Color("ff8155"))
		indicator.emission_energy_multiplier=0.
		leds.append(indicator)
	var ticket=mount(self,Vector3(.232,.025,.019))
	ticket.rotation.z=-.032
	plate(ticket,Vector3.ZERO,Vector3(.273,.326,.022),CAST)
	plate(ticket,Vector3(0,0,.013),Vector3(.26,.311,.002),Color("dccda8"))
	Press.face(ticket,Vector3(0,0,.015),Vector2(.26,.311),"records/custody",Rect2i(633,4,616,825))
	Digits.put(ticket,Vector3(0,-.059,.0165),stamp,.029,Color("963723"))
	for side in [-1,1]:
		plate(ticket,Vector3(0,.153*side,.019),Vector3(.109,.026,.01),TRIM)
		plate(ticket,Vector3(0,.153*side,.025),Vector3(.082,.009,.004),CAST)

func prepare(c,_p):
	feed=SubViewport.new(); add_child(feed)
	feed.size=Vector2i(512,332); feed.own_world_3d=true
	feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var room=Node3D.new(); feed.add_child(room)
	plate(room,Vector3(0,1.5,-1.36),Vector3(5.,3.,.05),Color("405486"))
	plate(room,Vector3(0,1.13,-1.33),Vector3(5.,.084,.035),INK)
	for side in [-1,1]:
		plate(room,Vector3(side*.61,1.26,-1.26),Vector3(1.16,2.49,.092),CAST)
		plate(room,Vector3(side*.61,1.72,-1.2),Vector3(1.16,.175,.03),Color("1a3a7b"))
		Press.face(room,Vector3(side*.61,1.72,-1.181),Vector2(.436,.163),"records/emergency",Rect2i(9,1353,487,173))
	plate(room,Vector3(0,2.217,-1.08),Vector3(1.36,.056,.21),PAPER)
	var camera=Camera3D.new(); room.add_child(camera)
	camera.position=Vector3(0,1.61,1.33)
	camera.fov=43; camera.look_at(Vector3(0,1.379,0)); camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR; env.background_color=Color("121c32")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy=.26; env.ambient_light_color=Color("d9e4ff")
	camera.environment=env
	light(room,Vector3(-.66,2.04,.91),Color("ffe1b0"),.64,2.9)
	light(room,Vector3(.81,2.02,-.0),Color("a4c2ff"),.47,1.46)
	subject=preload("res://scripts/staff_avatar.gd").new(); room.add_child(subject)
	subject.remove_from_group("dialogue_actors")
	subject.build(false,0,Tape.appearance(c)); subject.set_process(false)
	Tape.Band.wear(subject,Tape.Replacement.public_card(c.public).serial)
	subject.animation.play("motion/inspect"); subject.animation.pause()
	subject.position=Vector3(-.184,0,.10)
	bowl=c.public.evidence.has("morning_bowl")
	var set_dressing=preload("res://scripts/campaign/safe07_fittings.gd").new()
	reflection=Tape.impostor(c,set_dressing,room,bowl)
	set_dressing.free()
	film.set_shader_parameter("camera_feed",feed.get_texture())

func expose(g,delta: float,aim_x: float):
	if not is_instance_valid(feed): prepare(g.campaign,g.local_player)
	elapsed+=delta
	var next=int(minf(4.,elapsed)*12.)
	# When the image has settled, refresh the live view only on a change
	# of attention. The second claimant keeps staring straight ahead.
	if next==frame and is_equal_approx(gaze,aim_x): return
	gaze=move_toward(gaze,aim_x,delta*6.)
	frame=next
	var t=frame/12.
	var arrives=smoothstep(.66,1.72,t)
	var lift=smoothstep(1.34,2.38,t)
	subject.rotation.y=gaze*.18-.13*arrives
	subject.animation.seek(.29+.20*arrives,true)
	var other=reflection.body
	other.visible=t>=.72
	other.position=Vector3(-.17+.525*arrives,.02,-.59+.526*arrives)
	other.rotation.y=-.29+.285*lift
	other.animation.seek(2.5+lift*.79,true)
	Tape.present_item(other,reflection.hands,reflection.item,bowl,lift,smoothstep(2.12,2.8,t))
	var seen=2 if t>=1.14 else 1
	if seen!=occupants:
		occupants=seen
		Press.change(count,"numbers",DIGITS[occupants-1],.64)
	if occupants==2 and not triggered:
		triggered=true
		g.sound.spatial("scanner",global_position,-18)
	count.material_override.albedo_color=Color("ff995c") if triggered else GREEN
	leds[0].emission_energy_multiplier=1.3
	leds[1].emission=Color("ff7738")
	leds[1].emission_energy_multiplier=2.1 if triggered else 0.
	film.set_shader_parameter("signal_level",smoothstep(0.,.17,t))
	film.set_shader_parameter("tick",float(frame))
	film.set_shader_parameter("fault",maxf(0.,1.-absf(t-1.12)*8.5))
	feed.render_target_update_mode=SubViewport.UPDATE_ONCE

func answer(g):
	if answered or not triggered: return
	answered=true
	var actor=g.local_player
	var behind=actor.global_position+Vector3.UP*1.38+actor.global_basis.z*1.47
	if bowl and not g.sound.samples.has("supper_answer"):
		g.sound.samples.supper_answer=preload("res://scripts/campaign/opposite_setting.gd").clink(863.)
	g.sound.spatial("supper_answer" if bowl else "cloth",behind,-13)

func blackout():
	frame=-1; occupants=0
	Press.change(count,"records/custody",IDLE)
	count.material_override.albedo_color=Color.WHITE
	for diode in leds: diode.emission_energy_multiplier=0.
	film.set_shader_parameter("signal_level",0.)
