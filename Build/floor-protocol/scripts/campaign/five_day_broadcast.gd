extends RefCounted
## All television, radio, journal and subtitles interpolate the same session codes.
const PATH="res://data/five_day_broadcast.json"
const Media=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const COMPACT_CORRECTION_DELAY=90.0
const LEGACY_CORRECTION_DELAY=120.0
static var _data: Dictionary={}
static func data() -> Dictionary:
	if _data.is_empty(): _data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data

static func format_text(text: String,codes: Dictionary) -> String:
	for key in codes: text=text.replace("{"+str(key)+"}",str(codes[key]))
	return text

static func shots(codes: Dictionary) -> Array:
	return Media.shots(data().shots) if Media.matches(codes) else data().shots
static func duration(codes: Dictionary) -> float:
	return Media.MAIN_DURATION if Media.matches(codes) else 191.0
static func correction_delay(story: Dictionary) -> float:
	return float(story.get("correction_delay",LEGACY_CORRECTION_DELAY))

static func correction_offset(story: Dictionary) -> float:
	return float(story.elapsed)-float(story.wire_finished_at)-correction_delay(story)

static func correction_time(codes: Dictionary) -> String:
	return "00:10" if Media.matches(codes) else "23:50"
static func wire_time(codes: Dictionary) -> String:
	return "00:08" if Media.matches(codes) else "23:48"

static func text(kind: String,codes: Dictionary) -> String:
	if kind=="day": return "\n\n".join(shots(codes).map(func(s): return format_text(str(s.narration),codes)))
	if Media.matches(codes) and kind in ["wire","correction","dawn"]:
		var clip={"wire":"night","correction":"correction","dawn":"morning"}[kind]
		return str(Media.manifest().clips[clip].shots[0].text)
	return format_text(str(data().get(kind,"")),codes)

static func card(codes: Dictionary) -> String:
	return format_text("槐荫片区　防范通告 {notice}\n预计撤离：次日 00:30\n是否启动以正式更新为准\n指定入口 → 核验区 → 站台\n目的地：SAFE-07\n正式更新频道：{frequency}\n请保持联络，等候撤离通知",codes)

static func frame(seconds: float,codes: Dictionary) -> Dictionary:
	var programme_shots=shots(codes)
	for shot in programme_shots:
		if seconds<float(shot.end):
			var value=shot.duplicate(true)
			value.subtitle=format_text(str(shot.narration),codes)
			value.progress=clampf((seconds-float(shot.start))/maxf(1,float(shot.end)-float(shot.start)),0,1)
			value.card=card(codes)
			return value
	var value=programme_shots.back().duplicate(true); value.subtitle=""; value.progress=1.0; value.card=card(codes)
	return value

static func timestamp(seconds: float) -> String:
	var ms=roundi(seconds*1000); var whole=ms/1000
	return "%02d:%02d:%02d,%03d"%[whole/3600,(whole/60)%60,whole%60,ms%1000]

static func subtitles(codes: Dictionary) -> String:
	var result=""
	var rate=Media.MAIN_RATE if Media.matches(codes) else 1.
	for shot in shots(codes):
		result+="%s\n%s --> %s\n%s\n\n"%[shot.id,timestamp(shot.start/rate),timestamp(shot.end/rate),format_text(shot.narration,codes)]
	return result
