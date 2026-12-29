extends RefCounted
const CUES=["inside","peel","extension","jamb","axle","convoy","collar","fall","trail","shutter","crust","bill","glass","thread","bed","sheet","wake","coil","listen","pen","stamp","rescue","shed","wire","molt","bellows","ratchet","commute","station","release","freight","stub","fold","patter","latch"]
const DIR="res://assets/plus_one/"

static func paths() -> Dictionary:
	var clips={}
	for key in CUES: clips["other_"+key]=DIR+key+".res"
	return clips
