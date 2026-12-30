extends Node3D
## A single captive lead. The operator sees it in the hands lens, teammates
## see it terminate on their world copy of that same operator's equipment.
const Parts=preload("res://scripts/campaign/charge_castings.gd")
const Battery=preload("res://scripts/campaign/workshop_metal.gd")
const Hand=preload("res://scripts/field_hand.gd")
const Mirror=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const RINGS=24
const SIDES=10
var c
var owner_id=0
var armed=false
var load_on=false
var reach=0.
var thrust=0.
var stage: Node3D
var body: MeshInstance3D
var pins: MeshInstance3D
var lead: ImmediateMesh
var wire: StandardMaterial3D
var pilot: StandardMaterial3D
var hand
var grip_error=0.
var fairlead=Vector3.ZERO

func setup(chapter):
	c=chapter
	process_priority=6
	hide(); set_process(false)

func sync(available: bool,actor: int,engaged: bool):
	armed=available
	load_on=engaged
	owner_id=actor
	if not armed and not visible and is_instance_valid(stage): discard()
	set_process(armed or visible)

func released_locally(actor: int) -> bool:
	var p=c.game.local_player
	return is_instance_valid(p) and actor==p.peer_id and c.five_day.local_hold!="charge"

func _exit_tree():
	# The hands viewport can outlive the map that lent it this prop.
	if is_instance_valid(stage) and stage.get_parent()!=self: discard()

func discard():
	if is_instance_valid(stage):
		stage.hide(); stage.queue_free()
	stage=null; hand=null; body=null; pins=null
	pilot=null; lead=null; wire=null

func build(p,parent: Node3D,first: bool):
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("charge")
	discard()
	stage=Node3D.new(); stage.name="ChargeHarness"; parent.add_child(stage)
	var casting=Parts.new(); casting.plug()
	body=casting.attach(stage,"Bayonet")
	var core=Parts.new(); core.pins(); pins=core.attach(body,"SpringContacts")
	var ring=MeshInstance3D.new(); var lens=CylinderMesh.new()
	lens.top_radius=.034; lens.bottom_radius=.034; lens.height=.005; lens.radial_segments=24
	ring.mesh=lens; ring.rotation.x=PI*.5; ring.position.z=.019; body.add_child(ring)
	pilot=StandardMaterial3D.new(); pilot.emission_enabled=true
	ring.material_override=pilot
	var hose=MeshInstance3D.new(); lead=ImmediateMesh.new(); hose.mesh=lead
	hose.name="Flex"; stage.add_child(hose)
	wire=StandardMaterial3D.new(); wire.vertex_color_use_as_albedo=true; wire.vertex_color_is_srgb=true
	wire.cull_mode=BaseMaterial3D.CULL_DISABLED; wire.roughness=.64
	if first:
		p.prepare_viewmodel(stage)
		hand=Hand.new(); hand.build(p)
		hand.model.reparent(stage,false)
	trace.mark("grip")

func stow():
	hide()
	if not armed: discard()
	elif is_instance_valid(stage): stage.hide()
	reach=0.; thrust=0.
	set_process(armed)

