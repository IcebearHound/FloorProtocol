extends Node3D
## The night window. The short phrase is local to this visit; the next
## tap, reply and change of pose all use the room's clock, not SceneTimers.
signal struck(uv: Vector2, answering: bool, extra: bool)

const SIZE=Vector2(4.08,2.34)
const REST_EYE=Vector3(-.66,1.62,2.72)
const MAX_TAPS=7
const SILENCE=.82
const EXTRA_DELAY=.68
const PASSAGE=preload("res://assets/ui/registry/rain/passage.png")
const VISITOR=preload("res://assets/ui/registry/rain/visitor.png")
const PALM=preload("res://assets/ui/registry/rain/palm.png")
var glass=ShaderMaterial.new()
var taps: Array[Vector3]=[]
var answer=-1
var next_beat=0.0
var last_hit=Vector3(.5,.5,-10)
var impact=0.0
var print_at=Vector2(.34,.45)
var last_print=-10.0
var hand_age=10.0
var tube=1.0
var approach=0.0
var presence=1.0
var response=false
var finger=Vector2(-1,-1)
var trail=PackedVector3Array()
var trail_count=0

func build():
	name="SeventhFloor"
	position=Vector3(-1.07,1.98,-1.755)
	var pane=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=SIZE
	glass.shader=preload("res://shaders/registry_passage.gdshader")
	glass.set_shader_parameter("passage",PASSAGE)
	glass.set_shader_parameter("visitor",VISITOR)
	glass.set_shader_parameter("palm",PALM)
	trail.resize(8)
	quad.material=glass
	pane.name="RainGlass"; pane.mesh=quad
	pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	_joinery()

func _joinery():
	var frame=StandardMaterial3D.new()
	frame.albedo_texture=preload("res://assets/menu_registry/TRAPPED/textures/chair_color.png")
	frame.albedo_color=Color("504a43")
	frame.metallic=.48; frame.roughness=.55; frame.uv1_triplanar=true
	var trim=frame.duplicate()
	trim.albedo_color=Color("b9af96")
	for side in [-1,1]:
		_rail(Vector3(side*2.04,0,.04),Vector3(.12,2.47,.16),frame)
		_rail(Vector3(0,side*1.17,.06),Vector3(4.12,.12,.2),frame)
		_rail(Vector3(0,side*1.116,.025),Vector3(4.08,.016,.06),trim)
	for x in [-1.04,1.06]:
		_rail(Vector3(x,0,.036),Vector3(.052,2.30,.095),frame)
		_rail(Vector3(x-.022,0,.082),Vector3(.008,2.26,.012),trim)
	_rail(Vector3(0,-1.12,.14),Vector3(4.24,.06,.34),trim)

func _rail(at: Vector3,dimensions: Vector3,finish: Material):
	var mullion=MeshInstance3D.new()
	var box=BoxMesh.new()
	box.size=dimensions; box.material=finish
	mullion.position=at; mullion.mesh=box
	mullion.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mullion)

func under(camera: Camera3D,point: Vector2) -> Vector2:
	var eye=to_local(camera.project_ray_origin(point))
	var ray=global_basis.inverse()*camera.project_ray_normal(point)
	if ray.z>=-.0001 or eye.z<0: return Vector2(-1,-1)
	var hit=eye-ray*(eye.z/ray.z)
	return Vector2(.5+hit.x/SIZE.x,.5-hit.y/SIZE.y)

func on_glass(uv: Vector2) -> bool:
	return Rect2(.015,.024,.97,.946).has_point(uv)

func point_at(uv: Vector2) -> Vector3:
	return position+Vector3((uv.x-.5)*SIZE.x,(.5-uv.y)*SIZE.y,0)

func cancel():
	taps.clear()
	answer=-1; last_print=-10.; hand_age=10.; response=false
	last_hit.z=-10.; finger=Vector2(-1,-1)
	if trail_count>0:
		trail_count=0; glass.set_shader_parameter("trail_count",0)

func knock(at: float,uv: Vector2):
	if at-last_hit.z<.105 and answer<0: return
	# Interrupt a reply rather than layering another sequence over it.
	if answer>=0 or taps.size()>=MAX_TAPS or hand_age<5.4: cancel()
	last_hit=Vector3(uv.x,uv.y,at)
	impact=1.0
	taps.append(last_hit)
	next_beat=at+SILENCE
	struck.emit(uv,false,false)

