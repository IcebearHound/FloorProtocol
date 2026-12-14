extends Node3D
## The baker holds the day's stock by the cord, not at the interaction ray.
## Follow the animated wrist but let the sack hang vertically under gravity.
const Staff=preload("res://scripts/staff_avatar.gd")
const Meals=preload("res://scripts/campaign/counter_meals.gd")
const Paper=preload("res://scripts/campaign/prop_surface.gd")
var available=false
var baker
var wrist=-1
var rest_yaw=0.
var customer: Node3D
var turning=false

func setup(c):
	hide()
	process_priority=120
	customer=c.game.local_player
	var shop=c.map.get_node(c.civic_view.SPEAKERS.diner_service)
	for actor in shop.get_children():
		if actor.get_script()!=Staff or not actor.skeleton: continue
		baker=actor
		rest_yaw=baker.global_rotation.y
		for i in baker.skeleton.get_bone_count():
			if Staff.Motion.tag(baker.skeleton.get_bone_name(i))=="right_hand":
				wrist=i
				break
		break
	build()

func build():
	var kraft=Paper.new()
	var sand=Color("d2a062")
	var fold=Color("a76a39")
	var ink=Color("8b3223")
	# Folded gussets, rolled rim, a printed stripe and two twine loops.
	kraft.slab([Vector2(-131,-74),Vector2(131,-74),Vector2(131,74),Vector2(-131,74)],-397,-389,fold)
	for sign_x in [-1,1]:
		for sign_z in [-1,1]:
			kraft.strip(Vector2(119*sign_x,0),Vector2(131*sign_x,sign_z*74),4,-395,-178,fold)
	for z in [-74,74]:
		kraft.strip(Vector2(-132,z),Vector2(132,z),5,-396,-177,sand)
		kraft.strip(Vector2(-132,z),Vector2(132,z),8,-188,-176,fold)
		kraft.strip(Vector2(-132,z),Vector2(132,z),6,-376,-346,ink)
		var offset=signf(z)*5
		for side in [-1,1]:
			var a=Vector3(side*76,-205,z+offset)
			var b=Vector3(side*36,-52,0)
			var delta=b-a
			for axis in [Vector3.RIGHT,Vector3.BACK]:
				var e=axis*4
				var n=delta.cross(e)
				for d in [-1,1]:
					kraft.face(a-e,a+e,b-e,n*d,fold)
					kraft.face(a+e,b+e,b-e,n*d,fold)
		for i in 4:
			var x=(i-1.5)*19
			kraft.strip(Vector2(x-7,z+offset),Vector2(x+7,z+offset),2,-309+i*8,-268+i*8,ink)
	kraft.strip(Vector2(-39,0),Vector2(39,0),11,-58,-47,fold)
	var mesh=MeshInstance3D.new()
	mesh.mesh=kraft.finish()
	add_child(mesh)
	for side in [-1,1]:
		var loaf=Meals.serve("bread")
		add_child(loaf)
		loaf.position=Vector3(.065*side,-.192+side*.016,0)
		loaf.rotation=Vector3(1.35,0,side*1.16)
		loaf.scale=Vector3(1.18,1.,.94)

func _process(delta: float):
	if not is_instance_valid(baker) or wrist<0 or not is_instance_valid(customer): return
	var offset=customer.global_position-baker.global_position
	var near=offset.length_squared()<14. and absf(offset.y)<1.
	if not baker.dialogue_active and ((near and available) or turning):
		var yaw=atan2(offset.x,offset.z) if available and near else rest_yaw
		baker.global_rotation.y=rotate_toward(baker.global_rotation.y,yaw,delta*4.)
		turning=(available and near) or absf(angle_difference(baker.global_rotation.y,rest_yaw))>.001
	visible=available and offset.length_squared()<900. and baker.is_visible_in_tree()
	if not visible: return
	var palm=baker.skeleton.get_bone_global_pose(wrist).origin
	global_transform=Transform3D(Basis(Vector3.UP,baker.global_rotation.y),baker.skeleton.to_global(palm))
	translate_object_local(Vector3(0,-.074,.036))

func _exit_tree():
	if turning and is_instance_valid(baker) and baker.is_inside_tree() and not baker.dialogue_active:
		baker.global_rotation.y=rest_yaw
