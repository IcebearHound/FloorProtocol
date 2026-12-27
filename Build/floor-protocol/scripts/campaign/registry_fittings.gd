extends RefCounted
## A04 as built: tiled return facing the park, open south porch and
## the small passage inside. Work coordinates remain the survey's originals.
const Job=preload("res://scripts/campaign/registry_job.gd")
const Case=preload("res://scripts/campaign/sealed_file.gd")
const DIR="res://assets/cast_detail/registry/"
const BED=.837
const CENTER=BED+.097
const BRICK=Vector3(14.91,0,20.4901)
const DOOR=Vector3(23.795,2.971,33.691)

static func casting(parent: Node3D,key: String,at: Vector3,yaw: float,limit: float) -> MeshInstance3D:
	var node=MeshInstance3D.new()
	node.name=key.capitalize()
	node.mesh=load(DIR+key+".res")
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end=limit
	node.visibility_range_end_margin=2.
	parent.add_child(node)
	node.global_transform=Transform3D(Basis(Vector3.UP,yaw),at)
	return node

static func envelope(c,house: Node3D,front: Node3D):
	# Apply to the surveyed shell only. Several other buildings use the
	# same original image on very different UVs and at different scales.
	var shell=house.get_node_or_null("Casa") as MeshInstance3D
	if not shell or not shell.mesh or shell.mesh.get_surface_count()<10: return
	var brick=ShaderMaterial.new()
	brick.shader=preload("res://shaders/kiln_wall.gdshader")
	brick.set_shader_parameter("origin",c.ORIGIN)
	brick.set_shader_parameter("clay",load(DIR+"clay.res"))
	brick.set_shader_parameter("pointing",load(DIR+"mortar.res"))
	brick.set_shader_parameter("streak",preload("res://assets/fieldwork/rain_limewash.png"))
	brick.set_shader_parameter("wetness",c.map.get_meta("wall_wet",0.))
	shell.set_surface_override_material(2,brick)
	c.map.set_meta("kiln_wall",brick)
	# Moulded sides of the five posts. The tiled landing and its ramp
	# are independent surfaces, not part of the jamb.
	var timber=StandardMaterial3D.new()
	timber.albedo_texture=preload("res://scripts/campaign/residential_mesh.gd").OAK
	timber.albedo_color=Color(1.21,1.28,1.42)
	timber.uv1_triplanar=true
	timber.uv1_scale=Vector3(2.33,.53,2.33)
	timber.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	timber.roughness=.79
	var grain=preload("res://scripts/campaign/surface_finish.gd")
	grain.relief(timber,grain.OAK,.41)
	shell.set_surface_override_material(9,timber)
	for key in ["Lampara1","Lampara1_001"]:
		var old=house.get_node_or_null(key) as MeshInstance3D
		if not old: continue
		var mount=(old.global_transform*old.get_aabb()).get_center()
		mount.z=c.ORIGIN.z+DOOR.z
		old.hide()
		var lamp=casting(front,"lamp",mount,0.,31.)
		var pool=OmniLight3D.new()
		pool.light_color=Color("ffc285")
		pool.light_energy=.524; pool.omni_range=1.94; pool.omni_attenuation=1.08
		pool.position=Vector3(0,-.133,.307)
		pool.distance_fade_enabled=true; pool.distance_fade_begin=13.; pool.distance_fade_length=4.
		lamp.add_child(pool)

static func open_shop(c):
	var house=c.map.get_node_or_null("Buildings/A04")
	if not is_instance_valid(house) or house.has_node("Darkroom"): return
	var front=Node3D.new()
	front.name="Darkroom"; house.add_child(front)
	front.global_transform=Transform3D(Basis.IDENTITY,c.ORIGIN)
	envelope(c,house,front)
	casting(front,"front",c.ORIGIN+BRICK,PI,76.)
	casting(front,"alley",c.ORIGIN+Vector3(-5.024,0,BRICK.z),-PI*.5,47.)
	casting(front,"marquee",c.ORIGIN+DOOR,0.,32.)
	# The contact used to end flush with the collision capsule. A player
	# looking at the center of his chest could hit the body before the Area.
	var keeper=c.targets.get(Job.KEEP)
	if keeper:
		for collider in keeper.get_children():
			if collider is CollisionShape3D and collider.shape is BoxShape3D:
				collider.shape=collider.shape.duplicate()
				collider.shape.size=Vector3(.69,1.14,.72)
				collider.position.y-=.12
	# A decorative closed leaf used to be walk-through. Pivot into the
	# east jamb; the west side of the passage is the walkable approach.
	var door=house.get_node_or_null("Puerta") as MeshInstance3D
	if door:
		var hinge=(door.global_transform*door.get_aabb()).get_center()+Vector3.RIGHT*.478
		var swing=Basis(Vector3.UP,-PI*.527)
		door.global_transform=Transform3D(swing*door.global_basis,hinge+swing*(door.global_position-hinge))
	# A backed curtain pierced a solid 20 cm brick wall.
	var curtain=house.get_node_or_null("Cortina") as MeshInstance3D
	if curtain: curtain.global_position+=Vector3.BACK*.915

