@tool
extends RichTextEffect
var bbcode="ev_wave"
var kind="wave"

func _process_custom_fx(glyph: CharFXTransform) -> bool:
	var phase=glyph.elapsed_time*3.0+glyph.relative_index*.45
	match kind:
		"wave": glyph.offset.y+=sin(phase)*2.0
		"scale": glyph.transform=glyph.transform.scaled_local(Vector2.ONE*(1.0+.06*sin(phase)))
		"rainbow": glyph.color=Color.from_hsv(fposmod(glyph.elapsed_time*.18+glyph.relative_index*.025,1),.45,1,glyph.color.a)
		"rotate": glyph.transform=glyph.transform.rotated_local(sin(phase)*.09)
	return true
