extends RefCounted
## Existing two-second E holds drive real props and the original nurse rig.
const Demonstrator=preload("res://scripts/campaign/clinic_hands.gd")
const Fittings=preload("res://scripts/campaign/casting_surface.gd")

var _clinic: WeakRef
var clinic:
	get: return _clinic.get_ref() if _clinic else null
var dirty: Node3D
var clean: Node3D
var pen: Node3D
var seal: Node3D
var hand=-1
var left=-1
var hands: Demonstrator
var passenger: Demonstrator
var phase=""
var progress=0.0
var homes={}
func setup(owner):
	_clinic=weakref(owner)
	hands=Demonstrator.new()
	hands.bind(clinic.nurse); hands.name="NurseWritingReach"
	hand=hands.chains.right.hand
	left=hands.chains.left.hand
	dirty=clinic.w.Assets.instantiate("canvas"); clinic.props.add_child(dirty); dirty.scale=Vector3(.22,.22,.22)
	clean=clinic.w.Assets.instantiate("canvas"); clinic.props.add_child(clean); clean.scale=Vector3(.28,.075,.28)
	dress_desk()
	# This peel belongs to the teaching sample, not the reserved case.
	seal=preload("res://scripts/campaign/field_clinic.gd").seal(); clinic.props.add_child(seal); seal.name="DemonstrationPackageSeal"
	homes={"kit":clinic.kit.position,"dressing":clinic.dressing.position,"card":clinic.card.position,"nurse":clinic.nurse.position,"yaw":clinic.nurse.rotation.y}

func stage(f: Dictionary) -> Dictionary:
	var s=f.world.get("clinic",{})
	for key in ["surface","supplies","record"]:
		if not s.get({"record":"recorded"}.get(key,key),false) and f.holds.has(key): return {"phase":key,"progress":clampf(float(f.holds[key].get("progress",0))/2.0,0,1)}
	return {"phase":"done" if s.get("kit",false) else "recorded" if s.get("recorded",false) else "supplied" if s.get("supplies",false) else "clean" if s.get("surface",false) else "idle","progress":1.0}

func dress_desk():
	# Keep both original cloth meshes and their different shelf heights.
	var metal=Fittings.new()
	for cloth in [clean,dirty]:
		var mat=metal.surface(Fittings.CLOTH)
		mat.uv1_scale=Vector3.ONE*1.4
		mat.albedo_color*=Color("fef8e6" if cloth==clean else "78a9a4")
		cloth.get_node("canvas").material_override=mat
	# The tip is the origin; the ferrule, collar and clip stay on one rigid
	# barrel through pickup, writing and set-down, including a paused hold.
	var blue=Color("164555")
	metal.turn(Vector3.ZERO,[Vector2(.0007,0),Vector2(.0014,.004),Vector2(.0048,.013)],Fittings.SHADE,Fittings.METAL,12)
	metal.turn(Vector3.ZERO,[Vector2(.0051,.013),Vector2(.006,.018),Vector2(.006,.063),Vector2(.0056,.111),Vector2(.0063,.118),Vector2(.0063,.143),Vector2(.004,.145)],blue,Fittings.GLAZE,16)
	for y in [.019,.026,.033,.04,.104,.137]:
		metal.turn(Vector3.UP*y,[Vector2(.0064,0),Vector2(.0064,.002)],Fittings.LIGHT if y>.07 else Fittings.SHADE,Fittings.METAL,14)
	metal.rod(Vector3.UP*.142,Vector3.UP*.151,.0042,Fittings.SHADE)
	metal.tube([Vector3(.004,.135,0),Vector3(.009,.134,0),Vector3(.01,.093,0),Vector3(.008,.092,0)],.0017,Fittings.SHADE)
	pen=metal.attach(clinic.props,"IntakePen")

func tidy(t: float):
	# Compress the towel during the stroke, before the hand releases it.
	# Its entire path stays behind the illustrated card and sealed pad.
	var push=smoothstep(.211,.768,t)
	var press=smoothstep(.178,.211,t)*(1.-smoothstep(.77,.798,t))
	dirty.scale.y=.207-.085*press
	dirty.position=homes.card+Vector3(lerpf(.113,-.422,push),-.011+.058*dirty.scale.y,-.255-.048*sin(PI*push))
	dirty.rotation.y=.078-.208*push
	hands.cloth=dirty.global_position+Vector3.UP*.052*dirty.scale.y
	clean.position=homes.card+Vector3.DOWN*.0068

func place_pen(t: float):
	var hold=smoothstep(.004,.153,t)*(1.-smoothstep(.904,1.,t))
	var line=smoothstep(.148,.906,t)
	var up=sin(PI*hold)
	var tip=Vector3(.062+.006*sin(TAU*line*7),.0022+.003*pow(sin(TAU*line*4),8),lerpf(.078,-.069,line))
	pen.position=homes.card+Vector3(.126,-.003,.133).lerp(tip,hold)+Vector3.UP*.055*up
	var slope=Vector3(.155+.011*sin(t*TAU),.774,.606).normalized()
	pen.basis=Basis(Quaternion(Vector3.UP,Vector3.RIGHT.slerp(slope,hold)))
	hands.tip=pen.global_position
	hands.shaft=pen.global_basis.y