func _reply(at: float):
	if taps.is_empty() or at<next_beat: return
	answer+=1
	var extra=answer==taps.size()
	var note=taps[mini(answer,taps.size()-1)]
	var point=Vector2(1.0-note.x,note.y)
	if extra:
		# A final unasked-for knock. With three taps it's on the inside.
		response=taps.size()==3
		last_print=at
		print_at=Vector2(.64 if note.x<.5 else .38,clampf(note.y,.33,.59))
		point=print_at
		taps.clear(); answer=-1
	else:
		var more=answer+1<taps.size()
		var delay=taps[answer+1].z-note.z if more else EXTRA_DELAY
		next_beat+=delay
	last_hit=Vector3(point.x,point.y,at)
	impact=2.4 if extra else 1.35
	struck.emit(point,true,extra)

func hint() -> String:
	if answer>=0: return "窗外     "+"叩  ".repeat(answer+1).strip_edges()
	if hand_age<4.2: return "最后一下，是从里面敲的。" if response else "多了一声。"
	if not taps.is_empty(): return "叩  ".repeat(taps.size()).strip_edges()
	return "轻敲玻璃，停下来听。"

func _condensation(at: float):
	# Sample in glass coordinates. A short path survives the pointer and
	# the camera drift, then fogs over. No render target or frame readback.
	if finger.x>=0. and (trail_count==0 or at-trail[0].z>.075):
		trail_count=mini(trail_count+1,trail.size())
		for i in range(trail_count-1,0,-1): trail[i]=trail[i-1]
		trail[0]=Vector3(finger.x,finger.y,at)
		glass.set_shader_parameter("trail",trail)
		glass.set_shader_parameter("trail_count",trail_count)
	elif trail_count and at-trail[0].z>1.35:
		trail_count=0; glass.set_shader_parameter("trail_count",0)

func advance(at: float,delta: float,camera: Camera3D,state: Dictionary,lamp_on: bool,fx: bool):
	_reply(at)
	_condensation(at)
	hand_age=at-last_print
	var palm_strength=1.0-smoothstep(2.3,5.4,hand_age)
	var palm_pos=print_at+Vector2.DOWN*.135*smoothstep(.12,3.7,hand_age)
	var close_up=response and hand_age<2.25
	var off=not lamp_on
	# Change the distance only in the dark, then let the water keep the
	# reflection during the empty interval. No strobe or camera jump.
	var caught=close_up and hand_age>=.23
	# Even during the reflection-only interval the player can turn off
	# the lamp to see who's actually standing at the glass.
	var empty=response and lamp_on and hand_age>=2.25 and hand_age<4.9
	var dark_pulse=0.0
	if response and fx:
		dark_pulse=smoothstep(.0,.19,hand_age)*(1.0-smoothstep(.25,.54,hand_age))
	elif fx:
		dark_pulse=.36*(1.0-smoothstep(.0,.34,hand_age))
	var target=1.0 if caught else .55 if off else 0.0
	var speed=36. if close_up and fx else 4.2
	approach=lerpf(approach,target,1.0-exp(-delta*speed))
	var fade_speed=9.0 if empty else 3.6 if off else 1.2
	presence=move_toward(presence,0.0 if empty else 1.0,delta*fade_speed)
	var breath=.96+.055*sin(at*1.42)+.03*sin(at*2.13)
	var fault=0.0
	if fx and state.foot_age>0.0:
		fault=.57*sin(PI*clampf(state.foot_age/3.1,0.,1.))
	tube=breath*(1.0-fault)*(1.0-.965*dark_pulse)
	var eye=get_parent_node_3d().to_local(camera.global_position)-REST_EYE
	var shift=Vector2(eye.x*.088,-eye.y*.14).limit_length(.13)
	glass.set_shader_parameter("seconds",at)
	glass.set_shader_parameter("parallax",shift)
	glass.set_shader_parameter("tube",tube)
	glass.set_shader_parameter("safety",.97+fault*2.8)
	glass.set_shader_parameter("approach",approach)
	glass.set_shader_parameter("presence",presence)
	glass.set_shader_parameter("weather",1.0 if fx else 0.0)
	glass.set_shader_parameter("knock",Vector4(last_hit.x,last_hit.y,at-last_hit.z,impact))
	glass.set_shader_parameter("hand",Vector3(palm_pos.x,palm_pos.y,palm_strength))
	glass.set_shader_parameter("fingertip",finger)
