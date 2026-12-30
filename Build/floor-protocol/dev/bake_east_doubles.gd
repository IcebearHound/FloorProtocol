extends SceneTree
## Generate the running doubles from the same dressed actors and 100STYLE
## takes as the live street. See cast/README.md for regeneration and review.
const Crowd=preload("res://scripts/campaign/east_arrivals.gd")
const Runner=preload("res://scripts/campaign/east_double.gd")
const Avatar=preload("res://scripts/staff_avatar.gd")
const Suit=preload("res://dev/cast/distance_suit.gd")
var triangles_in=0
var triangles_out=0

func _initialize(): call_deferred("dress")

func own(node: Node,holder: Node):
	node.scene_file_path=""
	node.owner=holder
	for child in node.get_children(): own(child,holder)

func size_of(mesh: ArrayMesh) -> int:
	var indices=0
	for i in mesh.get_surface_count():
		var n=mesh.surface_get_array_index_len(i)
		indices+=n if n>0 else mesh.surface_get_array_len(i)
	return indices/3

func prepare(row: Array) -> PackedScene:
	var actor=Avatar.new()
	root.add_child(actor)
	actor.build_double(Crowd.Street.CAST+row[0])
	if not actor.detailed_face: actor.install_detail(true)
	var face=actor.detailed_face
	if not face: actor.free(); return null
	var outfit=Suit.compact(face.mesh)
	if not outfit: actor.free(); return null
	triangles_in+=size_of(face.mesh)
	triangles_out+=size_of(outfit)
	face.mesh=outfit
	face.skin=face.skin.duplicate()
	actor.scale=Vector3.ONE*row[2]
	var names=row[1].fit(actor,row[3])
	var runner=Runner.new()
	runner.name="Distant_"+row[0]
	runner.transform=actor.transform
	runner.run_metres=actor.run_metres
	runner.detailed_face=face
	runner.animation=actor.animation
	runner.skeleton=actor.skeleton
	if row[1]==Crowd.Street.VEER:
		runner.glance.assign([names.Spine,names.Neck,names.Head])
	# Keep the fitted transform, rest skeleton, motion clip and Skin. Do not
	# reference the original FBX scene or the multi-action animation player.
	if actor.native_player: actor.native_player.free()
	for node in [actor.model,actor.animation]:
		actor.remove_child(node)
		runner.add_child(node)
		own(node,runner)
	actor.free()
	var scene=PackedScene.new()
	var error=scene.pack(runner)
	runner.free()
	return scene if error==OK else null

func dress():
	var dir=Crowd.DRESS
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))!=OK:
		push_error("Cannot open "+dir)
		quit(1)
		return
	var count=0
	for row in Crowd.GROUPS:
		var path=Crowd.costume(row[0])
		var scene=prepare(row)
		if not scene or ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Failed to dress "+row[0])
			quit(1)
			return
		count+=1
		print("DRESSED ",row[0]," stride=",count," triangles=",triangles_out)
		await process_frame
	print("EAST_DOUBLES ",count," triangles=",triangles_in,"->",triangles_out)
	quit()