func package(t: float):
	var take=smoothstep(.11,.35,t)
	var release=smoothstep(.72,1,t)
	var sample=homes.card+Vector3(-.104,.226,.032)
	var opened=homes.card+Vector3(-.251,.001,-.03)
	clinic.dressing.position=homes.dressing.lerp(sample,take).lerp(opened,release)
	var peel=smoothstep(.28,.69,t)
	var rise=preload("res://scripts/campaign/field_clinic.gd").PAD+sin(peel*PI)*.093+.08*peel
	seal.position=(clinic.dressing.position+Vector3(.128*peel,rise,0)).lerp(homes.card+Vector3(.208,-.008,-.008),release)
	seal.scale.y=lerpf(1.,.075,smoothstep(0.,.5,peel))
	seal.rotation.z=-1.38*peel*(1.-smoothstep(.84,1,t))
	hands.sample_at=clinic.dressing.global_position
	hands.flap_at=seal.global_position
	hands.flap_angle=seal.rotation.z

func patient():
	# Fittings adds the original head-turn modifier after demo.setup().
	# Bind here, after that modifier, so the seated hands can stay supported.
	if not is_instance_valid(passenger):
		passenger=Demonstrator.new()
		passenger.bind(clinic.patient)
		passenger.name="ChairPassengerReach"
		passenger.prepare()
		passenger.seated=true
	var listener=clinic.fittings.listener
	passenger.glance=listener.turn if is_instance_valid(listener) else 0.
	passenger.acknowledge=0.

func return_to_chair(lead: Vector3,t: float):
	var nurse=clinic.nurse
	var seat=clinic.chair
	var end=seat.position+seat.basis*Vector3(-.552,0,.41)
	end.y=homes.nurse.y
	var heading=end-lead
	var arrival=seat.position-end
	nurse.position=lead.lerp(end,smoothstep(.19,.92,t))
	nurse.rotation.y=lerp_angle(PI,atan2(heading.x,heading.z),smoothstep(.07,.34,t))
	nurse.rotation.y=lerp_angle(nurse.rotation.y,atan2(arrival.x,arrival.z),smoothstep(.68,.94,t))
	nurse.locomotion="interact" if t>=1 else "walk" if t>.19 else "idle"
	if passenger.shoulder.is_finite():
		hands.attention=smoothstep(.797,1.,t)
		hands.shoulder=passenger.shoulder
		passenger.acknowledge=smoothstep(.56,.965,t)*(1.-passenger.glance)

func visuals():
	if not is_instance_valid(clinic.nurse): return
	var f=clinic.c.public.five_day
	var s=f.world.get("clinic",{})
	var active=f.event=="D3-02"
	var row=stage(f)
	phase=row.phase
	progress=row.progress
	patient()
	var origin=homes.card
	var work_at=origin+Vector3(.026,-origin.y,.343)
	var present=active and not s.get("kit",false)
	dirty.visible=active
	clean.visible=active and phase!="idle"
	seal.visible=present and phase!="idle"
	pen.visible=present and phase!="idle"
	tidy(progress if phase=="surface" else 1. if s.get("surface",false) else 0.)
	clinic.kit.position=homes.kit
	clinic.kit.visible=present
	clinic.dressing.visible=seal.visible
	hands.attention=0.
	var greeting=present and phase=="idle" and s.get("delivered",false) and is_instance_valid(clinic.phone)
	if not greeting: hands.reception.active=false
	if present and phase!="idle":
		clinic.nurse.locomotion="interact" if phase in ["surface","supplies","record"] else "idle"
		var step=smoothstep(0.,.205,progress) if phase=="surface" else 1.
		clinic.nurse.position=homes.nurse.lerp(work_at,step)
		var initial=hands.reception.yaw if hands.reception.cue=="teach" else homes.yaw
		clinic.nurse.rotation.y=lerp_angle(initial,PI,step)
		place_pen(progress if phase=="record" else 0.)
		package(progress if phase=="supplies" else 1. if s.get("supplies",false) else 0.)
	elif s.get("kit",false):
		var back=clampf(float(f.get("event_seconds",0))/1.5,0,1) if f.event in ["D3-02","D3-03"] else 1.0
		return_to_chair(work_at,back)
	else:
		clinic.nurse.locomotion="idle"
		clinic.nurse.position=homes.nurse
		clinic.nurse.rotation.y=homes.yaw
		if greeting: hands.reception.observe(clinic,f,s,homes.yaw)
	if present:
		clinic.medical_card.place("clinic",clinic.props,origin,s.get("surface",false) or phase=="surface")
		clinic.card.rotation.y=PI*.5
		clinic.medical_card.demo_record(s.get("recorded",false) or phase=="record" and progress>.72)
	elif clinic.medical_card.owner=="clinic": clinic.card.hide()
	hands.studying=present and phase!="idle"
	hands.wiping=present and phase=="surface"
	hands.opening=present and phase=="supplies"
	hands.writing=present and phase=="record"
	hands.offering=present and phase=="recorded"
	hands.peel=progress
	hands.card=clinic.props.to_global(origin)
	hands.table=hands.card.y-.011
	if greeting or hands.studying or hands.attention>0.: hands.prepare()

func restore():
	if is_instance_valid(hands): hands.queue_free()
	if is_instance_valid(passenger): passenger.queue_free()
	_clinic=null
	dirty=null
	clean=null
	pen=null
	seal=null
	hands=null
	passenger=null
	homes={}
	hand=-1
	left=-1
	phase=""
	progress=0.
