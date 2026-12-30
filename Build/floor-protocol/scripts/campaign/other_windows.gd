extends Node3D
## The buildings fall into the game camera, not into a second viewport.
## Only these five shells and the answering tenant belong to the shot.
const Edit=preload("res://scripts/campaign/east_signal.gd")
const Space=preload("res://scripts/campaign/campaign_space.gd")
const Walkup=preload("res://scripts/campaign/walkup_shell.gd")
const Call=preload("res://scripts/campaign/last_call.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
# Same lots as the continuous neighbourhood. Their roofs point down;
# the two rows are offset so the gap above the street closes in depth.
const LOTS=["urban/flat_Lshape_large_alt","urban/flat_Lshape_vertical_stripes"]
# Plan, underside of the street, yaw, time of lighting relative to the tilt.
const ROWS=[
	[1,Vector3(-98.,87.,4.6),-.02,2.13],
	[0,Vector3(-66.,80.,-53.),.14,2.81],
	[1,Vector3(-68.,82.,53.),-.16,2.97],
	[0,Vector3(-36.,68.5,-16.5),.04,2.47],
	[1,Vector3(-29.,63.8,17.5),-.06,2.68]
]
var heights=Node3D.new()
var lamps=[]
var room=Node3D.new()
var figure=Node3D.new()
var receiver
var key: OmniLight3D
var rim: OmniLight3D

func install(meal):
	var c=meal.c
	name="SecondNeighbourhood"
	add_child(heights)
	heights.hide()
	var stock=[]
	for lot in LOTS: stock.append(Walkup.new().build_lot(lot))
	for row in ROWS:
		var block=MeshInstance3D.new()
		block.mesh=stock[row[0]]
		# Never cast a slab of darkness on the street, or re-light the
		# original lots. Each facade has its own switch and no physics.
		block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		block.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var finish=block.mesh.surface_get_material(0).duplicate()
		finish.set_shader_parameter("map_origin",c.ORIGIN)
		finish.set_shader_parameter("wetness",.72)
		block.material_override=finish
		lamps.append(finish)
		var turn=Basis(Vector3.UP,row[2])*Basis(Vector3.RIGHT,PI)
		var centre=Space.point(c,"east_gate",row[1])
		block.transform=Transform3D(turn,centre-turn*Vector3(10.5,0,4.5))
		heights.add_child(block)
	add_child(room)
	room.add_child(figure)
	room.hide()
	room.global_transform=casement(c)

func casement(c) -> Transform3D:
	# Pick the actual second-storey east opening, including the reveal,
	# real panes and whatever is visible in the landing behind them.
	var frames=c.map.get_node_or_null("Buildings/NPCResidence/Casements/Reveals")
	if frames and frames.multimesh.instance_count:
		var best=INF
		var pane=Transform3D.IDENTITY
		for i in frames.multimesh.instance_count:
			var xf=frames.multimesh.get_instance_transform(i)
			var distance=xf.origin.distance_squared_to(Vector3(10.5,6.23,0.))
			if distance<best:
				pane=xf
				best=distance
		return frames.global_transform*pane
	# The compact map has no high-rise stair. Use its physical house pane.
	var opening=c.five_day.window.frame_bounds
	return Transform3D(Basis(Vector3.UP,PI*.5),c.map.to_global(opening.get_center()))

func bulb(at: Vector3,tint: Color,reach: float) -> OmniLight3D:
	var light=OmniLight3D.new()
	room.add_child(light)
	light.position=at
	light.light_color=tint
	light.omni_range=reach
	light.light_volumetric_fog_energy=0.
	return light

func answer(shopkeeper):
	# The man who just answered the call is also at the other end.
	# Reuse his actual rig, handset and grip without moving the shop NPC.
	figure.position=Vector3(-.065,-2.18,-.97)
	var double=Avatar.new()
	figure.add_child(double)
	double.build(false,3,shopkeeper.appearance,true)
	double.remove_from_group("dialogue_actors")
	double.set_process(false)
	double.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	double.animation.seek(.36,true)
	var phone=Node3D.new()
	figure.add_child(phone)
	phone.position=Vector3(.41,.59,.1)
	receiver=Call.new()
	receiver.install(double,phone)
	receiver.sync(3.)
	key=bulb(Vector3(.52,-.55,-.54),Color("ffac72"),1.84)
	rim=bulb(Vector3(-.8,.34,-1.94),Color("86cccc"),3.3)

func sample(t: float,shopkeeper):
	var beat=t-Edit.SKY
	heights.visible=beat>=0. and beat<5.38
	if heights.visible:
		var fall=smoothstep(.18,4.86,beat)
		heights.position.y=27.*(1.-fall)-2.8*smoothstep(4.49,5.29,beat)
		for i in lamps.size():
			var click=ROWS[i][3]
			var lit=.78*smoothstep(click,click+.72,beat)
			lamps[i].set_shader_parameter("lit_fraction",lit)
	if beat>3.54 and not receiver: answer(shopkeeper)
	room.visible=beat>=5.38
	if room.visible:
		var still=t-Edit.WINDOWS
		figure.rotation.y=lerpf(-.87,-.115,smoothstep(.04,.78,still))
		key.light_energy=lerpf(.07,.59,smoothstep(.15,.36,still))
		rim.light_energy=.98

func window_view(t: float) -> Transform3D:
	var push=smoothstep(Edit.WINDOWS,Edit.WINDOWS+1.46,t)
	var eye=Vector3(.22-.27*push,-1.16-.4*push,4.43-.92*push)
	return room.global_transform*Transform3D(Basis.IDENTITY,eye).looking_at(Vector3(-.045,-.58,-.97),Vector3.UP)
