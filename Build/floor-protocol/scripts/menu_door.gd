extends Node3D
## Door 07. Its leaf, chain, visitor, lights and knock pattern share the
## same local space and stage clock. No timers can fire behind a modal.
signal struck(uv: Vector2,answering: bool,extra: bool)
const Office=preload("res://scripts/menu_office.gd")
const LEAF=preload("res://assets/ui/registry/duty/leaf.png")
const CALLER=preload("res://assets/ui/registry/duty/relief.png")
const SILENCE=.82
const EXTRA_DELAY=.68
const MAX_TAPS=7
const REST_ANGLE=.44
const FAR_PIN=Vector3(.675,1.34,.115)
var hinge: Node3D
var face: MeshInstance3D
var visitor: MeshInstance3D
var bulb: StandardMaterial3D
var backlight: OmniLight3D
var alarm: OmniLight3D
var throat: ShaderMaterial
var flare: ShaderMaterial
var chain: Array[MeshInstance3D]=[]
var taps: Array[Vector3]=[]
var answer=-1
var next_beat=0.
var response=false
var reply_age=10.
var last_reply=-10.
var last_hit=-10.
var last_rattle=-10.
var impulse=0.
var tube=1.
var openness=0.
var glimpse=""

func build(room):
	name="Door07"
	position=Office.DOOR_AT
	for side in [-1,1]:
		room.box(self,Vector3(side*.659,1.25,-.15),Vector3(.118,2.5,.51),room.enamel)
		room.box(self,Vector3(side*.668,1.25,.058),Vector3(.136,2.51,.073),room.steel)
		room.box(self,Vector3(side*.716,1.25,.102),Vector3(.012,2.51,.018),room.black)
	room.box(self,Vector3(0,2.492,.016),Vector3(1.47,.111,.15),room.steel)
	room.box(self,Vector3(0,2.439,-.28),Vector3(1.26,.063,.69),room.black)
	room.box(self,Vector3(0,.02,-.07),Vector3(1.27,.036,.43),room.brass)
	for side in [-1,1]:
		room.box(self,Vector3(side*.815,1.23,-.88),Vector3(.13,2.46,1.4),room.black)
	hinge=Node3D.new()
	hinge.name="Hinge"; hinge.position=Vector3(-.592,0,.022); add_child(hinge)
	var skin=room.finish("fffbee",.13,.72)
	skin.albedo_texture=LEAF
	room.box(hinge,Vector3(.588,1.242,0),Vector3(1.176,2.374,.074),room.enamel)
	face=room.front(hinge,Vector3(.588,1.242,.038),Vector2(1.176,2.374),skin)
	face.name="Enamel07"
	for y in [.28,1.12,2.16]:
		room.pipe(self,Vector3(-.595,y,.091),Vector3(-.595,y+.143,.091),.024,room.brass)
	room.box(hinge,Vector3(1.048,1.13,.049),Vector3(.088,.213,.026),room.brass)
	room.pipe(hinge,Vector3(1.048,1.16,.06),Vector3(1.048,1.16,.135),.025,room.brass)
	room.pipe(hinge,Vector3(1.048,1.16,.135),Vector3(.868,1.16,.135),.021,room.brass)
	room.pipe(hinge,Vector3(1.048,1.085,.058),Vector3(1.048,1.085,.064),.012,room.black)
	room.box(hinge,Vector3(.99,1.34,.064),Vector3(.253,.053,.041),room.brass)
	room.box(hinge,Vector3(.982,1.34,.086),Vector3(.203,.016,.006),room.black)
	room.box(self,FAR_PIN,Vector3(.081,.072,.051),room.brass)
	var link=TorusMesh.new()
	link.inner_radius=.012; link.outer_radius=.018; link.rings=12; link.ring_segments=6
	for i in 24:
		var circle=room.surface(self,link,Vector3.ZERO,room.brass)
		circle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chain.append(circle)
	_sconce(room)
	_recess(room)
	_swing(REST_ANGLE,0.)

