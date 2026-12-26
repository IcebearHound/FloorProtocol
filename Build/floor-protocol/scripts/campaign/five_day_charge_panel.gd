extends RefCounted
## A single authored charging point on A02's dry prep wall, nothing to do
## with the kitchen stock area or the table/bedside phone pads.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Parts=preload("res://scripts/campaign/charge_castings.gd")
const STATION="kitchen_charge"
const KEY="five_kitchen_charge"
const TITLE="备餐台充电口"
const WALL=Vector3(-5.377,1.96,-27.37)
const APPROACH=Vector3(-7.06,.57,-27.37)
var target: Area3D
var lamp: OmniLight3D
var gauge: Node3D
var segments=[]
var plug
var needle: MeshInstance3D
var actor_id=0
var closed=false
var changed_at=0.
var deflection=0.
var previous_at=-1.
var contact: AudioStreamPlayer3D
var last_level=-1.
var live_at=-1.
var full_at=-1.
var warm: StandardMaterial3D
var ready: StandardMaterial3D
var idle: StandardMaterial3D

func setup(w):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("charge")
	var c=w.c
	var at: Vector3=Space.point(c,"A02",WALL)
	var approach: Vector3=Space.point(c,"A02",APPROACH)
	w.anchor(KEY,TITLE,at+Vector3(-.048,0,0),approach)
	target=c.targets[KEY]
	target.get_child(0).shape.size=Vector3(.112,.32,.34)
	target.collision_layer=0
	var panel=Node3D.new()
	panel.name="KitchenChargeFaceplate"; panel.position=at+Vector3.DOWN*.014; w.root.add_child(panel)
	panel.rotation.y=-PI*.5
	var regulator=Parts.new(); regulator.panel()
	regulator.attach(panel,"EnamelRegulator")
	var dial=Parts.new(); dial.needle()
	needle=dial.attach(panel,"MovingCoil")
	needle.position=Parts.PIVOT; needle.rotation.z=Parts.SWING
	var nameplate=Label3D.new()
	nameplate.text="应急 24V"; nameplate.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	nameplate.font_size=32; nameplate.pixel_size=.00048; nameplate.outline_size=0
	nameplate.modulate=Color("ffedbd"); nameplate.shaded=true
	nameplate.position=Vector3(.078,-.110,.052); panel.add_child(nameplate)
	segments.clear()
	warm=lit(Color("ffa348")); ready=lit(Color("75d6ac")); idle=matte(Color("314040"),.72)
	gauge=Node3D.new(); panel.add_child(gauge)
	var window=BoxMesh.new(); window.size=Vector3(.015,.016,.004)
	for i in 5:
		var bar=MeshInstance3D.new()
		bar.mesh=window; bar.position=Parts.cell(i)+Vector3.BACK*.002
		bar.material_override=idle; gauge.add_child(bar); segments.append(bar)
	plug=preload("res://scripts/campaign/charge_lead.gd").new()
	panel.add_child(plug); plug.setup(c)
	lamp=OmniLight3D.new(); gauge.add_child(lamp)
	lamp.position=Vector3(-.05,-.025,.30); lamp.omni_range=.79; lamp.omni_attenuation=1.2
	lamp.light_specular=.22
	contact=AudioStreamPlayer3D.new(); panel.add_child(contact)
	contact.bus="SFX"; contact.stream=preload("res://assets/five-day/authored/forecourt-contact.wav")
	contact.max_distance=6.; contact.unit_size=1.85
	reset_reading()
	trace.mark("wall")

func reset_reading():
	last_level=-1.; live_at=-1.; full_at=-1.
	closed=false; changed_at=0.; deflection=0.; previous_at=-1.; actor_id=0
	needle.rotation.z=Parts.SWING
	contact.stop(); gauge.hide()
	plug.sync(false,0,false); plug.stow()

func lit(tint: Color):
	var mat=matte(tint,.5)
	mat.emission_enabled=true; mat.emission=tint; mat.emission_energy_multiplier=1.3
	return mat

