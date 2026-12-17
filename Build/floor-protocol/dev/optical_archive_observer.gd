extends "res://scripts/campaign/optical_archive.gd"
## Development counters around production methods; no alternative capture code.
var submitted:
	get: return _readback_serial
var completed=0
var discarded=0
var synchronous=0
var receiving=false
func _receive_optical_frame(key: String,id: int,img: Image):
	var pending=_readback_pending.get(key,{})
	if pending.is_empty() or int(pending.id)!=id: discarded+=1
	elif img!=null and not img.is_empty() and (not is_instance_valid(chapter) or not chapter.active or chapter.map_kind!="home"): discarded+=1
	receiving=true
	super._receive_optical_frame(key,id,img)
	receiving=false
func _store_optical_frame(key: String,img: Image,stamp: Dictionary):
	super._store_optical_frame(key,img,stamp)
	if receiving: completed+=1
	else: synchronous+=1
