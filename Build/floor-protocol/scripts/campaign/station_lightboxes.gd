extends "res://scripts/campaign/casting_surface.gd"
## B10's commercial cases belong to the tiled concourse wall. The opposing
## glass, moving train, public guides and the handset triptych are separate.
const NEIGHBOURS=preload("res://assets/fieldwork/huaiyin_neighbours.png")
const WALL=-70.185
const TUBE=11

# A local optical detail like the missing swallow. No event flag, timer,
# multiplayer state, input target or per-frame work on the street.
class Reel:
	var pier: MeshInstance3D
	var flat: MeshInstance3D
	var crossing=0.
	var steps=0.
	var indoors=false

	func watching(c,eye: Camera3D,board: MeshInstance3D) -> bool:
		var offset=board.global_position-eye.global_position
		if offset.length_squared()>100. or offset.z<.08: return false
		if -eye.global_basis.z.dot(offset.normalized())<.78 or not eye.is_position_in_frustum(board.global_position): return false
		return c.game.clear_line(eye.global_position,board.global_position+Vector3.FORWARD*.03)

	func watch(c,dt: float):
		if dt<=0. or c.game.ui_block or not is_instance_valid(c.game.local_player): return
		var eye: Camera3D=c.game.local_player.camera
		if not eye.current or not pier.is_visible_in_tree(): return
		var delta=minf(dt,.1)
		if crossing<7. and watching(c,eye,pier):
			crossing=minf(crossing+delta,7.)
			pier.material_override.set_shader_parameter("elapsed",crossing)
		elif crossing>0. and eye.global_position.distance_squared_to(pier.global_position)>196. and behind(eye,pier):
			crossing=0.
			pier.material_override.set_shader_parameter("elapsed",0.)
		if steps<7. and watching(c,eye,flat):
			steps=minf(steps+delta,7.)
			flat.material_override.set_shader_parameter("elapsed",steps)
		# The wet prints move in plain sight. The folded umbrella only
		# crosses the room once the whole print is behind the resident.
		if not indoors and steps>1.4 and behind(eye,flat):
			indoors=true
			flat.material_override.set_shader_parameter("indoors",true)

	func behind(eye: Camera3D,board: MeshInstance3D) -> bool:
		# Project the actual half-extents onto the viewing axis. A person
		# standing close to the bench can still turn fully away, whereas
		# glancing along the wall must not swap a visible corner.
		var back=eye.global_basis.z
		var local=board.global_basis.transposed()*back
		var extent=Vector2(absf(local.x),absf(local.y)).dot(board.mesh.size)*.5
		return back.dot(board.global_position-eye.global_position)>extent+.02

static func install(host,station: Node3D) -> Reel:
	var bank=Node3D.new()
	bank.name="ConcourseLightboxes"
	host.add_child(bank)
	var frames=new()
	var reel=Reel.new()
	# Stay under the batch monitor and clear of the earlier grille drop.
	reel.pier=frames.frame(host,bank,"WeekendFerry",Vector3(26.34,host.FLOOR+2.056,-70.36),Vector2(2.94,1.47),Color("b8ecff"))
	var sea=ShaderMaterial.new()
	sea.shader=preload("res://shaders/station_ferry.gdshader")
	sea.set_shader_parameter("print_stock",preload("res://assets/fieldwork/huaiyin_ferry.png"))
	reel.pier.material_override=sea
	# Reuse three actual boxed print bays, including when the old gallery
	# has been baked. Keep the two birds and the falling telephone intact.
	for i in [8,6,2]:
		var source=station.get_node("Poster_%02d"%i)
		var bounds=(host.global_transform.affine_inverse()*source.global_transform)*source.mesh.get_aabb()
		var at=bounds.get_center()
		at.z=bounds.position.z-.164
		if i==6:
			at.x+=1.14
			reel.flat=frames.frame(host,bank,"ComingHome",at,Vector2(3.23,1.615),Color("ffca8f"))
			var home=ShaderMaterial.new()
			home.shader=preload("res://shaders/station_home.gdshader")
			home.set_shader_parameter("daylight",preload("res://assets/fieldwork/huaiyin_daylight.png"))
			home.set_shader_parameter("homecoming",preload("res://assets/fieldwork/huaiyin_homecoming.png"))
			reel.flat.material_override=home
		else:
			var soda=i==8
			var sheet=frames.frame(host,bank,"OrangeSoda" if soda else "Kettle",at,Vector2(1.,1.5),Color("ffb163") if soda else Color("ffefce"))
			var print_ink=StandardMaterial3D.new()
			print_ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			print_ink.albedo_texture=NEIGHBOURS
			print_ink.albedo_color=Color("f9f4e7")
			print_ink.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			print_ink.uv1_scale=Vector3(.494,.992,1.)
			print_ink.uv1_offset=Vector3(.003 if soda else .503,.004,0)
			sheet.material_override=print_ink
	frames.attach(bank,"WallCases")
	return reel

func surface(finish: int) -> StandardMaterial3D:
	if finish!=TUBE: return super.surface(finish)
	var bulb=super.surface(PAINT)
	bulb.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return bulb

func frame(host,bank: Node3D,key: String,at: Vector3,size: Vector2,spill: Color) -> MeshInstance3D:
	var depth=WALL-at.z
	var w=size.x
	var h=size.y
	pose=Transform3D(Basis(Vector3.UP,PI),at)
	# Box out to the tiles, not just to the old lithograph. A stepped
	# enamel hood, dark gasket, two inset tubes and captive fasteners.
	box(Vector3(0,0,-depth*.5),Vector3(w+.072,h+.072,depth+.008),Color("26423e"),IRON)
	casting(Vector3(0,0,-.031),Vector3(w+.134,h+.134,.123),.047,ZINC,Color("b7cac2"))
	box(Vector3(0,0,.033),Vector3(w+.067,h+.067,.021),INK)
	for side in [-1,1]:
		box(Vector3(0,side*(h*.5+.011),.046),Vector3(w+.028,.014,.009),Color("fff1cb"),TUBE)
		box(Vector3(side*(w*.5+.015),0,.045),Vector3(.009,h,.01),LIGHT,ZINC)
		for x in [-1.,1.]:
			stud(Vector3(x*(w*.5+.041),side*(h*.5+.034),.031),.59)
		for i in 6:
			box(Vector3(side*(w*.5+.067),h*.5-.137-i*.034,-.032),Vector3(.004,.014,.073),INK)
	var board=MeshInstance3D.new()
	board.name=key; board.mesh=QuadMesh.new(); board.mesh.size=size
	bank.add_child(board); board.transform=pose.translated_local(Vector3.BACK*.045)
	board.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb=host.light(bank,at+Vector3.FORWARD*.51,spill,.63 if w>2. else .32,2.89 if w>2. else 1.98)
	bulb.light_specular=.29
	bulb.distance_fade_enabled=true; bulb.distance_fade_begin=16.; bulb.distance_fade_length=6.
	return board