static func glass(parent: Node3D) -> MeshInstance3D:
	var lamp=MeshInstance3D.new()
	lamp.name="SafeGlass"
	var cylinder=CylinderMesh.new()
	cylinder.top_radius=.059; cylinder.bottom_radius=.059
	cylinder.height=.17; cylinder.radial_segments=20
	lamp.mesh=cylinder
	lamp.position=Vector3(-.353,1.223,-.193)
	var color=StandardMaterial3D.new()
	color.albedo_color=Color("c23419")
	color.roughness=.195
	color.emission_enabled=true; color.emission=Color("ff3f18")
	color.emission_energy_multiplier=.54
	lamp.material_override=color
	lamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.visibility_range_end=18.
	parent.add_child(lamp)
	var glow=OmniLight3D.new()
	glow.name="DarkroomLight"; glow.light_color=Color("ff652f")
	glow.omni_range=1.48; glow.light_energy=.48
	glow.distance_fade_enabled=true; glow.distance_fade_begin=9.; glow.distance_fade_length=2.5
	lamp.add_child(glow)
	return lamp

static func station(holder: Node3D,inside: bool) -> MeshInstance3D:
	holder.visible=true
	var area=holder.get_node("Action")
	# Stay off the baked curve across the porch (z=34.9-35.2). Mount
	# under the right lamp against the brick, not in the passing lane.
	var origin=holder.global_position+(Vector3.DOWN*.04 if inside else Vector3(.215,-.04,-1.175))
	area.global_position=origin+Vector3.UP*CENTER
	holder.get_node("Prop").hide()
	for marker in holder.find_children("*","Label3D",true,false): marker.hide()
	if holder.has_node("ReceivingTray"): holder.get_node("ReceivingTray").hide()
	var desk=casting(holder,"exposure" if inside else "reception",origin,0.,29.)
	desk.name="Cabinet"
	var base=StaticBody3D.new()
	base.name="Joinery"; base.collision_layer=1; base.collision_mask=0
	var block=CollisionShape3D.new()
	block.shape=BoxShape3D.new()
	block.shape.size=Vector3(.824,.781,.541)
	block.position=Vector3(0,.391,0)
	base.add_child(block)
	desk.add_child(base)
	var case_node=Case.make()
	case_node.position=Vector3.UP*CENTER
	desk.add_child(case_node)
	case_node.hide()
	if inside: glass(desk)
	return desk

static func sync(c,holder: Node3D,inside: bool):
	var desk=holder.get_node_or_null("Cabinet")
	if not desk: desk=station(holder,inside)
	var book=Job.state(c.public)
	var step=int(book.get("step",-1))
	var last=int(holder.get_meta("archive_step",-2))
	if last==step and holder.get_meta("archive_open",false)==Job.open(c.public): return
	holder.set_meta("archive_step",step)
	holder.set_meta("archive_open",Job.open(c.public))
	var packet=desk.get_node("Roll07")
	packet.visible=(step!=1) if inside else (step==2)
	var area=holder.get_node("Action")
	var active=Job.open(c.public) and ((step in [0,2]) if inside else step==1)
	area.collision_layer=4 if active else 0
	area.set_meta("title",("第二只 07 号箱" if step==2 else "封存档案箱") if inside else "底片交接桌")
	if inside:
		var on=step==2
		var lamp=desk.get_node("SafeGlass")
		lamp.material_override.emission_energy_multiplier=2.48 if on else .54
		lamp.get_node("DarkroomLight").light_energy=1.68 if on else .48
	if last<0 or last>=step: return
	if (inside and step==1) or (not inside and step==2):
		var actor=c.game.players.get(int(book.get("actor",0)))
		if actor: actor.avatar.play_action("interact",.65)
		c.game.sound.spatial("cloth" if inside else "work",area.global_position,-18.)
	if step==2:
		packet.position.y=CENTER+.075
		var tween=desk.create_tween()
		tween.tween_property(packet,"position:y",CENTER,.19).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		if inside:
			# The listener is facing away. A second thud comes from the room.
			tween.tween_interval(.44)
			tween.tween_callback(func():
				if is_instance_valid(c.game) and is_instance_valid(area) and area.is_inside_tree():
					c.game.sound.spatial("switch",area.global_position,-13.))
