extends Control
## 101's retained corridor tape. This world belongs to the player, with
## one optical lens and a seekable clock. No live capture, story updates,
## or local animation of the actors in the house.
signal transport_changed
const Ink=preload("res://scripts/registry_skin.gd")
const RUN=14.75
const LEADS=[0.,2.16,5.8,8.73,11.28]
# Cue in-point on the tape, source file, in and out in the original take.
# Cuts land in the silence between actual phrases, not at word counts.
const VOICES=[
	[2.32,"9050c870d95f1d78d3021bf89d087da37e752a01b2429c2f289fa0b5850f6e8c.wav",0.,2.94,"灯又不亮了，我来看看。"],
	[5.95,"1a0ec3bf79c3271fab74a1fd97fcceeec488bccc24e1fc332276766a155a8b4f.wav",0.,2.11,"快递。开下门。"],
	[8.91,"5970158957628503bd590da1a3b16f0c3ff4ad857835dd7cf3e1e8ad8bb0af95.wav",1.92,3.73,"开门，阿姨给你看看。"]
]
const HITS=[.27,.68,1.02,1.29,4.76,7.82,11.64,12.43,13.3]
const RESIDENT=preload("res://assets/door101/warning.wav")
const CORRIDOR=preload("res://assets/door101/corridor.wav")
const MINT=Color("b7e1cd")
const RED=Color("ff916c")
const INK=Color("101717f6")
# The maintenance corridor shares the apartment's lime and oxidised
# sheet metal, down to the casing on the outside strike.
class Passage extends "res://scripts/campaign/route_objects.gd":
	func surface(finish: int) -> StandardMaterial3D:
		var coat=super.surface(finish)
		if finish==PAINT or finish==METAL:
			coat.uv1_triplanar=true
			coat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			coat.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png") if finish==PAINT else preload("res://assets/fieldwork/old_zinc.png")
			coat.uv1_scale=Vector3(.42,.74,.42) if finish==PAINT else Vector3.ONE*.62
			coat.albedo_color=Color(1.75,1.75,1.78) if finish==PAINT else Color(2.15,2.,2.)
		return coat

var deadbolt: MeshInstance3D
var world=SubViewport.new()
var movie=TextureRect.new()
var overlay=Control.new()
var lens=Camera3D.new()
var screen=ShaderMaterial.new()
var visitor
var head_bone=-1
var head_frame: Basis
var neutral: Quaternion
var room=Node3D.new()
var flat: MeshInstance3D
var front: MeshInstance3D
var door_lamp: OmniLight3D
var voice=AudioStreamPlayer.new()
var foley=AudioStreamPlayer.new()
var force=0.
var quiet_motion=false
var tracks=[]
var cursor=0.
var playing=false
var frame=-1
var saying=-1
var subtitle=""

func mount(on: Control,reduce_motion: bool):
	name="Door101"
	size=Vector2(800,450)
	mouse_filter=MOUSE_FILTER_IGNORE
	on.add_child(self)
	quiet_motion=reduce_motion
	for cue in VOICES: tracks.append(load("res://assets/voice/qwen/"+cue[1]))
	voice.name="CopiedVoices"; voice.bus="Voice"; voice.volume_db=-3.
	add_child(voice)
	foley.bus="SFX"; foley.stream=CORRIDOR; foley.volume_db=-7.5
	add_child(foley)
	world.size=Vector2i(960,540)
	world.own_world_3d=true
	world.render_target_update_mode=SubViewport.UPDATE_DISABLED
	world.handle_input_locally=false
	add_child(world)
	world.add_child(room)
	movie.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	movie.texture=world.get_texture()
	movie.size=size
	screen.shader=preload("res://shaders/visitor_tape.gdshader")
	movie.material=screen
	movie.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(movie)
	overlay.mouse_filter=MOUSE_FILTER_IGNORE
	overlay.size=size
	add_child(overlay)
	overlay.draw.connect(markings)
	studio()
	seek(0.,false)

func bulb(at: Vector3,tint: Color,energy: float,reach: float) -> OmniLight3D:
	var lamp=OmniLight3D.new()
	lamp.light_color=tint
	lamp.omni_range=reach
	lamp.light_energy=energy
	lamp.position=at
	room.add_child(lamp)
	return lamp

