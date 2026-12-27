extends Node3D
## The reusable B01 scene also serves ordinary civic visits. Fit only this
## instance during clinic play; no resource shared with reception is edited.
const Factory=preload("res://scripts/campaign/ward_joinery.gd")
const Timekeeper=preload("res://scripts/campaign/phone_clock.gd")
const Counter=preload("res://shaders/ward_counter.gdshader")
const Index=preload("res://scripts/registry_skin.gd").INDEX
const Observation=preload("res://scripts/campaign/bay_six.gd")
var bay: Observation
var chapter: Node
var table: MeshInstance3D
var counter: ShaderMaterial
var work: SpotLight3D
var landing: SpotLight3D
var practical: OmniLight3D
var diffuser: StandardMaterial3D
var old_lamp=[]
var hands=[]
var surfaces=[]
var phase=-1
var minute=-1
var second=-1
var shift=""
var supported_shadows=false
var fitted=false

func finish(node: MeshInstance3D,skin: Material):
	surfaces.append([node,node.material_override,skin])
	if fitted: node.material_override=skin

func display(on: bool):
	if fitted==on: return
	fitted=on
	for pair in surfaces:
		if is_instance_valid(pair[0]) and pair[0].material_override==pair[1 if on else 2]:
			pair[0].material_override=pair[2 if on else 1]
	if is_instance_valid(practical):
		# District power owns energy. Limit this particular fluorescent
		# fixture's reach rather than changing the entire hospital's sky.
		practical.omni_range=6.35 if on else old_lamp[0]
		practical.light_color=Color("adbfca") if on else old_lamp[1]
		practical.light_specular=.24 if on else old_lamp[2]

func _exit_tree():
	display(false)

func top(at: Vector3) -> Vector2:
	var point=table.to_local(at)
	var center=table.get_aabb().get_center()
	return Vector2(point.x-center.x,point.z-center.z)

func install(ward,rig):
	name="PharmacyShift"
	# The portable demonstration and its tray can also be assembled
	# without a hospital. No room-scale lighting belongs to that setup.
	var hospital=ward.c.map.get_node_or_null("Buildings/B01")
	if not is_instance_valid(hospital): return
	chapter=ward.c
	supported_shadows=RenderingServer.get_current_rendering_method()=="forward_plus"
	global_transform=hospital.global_transform
	table=hospital.get_node("Table")
	counter=ShaderMaterial.new(); counter.shader=Counter
	counter.set_shader_parameter("zinc",Factory.COATS[Factory.ZINC][0])
	counter.set_shader_parameter("scuffs",Factory.COATS[Factory.IRON][0])
	var phone=hospital.get_node("Landline_phone")
	counter.set_shader_parameter("phone",top(phone.to_global(phone.get_aabb().get_center())))
	counter.set_shader_parameter("sign_base",top(rig.rest.global_position))
	counter.set_shader_parameter("kit",top(ward.kit.global_position))
	counter.set_shader_parameter("folded",top(rig.cloth.global_position))
	finish(table,counter)
	for node in hospital.get_children():
		if node is OmniLight3D and node.position.distance_squared_to(Vector3(7,2.12,5))<.001:
			practical=node
			old_lamp=[node.omni_range,node.light_color,node.light_specular]
			break
	# The demonstration is on the near end of the counter. Reserve the
	# entire wall behind the nurse; the clock belongs on the far return.
	clock(rig)
	lighting(rig)
	if hospital.has_node("HospitalUpper/Floor3"):
		bay=Observation.new()
		bay.install(self,hospital,rig,ward.chair)
	visibility_changed.connect(func(): display(is_visible_in_tree()))
	display(is_visible_in_tree())

func clock(rig):
	var dial=rig.mount(self,Vector3(11.947,1.784,5.13),-PI*.5)
	var shell=Factory.new(); shell.timepiece(); shell.attach(dial,"ShiftClock")
	for i in 4:
		var at=Vector3(0,.133,.066).rotated(Vector3.FORWARD,i*PI*.5)
		rig.print_on(dial,at,["12","3","6","9"][i],.047,rig.INK).font=Index
	for i in 2:
		var hand=rig.mount(dial,Vector3.BACK*(.071+i*.006)); hands.append(hand)
		rig.plate(hand,Vector3.UP*(.044 if i==0 else .072),Vector3(.019 if i==0 else .011,.129 if i==0 else .186,.004),rig.INK)

