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

func setup(w):
	var c=w.c
	var at: Vector3=Space.point(c,"A02",WALL)
	var approach: Vector3=Space.point(c,"A02",APPROACH)
	w.anchor(KEY,TITLE,at+Vector3(-.048,0,0),approach)
	target=c.targets[KEY]
	target.get_child(0).shape.size=Vector3(.072,.15,.24)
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

func visuals(view: Dictionary):
	if not is_instance_valid(target): return
	var f=view.five_day
	var layer=4 if f.event=="D2-03" and f.done.has("power") and not f.done.has("charge") else 0
	if target.collision_layer!=layer: target.collision_layer=layer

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
