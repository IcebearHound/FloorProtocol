extends Node3D
## A local misperception on the walk to the parcel office. It can neither
## create a story fact nor make a mark on another resident's window.
const Trace=preload("res://scripts/campaign/return_signal.gd")
const GLASS=preload("res://shaders/seventh_window.gdshader")
const BAY=Vector3(16.5,10.38,-9.023)
const LATE=.65
var c
var taps=[]
var lamps=[]
var age=-1.
var gaze=0.
var vanished=-1.
var wait=0.
var far_for=0.
var answered=false

func mount(chapter,block: Node3D):
	c=chapter
	name="SeventhWindow"
	block.add_child(self)
	position=BAY

static func programme(record: Dictionary) -> Array:
	var offsets=record.get("offsets",[])
	if not Trace.valid_offsets(offsets): return [0.]
	var times=[]
	for ms in offsets: times.append(.001*ms)
	# No one sent the last knock.
	times.append(times[-1]+LATE)
	return times

func wake():
	age=0.
	taps=programme(c.public.get("evidence",{}).get(Trace.KEY,{}))
	var dash=QuadMesh.new()
	dash.size=Vector2(1.896,1.88)
	for i in taps.size():
		var last=i==taps.size()-1
		var glass=ShaderMaterial.new()
		glass.shader=GLASS
		glass.set_shader_parameter("last",last)
		glass.set_shader_parameter("wet_hand",preload("res://assets/ui/registry/rain/palm.png"))
		glass.set_shader_parameter("umbrella",preload("res://assets/ui/registry/rain/visitor.png"))
		var room=MeshInstance3D.new()
		room.mesh=dash
		room.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.material_override=glass
		room.layers=get_parent().layers
		room.rotation.y=PI
		# Seventh down to fourth. Five taps also use the third floor.
		room.position.y=(minf(0.,5.-taps.size()) if last else 4.-i)*4.
		room.hide()
		add_child(room)
		lamps.append(room)

func watches(p,at: Vector3,precision: bool) -> bool:
	var eye=p.camera
	if not eye.is_position_in_frustum(at): return false
	if precision:
		var direction=at-eye.global_position
		if direction.dot(-eye.global_basis.z)<.997*direction.length(): return false
	var ray=PhysicsRayQueryParameters3D.create(eye.global_position,at,1)
	ray.exclude=[p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _physics_process(delta: float):
	if not c.active or c.game.campaign_loading.busy or c.paused or c.failure: return
	var f=c.public.get("five_day",{})
	if f.get("event","")!="D1-02" or f.done.has("parcel"):
		if age>=0. or f.get("event","") not in ["","D1-01","D1-02"]: queue_free()
		return
	var p=c.game.local_player
	if not is_instance_valid(p) or not p.camera.current or c.game.ui_block:
		gaze=0.
		return
	var pos=p.camera.global_position
	var lane=pos-global_position
	if age<0.:
		wait-=delta
		if wait>0.: return
		wait=.14
		if lane.z> -27. or lane.z< -52. or absf(lane.x)>7.: return
		if watches(p,global_position,false): wake()
		else: return
	age+=delta
	far_for=far_for+delta if lane.z> -16. or lane.length_squared()>3600. else 0.
	if far_for>1.5 or age>52.:
		queue_free()
		return
	for i in lamps.size()-1:
		var t=age-taps[i]
		var room=lamps[i]
		room.visible=t>0. and t<1.03
		if room.visible:
			var energy=smoothstep(0.,.16,t)*(1.-smoothstep(.2,1.03,t))
			room.material_override.set_shader_parameter("warmth",energy)
	var lit=age-taps[-1]
	if lit<0.: return
	var last=lamps[-1]
	last.show()
	var shade=last.material_override
	var heat=smoothstep(0.,.41,lit)
	if vanished<0.:
		if lit>.38 and p.study.phase>.86 and watches(p,last.global_position,true):
			gaze+=delta
			if gaze>.68: vanished=0.
		else: gaze=0.
	else:
		vanished+=delta
		if vanished>.17 and not answered:
			answered=true
			var back=(p.camera.global_basis.z+p.camera.global_basis.x*.46).normalized()
			c.game.sound.spatial("rain_tap",pos+back*1.65,-8.)
		heat=(1.-smoothstep(.05,.19,vanished))+.73*smoothstep(.22,.48,vanished)
		shade.set_shader_parameter("retreat",smoothstep(0.,.31,vanished))
		shade.set_shader_parameter("condensation",smoothstep(.27,.5,vanished))
	heat*=1.-smoothstep(45.,51.,age)
	shade.set_shader_parameter("warmth",heat)