func enamel(at: Vector3,angle: float,label: String,host: Node3D):
	var card=Label3D.new()
	card.position=at
	card.rotation.y=angle
	card.font=Ink.BODY
	card.modulate=Color("fff3cf")
	card.outline_size=0
	card.font_size=64; card.pixel_size=.0011
	card.text=label
	host.add_child(card)

func studio():
	var env=Environment.new()
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("a0c4be")
	env.ambient_light_energy=.44
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("11201a")
	lens.environment=env
	lens.near=.04; lens.far=18.
	room.add_child(lens)
	lens.current=true
	var plaster=Color("c1bda8")
	var skirting=Color("275149")
	var trim=Passage.new()
	trim.box(Vector3(0,-.082,0),Vector3(3.6,.16,8.6),Color("b2a693"))
	for x in range(-2,3): trim.box(Vector3(x*.6,0,0),Vector3(.009,.004,8.),Color("524e44"))
	for z in range(-6,6): trim.box(Vector3(0,0,z*.6),Vector3(3.1,.004,.009),Color("524e44"))
	for edge in [-1.,1.]:
		var x=edge*1.38
		trim.box(Vector3(x,1.52,0),Vector3(.14,3.04,8.),plaster)
		trim.box(Vector3(x, .51,0),Vector3(.15,1.02,8.),skirting)
		trim.box(Vector3(x,1.06,0),Vector3(.17,.037,8.),skirting)
		trim.box(Vector3(x,.08,0),Vector3(.18,.16,8.),trim.INK)
		trim.box(Vector3(-1.221,1.16,edge*.65),Vector3(.18,2.32,.088),trim.KRAFT,trim.WOOD)
		trim.rod(Vector3(x*.78,.02,-2.84),Vector3(x*.78,3.,-2.84),.052,trim.STEEL)
		trim.rod(Vector3(x*.86,.02,-2.75),Vector3(x*.86,3.,-2.75),.027,trim.STEEL)
		for y in [.15,1.55,1.8,2.35]:
			trim.rod(Vector3(x*.78,y,-2.84),Vector3(x*.78,y+.064,-2.84),.064,trim.RUBBER)
	trim.box(Vector3(-1.221,2.276,0),Vector3(.18,.1,1.39),trim.KRAFT,trim.WOOD)
	trim.box(Vector3(-1.229,1.1,0),Vector3(.15,2.2,1.24),trim.INK)
	trim.box(Vector3(.02,1.5,-3.47),Vector3(3.1,3.,.255),plaster)
	trim.box(Vector3(.14,1.14,-3.27),Vector3(1.42,2.28,.18),trim.INK)
	trim.box(Vector3(.14,2.45,-3.25),Vector3(.47,.16,.12),skirting)
	enamel(Vector3(.14,2.45,-3.184),0.,"出 口",room)
	for x in [-.34,.14,.62]:
		trim.rod(Vector3(x,2.67,-3.),Vector3(x,2.67,-.2),.043,trim.STEEL)
	trim.mount(room,"PaintedPassage")
	var oak=Passage.new()
	oak.box(Vector3(0,1.1,-.61),Vector3(.086,2.19,1.21),Color("a26f4a"),oak.WOOD)
	for z in [-.32,-.9]:
		for y in [.52,1.46]:
			oak.box(Vector3(.043,y,z),Vector3(.03,.78,.445),Color("975e40"),oak.WOOD)
			oak.box(Vector3(.054,y,z),Vector3(.022,.673,.354),Color("70442b"),oak.WOOD)
	oak.box(Vector3(.063,1.78,-.61),Vector3(.036,.17,.34),skirting)
	oak.box(Vector3(.064,1.04,-1.08),Vector3(.03,.28,.089),oak.BRASS,oak.METAL)
	oak.rod(Vector3(.069,1.06,-1.08),Vector3(.135,1.06,-1.08),.03,oak.BRASS)
	oak.rod(Vector3(.135,1.06,-1.08),Vector3(.135,1.06,-.915),.022,oak.BRASS)
	flat=oak.mount(room,"InnerDoor")
	flat.position=Vector3(-1.17,0,.61)
	enamel(Vector3(.085,1.78,-.61),PI*.5,"1 0 1",flat)
	var latch=Passage.new()
	latch.rod(Vector3(0,0,0),Vector3(0,0,-.24),.019,latch.BRASS,latch.METAL)
	latch.rod(Vector3(0,0,-.075),Vector3(.065,.007,-.075),.015,latch.BRASS,latch.METAL)
	latch.rod(Vector3(.063,.007,-.075),Vector3(.063,.053,-.075),.014,latch.SAFFRON)
	deadbolt=latch.mount(flat,"Bolt101")
	var socket=Passage.new()
	for z in [-.96,-1.135]:
		socket.box(Vector3(.075,1.29,z),Vector3(.055,.092,.072),socket.STEEL,socket.METAL)
	socket.mount(flat,"Guides101")
	var steel=Passage.new()
	steel.box(Vector3(0,1.08,0),Vector3(1.23,2.17,.084),Color("3c443f"),steel.METAL)
	for z in [-1.,1.]:
		for j in 8:
			var width=.04 if j%2==0 else .019
			steel.box(Vector3(z*(.043+j*.065),1.08,.047),Vector3(width,2.05,.026),steel.STEEL,steel.METAL)
	steel.box(Vector3(0,.93,.075),Vector3(1.24,.09,.08),steel.SAFFRON)
	front=steel.mount(room,"OutsideDoor")
	front.position=Vector3(.14,0,-3.12)
	var actor=preload("res://scripts/staff_avatar.gd").new()
	room.add_child(actor)
	actor.build(false,3,"cast/psx/Character_07")
	visitor=actor
	visitor.set_process(false)
	visitor.animation.pause()
	var rig: Skeleton3D=actor.skeleton
	for i in rig.get_bone_count():
		if actor.Motion.tag(rig.get_bone_name(i))=="head":
			head_bone=i
			var rest=rig.get_bone_global_rest(i)
			head_frame=(actor.global_basis.inverse()*rig.global_basis*rest.basis).orthonormalized().inverse()
			neutral=rig.get_bone_rest(i).basis.get_rotation_quaternion()
			break
	var lamp=bulb(Vector3(.54,2.51,.49),Color("e8ffe4"),1.32,4.5)
	lamp.shadow_enabled=true; lamp.shadow_bias=.042
	door_lamp=bulb(Vector3(.14,2.45,-2.37),Color("ff7133"),1.6,2.5)
	bulb(Vector3(-.68,1.85,1.31),Color("dac9ac"),.38,2.2)

