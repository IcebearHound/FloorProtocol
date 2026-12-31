extends RefCounted
## User-approved v19 films. Keep older saves' identifiers and recordings intact.
const DIRECTORY="res://assets/five-day/broadcast-v19/"
const MANIFEST=DIRECTORY+"source-manifest.json"
# Save positions, captions, receipts and CCTV beats stay in the source
# timeline. Only the main film and its live voice have a faster print.
const MAIN_DURATION=191.83333333333334
const MAIN_RATE=1.3
const LIVE_VOICE=DIRECTORY+"main-live.ogg"
static var _manifest: Dictionary={}
static var _shots: Array=[]
static func manifest() -> Dictionary:
	if _manifest.is_empty(): _manifest=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	return _manifest
static func codes() -> Dictionary:
	var config=manifest().config
	return {"notice":config.notice,"update":config.update_notice,"batch":config.batch,"answer":config.recognition,"frequency":config.channel}
static func matches(session: Dictionary) -> bool:
	var recorded=codes()
	for key in recorded:
		if session.get(key)!=recorded[key]: return false
	return true
static func path(kind: String) -> String:
	return DIRECTORY+kind+"_godot.ogv"
static func audio(kind: String) -> String:
	return DIRECTORY+kind+".wav"
static func duration(kind: String) -> float: return float(manifest().clips[kind].duration)
static func playback_duration(kind: String) -> float:
	return duration(kind)/MAIN_RATE if kind=="main" else duration(kind)

static func shots(legacy: Array) -> Array:
	if _shots.is_empty():
		for i in legacy.size():
			var row=legacy[i].duplicate(true); var ready=manifest().clips.main.shots[i]
			row.start=ready.start; row.end=ready.end; row.narration=ready.text
			_shots.append(row)
	return _shots

# The same timecodes drive the live subtitles and the tuner highlight.
# Keep the supplied pauses rather than using shot/receipt boundaries.
static func caption(at: float) -> String:
	for cue in manifest().clips.main.cues:
		if at<cue[0]: break
		if at<cue[1]: return str(cue[2])
	return ""
