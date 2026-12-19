extends RefCounted
## Preserve the part that distinguishes names like 槐荫巷的夜班住户01 / 02.
## Only the faceplate is shortened. Moderation and the roll call use the ID.
static func fit(label: Label,full: String):
	label.accessibility_name=full
	label.resized.connect(refresh.bind(label,full))
	refresh(label,full)

static func refresh(label: Label,full: String):
	if label.size.x<=0.: return
	var font=label.get_theme_font("font")
	var px=label.get_theme_font_size("font_size")
	var room=floorf(label.size.x)-2.
	var display=full
	if font.get_string_size(full,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>room:
		var cuts=TextServerManager.get_primary_interface().string_get_character_breaks(full)
		for keep in range(cuts.size()-1,1,-1):
			var tail=mini(4,keep>>1)
			var face=full.left(cuts[keep-tail-1])+"…"+full.substr(cuts[cuts.size()-tail-1])
			if font.get_string_size(face,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=room:
				display=face
				break
	if label.text!=display: label.text=display
