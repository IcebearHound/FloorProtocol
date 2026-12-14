extends RefCounted
const Library=preload("res://scripts/asset_library.gd")
## The source camera lens faces -Y, not Godot's conventional -Z. Keep its
## bracket aligned with its support and rotate only the head toward the subject.
static func orient(root: Node3D,model: Node3D,subject: Vector3,normal: Vector3):
	# Local +Y enters the mounting surface; the bracket extends along -Y.
	var up=-normal.normalized()
	var forward=(subject-root.global_position).slide(up).normalized()
	if forward.length_squared()<.001: forward=Vector3.DOWN.slide(up).normalized()
	if forward.length_squared()<.001: forward=Vector3.BACK.slide(up).normalized()
	root.global_basis=Basis(up.cross(forward).normalized(),up,forward)
	model.rotation.x=-PI/2
	# Vendor mounting disk's back is 2.575 mm below its origin.
	model.position.y=.002575
static func build(parent: Node3D,mount: Vector3,subject: Vector3,normal: Vector3=Vector3.DOWN) -> Node3D:
	var root=Node3D.new(); root.name="InstalledCCTV"; parent.add_child(root); root.position=mount
	var model=Library.new().instantiate("home/cctv"); root.add_child(model)
	root.set_meta("asset_source","home/cctv")
	preload("res://scripts/campaign/patrol_lens.gd").fit(model)
	aim(root,subject,normal)
	if parent.has_meta("device_fittings_revision"):
		# The permanent socket already supplies these exact vendor parts.
		# Clear only their mesh, preserving the nested head/lens transforms.
		for node in model.find_children("*","MeshInstance3D",true,false):
			if "assembled" in str(node.name) or "stick" in str(node.name): node.mesh=null
	return root
static func aim(root: Node3D,subject: Vector3,normal: Vector3):
	var model=root.get_child(0)
	orient(root,model,subject,normal)
	var head: MeshInstance3D
	var lens: MeshInstance3D
	for node in model.find_children("*","MeshInstance3D",true,false):
		if "lens" in str(node.name): lens=node
		elif "rectangular" in str(node.name) and "assembled" not in str(node.name) and "stick" not in str(node.name): head=node
	if is_instance_valid(head) and is_instance_valid(lens):
		# Source hierarchy includes a 180 degree Y rotation. Its local right axis
		# therefore points opposite the mounting frame's right axis.
		for iteration in range(3):
			var direction=(subject-lens.global_position).normalized()
			var forward=(lens.global_basis*Vector3.UP).normalized()
			var axis=head.global_basis.x.normalized()
			head.rotate_object_local(Vector3.RIGHT,forward.signed_angle_to(direction,axis))
		root.set_meta("lens_path",root.get_path_to(lens))

static func align_lens(cam: Camera3D,housing: Node3D,subject: Vector3):
	# Preview and recordings must both look out from the lens, never from
	# inside the wall plate, the overhang or the first-person equipment.
	cam.cull_mask=5; cam.near=.015
	cam.global_position=lens_position(housing)
	cam.look_at(subject)
	cam.global_position-=cam.global_basis.z*.012

static func build_base(parent: Node3D,mount: Vector3,subject: Vector3,normal: Vector3=Vector3.DOWN) -> Node3D:
	var root=Node3D.new(); parent.add_child(root); root.position=mount
	var model=Library.new().instantiate("home/cctv_base"); root.add_child(model)
	orient(root,model,subject,normal)
	root.set_meta("asset_source","home/cctv_base")
	return root
static func lens_position(root: Node3D) -> Vector3:
	var lens=root.get_node_or_null(root.get_meta("lens_path",NodePath(""))) as Node3D
	return lens.global_position if lens else root.global_position
