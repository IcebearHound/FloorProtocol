extends RefCounted
## Source street only, on its existing reader. The native binary loader
## reuses cached local resources by "<package>::<scene id>". Build the
## largest concave trees during texture IO instead of submitting them all
## to the same physics sync. Never replace an existing entry or read a
## second copy of the package into memory.
const BLOCK=4096
const INDEX_LIMIT=2*1024*1024
const MIN_TRIANGLES=500
const BATCH_TRIANGLES=28000
const PREFIX="local://ConcavePolygonShape3D_"
const RECORD_BYTES=62 # class + prop count + true flag + array header + nil script
const FACE_BYTES=36 # three float32 Vector3s

var source: FileAccess
var blocks: PackedInt32Array
var plan=[]
var flag_key=-1
var data_key=-1
var script_key=-1
var pins=[]
var identities={}
var profile=false
var planned=0
var batches=0
var triangles=0
var peak=0
var worker_us=0

func prepare(path: String,trace: bool):
	profile=trace
	var started=Time.get_ticks_usec()
	# Only the authored little-endian float32 RSCC. Unknown formats,
	# remapped packages, and unscheduled shapes stay with ResourceLoader.
	var vector=PackedVector3Array([Vector3.RIGHT]).to_byte_array()
	if vector.size()!=12 or vector.decode_float(0)!=1. or FileAccess.file_exists(path+".remap"): return
	source=FileAccess.open(path,FileAccess.READ)
	if not source or not read_blocks() or not read_index(path):
		plan.clear()
		source=null
		return
	# If dependencies finish early, spend the available ticks on the
	# most expensive trees first. Never wait for another tick.
	plan.sort_custom(func(a,b): return a[0]<b[0])
	planned=plan.size()
	worker_us=Time.get_ticks_usec()-started

func read_blocks() -> bool:
	var length=source.get_length()
	if length<16 or length>512*1024*1024: return false
	if source.get_buffer(4).get_string_from_ascii()!="RSCC": return false
	if source.get_32()!=FileAccess.COMPRESSION_ZSTD or source.get_32()!=BLOCK: return false
	var size=source.get_32()
	if size<INDEX_LIMIT or size>512*1024*1024: return false
	var count=(size>>12)+1
	blocks=source.get_buffer(4*count).to_int32_array()
	if blocks.size()!=count: return false
	var cursor=source.get_position()
	for i in count:
		var n=blocks[i]
		if n<=0 or n>BLOCK*2: return false
		blocks[i]=cursor
		cursor+=n
	if cursor+4!=length: return false
	blocks.append(cursor)
	source.seek(cursor)
	return source.get_buffer(4).get_string_from_ascii()=="RSCC"

# One contiguous read per record. Never decode the partial final block.
func region(offset: int,length: int) -> PackedByteArray:
	var first=offset>>12
	var stop=((offset+length-1)>>12)+1
	if first<0 or stop>=blocks.size()-1: return PackedByteArray()
	source.seek(blocks[first])
	var compressed=source.get_buffer(blocks[stop]-blocks[first])
	var plain=PackedByteArray()
	if compressed.size()!=blocks[stop]-blocks[first]: return plain
	for i in range(first,stop):
		var chunk=compressed.slice(blocks[i]-blocks[first],blocks[i+1]-blocks[first])
		var decoded=chunk.decompress(BLOCK,FileAccess.COMPRESSION_ZSTD)
		if decoded.size()!=BLOCK: return PackedByteArray()
		plain.append_array(decoded)
	return plain.slice(offset%BLOCK,offset%BLOCK+length)