func spot(parent: Node3D,at: Vector3,tint: Color,spread: float,reach: float) -> SpotLight3D:
	var lamp=SpotLight3D.new(); parent.add_child(lamp)
	lamp.position=at; lamp.rotation.x=-PI*.5
	lamp.light_color=tint; lamp.light_specular=.26
	lamp.spot_angle=spread; lamp.spot_angle_attenuation=1.28
	lamp.spot_range=reach; lamp.spot_attenuation=.66
	lamp.light_bake_mode=Light3D.BAKE_DISABLED
	lamp.distance_fade_enabled=true; lamp.distance_fade_begin=12.; lamp.distance_fade_length=4.
	return lamp

func lighting(rig):
	var head=rig.mount(self,Vector3(5.185,2.488,3.94),PI*.5)
	var case=Factory.new(); case.strip_light(); case.attach(head,"WorkFluorescent")
	var tube=CylinderMesh.new(); tube.height=.97; tube.top_radius=.016; tube.bottom_radius=.016; tube.radial_segments=16
	diffuser=StandardMaterial3D.new()
	diffuser.albedo_color=Color("dbe5d3"); diffuser.emission_enabled=true; diffuser.emission=Color("f6f2d7")
	for side in [-1,1]:
		var strip=MeshInstance3D.new(); strip.mesh=tube; strip.material_override=diffuser
		strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(strip); strip.rotation.z=PI*.5; strip.position=Vector3(0,-.046,side*.043)
	work=spot(head,Vector3(0,-.109,0),Color("fff2db"),62.,2.72)
	work.shadow_bias=.023; work.shadow_normal_bias=.42; work.shadow_opacity=.71
	work.distance_fade_shadow=7.
	# B01's side passage is the only safe route back after the door shuts.
	# Keep both the warning on 06 and the actual opening easy to identify.
	for side in [-1,1]:
		var lintel=rig.mount(self,Vector3(8.7,2.318,1.97+side*.093),0. if side>0 else PI)
		var plate=Factory.new(); plate.side_passage(); plate.attach(lintel,"Pharmacy")
		rig.print_on(lintel,Vector3(0,0,.023),"药 房    /    侧 门",.128)
	landing=spot(self,Vector3(8.7,2.115,1.97),Color("c3eadf"),64.,2.49)

func isolation(panel: MeshInstance3D,shutter: Node3D,width: float):
	var shell=Factory.new(); shell.pressure_door(width); shell.attach(shutter,"PressureDoor")
	var paint=StandardMaterial3D.new()
	Factory.coat(paint,Factory.ZINC)
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.uv1_scale=Vector3.ONE*1.19
	paint.metallic=.09; paint.roughness=.59
	paint.albedo_color=Color(1.21,1.23,1.18)
	finish(panel,paint)

func sync(f: Dictionary,s: Dictionary):
	if not is_instance_valid(table): return
	if bay and is_visible_in_tree(): bay.follow(get_process_delta_time())
	var tick=int(chapter.public.total_time)
	if second!=tick or shift!=f.event:
		second=tick; shift=f.event
		var now=Timekeeper.minutes(chapter.public)
		if now!=minute:
			minute=now
			hands[0].rotation.z=-TAU*(minute%720)/720.
			hands[1].rotation.z=-TAU*(minute%60)/60.
	var active=f.event=="D3-02" and not s.get("kit",false)
	var donated=f.world.get("hospital_visit",{}).get("donated",false)
	var day=int(chapter.public.day)
	var flags=4*day+int(active)+2*int(donated)
	if flags!=phase:
		phase=flags
		counter.set_shader_parameter("has_kit",active)
		counter.set_shader_parameter("has_linen",donated)
		var power=1.0 if day<=3 else .35 if day<=5 else .06
		diffuser.emission_energy_multiplier=power
		work.light_energy=1.08*power
		landing.light_energy=.53*power
		if bay: bay.reading.light_energy=.76*power
	var shadow=supported_shadows and chapter.game.neighborhood_shadows!=2 and day<=3
	if work.shadow_enabled!=shadow: work.shadow_enabled=shadow
