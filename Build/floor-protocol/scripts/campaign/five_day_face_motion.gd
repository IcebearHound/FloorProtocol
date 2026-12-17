extends Node3D
## Detailed faces deform their own eyelids and lips. Other
## visitors retain the original tracked lip geometry.
var detailed_face: MeshInstance3D
@export var expression="smile"
@export var amount=0.0
var avatar_ref: WeakRef
var lip: MeshInstance3D
var mouth: MeshInstance3D
var clock=0.0
var last_amount=-1.0
var mesh_expression=""
var head_bone=-1
const MOUTH_HEIGHT={"cast/psx/Character_29_Female":.027,"cast/psx/Character_23_Female_Doctor":.020,"cast/psx/Character_07":.025,"cast/psx/Character_03":.029,"cast/psx/Character_04":.031,"cast/psx/Character_30":.035}
var mouth_offset=Vector3(0,.027,.16)
var rest_head_basis=Basis.IDENTITY
func bind(avatar):
	avatar_ref=weakref(avatar)
	detailed_face=avatar.detailed_face
	if detailed_face:
		lip.hide(); mouth.hide()
		for i in avatar.skeleton.get_bone_count():
			if avatar.Motion.tag(avatar.skeleton.get_bone_name(i))=="head":
				head_bone=i; break
		follow_lips(avatar)
		return
	mouth_offset.y=MOUTH_HEIGHT.get(avatar.appearance,.027)
	if avatar.skeleton:
		for i in avatar.skeleton.get_bone_count():
			if preload("res://scripts/actor_motion.gd").tag(avatar.skeleton.get_bone_name(i))=="head": head_bone=i; break
		if head_bone>=0:
			var joint=avatar.skeleton.global_transform*avatar.skeleton.get_bone_global_pose(head_bone)
			rest_head_basis=avatar.global_basis.orthonormalized().inverse()*joint.basis.orthonormalized()
			# Find the actual face surface from skinned vertices; the source heads
			# have different depths and bone origins. No universal +9cm anchor.
			var front=-INF; var inverse=avatar.global_basis.orthonormalized().inverse()
			for mesh in avatar.model.find_children("*","MeshInstance3D",true,false):
				if not mesh.mesh: continue
				var rig=mesh.get_node_or_null(mesh.skeleton) if mesh.skin else null
				for surface in mesh.mesh.get_surface_count():
					var arrays=mesh.mesh.surface_get_arrays(surface); var vertices=arrays[Mesh.ARRAY_VERTEX]; var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
					var projected=[]
					for index in vertices.size():
						var at=mesh.global_transform*vertices[index]
						if rig is Skeleton3D and bones!=null and weights!=null:
							var posed=Vector3.ZERO; var influences=bones.size()/vertices.size()
							for influence in influences:
								var bind_index=int(bones[index*influences+influence]); var weight=float(weights[index*influences+influence])
								if weight<=0: continue
								var bone=mesh.skin.get_bind_bone(bind_index)
								if bone<0: bone=rig.find_bone(mesh.skin.get_bind_name(bind_index))
								if bone>=0: posed+=(rig.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(bind_index)*vertices[index])*weight
							at=rig.global_transform*posed
						var relative=inverse*(at-joint.origin)
						projected.append(relative)
					var indices=arrays[Mesh.ARRAY_INDEX]; var total=indices.size() if indices!=null and not indices.is_empty() else vertices.size()
					for triangle in range(0,total-2,3):
						var a=int(indices[triangle]) if indices!=null and not indices.is_empty() else triangle
						var b=int(indices[triangle+1]) if indices!=null and not indices.is_empty() else triangle+1
						var d=int(indices[triangle+2]) if indices!=null and not indices.is_empty() else triangle+2
						var hit=Geometry3D.segment_intersects_triangle(Vector3(0,mouth_offset.y,1),Vector3(0,mouth_offset.y,-1),projected[a],projected[b],projected[d])
						if hit!=null: front=maxf(front,hit.z)
			if is_finite(front): mouth_offset.z=clampf(front+.006,.045,.23)
func _ready():
	lip=MeshInstance3D.new(); lip.name="OriginalLips"; add_child(lip)
	var material=StandardMaterial3D.new(); material.albedo_color=Color("775451"); material.roughness=.85; material.cull_mode=BaseMaterial3D.CULL_DISABLED; lip.material_override=material
	mouth=MeshInstance3D.new(); mouth.name="MouthCavity"; add_child(mouth); mouth.mesh=SphereMesh.new(); mouth.mesh.radius=.029; mouth.mesh.height=.058; mouth.mesh.radial_segments=12; mouth.mesh.rings=4
	var dark=StandardMaterial3D.new(); dark.albedo_color=Color("302329"); dark.roughness=1; mouth.material_override=dark; mouth.position.z=-.001
func shape(value: float):
	if is_instance_valid(detailed_face):
		detailed_face.set_instance_shader_parameter("expression",value if expression=="smile" else -value)
		return
	if mesh_expression!=expression:
		lip.mesh=preload("res://scripts/prepared_interactions.gd").expression(expression)
		mesh_expression=expression; last_amount=-1.0
	if is_equal_approx(value,last_amount): return
	last_amount=value; lip.set_blend_shape_value(0,value)
	var width=.027+.005*value; var gap=.001 if expression=="smile" else .008*value
	mouth.scale=Vector3(width/.029,maxf(.015,gap/.029),.15); mouth.visible=expression!="smile" and value>.12
func _exit_tree():
	if is_instance_valid(detailed_face): detailed_face.set_instance_shader_parameter("expression",0.)

func follow_lips(avatar):
	if head_bone<0 or not detailed_face.mesh.has_meta("lip_socket"): return
	top_level=true
	var joint=avatar.skeleton.global_transform*avatar.skeleton.get_bone_global_pose(head_bone)
	global_transform=joint*detailed_face.mesh.get_meta("lip_socket")

func _process(delta: float):
	clock+=delta
	var avatar=avatar_ref.get_ref() if avatar_ref else null
	if avatar and is_instance_valid(detailed_face):
		follow_lips(avatar)
	elif avatar:
		top_level=true; var at=avatar.global_position+Vector3(0,1.64,.105)
		var basis=avatar.global_basis.orthonormalized()
		if avatar.skeleton and head_bone>=0:
			var joint=avatar.skeleton.global_transform*avatar.skeleton.get_bone_global_pose(head_bone)
			basis=joint.basis.orthonormalized()*rest_head_basis.inverse()
			at=joint.origin+basis*mouth_offset
		global_transform=Transform3D(basis,at)
	var value=clampf(amount if amount>0 else (smoothstep(0,1,minf(1,clock/1.2)) if expression=="smile" else .5+.5*sin(clock*2.6)),0,1)
	shape(value)