func _sconce(room):
	var center=Vector3(0,2.707,.085)
	room.box(self,center+Vector3(0,0,-.096),Vector3(.317,.154,.12),room.black)
	bulb=room.finish("bd1c09"); bulb.emission_enabled=true; bulb.emission=Color("ff3217")
	room.pipe(self,center-Vector3.RIGHT*.109,center+Vector3.RIGHT*.109,.057,bulb)
	for i in [-1,1]:
		var cap=center+Vector3.RIGHT*.118*i
		room.pipe(self,cap-Vector3.RIGHT*.014,cap+Vector3.RIGHT*.014,.081,room.steel)
	for i in range(-2,3):
		var pin=center+Vector3(i*.04,0,.056)
		room.pipe(self,pin-Vector3.UP*.071,pin+Vector3.UP*.071,.005,room.black)
	alarm=OmniLight3D.new(); alarm.name="ServiceLamp"
	alarm.position=center+Vector3(0,.03,.173)
	alarm.omni_range=1.52; alarm.light_color=Color("ff3215")
	alarm.light_energy=1.04; add_child(alarm)
	flare=ShaderMaterial.new(); flare.shader=preload("res://shaders/registry_glow.gdshader")
	flare.set_shader_parameter("kind",3)
	room.front(self,center+Vector3(0,0,.092),Vector2(1.26,.97),flare)

func _recess(room):
	throat=ShaderMaterial.new(); throat.shader=preload("res://shaders/menu_red_hall.gdshader")
	room.front(self,Vector3(0,1.26,-1.11),Vector2(2.31,3.1),throat)
	backlight=OmniLight3D.new(); backlight.name="EmergencySpill"
	backlight.position=Vector3(.464,1.58,-.094); backlight.light_color=Color("ff240e")
	backlight.omni_range=2.54; backlight.light_energy=2.8; backlight.light_specular=.86
	add_child(backlight)
	var silhouette=ShaderMaterial.new()
	silhouette.shader=preload("res://shaders/menu_relief.gdshader")
	silhouette.set_shader_parameter("portrait",CALLER)
	visitor=room.front(self,Vector3(.94,1.154,-.46),Vector2(.891,1.783),silhouette)
	visitor.name="ReliefOnDuty"; visitor.visible=false

func _swing(angle: float,jerk: float):
	hinge.rotation.y=-angle
	var latch=hinge.transform*Vector3(1.069,1.34,.103)
	# A hanging chain has fixed length. Solve sinh(b)/b = length/span
	# once, then distribute links by arc length, not by screen distance.
	var span=FAR_PIN.distance_to(latch)
	var ratio=maxf(1.006/span,1.0001)
	var b=sqrt(6.*(ratio-1.))
	for i in 4:
		b-=(sinh(b)-b*ratio)/(cosh(b)-ratio)
	var a=.5*span/b
	var half=a*sinh(b)
	var tangent=latch.direction_to(FAR_PIN)
	var up=Vector3.UP.rotated(tangent,jerk*.286)
	var midpoint=(FAR_PIN+latch)*.5
	for i in chain.size():
		var s=half*(2.*(i+.5)/chain.size()-1.)
		var point=midpoint+tangent*a*asinh(s/a)+up*(sqrt(s*s+a*a)-sqrt(half*half+a*a))
		var dir=(tangent*a+up*s).normalized()
		var orientation=Basis(Quaternion(Vector3.RIGHT,dir)).rotated(dir,(i%2)*PI*.5+.24)
		chain[i].transform=Transform3D(orientation.scaled_local(Vector3(1.65,1,1)),point)

func cancel():
	taps.clear()
	answer=-1; response=false; last_hit=-10.; last_reply=-10.; reply_age=10.
	impulse=0.; openness=0.; glimpse=""
	if is_instance_valid(visitor): visitor.hide()

func rattle(at: float):
	last_rattle=at

func knock(at: float,uv: Vector2):
	if at-last_hit<.105 and answer<0: return
	if answer>=0 or taps.size()>=MAX_TAPS or reply_age<5.4: cancel()
	last_hit=at
	taps.append(Vector3(uv.x,uv.y,at))
	next_beat=at+SILENCE
	struck.emit(uv,false,false)