# Same format-6 contract as dev/order_street_collision.py. Resolve field
# keys and local offsets from this file, not a separately generated manifest.
func read_index(path: String) -> bool:
	var index=region(0,INDEX_LIMIT)
	if index.size()!=INDEX_LIMIT or index.slice(0,24).to_int32_array()!=PackedInt32Array([0,0,4,5,6,9]): return false
	if index.slice(24,33)!="Resource".to_ascii_buffer()+PackedByteArray([0]) or index.decode_u32(41)!=3: return false
	var pos=97 # metadata, flags, UID and 11 reserved words
	var names=index.decode_u32(pos)
	pos+=4
	for i in names:
		if pos+4>INDEX_LIMIT: return false
		var n=index.decode_u32(pos)
		pos+=4
		if n<1 or pos+n>INDEX_LIMIT or index[pos+n-1]!=0: return false
		match index.slice(pos,pos+n-1).get_string_from_utf8():
			"backface_collision": flag_key=i
			"data": data_key=i
			"script": script_key=i
		pos+=n
	if flag_key<0 or data_key<0 or script_key<0 or pos+4>INDEX_LIMIT: return false
	var external=index.decode_u32(pos)
	pos+=4
	for i in external:
		for field in 2: # type, path
			if pos+4>INDEX_LIMIT: return false
			pos+=4+index.decode_u32(pos)
		pos+=8 # UID
	if pos+4>INDEX_LIMIT: return false
	var internal=index.decode_u32(pos)
	pos+=4
	var start=0
	var name_start=0
	var name_end=0
	for i in internal:
		if pos+4>INDEX_LIMIT: return false
		var n=index.decode_u32(pos)
		pos+=4
		if n<1 or pos+n+8>INDEX_LIMIT or index[pos+n-1]!=0: return false
		var stop=index.decode_u64(pos+n)
		if stop<=start: return false
		var bytes=stop-start-RECORD_BYTES
		if name_start and bytes>=MIN_TRIANGLES*FACE_BYTES and bytes<=BATCH_TRIANGLES*FACE_BYTES and bytes%FACE_BYTES==0:
			# The next offset establishes the exact size of the previous record.
			var id=index.slice(name_start,name_end).get_string_from_utf8()
			if id.begins_with(PREFIX) and id.trim_prefix("local://").is_valid_ascii_identifier():
				plan.append([int(bytes/float(FACE_BYTES)),start,path+"::"+id.trim_prefix("local://")])
		name_start=pos
		name_end=pos+n-1
		pos+=n+8
		start=stop
	return true

func advance():
	if plan.is_empty(): return
	var started=Time.get_ticks_usec()
	var count=0
	var remaining=BATCH_TRIANGLES
	while not plan.is_empty() and plan.back()[0]<=remaining:
		var item=plan.pop_back()
		remaining-=item[0]
		if ResourceLoader.has_cached(item[2]): continue
		var shape=decode_shape(item[0],item[1])
		if not shape: continue
		shape.resource_scene_unique_id=item[2].get_slice("::",1)
		shape.resource_path=item[2]
		pins.append(shape)
		if profile: identities[item[2]]=shape.get_instance_id()
		count+=item[0]
	batches+=1
	triangles+=count
	peak=maxi(peak,count)
	worker_us+=Time.get_ticks_usec()-started
	if plan.is_empty(): source=null

func decode_shape(faces: int,offset: int) -> ConcavePolygonShape3D:
	var length=RECORD_BYTES+faces*FACE_BYTES
	var raw=region(offset,length)
	if raw.size()!=length or raw.decode_u32(0)!=22 or raw.slice(4,25).get_string_from_ascii()!="ConcavePolygonShape3D" or raw[25]!=0: return null
	# Exact supported property sequence only. Tags: bool=2, Vector3[]=35,
	# nil=1. Preserve point order, duplicates, winding and resource identity.
	if raw.decode_u32(26)!=3 or raw.decode_u32(30)!=flag_key or raw.decode_u32(34)!=2 or raw.decode_u32(38)!=1: return null
	if raw.decode_u32(42)!=data_key or raw.decode_u32(46)!=35 or raw.decode_u32(50)!=faces*3: return null
	if raw.decode_u32(length-8)!=script_key or raw.decode_u32(length-4)!=1: return null
	var shape=ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(raw.slice(54,length-8).to_vector3_array())
	return shape

func finish(loaded: bool):
	source=null
	var pinned=pins.size()
	pins.clear()
	if not profile: return
	# Check only after releasing our references: the package must own them.
	var retained=0
	if loaded:
		for path in identities:
			var shape=ResourceLoader.get_cached_ref(path)
			if shape and shape.get_instance_id()==identities[path]: retained+=1
	print("STREET_COLLISION planned=",planned," pinned=",pinned," retained=",retained,
		" triangles=",triangles," batches=",batches," peak_triangles=",peak,
		" worker_ms=",worker_us/1000.," loaded=",loaded)
