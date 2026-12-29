extends RefCounted
const CUES=["inside","peel","extension","jamb","axle","convoy","collar","fall","trail","shutter","crust","bill"]
const DIR="res://assets/plus_one/"

static func paths() -> Dictionary:
	var clips={}
	for key in CUES: clips["other_"+key]=DIR+key+".res"
	return clips