func heading() -> int:
	for i in range(LEADS.size()-1,-1,-1):
		if cursor>=LEADS[i]: return i
	return 0

func change(direction: int):
	var step=clampi(heading()+direction,0,LEADS.size()-1)
	seek(LEADS[step],true)

func seek(point: float,run: bool):
	cursor=clampf(point,0.,RUN)
	frame=-1; saying=-1
	voice.stop(); foley.stop()
	voice.stream_paused=false; foley.stream_paused=false
	playing=run and cursor<RUN
	if playing: foley.play(cursor)
	sample()
	transport_changed.emit()

func toggle():
	if cursor>=RUN:
		seek(0.,true)
		return
	playing=not playing
	voice.stream_paused=not playing
	foley.stream_paused=not playing
	transport_changed.emit()
	overlay.queue_redraw()

func _exit_tree():
	voice.stop(); foley.stop()

func _process(delta):
	if not playing or not is_visible_in_tree(): return
	cursor=minf(RUN,cursor+delta)
	if frame!=int(cursor*24.): sample()
	if cursor>=RUN:
		playing=false
		voice.stop(); foley.stop()
		overlay.queue_redraw()
		transport_changed.emit()

func sample():
	frame=int(cursor*24.)
	var t=frame/24.
	var cut=0.
	var echo=0.
	for impact in HITS:
		if t>=impact and t<impact+.3:
			var age=t-impact
			cut=maxf(cut,exp(-age*18.))
			if impact>4.: echo+=sin(age*67.)*exp(-age*12.)
	force=absf(echo)
	var next=-2 if t>=.72 and t<2.16 else -1
	subtitle="屋里　「别进来！」" if next==-2 else ""
	for i in VOICES.size():
		var cue=VOICES[i]
		if t>=cue[0] and t<cue[0]+cue[3]-cue[2]:
			next=i
			subtitle="门外　「"+str(cue[4])+"」"
	if saying!=next:
		voice.stop()
		saying=next
		if next==-2 and playing:
			voice.stream=RESIDENT
			voice.play(t-.72)
		elif next>=0 and playing:
			voice.stream=tracks[next]
			voice.play(VOICES[next][2]+t-VOICES[next][0])
	if t>=11.64 and t<13.92: subtitle="〔外门接连传来撞击声〕"
	flat.rotation.y=-.71*(1.-smoothstep(0.,.31,t))
	deadbolt.position=Vector3(.112,1.29,-.943-.116*smoothstep(.53,.68,t))
	front.position.z=-3.12+.165*echo
	front.rotation.y=echo*.068
	door_lamp.light_energy=1.51+force*(1.6 if quiet_motion else 5.3)
	var gaze=smoothstep(9.18,10.78,t)
	visitor.position=Vector3(-.23,0,-.13-.88*(1.-smoothstep(.03,.98,t)))
	visitor.rotation.y=-PI/2.+gaze*1.57
	var clip="motion/walk" if t<1. else "motion/idle"
	if visitor.animation.assigned_animation!=clip:
		visitor.animation.play(clip)
		visitor.animation.pause()
	visitor.animation.seek(fposmod(t,visitor.animation.get_animation(clip).length),true)
	# Shoulders stop short. The last part of the turn belongs to the neck,
	# on a fixed tape clock so jumping back never accumulates bone offsets.
	if head_bone>=0 and gaze>0.:
		var glance=smoothstep(9.82,10.68,t)
		var aim=Quaternion(head_frame*Vector3.UP,.59*glance)*Quaternion(head_frame*Vector3.RIGHT,-.32*glance)
		visitor.skeleton.set_bone_pose_rotation(head_bone,neutral*aim)
	lens.position=Vector3(1.21,2.48,2.1)
	# The operator zoomed the same lens. No cut to a second apartment.
	var zoom=smoothstep(8.7,10.56,t)*(1.-smoothstep(11.6,12.95 if quiet_motion else 11.92,t))
	if quiet_motion: zoom*=.65
	var wide=Vector3(-.44,1.24,-.51)
	lens.look_at(wide.lerp(visitor.position+Vector3.UP*1.61,zoom))
	lens.fov=45.-31.*zoom
	var interference=0. if quiet_motion else cut+.29*(1.-smoothstep(0.,.2,fposmod(t,5.7)))
	screen.set_shader_parameter("cut",interference)
	screen.set_shader_parameter("frame",float(frame%600))
	world.render_target_update_mode=SubViewport.UPDATE_ONCE
	overlay.queue_redraw()

func markings():
	overlay.draw_rect(Rect2(13,13,158,40),INK)
	overlay.draw_circle(Vector2(32,32),5,RED if playing else MINT)
	overlay.draw_string(Ink.BODY,Vector2(50,40),"101   /   走廊",HORIZONTAL_ALIGNMENT_LEFT,122,20,MINT)
	overlay.draw_rect(Rect2(622,13,163,40),INK)
	overlay.draw_string(Ink.INDEX,Vector2(639,41),"02:17:%02d  :  %02d"%[int(cursor)+26,frame%24],HORIZONTAL_ALIGNMENT_LEFT,148,22,MINT)
	if not subtitle.is_empty():
		var w=Ink.BODY.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		overlay.draw_rect(Rect2(378.-w*.5,360,w+44.,52),INK)
		overlay.draw_string(Ink.BODY,Vector2(0,395),subtitle,HORIZONTAL_ALIGNMENT_CENTER,size.x,24,Ink.INK)
	overlay.draw_rect(Rect2(0,437,800,13),INK)
	for start in LEADS: overlay.draw_rect(Rect2(800*start/RUN,436,2,14),MINT)
	overlay.draw_rect(Rect2(0,440,800*cursor/RUN,7),RED)
