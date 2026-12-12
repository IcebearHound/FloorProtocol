extends RefCounted
## A single authored charging point on A02's dry prep wall, nothing to do
## with the kitchen stock area or the table/bedside phone pads.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const STATION="kitchen_charge"
const KEY="five_kitchen_charge"
const TITLE="备餐台充电口"
const WALL=Vector3(-5.377,1.96,-27.37)
const APPROACH=Vector3(-7.06,.57,-27.37)
var target: Area3D
var lamp: OmniLight3D
var gauge: Node3D
var segments=[]
var plug: Node3D
var contact: AudioStreamPlayer3D
var last_level=-1.
var live_at=-1.
var full_at=-1.
var warm: StandardMaterial3D
var ready: StandardMaterial3D
var idle: StandardMaterial3D

func setup(w):
	var c=w.c
	var at: Vector3=Space.point(c,"A02",WALL)
	var approach: Vector3=Space.point(c,"A02",APPROACH)
	w.anchor(KEY,TITLE,at+Vector3(-.048,0,0),approach)
	target=c.targets[KEY]
	target.get_child(0).shape.size=Vector3(.112,.32,.34)
	target.collision_layer=0
	var panel=Node3D.new()
	panel.name="KitchenChargeFaceplate"; panel.position=at; w.root.add_child(panel)
	var coat=matte(Color("c8c5b8"),.8)
	var inset=matte(Color("777c79"),.65)
	var slot=matte(Color("1d262a"),.9)
	var worn_screws=matte(Color("675e54"),.6)
	part(panel,"IvoryFaceplate",Vector3(-.012,0,0),Vector3(.023,.122,.205),coat)
	part(panel,"SocketInsert",Vector3(-.025,-.016,0),Vector3(.008,.063,.100),inset)
	part(panel,"ContactLeft",Vector3(-.030,-.024,-.022),Vector3(.006,.018,.006),slot,.43)
	part(panel,"ContactRight",Vector3(-.030,-.024,.022),Vector3(.006,.018,.006),slot,-.43)
	part(panel,"ContactCentre",Vector3(-.030,.002,0),Vector3(.006,.014,.005),slot)
	for z in [-.080,.080]:
		var fastener=MeshInstance3D.new(); var screw=CylinderMesh.new()
		screw.top_radius=.004; screw.bottom_radius=.004; screw.height=.002; screw.radial_segments=8
		fastener.mesh=screw; fastener.material_override=worn_screws
		fastener.rotation.z=PI*.5; fastener.position=Vector3(-.024,0,z)
		panel.add_child(fastener)
	var nameplate=Label3D.new()
	nameplate.text="应急电源"; nameplate.font=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	nameplate.font_size=32; nameplate.pixel_size=.00067; nameplate.outline_size=0
	nameplate.modulate=Color("323b3d"); nameplate.shaded=true
	nameplate.position=Vector3(-.024,.033,0); nameplate.rotation.y=-PI*.5
	panel.add_child(nameplate)
	segments.clear(); last_level=-1.; live_at=-1.; full_at=-1.
	warm=lit(Color("ffab4a")); ready=lit(Color("83ffc4")); idle=matte(Color("314040"),.72)
	gauge=Node3D.new(); panel.add_child(gauge)
	part(gauge,"StatusRail",Vector3(-.028,-.104,0),Vector3(.055,.07,.215),slot)
	for i in 5:
		var bar=part(gauge,"Bar"+str(i),Vector3(-.059,-.104,(i-2)*.038),Vector3(.011,.037,.029),idle)
		segments.append(bar)
	plug=Node3D.new(); panel.add_child(plug)
	part(plug,"Coupling",Vector3(-.066,-.013,0),Vector3(.084,.064,.071),slot)
	part(plug,"Sleeve",Vector3(-.114,-.013,0),Vector3(.031,.05,.057),warm)
	part(plug,"Lead",Vector3(-.124,-.159,0),Vector3(.016,.29,.016),slot)
	lamp=OmniLight3D.new(); gauge.add_child(lamp)
	lamp.position=Vector3(-.42,.095,.21); lamp.omni_range=1.32; lamp.omni_attenuation=1.7
	contact=AudioStreamPlayer3D.new(); panel.add_child(contact)
	contact.bus="SFX"; contact.stream=preload("res://assets/five-day/authored/forecourt-contact.wav")
	contact.max_distance=9.; contact.unit_size=1.85; contact.volume_db=-18.
	gauge.hide(); plug.hide()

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
	if ratio>last_level and last_level>=0 and f.get("world",{}).get("fuel",{}).get("collected",false):
		if last_level==0. or ratio==1.: contact.play()
		if ratio==1.: full_at=now
		live_at=now
	last_level=ratio
	gauge.visible=layer==4 or (full_at>=0. and now>=full_at and now-full_at<2.)
	plug.visible=gauge.visible and live_at>=0. and now-live_at<.25 and ratio<1.
	if not gauge.visible: return
	lamp.light_color=Color("97ffe2") if ratio==1. else Color("ffdea7")
	lamp.light_energy=.23 if plug.visible or ratio==1. else .115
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

func part(parent: Node3D,id: String,at: Vector3,extent: Vector3,material: Material,tilt: float=0):
	var node=MeshInstance3D.new()
	node.name=id; node.position=at; node.rotate_x(tilt)
	var mesh=BoxMesh.new(); mesh.size=extent
	node.mesh=mesh; node.material_override=material; parent.add_child(node)
	return node