static func level(view: Dictionary) -> float:
	var f=view.get("five_day",{})
	if f.get("branches",{}).get("backup_charged",false): return 1.
	if f.get("event","")!="D2-03": return 0.
	return clampf(float(f.holds.get("charge",{}).get("progress",0.))/5.,0.,1.)

static func readout(model: Node3D,view: Dictionary):
	var supply=view.get("five_day",{}).get("world",{}).get("preparation",{})
	var fraction=clampf(float(supply.backup_seconds)/1200.,0.,1.) if supply.has("backup_seconds") else level(view)
	var value=floori(fraction*100)
	if model.get_meta("meter",-1)==value: return
	model.set_meta("meter",value)
	var text=model.get_node("Charge")
	text.text="%d%%"%value
	text.modulate=Color("96fad2") if value>=20 else Color("ffc764")

func visuals(view: Dictionary):
	if not is_instance_valid(target): return
	var f=view.five_day
	var layer=4 if f.event=="D2-03" and f.done.has("power") and not f.done.has("charge") else 0
	if target.collision_layer!=layer: target.collision_layer=layer
	var now=float(view.total_time)
	var ratio=level(view)
	if now<previous_at or ratio<last_level: reset_reading()
	if layer==0 and last_level==ratio and not gauge.visible and not plug.visible: return
	var dt=clampf(now-previous_at,0.,.2)
	previous_at=now
	if layer==4: actor_id=int(f.holds.get("charge",{}).get("actor",0))
	var advanced=ratio>last_level and last_level>=0. and f.get("world",{}).get("fuel",{}).get("collected",false)
	if advanced:
		live_at=now
		if ratio==1.: full_at=now
	# Ownership of a saved partial charge is not an electrical contact.
	# Use fresh motion of the host's counter, allowing for snapshot cadence.
	var moving=layer==4 and live_at>=0. and now>=live_at and now-live_at<.25 and ratio<1.
	# The operator need not wait through the remote snapshot grace.
	if moving and not advanced and plug.released_locally(actor_id): moving=false
	if moving!=closed or (advanced and ratio==1.):
		closed=moving; changed_at=now
		contact.pitch_scale=1.23 if ratio==1. else .92 if closed else .73
		contact.volume_db=-16. if ratio==1. else -18. if closed else -23.
		contact.play()
	last_level=ratio
	gauge.visible=layer==4 or (full_at>=0. and now>=full_at and now-full_at<2.)
	plug.sync(layer==4,actor_id,closed)
	if not gauge.visible: return
	# The ammeter returns to zero when the operator takes pressure off.
	# Five latched windows and the pack display retain the actual percentage.
	var age=maxf(0.,now-changed_at)
	var amps=.79-.60*smoothstep(.70,1.,ratio) if closed else 0.
	deflection=lerpf(deflection,amps,1.-exp(-dt*17.))
	var kick=sin(age*30.)*exp(-age*10.)*(.20 if closed else -.09)
	needle.rotation.z=Parts.SWING*(1.-2.*clampf(deflection+kick,0.,1.))
	lamp.light_color=Color("aff0cf") if ratio==1. else Color("ffdda3")
	lamp.light_energy=.047 if closed or ratio==1. else .029
	warm.emission_energy_multiplier=.94+.45*sin(age*8.) if closed else .36
	for i in segments.size():
		segments[i].material_override=ready if ratio*5>=i+1 else warm if i==floori(ratio*5) else idle

static func migrate_hold(data: Dictionary):
	# A legitimate pause may have part of the old five seconds saved. Move
	# only its station reference; time, actor and inventory stay as saved.
	var f=data.five_day
	if f.event!="D2-03": return
	var saved=f.holds.get("charge",{})
	if saved.get("station","")=="pantry": saved.station=STATION

func matte(color: Color,roughness: float) -> StandardMaterial3D:
	var material=StandardMaterial3D.new()
	material.albedo_color=color; material.roughness=roughness
	return material
