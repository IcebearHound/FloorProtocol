extends RefCounted
## The street cut never goes to portrait distance. Preserve every garment
## and accessory, the face's fitted UVs and every hair strip on each head.
const FACE_LIMIT=.0019
const STRAND_LIMIT=.0019

static func portrait(data: Array) -> PackedInt32Array:
	var proxy=ImporterMesh.new()
	var shape=[]
	shape.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
		shape[slot]=data[slot]
	proxy.add_surface(Mesh.PRIMITIVE_TRIANGLES,shape)
	proxy.generate_lods(65.,25.,[])
	var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	for level in proxy.get_surface_lod_count(0):
		if proxy.get_surface_lod_size(0,level)<=FACE_LIMIT:
			var strip=proxy.get_surface_lod_indices(0,level)
			if strip.size()<indices.size(): indices=strip
	return indices

# Never collapse across a parting or move a tip. On a two/three-column
# ribbon (groom.py), keep the row with the greatest interpolation error.
static func fit_lock(points: PackedVector3Array,cols: int,a: int,b: int,indices: PackedInt32Array):
	var worst=STRAND_LIMIT*STRAND_LIMIT
	var cut=-1
	for row in range(a+cols,b,cols):
		var t=float(row-a)/(b-a)
		for j in cols:
			var deviation=points[a+j].lerp(points[b+j],t).distance_squared_to(points[row+j])
			if deviation>worst:
				worst=deviation
				cut=row
	if cut>=0:
		fit_lock(points,cols,a,cut,indices)
		fit_lock(points,cols,cut,b,indices)
		return
	for j in cols-1:
		# geometry.Surface.write exports the two triangles in reverse order.
		indices.append_array(PackedInt32Array([b+j,a+j+1,a+j,b+j,b+j+1,a+j+1]))

static func hair(data: Array) -> PackedInt32Array:
	var tag: PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
	var uv: PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var src: PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var first=0
	while first<tag.size() and tag[first].y==0.: first+=1
	var start=0
	while start<src.size() and src[start]<first: start+=3
	var out=src.slice(0,start)
	var cursor=first
	while cursor<tag.size():
		var width=2 if tag[cursor].y>.8 else 3
		var last=cursor
		while last+width<tag.size() and uv[last+width].y>uv[last].y:
			last+=width
		if last==cursor or last+width>tag.size() or not is_zero_approx(uv[cursor].y) or not is_equal_approx(uv[last].y,1.):
			push_error("Unexpected groom topology at "+str(cursor))
			return PackedInt32Array()
		fit_lock(data[Mesh.ARRAY_VERTEX],width,cursor,last,out)
		cursor=last+width
	return out

# Gather the original attribute tuples instead of interpolating across the
# jaw, eyelids and hairline. No head vertex uses more than four Skin slots.
static func gather(data: Array,indices: PackedInt32Array) -> Array:
	var count=data[Mesh.ARRAY_VERTEX].size()
	var used=PackedInt32Array()
	var ids=PackedInt32Array()
	ids.resize(count)
	ids.fill(-1)
	for j in indices.size():
		var source=indices[j]
		if ids[source]<0:
			ids[source]=used.size()
			used.append(source)
		indices[j]=ids[source]
	var result=[]
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_INDEX]=indices
	for channel in Mesh.ARRAY_INDEX:
		var src=data[channel]
		if src==null: continue
		var stride=int(src.size()/count)
		var dest=src.slice(0,0)
		var skin=channel==Mesh.ARRAY_WEIGHTS or channel==Mesh.ARRAY_BONES
		var slots=4 if skin else stride
		dest.resize(used.size()*slots)
		for i in used.size():
			var start=used[i]*stride
			for k in slots: dest[i*slots+k]=src[start+k]
			if channel==Mesh.ARRAY_WEIGHTS:
				for k in range(slots,stride):
					if src[start+k]!=0.:
						push_error("Unexpected fifth head influence")
						return []
		result[channel]=dest
	return result

static func compact(original: ArrayMesh) -> ArrayMesh:
	var result=ArrayMesh.new()
	for i in original.get_surface_count():
		var data=original.surface_get_arrays(i)
		var label=original.surface_get_name(i)
		var flags=original.surface_get_format(i)&(Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS|(Mesh.ARRAY_FORMAT_CUSTOM_MASK<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		if label in ["portrait","hair"]:
			var indices=portrait(data) if label=="portrait" else hair(data)
			if indices.is_empty(): return null
			data=gather(data,indices)
			if data.is_empty(): return null
			flags&=~Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},flags)
		result.surface_set_name(i,label)
		result.surface_set_material(i,original.surface_get_material(i).duplicate())
	return result
