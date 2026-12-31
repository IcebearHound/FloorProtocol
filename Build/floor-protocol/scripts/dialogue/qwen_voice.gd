extends Node
## Baked Qwen clips. No Python process, GPU inference or network during play.
const Sequences=preload("res://scripts/dialogue/story_speech_sequence.gd")
const DIRECTORY="res://assets/voice/qwen/"
const MANIFEST=DIRECTORY+"manifest.json"
const Night=preload("res://scripts/dialogue/after_hours.gd")
const Pace=preload("res://scripts/dialogue/dialogue_pace.gd")
static var catalog: Dictionary={}
static var catalog_loaded=false
static var loader: Node
static var active_players=0
var player
var positional=false
var voice_position=Vector3.ZERO
var emitter: WeakRef
var visitor_lips
var pending_path=""
var in_point=0.
var ticket=0
var request_serial=0
var single_request=0
var active=false
var counted=false
var sequence_requests={}
var sequence_streams: Array=[]

static func spoken_text(value: String) -> String:
	var parts: PackedStringArray=[]
	for raw in value.replace("\r","").split("\n"):
		var line=raw.strip_edges()
		var styled=false
		for style in ["WAVE","SCALE","RAINBOW","ROTATE"]:
			if line.begins_with("["+style+"]"): styled=true
		if line.is_empty() or line.begins_with("[") and not styled: continue
		for style in ["WAVE","SCALE","RAINBOW","ROTATE"]:
			line=line.replace("["+style+"]","").replace("[/"+style+"]","")
		parts.append(line.strip_edges())
	return " ".join(parts)

static func reload_catalog():
	catalog={}; catalog_loaded=true
	if not FileAccess.file_exists(MANIFEST): return
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if parsed is Dictionary and parsed.get("version",0)==1: catalog=parsed

static func lookup(name_tag: String,value: String) -> Dictionary:
	if not catalog_loaded: reload_catalog()
	var text=spoken_text(value)
	if name_tag==Sequences.GATE_OUTSIDE and text==Sequences.GATE_REPLY:
		var source=lookup(Sequences.GATE_VOICE,Sequences.GATE_WARNING)
		if not source.has("file") or float(source.get("seconds",0))<=Sequences.GATE_IN: return {}
		return {"file":source.file,"name":name_tag,"text":text,"in_point":Sequences.GATE_IN,"seconds":float(source.seconds)-Sequences.GATE_IN}
	var cut=Night.get_cut(name_tag.strip_edges(),text)
	if not cut.is_empty(): return cut
	var key=(name_tag.strip_edges()+"\n"+text).sha256_text()
	var lines: Dictionary=catalog.get("lines",{})
	if not lines.has(key):
		var sequence=Sequences.compose(catalog,name_tag.strip_edges(),text)
		if not sequence.is_empty(): return sequence
	if not lines.has(key): key=str(catalog.get("text_index",{}).get(text.sha256_text(),""))
	return lines.get(key,{})

static func name_for_skin(name_tag: String,skin: String) -> String:
	if name_tag=="来访员工":
		var female=skin.to_lower().contains("female")
		var senior=skin.get_file() in ["Character_29_Female","Character_30_Female","Character_31_Female","Character_29","Character_30","Character_31","Character_32","Character_Male_33","Character_Male_34","Character_Male_35"]
		if senior: return "来访员工 · 年长女声" if female else "来访员工 · 年长男声"
		if female: return "来访员工 · 女声"
	return name_tag

func _ready():
	player=AudioStreamPlayer3D.new() if positional else AudioStreamPlayer.new()
	player.bus=Pace.voice_bus(); player.pitch_scale=Pace.SPEECH_RATE; player.volume_db=-3; add_child(player)
	if positional:
		player.panning_strength=preload("res://scripts/player_hearing.gd").steady_pan()
		player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size=2.5; player.max_distance=18.0; player.global_position=voice_position
	player.finished.connect(ended)

func _process(_delta):
	if not positional or emitter==null: return
	var actor=emitter.get_ref()
	if is_instance_valid(actor): player.global_position=actor.global_position+Vector3.UP*1.5
	if visitor_lips: visitor_lips.follow(self,actor)

func play_recording(clip: AudioStream):
	stop()
	active=true
	_begin(clip)

