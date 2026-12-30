extends RefCounted
## A section is an authored room. The transform of its parent carries the
## stride; only the plate, live controls and the pulse differ between spans.
const L=preload("res://scripts/campaign/safe07_levels.gd")
const W=preload("res://scripts/campaign/safe07_walk.gd")
const Staff=preload("res://scripts/campaign/safe07_sounding.gd")
const Refund=preload("res://scripts/campaign/safe07_refund.gd")
const Layers=preload("res://scripts/render_layers.gd")
const Current=preload("res://shaders/safe07_current.gdshader")
const Wire=preload("res://scripts/campaign/residential_mesh.gd")
const AXES=[Vector3.DOWN*2.48,Vector3.DOWN*2.48,Vector3.RIGHT,Vector3.FORWARD,Vector3.RIGHT]
const INKS=["76baf5","76baf5","ff7138","efa24b","8baafa"]
const RADII=[2,2,7,8,9]
const MODULES=["cycle","cycle","reel","rod","glass"]

static func stride(id: int) -> Vector3:
	match id:
		W.MAIN,W.WEST: return Vector3.DOWN*L.RISE
		W.RETURN: return Vector3.RIGHT*W.WINDOW
		W.STAFF: return L.INTERVAL
		_: return Vector3.RIGHT*W.GLASS

static func index(id: int,at: Vector3) -> int:
	var u=W.phase(id,at)
	return floori(u*.5) if id in [W.MAIN,W.WEST] else floori(u)

static func anchor(id: int) -> Vector3:
	match id:
		W.MAIN,W.WEST: return L.corner(L.WELLS[id],0.,0.,0.)
		W.RETURN: return Refund.place(0)
		W.STAFF: return L.LIP
		_: return W.INLET+Vector3.RIGHT*W.GLASS*.5

static func origin(id: int) -> Vector3:
	match id:
		W.MAIN,W.WEST: return L.corner(L.WELLS[id],0.,-L.HALF,.208)
		W.RETURN: return Refund.place(0)
		W.STAFF: return L.LIP+L.INTERVAL
		_: return W.INLET+Vector3.RIGHT*W.GLASS*2.5

static func driver(id: int) -> ShaderMaterial:
	var ink=ShaderMaterial.new()
	ink.shader=Current
	ink.set_shader_parameter("axis",AXES[id])
	ink.set_shader_parameter("upstream",id in [W.MAIN,W.WEST])
	ink.set_shader_parameter("start",AXES[id].dot(origin(id)))
	ink.set_shader_parameter("tint",Color(INKS[id]))
	return ink

static func mark(node: Node,layer: int,add:=true):
	if node is VisualInstance3D:
		Layers.set_mask(node,(node.layers|layer) if add else layer)
	for child in node.get_children(): mark(child,layer,add)

static func obstacle(body: StaticBody3D,at: Vector3,size: Vector3):
	var block=CollisionShape3D.new()
	block.shape=BoxShape3D.new()
	block.shape.size=size
	block.position=at
	body.add_child(block)

static func make(parent: Node3D,cast,id: int,ink: ShaderMaterial,kind: int) -> Node3D:
	var room=Node3D.new()
	room.name="Span"
	parent.add_child(room)
	var bay=load("res://scenes/section/loop/"+MODULES[id]+".tscn").instantiate()
	bay.position=anchor(id)
	room.add_child(bay)
	var body=bay.get_node("Structure")
	body.collision_layer=W.mask(id)
	var wire=Wire.new()
	match id:
		W.MAIN,W.WEST:
			if kind==1: obstacle(body,Vector3(0,-.854,.227),Vector3(1.481,2.492,.346))
			for s in [-1,1]:
				wire.box(Vector3(s*2.827,-L.HALF,4.537),Vector3(.011,L.RISE,.035),Color.WHITE)
				for j in L.TREADS:
					var travel=.29*(j+.5)
					var xyz=Vector3(2.692*s,-.175*(j+.5),L.EDGE-travel if s>0 else L.MID+travel)
					if s<0: xyz.y-=L.HALF
					wire.box(xyz+Vector3.UP*.157,Vector3(.036,.026,.094),Color.WHITE)
		W.RETURN:
			bay.shift_frame(bay.get_node("Details/Number"),"AtrReel",Vector2(.5*(kind%2),.25*floori(kind/2.)))
			for s in [-1,1]:
				wire.box(Vector3(0,3.194,4.017+s*.496),Vector3(6.,.01,.034),Color.WHITE)
		W.STAFF:
			for s in [-1,1]:
				wire.box(Vector3(s*1.091,-L.HALF+.014,-4.88),Vector3(.018,.009,2.8),Color.WHITE)
				for j in L.TREADS:
					var toe=Vector3(s*1.169,-(j+.5)*.175+.034,-(j+.5)*.29)
					wire.box(toe,Vector3(.102,.02,.038),Color.WHITE)
		W.PRINT: gallery(room,bay,body,cast,kind,wire)
	var strip=wire.mount(bay,"Pulse",W.view(id),0.)
	strip.material_override=ink
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	mark(room,W.view(id),false)
	for light in room.find_children("*","Light3D",true,false):
		light.light_cull_mask=W.view(id)
		light.set_meta("nominal",light.light_energy)
	return room

static func gallery(room: Node3D,bay,body,cast,kind: int,wire):
	var number=kind%W.BLOCKS
	bay.shift_frame(bay.get_node("Details/Number"),"AtrProof",Vector2(.5*(number%2),[0.,.269,.539][int(number/2.)]))
	for z in [1.966,4.56]:
		wire.box(Vector3(0,.023,z),Vector3(W.GLASS,.011,.026),Color.WHITE)
	var cassette=Node3D.new()
	cassette.name="Cassette"
	room.add_child(cassette)
	var point=bay.position+Vector3.FORWARD*.377
	var after=kind>=W.BLOCKS
	for i in (2 if after else 1):
		var office=cast.piece("check_bay",cassette,point)
		if i: office.rotation.z=PI
		var light=Refund.bulb(office,Vector3(0.,2.21,-1.88),3.76,"ffd9af")
		light.light_energy=1.21
	if after: return
	# The controls themselves remain at the public coordinates and on both
	# view layers. Keep their real envelopes when the walls are replaced.
	obstacle(body,Vector3(0,.754,.426),Vector3(.777,.758,.282))
	if number in [1,3]:
		obstacle(body,Vector3(.482,1.418,5.673),Vector3(.842,1.376,.336))
	else:
		obstacle(body,Vector3(0,.459,5.441),Vector3(1.165,.917,.591))
