extends RefCounted
const SKINS=["cast/psx/Character_29_Female","cast/psx/Character_23_Female_Doctor","cast/psx/Character_07","cast/psx/Character_03","cast/psx/Character_04","cast/psx/Character_30"]
static func scene(index: int) -> String:
	return "res://scenes/neighborhood/resident_"+str(index)+".scn"
