extends Node3D
## Transient motion belongs to the floor; no collision or extra pickup.
const Palm=preload("res://scripts/campaign/cinder_hand.gd")
const Cell=preload("res://scripts/campaign/nickel_cell.gd")
const SOUNDS={
	"cinder_roll":preload("res://assets/after_hours/cinder_roll.wav"),
	"cinder_signal":preload("res://assets/after_hours/cinder_signal.wav"),
	"cinder_scrabble":preload("res://assets/after_hours/cinder_scrabble.wav")}
const RADIUS=.03472
const LOCK=Basis(Vector3.UP,-PI*.5)*Basis(Vector3.BACK,-PI*.5)
const TAP=4.48
const PERIOD=6.53
var hand:MeshInstance3D
var battery:MeshInstance3D
var track:MeshInstance3D
var previous=-1.
var away=-1.
var last_pose=Vector4.INF

func mount(w,s:Dictionary):
	name="Sleeper"
	w.root.add_child(self)
	global_position=Palm.anchor(w.c,int(s.place))
	for key in SOUNDS: w.c.game.sound.samples[key]=SOUNDS[key]
	hand=MeshInstance3D.new(); hand.name="RedString"
	hand.mesh=preload("res://assets/after_hours/cinder_palm.res")
	hand.custom_aabb=AABB(Vector3(-.65,-.01,-.25),Vector3(1.1,.24,.5))
	add_child(hand)
	battery=Cell.cell(Palm.Ground.span("battery"))
	add_child(battery)
	track=MeshInstance3D.new()
	track.name="Floorboard"
	var plane=QuadMesh.new()
	plane.size=Vector2(.91,.48)
	track.mesh=plane
	track.position=Vector3(.247,.002,0.)
	track.rotation.x=-PI*.5
	track.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var polish=ShaderMaterial.new()
	polish.shader=preload("res://shaders/cinder_marks.gdshader")
	track.material_override=polish
	add_child(track)
	hide()

func beat(t:float) -> float:
	# Loose joints lead the taps. The nail meets the board on the front of
	# each transient, with a lighter third echo before the hand goes still.
	var rhythm=0.
	for stamp in [0.,.31,.466]:
		var lag=t-stamp
		rhythm=maxf(rhythm,smoothstep(-.088,.009,lag)*(1.-smoothstep(.021,.095,lag)))
	return rhythm

func present(c,s:Dictionary,active:bool):
	var now=float(c.public.total_time)
	var t=now-float(s.at)
	var released=float(s.released)>=0.
	if not active and away<0.: away=now
	var back=now-float(s.released) if released else now-away if away>=0. else -1.
	if t<0. or (not released and back>=.79):
		hide()
		return
	show()
	var alarm=t-TAP
	var phase=fposmod(alarm+.15,PERIOD)-.15
	var pos=global_position+Vector3(Palm.CELL,.061,0.)
	# Don't replay a missed sound on reconnect, skip or a return to the house.
	if previous>=0. and t-previous<.5:
		if previous<Palm.START and t>=Palm.START: c.game.sound.spatial("cinder_roll",pos,-11.)
		if back>=0. and back<t-previous: c.game.sound.spatial("cinder_scrabble",pos,-13.)
		if back<0. and alarm>=0. and phase>=0. and phase<t-previous:
			c.game.sound.spatial("cinder_signal",pos,-15.)
	previous=t
	var slide=clampf((t-Palm.START-.081)/1.424,0.,1.)
	var x=lerpf(-.384,Palm.CELL,1.-pow(1.-slide,1.46))
	var lift=smoothstep(0.,.16,back) if back>=0. else .61*smoothstep(.03,1.,float(s.lit)/Palm.STEADY)
	var tapping=beat(phase)*(1.-lift) if alarm>-.15 and back<0. else 0.
	var withdraw=smoothstep(.124,.751,back)
	if not released and back>=0.: x-=withdraw*.94
	var pose=Vector4(x,lift,tapping,withdraw)
	if last_pose==pose and battery.visible!=released: return
	last_pose=pose
	hand.visible=withdraw<1.
	battery.visible=not released
	var recoil=withdraw*.94 if released else 0.
	if hand.visible:
		hand.position=Vector3(x-.241-recoil,.009*lift,.016*sin(withdraw*8.)*withdraw)
		hand.set_blend_shape_value(0,tapping)
		hand.set_blend_shape_value(1,lift)
	if battery.visible:
		battery.position=Vector3(x,RADIUS,0.)
		battery.basis=Basis(Vector3.BACK,(Palm.CELL-x)/RADIUS)*LOCK
	var ink=Vector4(x-recoil,smoothstep(.1,.69,back) if released else 0.,1.-withdraw,0.)
	track.material_override.set_shader_parameter("print_state",ink)
