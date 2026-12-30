extends SceneTree
const World=preload("res://scripts/campaign/five_day_world.gd")
class Context extends RefCounted:
	var map: Node3D
var checks=0
var failures=[]
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); print("FAIL ",label)
func run():
	var renderer=RenderingServer.get_current_rendering_method()
	var tag=OS.get_environment("FLOOR_PROTOCOL_OCCLUSION_GATE_TAG")
	if tag.is_empty(): tag="r1"
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): folder="user://"
	var output=folder.path_join("underground-runtime-gate-"+renderer+"-"+tag+".json")
	if FileAccess.file_exists(output): push_error("Preserve runtime gate evidence"); quit(1); return
	var map=Node3D.new(); root.add_child(map)
	var underground=Node3D.new(); underground.name="Underground"; map.add_child(underground)
	var enclosure=Node3D.new(); enclosure.name="MetroEnclosure"; underground.add_child(enclosure)
	var sun=DirectionalLight3D.new(); sun.name="Sun"; map.add_child(sun)
	var camera=Camera3D.new(); camera.cull_mask=1048571; map.add_child(camera); camera.current=true
	var wall=MeshInstance3D.new(); wall.mesh=BoxMesh.new(); wall.mesh.size=Vector3(4,3,.2); wall.material_override=StandardMaterial3D.new(); wall.visibility_range_end=130; wall.visibility_range_end_margin=4; underground.add_child(wall)
	var story=Node3D.new(); map.add_child(story)
	var context=Context.new(); context.map=map; var world=World.new(); world.c=context; world.root=story
	var old_occlusion=root.use_occlusion_culling
	root.use_occlusion_culling=false; world.prepare_underground_occlusion()
	check(not story.has_node("OriginalUndergroundOcclusion") and wall.visibility_range_end==130,"disabled viewport occlusion does not alter original source availability")
	root.use_occlusion_culling=true; world.prepare_underground_occlusion()
	if renderer in ["forward_plus","gl_compatibility"]:
		var group=story.get_node_or_null("OriginalUndergroundOcclusion")
		check(group!=null and group.get_child_count()>0 and wall.visibility_range_end==0,"enabled viewport installs real production class and retains its source")
		var id=group.get_instance_id(); world.prepare_underground_occlusion()
		check(story.get_node("OriginalUndergroundOcclusion").get_instance_id()==id,"runtime setup remains idempotent")
		map.position=Vector3(23,5,-133)
		camera.position=Vector3(10,-8,-76); group._process(0.)
		check((sun.layers&camera.cull_mask)==0 and (sun.layers&5)!=0 and sun.visible,"a buried player leaves sunlight on the ground security lens")
		camera.position=Vector3(-11,-6,-60.9); group._process(0.)
		check(sun.layers==1,"public entrance keeps original lighting")
		camera.position=Vector3(93,-9,-79); group._process(0.)
		check(sun.layers==4,"sealed departure bore ignores surface shadow maps")
		group.free()
		check(sun.layers==1,"leaving the map restores the original sun")
		check(wall.visibility_range_end==130 and wall.visibility_range_end_margin==4,"runtime group removal restores original distance policy")
		world.false_platform.portal_original={"node":wall}; world.prepare_underground_occlusion()
		group=story.get_node("OriginalUndergroundOcclusion")
		check(group.get_child_count()==0 and wall.visibility_range_end==130,"actual runtime helper excludes controller-retired generic portal source")
		group.free()
		check_station_tiles(world,story,underground)
	else:
		check(not story.has_node("OriginalUndergroundOcclusion") and wall.visibility_range_end==130,"other renderer keeps its original geometry distance path")
	root.use_occlusion_culling=old_occlusion; map.free(); world=null; context=null
	var report={"checks":checks,"failures":failures,"renderer":renderer,"scope":"Installation on a known wall, viewport opt-out, original portal exclusion and restoration of the wall distance on removal."}
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(report,"\t")); print("UNDERGROUND_RUNTIME_GATE ",JSON.stringify(report)); quit(0 if failures.is_empty() else 1)

func check_station_tiles(world,story,underground):
	# Two siblings share a reflected, double-sided B10 finish. The real
	# St_02 opening and a moving ancestor must not become solid occluders.
	var platform=Node3D.new(); platform.name="B10"; underground.add_child(platform)
	var mat=StandardMaterial3D.new(); mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh=ArrayMesh.new()
	var arrays=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3(4,0,0),Vector3(0,3,0)])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	var tiles=[]
	for key in ["St","St_01","St_02"]:
		var tile=MeshInstance3D.new(); tile.name=key; tile.mesh=mesh
		tile.visibility_range_end=80
		platform.add_child(tile)
		tile.transform=Transform3D(Basis.from_scale(Vector3(-1,1,1)),Vector3(6,0,tiles.size()))
		tiles.append(tile)
	var door=Node3D.new(); door.name="PassengerGate"; platform.add_child(door)
	var panel=MeshInstance3D.new(); panel.mesh=mesh; panel.visibility_range_end=80; door.add_child(panel)
	world.prepare_underground_occlusion()
	var group=story.get_node("OriginalUndergroundOcclusion")
	check(group.get_child_count()==1,"two walls share a single occlusion cell")
	if group.get_child_count()==1:
		var shape=group.get_child(0).occluder
		check(shape.vertices==PackedVector3Array([Vector3(6,0,0),Vector3(6,3,0),Vector3(2,0,0),
			Vector3(6,0,1),Vector3(6,3,1),Vector3(2,0,1)]) and shape.indices==PackedInt32Array([0,1,2,3,4,5]),"non-indexed station triangles retain reflected winding and order")
	check(tiles[0].visibility_range_end==0 and tiles[1].visibility_range_end==0 and tiles[2].visibility_range_end==80 and panel.visibility_range_end==80,"portal and moving gate keep their own distance rules")
	group.free()
	check(tiles[0].visibility_range_end==80 and tiles[1].visibility_range_end==80,"both station distances restored")
