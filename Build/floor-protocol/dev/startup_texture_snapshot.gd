extends RefCounted
## Static noise in authored materials is sampled once, without changing any
## pixels or shader animation. Runtime cloud motion still comes from shader UVs.
var visited={}
var textures={}
var snapshots=[]
var failed=false
func freeze(value):
	# PackedScene metadata may retain transient leaf-node references after
	# partition parity releases its temporary hierarchy. They serialize as
	# null and door adapters rebuild them from stable child paths on load.
	if typeof(value)==TYPE_OBJECT and not is_instance_valid(value): return null
	if value is NoiseTexture2D:
		if textures.has(value): return textures[value]
		var pixels=value.get_image()
		if pixels==null or pixels.is_empty():
			failed=true; push_error("Static noise must finish generating before recording it"); return value
		var texture=ImageTexture.create_from_image(pixels)
		if texture.get_image().get_data()!=pixels.get_data():
			failed=true; push_error("Static noise snapshot changed pixels"); return value
		textures[value]=texture
		snapshots.append({"width":pixels.get_width(),"height":pixels.get_height(),"mipmaps":pixels.has_mipmaps(),"sha256":pixels.get_data().hex_encode().sha256_text()})
		return texture
	if value is Resource:
		if visited.has(value): return value
		visited[value]=true
		if value is Script or value is Texture2D or value is Font or value is AudioStream or value is VideoStream: return value
		for property in value.get_property_list():
			if int(property.usage)&PROPERTY_USAGE_STORAGE:
				var original=value.get(property.name)
				var frozen=freeze(original)
				if frozen!=original: value.set(property.name,frozen)
	elif value is Array:
		var result=value.duplicate()
		for i in value.size(): result[i]=freeze(value[i])
		return result if result!=value else value
	elif value is Dictionary:
		var result=value.duplicate()
		for key in value: result[key]=freeze(value[key])
		return result if result!=value else value
	return value