func _reply(at: float):
	if taps.is_empty() or at<next_beat: return
	answer+=1
	var extra=answer==taps.size()
	var note=taps[mini(answer,taps.size()-1)]
	var point=Vector2(1.-note.x,note.y)
	if extra:
		response=taps.size()==3
		last_reply=at; last_rattle=at
		taps.clear(); answer=-1
	else:
		next_beat+=taps[answer+1].z-note.z if answer+1<taps.size() else EXTRA_DELAY
	last_hit=at
	struck.emit(point,true,extra)

func point_at(uv: Vector2) -> Vector3:
	return position+hinge.transform*Vector3(uv.x*1.176,2.429-uv.y*2.374,.041)

func under(camera: Camera3D,screen: Vector2) -> Vector2:
	var eye=hinge.to_local(camera.project_ray_origin(screen))
	var ray=hinge.global_basis.inverse()*camera.project_ray_normal(screen)
	if absf(ray.z)<.0001: return Vector2(.5,.5)
	var hit=eye+ray*((.04-eye.z)/ray.z)
	return Vector2(hit.x/1.176,(2.429-hit.y)/2.374).clamp(Vector2.ZERO,Vector2.ONE)

func hint() -> String:
	if answer>=0: return "门外    "+"叩  ".repeat(answer+1).strip_edges()
	if reply_age<4.2: return "第四声，在你身后。" if response else "门外多敲了一声。"
	if not taps.is_empty(): return "叩  ".repeat(taps.size()).strip_edges()
	return "敲门"

func advance(at: float,delta: float,state: Dictionary,lamp_on: bool,fx: bool,awake: bool):
	if awake: _reply(at)
	reply_age=at-last_reply
	var hit=at-last_hit
	var ring=at-last_rattle
	impulse=sin(ring*19.)*exp(-ring*2.2) if ring>=0. and ring<3. else 0.
	var bump=sin(hit*45.)*exp(-hit*10.) if hit>=0. and hit<1. else 0.
	var danger=response and reply_age<3.72
	var disturbance=fx and state.glimpse_id>=0 and awake
	glimpse="auto_%d"%int(state.glimpse_id) if disturbance else ""
	var company=awake and (not lamp_on or danger or (disturbance and state.glimpse>.5))
	var target=1. if danger else .818 if company else .385 if reply_age<2. else 0.
	openness=lerpf(openness,target,1.-exp(-delta*(3.92 if target>openness else 2.85)))
	var volume=.97+.024*sin(at*2.4)
	if fx:
		volume*=1.-.81*smoothstep(.03,.16,reply_age)*(1.-smoothstep(.29,.74,reply_age))
		if state.foot_age>0.: volume*=1.-.48*sin(PI*clampf(state.foot_age/3.1,0.,1.))
	tube=volume
	var sway=.012*sin(at*1.24) if fx else 0.
	_swing(REST_ANGLE+sway+.39*openness+bump*.044,impulse+.36*bump)
	# The visitor leans out from BEHIND the right jamb. No second camera.
	visitor.visible=awake and openness>.035
	var breath=.012*sin(at*1.46) if fx else 0.
	visitor.rotation=Vector3(0,-.08,.05*openness+breath)
	visitor.position=Vector3(1.031-.563*openness+breath,1.18+breath,-.46+.155*openness)
	visitor.material_override.set_shader_parameter("reveal",smoothstep(.33,.875,openness))
	visitor.material_override.set_shader_parameter("seconds",at if fx else 0.)
	var red=.82+.104*sin(at*1.49)+.51*openness+.17*bump
	if fx: red+=.3*float(state.alarm)*float(state.power)
	throat.set_shader_parameter("energy",red)
	throat.set_shader_parameter("time",at if fx else 0.)
	backlight.light_energy=1.95*red
	alarm.light_energy=1.04*red
	bulb.emission_energy_multiplier=3.4*red
	flare.set_shader_parameter("power",red)
