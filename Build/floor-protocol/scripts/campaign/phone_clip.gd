extends RefCounted
## A silent, seekable reel of actual sensor frames. Only the selected reel
## is indexed. Recording and playback each keep at most one decoded frame.
const STEP_MS=100
const LIMIT_MS=20000
const MAGIC=0x31565046 # FPV1
var output: FileAccess
var target=""
var started=0
var next=0
var count=0

func begin(sensor) -> bool:
	target=sensor.album.path_join("VID_%d_%d.fpv"%[int(Time.get_unix_time_from_system()),Time.get_ticks_usec()])
	output=FileAccess.open(target+".tmp",FileAccess.WRITE)
	if not output: return false
	output.store_32(MAGIC)
	output.store_32(0)
	var meta={"day":sensor.phone.c.public.get("day",1),"time":sensor.phone.story_time(),
		"lens":("前置" if sensor.front else "后置")+(" · 热成像" if sensor.thermal else "")}
	output.store_pascal_string(JSON.stringify(meta))
	count=0
	started=Time.get_ticks_msec()
	next=0
	return true

func elapsed() -> int:
	return Time.get_ticks_msec()-started

func take(image: Image) -> bool:
	if not image or image.is_empty(): return false
	var scale=minf(1.,640./maxi(image.get_width(),image.get_height()))
	if scale<1.:
		image.resize(maxi(1,roundi(image.get_width()*scale)),maxi(1,roundi(image.get_height()*scale)),Image.INTERPOLATE_BILINEAR)
	var bytes=image.save_jpg_to_buffer(.76)
	if bytes.is_empty(): return false
	var at=elapsed() if count else 0
	output.store_32(at)
	output.store_32(bytes.size())
	output.store_buffer(bytes)
	count+=1
	next=at+STEP_MS
	return output.get_error()==OK

func finish(ok: bool=true) -> bool:
	output.flush()
	ok=ok and count>0 and output.get_error()==OK
	if ok:
		output.seek(4)
		output.store_32(clampi(maxi(elapsed(),next),STEP_MS,LIMIT_MS))
		output.flush()
		ok=output.get_error()==OK
	output.close()
	output=null
	if ok and DirAccess.rename_absolute(target+".tmp",target)==OK: return true
	DirAccess.remove_absolute(target+".tmp")
	return false

static func header(file: FileAccess) -> Dictionary:
	if not file or file.get_32()!=MAGIC: return {}
	var ms=file.get_32()
	var length=file.get_32()
	if length>512 or ms<STEP_MS or ms>LIMIT_MS: return {}
	var meta=JSON.parse_string(file.get_buffer(length).get_string_from_utf8())
	if not meta is Dictionary or not meta.has_all(["day","time","lens"]): return {}
	return {"day":int(meta.day),"time":str(meta.time),"lens":str(meta.lens),"duration":ms*.001}

static func library(album: String) -> Array:
	var result=[]
	var files=DirAccess.get_files_at(album)
	files.reverse()
	for name in files:
		if not name.begins_with("VID_") or not name.ends_with(".fpv"): continue
		var meta=header(FileAccess.open(album.path_join(name),FileAccess.READ))
		if meta.is_empty(): continue
		meta.file=name
		result.append(meta)
	return result

var source: FileAccess
var offsets=[]
var stamps=PackedInt32Array()

func open(path: String) -> bool:
	source=FileAccess.open(path,FileAccess.READ)
	if header(source).is_empty(): return false
	var end=source.get_length()
	while source.get_position()<end:
		if source.get_position()+8>end or stamps.size()>LIMIT_MS/STEP_MS: return false
		var stamp=source.get_32()
		var length=source.get_32()
		if length<1 or length>1048576 or source.get_position()+length>end: return false
		if not stamps.is_empty() and stamp<=stamps[-1]: return false
		stamps.append(stamp)
		offsets.append([source.get_position(),length])
		source.seek(source.get_position()+length)
	return not stamps.is_empty()

func frame(seconds: float) -> int:
	return maxi(0,stamps.bsearch(roundi(seconds*1000.),false)-1)

func read(index: int) -> Image:
	var image=Image.new()
	source.seek(offsets[index][0])
	if image.load_jpg_from_buffer(source.get_buffer(offsets[index][1]))!=OK: return null
	return image