static func recording(entry: Dictionary) -> String:
	var file=str(entry.get("file",""))
	if file.is_empty() or file.get_file()!=file: return ""
	return (Night.DIRECTORY if entry.get("after_hours",false) else DIRECTORY)+file

static func playable(entry: Dictionary) -> bool:
	if entry.has("files"):
		return not entry.files.is_empty() and entry.files.all(func(file): return ResourceLoader.exists(recording({"file":file})))
	var path=recording(entry)
	return path!="" and ResourceLoader.exists(path)

func play_line(name_tag: String,value: String) -> bool:
	stop()
	var entry=lookup(name_tag,value)
	if entry.is_empty(): return false
	if entry.has("files"): return play_sequence(entry.files)
	var path=recording(entry)
	if path=="" or not ResourceLoader.exists(path): return false
	in_point=float(entry.get("in_point",0.))
	if not _load_single(path): return false
	# Night reception uses the positional textbox directly, without the
	# campaign transcript. The register speaks through the same box, but
	# only the visitor's four voice variants belong to this face.
	if positional and emitter!=null and (name_tag=="来访员工" or name_tag.begins_with("来访员工 · ")):
		visitor_lips=preload("res://scripts/dialogue/articulation.gd").new()
		visitor_lips.begin(entry,emitter.get_ref())
	return true

func _next_request() -> int:
	# One never-reused namespace for both single clips and sequence pieces.
	# Cancellation generations are independent of asynchronous request IDs.
	request_serial+=1
	return request_serial

func _request_path(path: String,request_id: int) -> bool:
	if not is_instance_valid(loader):
		loader=preload("res://scripts/dialogue/qwen_voice_loader.gd").new()
		loader.name="QwenVoiceLoader"; get_tree().root.call_deferred("add_child",loader)
	return loader.request(path,self,request_id)

func _load_single(path: String) -> bool:
	active=true; pending_path=path
	single_request=_next_request()
	if not _request_path(path,single_request):
		active=false; pending_path=""; single_request=0; return false
	return true

func loaded(stream,request_ticket: int):
	if sequence_requests.has(request_ticket):
		var index=int(sequence_requests[request_ticket]); sequence_requests.erase(request_ticket)
		if not active or not stream is AudioStream: stop(); return
		sequence_streams[index]=stream
		if not sequence_requests.is_empty(): return
		var playlist=AudioStreamPlaylist.new(); playlist.stream_count=sequence_streams.size()
		playlist.shuffle=false; playlist.loop=false; playlist.fade_time=.012
		for i in sequence_streams.size(): playlist.set_list_stream(i,sequence_streams[i])
		pending_path=""; _begin(playlist); return
	if request_ticket!=single_request or not active: return
	single_request=0; pending_path=""; _begin(stream)

func play_sequence(files: Array) -> bool:
	if files.is_empty() or files.size()>64: return false
	for file in files:
		if str(file).get_file()!=str(file) or not ResourceLoader.exists(DIRECTORY+str(file)): return false
	return _load_sequence(files.map(func(file): return DIRECTORY+str(file)))

func _load_sequence(paths: Array) -> bool:
	in_point=0.
	sequence_streams.resize(paths.size()); active=true; pending_path="sequence"
	var request_ids=[]
	# Register every piece before requests: cached results can arrive immediately.
	for i in paths.size():
		var request_id=_next_request(); request_ids.append(request_id); sequence_requests[request_id]=i
	for i in paths.size():
		if not _request_path(str(paths[i]),int(request_ids[i])): stop(); return false
	return true

func _begin(stream):
	if not stream is AudioStream: active=false; return
	if not counted: counted=true; active_players+=1
	player.stream=stream; player.play(in_point)

func ended():
	if visitor_lips:
		visitor_lips.clear()
		visitor_lips=null
	active=false
	if counted: counted=false; active_players=maxi(0,active_players-1)

func stop():
	ticket+=1; ended(); in_point=0.; pending_path=""; single_request=0; sequence_requests.clear(); sequence_streams.clear()
	if is_instance_valid(player): player.stop(); player.stream=null

func _exit_tree():
	stop()

func duration() -> float:
	return (player.stream.get_length()-in_point)/Pace.SPEECH_RATE if active and is_instance_valid(player) and player.stream!=null else 0.0
