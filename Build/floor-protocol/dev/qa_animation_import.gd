extends SceneTree

# A successful import isn't enough: the player can exist with an empty library.
# Inspect the native scenes before avatar motion and material overrides run.
const CAST_ROOT="res://assets/library/cast/"
const SUITS="radiation/Radiation Workers – Retro PSX Character Pack/"
const CAST={
	"wrapper/MonsterPSX":[6,1,"MonsterPSX_Rig|Attack_Lunge"],
	"watcher/The Watcher of the Hollow Eye/The Watcher of the Hollow Eye":[1,5,"all"],
	SUITS+"heavy radiation suit":[6,3,"run Heavy hazmat suit anim"],
	SUITS+"light hazmat suit":[5,4,"jump Light radiation suit"]
}
var failures=[]
var sampled=0

func _initialize(): call_deferred("run")

func require(ok: bool,what: String):
	if not ok:
		failures.append(what)
		push_error(what)

func pose(scene: Node):
	var transforms=[]
	for child in scene.find_children("*","Node3D",true,false):
		transforms.append(child.transform)
		if child is Skeleton3D:
			for i in child.get_bone_count(): transforms.append(child.get_bone_pose(i))
	return transforms

func probe(path: String,clip: String,clips: int=0,surfaces: int=0):
	var packed=load(path) as PackedScene
	if not packed:
		require(false,path+" not loadable")
		return
	var scene=packed.instantiate()
	var node_name="Motion" if clip.begins_with("motion/") else "AnimationPlayer"
	var player=scene.find_child(node_name,true,false) as AnimationPlayer
	if not player or not player.has_animation(clip):
		require(false,path+" missing "+clip)
		scene.free()
		return
	if clips:
		require(player.get_animation_list().size()==clips,path+" incomplete animation library")
		var textured=0
		for mesh in scene.find_children("*","MeshInstance3D",true,false):
			if not mesh.mesh: continue
			for i in mesh.mesh.get_surface_count():
				var material=mesh.get_active_material(i)
				if material is BaseMaterial3D and material.albedo_texture: textured+=1
		require(textured==surfaces,path+" textured surfaces %d/%d"%[textured,surfaces])
	root.add_child(scene)
	# The NPC may upgrade its baked player in _ready. Check both versions.
	if not player.is_inside_tree():
		player=scene.find_child(node_name,true,false) as AnimationPlayer
		if not player or not player.has_animation(clip):
			require(false,path+" lost "+clip+" on entry")
			scene.free()
			return
	player.play(clip)
	player.advance(0)
	var start=pose(scene)
	player.advance(player.get_animation(clip).length*.37)
	require(start!=pose(scene),path+" stationary during "+clip)
	scene.free()
	sampled+=1

func run():
	for key in CAST:
		var spec=CAST[key]
		probe(CAST_ROOT+key+".fbx",spec[2],spec[0],spec[1])
	if not "--cast-only" in OS.get_cmdline_user_args():
		probe("res://assets/library/neighborhood/animals/butterfly.glb","fly")
		probe("res://assets/menu_registry/HorrorDoor/door.gltf","Action_001")
		probe("res://assets/five-day/metal_gate.scn","gateAction")
		probe("res://scenes/neighborhood/npc_doctor.scn","motion/idle")
	print("ANIMATION_IMPORT sampled=",sampled," failures=",failures)
	quit(0 if failures.is_empty() else 1)
