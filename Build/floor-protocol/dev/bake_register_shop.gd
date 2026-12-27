extends SceneTree
## Run via the isolated QA profile, then take the named meshes from its
## output directory. No writable res:// or editor-side CSG needed at play time.
const Darkroom=preload("res://dev/darkroom_bench.gd")
const Sign=preload("res://dev/registry_fascia.gd")

func output(key: String,mesh: ArrayMesh) -> bool:
	if not is_instance_valid(mesh) or mesh.get_surface_count()==0: return false
	var tris=0
	for i in mesh.get_surface_count(): tris+=mesh.surface_get_array_index_len(i)/3
	var file=OS.get_environment("FLOOR_PROTOCOL_QA_DIR").path_join(key+".res")
	print("ARCHIVE_MESH ",file," ",mesh.get_aabb()," ",mesh.get_surface_count()," surfaces, ",tris," triangles")
	return ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS)==OK

func _initialize():
	if OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty():
		quit(1); return
	var result=output("front",Sign.new().produce())
	result=output("lamp",Sign.new().bulkhead()) and result
	result=output("alley",Darkroom.new().alley()) and result
	result=output("marquee",Darkroom.new().marquee()) and result
	result=output("reception",Darkroom.new().cabinet(false)) and result
	result=output("exposure",Darkroom.new().cabinet(true)) and result
	quit(0 if result else 1)
