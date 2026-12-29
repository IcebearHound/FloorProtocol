extends RefCounted
## Give shared GPU/physics resources stable external paths before paging scenes.
## Every page refers to the same mesh/material/shape instead of duplicating it.
# A page boundary externalizes all geometry shared with other pages.
# Keep each read bounded too: combining both wings in a single resource
# stalls input during finalization even with a threaded loader.
const PAGE_SIZE=1536
# Thermal v3 binds the live mesh. Keep single-page props in their page;
# split only the large vertex payloads to bound individual page reads.
const LARGE_MESH_VERTICES=16*1024
var seen={}
var directory=""
var saved=0
var failed=false
var owners={}
var shared={}
var last_owner={}
func collect(value,owner: int):
	if typeof(value)==TYPE_OBJECT and not is_instance_valid(value): return
	if value is Resource:
		if value is Script or value is Shader or value is Font or value is AudioStream or value is VideoStream: return
		if value is Texture2D and not value.is_built_in() and not value is ImageTexture: return
		if owners.has(value) and owners[value]!=owner: shared[value]=true
		else: owners[value]=owner
		if last_owner.get(value,-999)==owner: return
		last_owner[value]=owner
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE: collect(value.get(property.name),owner)
	elif value is Array:
		for child in value: collect(child,owner)
	elif value is Dictionary:
		for child in value.values(): collect(child,owner)
# A large standalone mesh can still share a material with a page-local
# sibling. Give it its own owner so both see the exact same dependencies.
func split_large_meshes():
	for value in owners.keys():
		if not value is ArrayMesh or shared.has(value): continue
		var vertices=0
		for i in value.get_surface_count():
			vertices+=value.surface_get_array_len(i)
		if vertices>=LARGE_MESH_VERTICES: collect(value,-2)

func externalize(value):
	if failed: return
	if typeof(value)==TYPE_OBJECT and not is_instance_valid(value): return
	if value is Resource:
		if seen.has(value): return
		seen[value]=true
		if value is Script or value is Shader or value is Font or value is AudioStream or value is VideoStream: return
		if value is Texture2D and not value.is_built_in() and not value is ImageTexture: return
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE: externalize(value.get(property.name))
		if shared.has(value) and not value is PackedScene:
			var path=directory+"/shared_%05d.res"%saved
			saved+=1
			value.take_over_path(path)
			if ResourceSaver.save(value,path,ResourceSaver.FLAG_COMPRESS)!=OK:
				failed=true; push_error("Cannot save shared startup resource: "+path)
	elif value is Array:
		for child in value: externalize(child)
	elif value is Dictionary:
		for child in value.values(): externalize(child)
func write(package,path: String,can_publish: Callable=Callable()) -> Dictionary:
	assert(package.pages.is_empty() and not package.pieces.is_empty())
	directory=path.get_basename()+"_pages_"+str(Time.get_unix_time_from_system()).replace(".","_")
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(directory)) or DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))!=OK:
		push_error("Cannot create startup page directory: "+directory); return {}
	for value in [package.shell,package.motion_libraries,package.cast_profiles,package.geometry_cuts,package.geometry_inputs]: collect(value,-1)
	for i in package.pieces.size(): collect(package.pieces[i],i/PAGE_SIZE)
	split_large_meshes()
	externalize(package)
	if failed: discard_unpublished(); return {}
	var count=package.pieces.size(); var pages=PackedStringArray()
	for start in range(0,count,PAGE_SIZE):
		var page=preload("res://scripts/campaign/neighborhood_package.gd").new()
		page.pieces.assign(package.pieces.slice(start,mini(count,start+PAGE_SIZE)))
		page.parents.assign(package.parents.slice(start,mini(count,start+PAGE_SIZE)))
		var page_path=directory+"/page_%04d.res"%pages.size()
		if ResourceSaver.save(page,page_path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error("Cannot save startup page: "+page_path); discard_unpublished(); return {}
		pages.append(page_path)
	package.pieces.clear(); package.parents.clear(); package.pages=pages
	var temporary=path+".pages.res"
	if ResourceSaver.save(package,temporary,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot save startup index: "+temporary); discard_unpublished(); return {}
	if can_publish.is_valid() and not can_publish.call():
		push_error("Static inputs changed during preparation; keeping previous startup index.")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		discard_unpublished(); return {}
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))!=OK:
		push_error("Cannot replace startup index: "+path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary)); discard_unpublished(); return {}
	return {"pages":pages.size(),"pieces":count,"shared_resources":saved,"directory":directory}

func discard_unpublished():
	# Only this call's previously nonexistent directory. Never sweep old
	# generations: their indices may still be live or retained for recovery.
	var dir=DirAccess.open(directory)
	if not dir: return
	for file in dir.get_files():
		if file.ends_with(".res") and (file.begins_with("page_") or file.begins_with("shared_")):
			dir.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(directory))