func _process(delta: float):
	var p=c.game.players.get(owner_id) if owner_id!=0 else c.game.local_player
	if not is_instance_valid(p) or not is_instance_valid(p.equipment) or p.inventory.equipped!="portable_power" or p.inventory.bag_open or p.monitor or p.captured or p.hidden:
		stow(); return
	var first=p.local and not p.dev_third_person
	var arms=p.arm_motion
	if first and (not is_instance_valid(arms.stage) or not arms.overlay.visible or c.game.ui_block):
		stow(); return
	var holder=arms.item_models.get("portable_power") if first else p.equipment.items.get("portable_power")
	if not is_instance_valid(holder) or not holder.is_visible_in_tree():
		stow(); return
	var wall=to_global(Parts.FAIRLEAD)
	var wanted=armed and load_on
	if first:
		if not p.camera.is_position_in_frustum(wall):
			stow(); return
		# Line up the pins on approach, but no contact until validated charge
		# progress arrives. A paused save never seats the plug by itself.
		wanted=armed and c.presentation_aim()=="five_kitchen_charge" and not p.inventory.busy(p)
	if not wanted and reach<=0.:
		stow(); return
	var parent=arms.stage if first else self
	if not is_instance_valid(stage) or stage.get_parent()!=parent: build(p,parent,first)
	show(); stage.show()
	reach=move_toward(reach,1. if wanted else 0.,delta*(6.3 if wanted else 3.3))
	thrust=move_toward(thrust,1. if wanted and load_on else 0.,delta*6.)
	var seat=smoothstep(.0,.76,thrust)*smoothstep(.58,1.,reach)
	var lock=smoothstep(.55,1.,thrust)
	var retract=1.-smoothstep(0.,1.,reach)
	var pack=holder.get_child(0)
	var socket=pack.to_global(Battery.INLET)
	var frame=pack.global_basis.orthonormalized()*Basis(Vector3.UP,PI*.5)
	var scale_by=pack.global_basis.x.length()
	var tip=socket+frame.z*(.090*(1.-seat)*scale_by)
	var twist=.67+.44*lock
	var turn=Basis(Vector3.BACK,twist)
	var origin=wall
	var down=Vector3.DOWN
	if first:
		var rect=p.camera.get_viewport().get_visible_rect()
		var uv=(p.camera.unproject_position(wall)-rect.position)/rect.size
		origin=arms.view_camera.project_position(uv*Vector2(arms.viewport.size),1.45)
		# Looking along the tray moves the waiting plug; the bayonet centres
		# on the pack as pressure is applied. The spring unlocks before withdrawal.
		var offset=Vector3(.53-uv.x,.49-uv.y,0).limit_length(.09)
		var off_axis=1.-smoothstep(.0,.72,seat)
		tip+=(offset*.55+Vector3.UP*.008)*off_axis
		tip+=Vector3(-.30,-.47,.16)*retract
		turn=Basis(Vector3.UP,off_axis*.29+retract*.68)*turn
	else:
		tip=tip.lerp(origin,retract)
	origin=stage.to_local(origin)
	fairlead=origin
	body.global_transform=Transform3D((frame*turn).scaled(Vector3.ONE*scale_by),tip)
	pins.rotation.z=-twist
	pins.position.z=maxf(0.,.011-.090*(1.-seat))
	pilot.albedo_color=Color("73d5bc") if load_on else Color("ce6a23")
	pilot.emission=pilot.albedo_color
	pilot.emission_energy_multiplier=1.3 if load_on else .11
	if first:
		# The original right hand still supports the base. Pose a mirrored
		# grip in its own parent, with the thumb tracking the rotating lock.
		hand.dress(p.equipment)
		var grip=body.global_transform.translated_local(Vector3(0,0,.105)).orthonormalized()
		grip_error=hand.place(Mirror*grip*Mirror,"Plug",.63+.37*seat)
		hand.model.global_transform=Mirror*hand.model.global_transform
	var end=body.transform*Vector3(0,0,.24)
	var tail=body.basis.z.normalized()
	if first:
		# Ease around the microwave and return tangent to the boot. The
		# legs of a single deep catenary coincide through this narrow lens.
		var bend=end+Vector3(-.23,-.027,-.17)
		flex(origin,origin+Vector3(.025,-.185,.18),end+tail*.13,end,bend)
	else:
		down=stage.global_basis.inverse()*down
		var span=origin.distance_to(end)
		var sag=down*minf(.44,span*.47)
		flex(origin,origin+Vector3.BACK*.22+sag*.44,end+tail*minf(.36,span*.36)+sag,end)

# Continuous copper-coloured tracer woven into the strain relief. Transport
# the radial frame along the curve, so a vertical run can't flip the stripe.
func flex(a: Vector3,b: Vector3,c1: Vector3,d: Vector3,bend:=Vector3.INF):
	cable(lead,wire,a,b,c1,d,bend)

# The wall plug and the fuel dispenser share the same transported cable.
static func cable(mesh: ImmediateMesh,material: Material,a: Vector3,b: Vector3,c1: Vector3,d: Vector3,bend:=Vector3.INF,radius:=.008,tracer:=Color("db8132")):
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,material)
	var prev=PackedVector3Array()
	var radial=Vector3.RIGHT
	var p=a
	var loop=bend.is_finite()
	var arc=Vector3(.013,-.08,.075)
	var start=a
	var entry=b
	var exit=bend-arc if loop else c1
	var finish=bend if loop else d
	for i in RINGS+1:
		var t=float(i)/RINGS
		if loop:
			t*=2.
			if t>=1.:
				start=bend; entry=bend+arc; exit=c1; finish=d; t-=1.
		var q=start.bezier_interpolate(entry,exit,finish,t)
		var tangent=start.bezier_derivative(entry,exit,finish,t).normalized()
		if absf(radial.dot(tangent))>.99: radial=Vector3.UP if absf(tangent.y)<.98 else Vector3.RIGHT
		radial=radial.slide(tangent).normalized()
		var across=radial.cross(tangent)
		var ring=PackedVector3Array()
		for j in SIDES+1:
			var angle=TAU*(float(j)/SIDES+1.5*i/RINGS)
			var normal=radial*cos(angle)+across*sin(angle)
			ring.append(normal)
			if i==0: continue
			mesh.surface_set_color(tracer if j in [3,4] else Color("292927"))
			mesh.surface_set_normal(prev[j]); mesh.surface_add_vertex(p+prev[j]*radius)
			mesh.surface_set_normal(normal); mesh.surface_add_vertex(q+normal*radius)
		prev=ring; p=q
	mesh.surface_end()
