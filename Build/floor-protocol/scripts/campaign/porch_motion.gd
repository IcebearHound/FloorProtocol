extends RefCounted
## The recorder and both viewers share the same optical coordinates. The
## authority owns the exposures; a client can only name a pixel in one.
const Evidence=preload("res://scripts/campaign/optical_evidence.gd")
const KEYS=["group_0","group_1","group_2"]
const FIELD=Rect2(Vector2.ZERO,Evidence.SIZE)
const RATE=16
const DURATION=6.75
const LIMIT=int(DURATION*RATE)+1
const THRESHOLD=.68
const MIN_SAMPLES=3
const GAP="门前录像不完整，可以直接隔门答复"

# A short batch may still grow. Once the recorder is closed, neither a
# pair of stills nor an ordinary walk can complete a motion investigation.
static func missed(clip: Dictionary) -> bool:
	if not clip.get("sealed",false): return false
	var rows=clip.get("frames",[])
	return rows.size()<MIN_SAMPLES or not rows.any(abnormal)

# Bind the three measured silhouettes at draw time, not several frames
# later when the device delivers the pixels.
static func measure(view: SubViewport,actors: Dictionary,at: float) -> Dictionary:
	var boxes=[]
	var points=Evidence.project(view,actors,KEYS,boxes)
	var row={"at":at,"subjects":points,"boxes":boxes,"extension":0.}
	if points.size()==3:
		var camera=view.get_node("OpticalCamera") as Camera3D
		var strength=1.
		for i in 3:
			var body=actors[KEYS[i]]
			var pose=body.get_meta("group_props",null) if body.has_meta("group_props") else null
			if not is_instance_valid(pose) or pose.approach_age<0.:
				strength=0.
				continue
			strength=minf(strength,pose.extension)
			if pose.outline.is_empty(): continue
			var b=boxes[i]
			var rect=Rect2(b[0],b[1],b[2],b[3])
			for joint in pose.outline:
				rect=rect.expand(camera.unproject_position(joint)*Evidence.SIZE/Vector2(view.size))
			rect=rect.grow(2.).intersection(FIELD)
			var start=rect.position.floor()
			var extent=rect.end.ceil()-start
			boxes[i]=[int(start.x),int(start.y),int(extent.x),int(extent.y)]
		row.extension=snappedf(strength,.001)
	return row

# The lens is fixed. Each patch contains both the old and the new footprints.
# A patch always references a full exposure; seeking decodes at most two JPEGs.
static func encode(rows: Array,row: Dictionary,image: Image):
	if image.get_size()!=Vector2i(Evidence.SIZE): image.resize(384,216)
	if image.get_format()!=Image.FORMAT_RGB8: image.convert(Image.FORMAT_RGB8)
	if not rows.is_empty() and row.subjects.size()==3:
		var base=rows.size()-1
		if rows[base].has("tile"): base=int(rows[base].tile[0])
		if rows.size()-base<RATE and rows[base].get("subjects",[]).size()==3:
			var region=area(rows[base]).merge(area(row)).grow(14.).intersection(FIELD)
			if region.get_area()<FIELD.get_area()*.72:
				var tile=Rect2i(region)
				image=image.get_region(tile)
				row["tile"]=[base,tile.position.x,tile.position.y]
	row["jpeg"]=Marshalls.raw_to_base64(image.save_jpg_to_buffer(.81))
	rows.append(row)

static func area(row: Dictionary) -> Rect2:
	var rect=Rect2()
	for box in Evidence.still_boxes(row,true):
		rect=box if not rect.has_area() else rect.merge(box)
	return rect

# One fixed field for the entire pass. Following a different centre on every
# shot made the pavement jitter and hid the distance the visitors covered.
static func framing(bounds: Rect2,minimum_height: float=120.) -> Rect2:
	if not bounds.has_area(): return FIELD
	var height=maxf(minimum_height,maxf(bounds.size.y+32.,(bounds.size.x+36.)*9./16.))
	var size_px=Evidence.SIZE*minf(1.,height/Evidence.SIZE.y)
	var corner=(bounds.get_center()-size_px*.5).clamp(Vector2.ZERO,Evidence.SIZE-size_px)
	return Rect2(corner,size_px)

static func decoded(row: Dictionary) -> Image:
	var image=Image.new()
	if image.load_jpg_from_buffer(Marshalls.base64_to_raw(row.get("jpeg","")))!=OK: return null
	return image

static func exposure(rows: Array,index: int,cache: Dictionary={}) -> Image:
	if index<0 or index>=rows.size(): return null
	var row=rows[index]
	var image=decoded(row)
	if not image or not row.has("tile"): return image
	var tile=row.tile
	var base=int(tile[0])
	if base<0 or base>=index or rows[base].has("tile"): return null
	if not cache.has(base):
		cache.clear()
		cache[base]=decoded(rows[base])
	if not cache[base]: return null
	var full: Image=cache[base].duplicate()
	full.blit_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i(tile[1],tile[2]))
	return full

static func abnormal(row: Dictionary) -> bool:
	return float(row.get("extension",0))>=THRESHOLD and row.get("subjects",[]).size()==3 and row.get("boxes",[]).size()==3 and not str(row.get("jpeg","")).is_empty()

static func verify(rows: Array,code: String) -> Array:
	var parts=code.split(":")
	if parts.size()!=4 or parts[0]!="motion": return []
	for i in range(1,4):
		if parts[i].length()>3 or not parts[i].is_valid_int(): return []
	var take=int(parts[1])
	if take<0 or take>=rows.size() or not abnormal(rows[take]): return []
	var point=Vector2(int(parts[2]),int(parts[3]))
	if not FIELD.has_point(point): return []
	var hit=Evidence.hit_box(Evidence.still_boxes(rows[take],true),point)
	if hit<0: return []
	return [take,hit]

# The preview, the scrubber and the film advance on the recorded clock, not
# a synthetic one-second interval per image. A late batch keeps old stamps.
static func timebase(rows: Array,stamps: PackedFloat64Array) -> float:
	for i in range(stamps.size(),rows.size()):
		var stamp=0.
		if i>0:
			var gap=float(rows[i].get("at",0.))-float(rows[i-1].get("at",0.))
			stamp=stamps[i-1]+(gap if gap>0. else 1./RATE)
		stamps.append(stamp)
	if rows.is_empty(): return 0.
	return stamps[-1]+(1./RATE if rows[0].has("extension") else 1.3)

static func selected(clip: Dictionary) -> int:
	var scan=clip.get("scan",[])
	if scan.size()==2: return int(scan[0])
	var pair=clip.get("pair",[])
	return int(pair[0][0]) if pair.size()==2 else 0
