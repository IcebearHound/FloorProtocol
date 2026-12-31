extends Node
signal skill_check_cue(kind: String)
const Hearing=preload("res://scripts/nearby_sounds.gd")
const Listener=preload("res://scripts/player_hearing.gd")
const Passage=preload("res://scripts/campaign/safe07_walk.gd")
const Wall=preload("res://scripts/through_wall.gd")
var wall: Wall
const Echo=preload("res://scripts/seventh_echo.gd")
const EastSignal=preload("res://scripts/campaign/east_signal.gd")
var echo=Echo.new()
var bearings: Control
const EnemyVoices=preload("res://scripts/enemy_voices.gd")
var enemies=EnemyVoices.new()
const Treads=preload("res://scripts/enemy_treads.gd")
var treads=Treads.new()

var game: Node
var samples={}
var drone: AudioStreamPlayer
var clock=0.0
var own_breath: AudioStreamPlayer
var pulse=0.0
var last_bell=-1
var music_a: AudioStreamPlayer
var music_b: AudioStreamPlayer
const BOW_SNAP="res://assets/audio/behind07/bow_snap.ogg"
var music_sting: AudioStreamPlayer
var sting_event=""
var sting_armed=false
var music_mode=""
var music_clock=0.0
var ambient_clock=12.0
var music_paths={}
var music_streams={}
var music_duck_left=0.0
var hush=0.
var requested_hush=0.
var ui_audio: Node
var pending_music=""
var pending_time=0.0
var music_context=""
# Levels sampled when the two existing decks cross into/out of the shaft.
var room_fade=0.
var room_in=0.
var room_out=0.
const MIX_BUSES=["Music","SFX","UI","Voice"]
static var Household: Script:
	get:
		if Household==null: Household=load("res://scripts/campaign/household_tasks.gd")
		return Household
static var Experience: Script:
	get:
		if Experience==null: Experience=load("res://scripts/campaign/five_day_experience.gd")
		return Experience
var voices: Array=[]
const EFFECT_VOICES=12
const SPATIAL_VOICES=16
var effect_pool: Array[AudioStreamPlayer]=[]
var spatial_pool: Array[AudioStreamPlayer3D]=[]
var voice_serial=0
var movement_tracks={}
var execution_tracks={}
const DEFAULT_SFX_IDS=[4,6,7,8,13,17,18,19,21,22,31,33,37,40,47,53,55,66,71,75,77,78,79,83,87,95,98,99,101,108,112,116,123]

var sfx_ids=DEFAULT_SFX_IDS.duplicate()

# One catalogue feeds the initial desk and the subsequent field reader.
static func effects(ids: Array) -> Dictionary:
	var paths={}
	paths["rain_tap"]="res://assets/audio/registry_rain/knuckle.ogg"
	for key in ["roomtone","bell","step","click","door","threat","heart","success"]:
		paths[key]="res://assets/audio/%s.wav" % key
	for id in ids:
		paths["alien_%03d" % id]="res://assets/library/sfx/%03d.wav" % id
	for kind in preload("res://scripts/campaign/night_uniform.gd").DYES:
		paths["porter_"+kind]="res://assets/audio/porter_%s.wav"%kind
	for key in ["attack_grab","attack_hit","attack_fall","attack_breath","cheek_slap","sleeve_swish"]:
		paths[key]="res://assets/audio/%s.wav" % key
	for key in ["bag_open","bag_close","cloth","switch","battery_insert","bandage","recorder_arm","scanner","pickup","work","step_metal","step_heavy","step_scrape"]:
		paths[key]="res://assets/audio/%s.wav" % key
	for key in ["lift_drive","lift_seal","drawer_slide","drawer_catch","case_clasp","foil_press"]: paths[key]="res://assets/night_round/"+key+".wav"
	for key in ["metro_arrival","metro_chime","metro_depart"]: paths[key]="res://assets/audio/"+key+".wav"
	var field=[
		"spindle_stop","spindle_return","door_knock","door_pound","locker_tap","locker_rattle",
		"lift_chime","handset","radio","record","b3_tap","b3_burr",
		"skill_check_warning","skill_check_good","skill_check_great","skill_check_miss",
		"desk_paper","desk_mug","desk_pen","desk_knock","desk_chair"
	]
	for key in field+preload("res://scripts/world_interaction_audio.gd").CUES.keys():
		paths[key]="res://assets/audio/field/%s.wav"%key
	paths.merge(preload("res://scripts/shoe_contact.gd").paths())
	paths.merge(preload("res://scripts/after_run.gd").paths())
	paths.merge(Wall.effects())
	paths.merge(Echo.paths(Echo.TEXTURES))
	paths.merge(EnemyVoices.paths())
	paths.merge(Treads.paths())
	paths.merge(preload("res://scripts/campaign/guest_foley.gd").paths())
	for key in ["throat","teeth","wash","shutter","drag","squall","tangle","draw","spit","drip","chest","joists","filament","parcel"]:
		paths["lung_"+key]="res://assets/inhale/"+key+".res"
	for key in preload("res://scripts/campaign/strike_foley.gd").SOURCES:
		paths["strike_"+key]="res://assets/inhale/"+key+".res"
	return paths

static func tracks() -> Dictionary:
	var paths={}
	var audio_paths=JSON.parse_string(FileAccess.get_file_as_string("res://assets/library/manifest.json")).audio
	for key in audio_paths:
		if key.begins_with("alien_"): continue
		if "Exploration" in key: paths.exploration=audio_paths[key]
		elif "Tense" in key: paths.tense=audio_paths[key]
		elif "victory" in key: paths.victory=audio_paths[key]
		elif "Dark" in key: paths.dark=audio_paths[key]
		elif "believe" in key: paths.menu=audio_paths[key]
		elif "Zombies" in key: paths.lockdown=audio_paths[key]
		else: paths.shadows=audio_paths[key]
	paths.platform="res://assets/audio/indexed/platform.wav"
	paths.terminal="res://assets/audio/indexed/terminal.wav"
	paths.at_the_door="res://assets/audio/behind07/at_the_door.ogg"
	paths.dead_circuit="res://assets/audio/behind07/dead_circuit.ogg"
	for theme in Wall.THEMES: paths[theme]=Wall.ROOT+theme+".ogg"
	paths.merge(Echo.paths(Echo.THEMES))
	return paths

const DESK_CUES=["click","door","bell","switch","recorder_arm","handset","desk_paper",
	"desk_mug","desk_pen","desk_knock","desk_chair","drawer_open","drawer_close","rain_tap"]

const FIELD_TAKES={
	"dry_cup":"res://assets/steep/dry_cup.wav",
	"step_wet":"res://assets/landing-step_wet.res",
	"bed_drip":"res://assets/landing-bed_drip.res",
	"bed_ring":"res://assets/landing-bed_ring.res",
}

static func startup_streams(desk_only: bool=false) -> Array:
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"): return []
	var paths=effects(DEFAULT_SFX_IDS)
	var music=tracks()
	var streams=preload("res://scripts/ui_sound.gd").paths().values()
	if not desk_only:
		return streams+paths.values()+music.values()+FIELD_TAKES.values()+[BOW_SNAP]
	for key in DESK_CUES:
		if paths.has(key): streams.append(paths[key])
	for key in Wall.THEMES: streams.append(music[key])
	return streams

# Desk controls and listening-room reels remain live during the handoff.
# Do not queue them again, even if the player is replaying one of them.
func field_streams() -> Array:
	var files=effects(sfx_ids)
	for key in samples: files.erase(key)
	var todo=files.values()+FIELD_TAKES.values()+[BOW_SNAP]
	for key in music_paths:
		if not music_streams.has(key): todo.append(music_paths[key])
	return todo

func _ready():
	ensure_buses()
	ui_audio=preload("res://scripts/ui_sound.gd").new()
	ui_audio.game=game
	add_child(ui_audio)
	if DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--audio-qa"):
		set_process(false)
		return
	prepare_effect_pools()
	music_paths=tracks()
	var office=game and game.has_meta("boot_loader") and game.supports_background_loading()
	if office:
		var paths=effects(sfx_ids)
		for key in DESK_CUES:
			if paths.has(key): samples[key]=load(paths[key])
		for key in Wall.THEMES: cache_track(key)
	if AudioServer.get_bus_index("Music")<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"Music")
		AudioServer.set_bus_send(AudioServer.bus_count-1,"Master")
	music_a=AudioStreamPlayer.new()
	music_b=AudioStreamPlayer.new()
	music_a.bus="Music"
	music_b.bus="Music"
	add_child(music_a)
	add_child(music_b)
	music_sting=AudioStreamPlayer.new()
	music_sting.bus="Music"
	add_child(music_sting)
	echo.mount(self)
	music_a.volume_db=-70
	music_b.volume_db=-70
	wall=Wall.new()
	add_child(wall)
	if not office: install_field_audio()

func cache_track(key: String,read: Dictionary={}):
	var stream=read[music_paths[key]] if read.has(music_paths[key]) else load(music_paths[key])
	# Ogg loops are authored in their import settings. Only WAVs need a local edit.
	if stream is AudioStreamWAV:
		stream=stream.duplicate()
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=int(stream.get_length()*stream.mix_rate)
	music_streams[key]=stream

# The desk handoff only adds missing streams. Never replace an active
# player's stream or restart the music when the last field file arrives.
func install_field_audio(read: Dictionary={},bleed: AudioStreamWAV=null):
	if is_instance_valid(drone) or not is_instance_valid(music_sting): return
	var paths=effects(sfx_ids)
	paths.merge(FIELD_TAKES)
	for key in paths:
		if not samples.has(key):
			samples[key]=read[paths[key]] if read.has(paths[key]) else load(paths[key])
	samples["safe07_bleed"]=bleed if bleed else preload("res://scripts/campaign/safe07_fault_sound.gd").bleed()
	Treads.prepare_bus()
	for key in music_paths:
		if not music_streams.has(key): cache_track(key,read)
	music_sting.stream=read[BOW_SNAP] if read.has(BOW_SNAP) else load(BOW_SNAP)
	drone=AudioStreamPlayer.new()
	drone.bus="SFX"
	drone.stream=samples.roomtone
	drone.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	drone.stream.loop_begin=0
	drone.stream.loop_end=int(drone.stream.get_length()*drone.stream.mix_rate)
	drone.volume_db=-26
	add_child(drone)
	if game and game.phase=="playing": drone.play()

static func ensure_buses():
	for bus in MIX_BUSES:
		if AudioServer.get_bus_index(bus)>=0: continue
		AudioServer.add_bus()
		var index=AudioServer.bus_count-1
		AudioServer.set_bus_name(index,bus)
		AudioServer.set_bus_send(index,"Master")

func ui(key: String,group: StringName=&""):
	if is_instance_valid(ui_audio): ui_audio.play(key,group)

func ui_notice(message: String):
	if is_instance_valid(ui_audio): ui_audio.notify(message)

func _exit_tree():
	var pooled: Array=[]; pooled.append_array(effect_pool); pooled.append_array(spatial_pool)
	for voice in pooled:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream=null
	voices.clear(); effect_pool.clear(); spatial_pool.clear()
	for player in [music_a,music_b,music_sting,wall,echo.cut]:
		if is_instance_valid(player):
			player.stop()
			player.stream=null
	if is_instance_valid(drone):
		drone.stop()
		drone.stream=null
	treads.pairs.clear()
	samples.clear()
	music_streams.clear()

func prepare_effect_pools():
	if not effect_pool.is_empty() or not spatial_pool.is_empty(): return
	for index in EFFECT_VOICES:
		var player=AudioStreamPlayer.new(); player.name="EffectVoice"+str(index); player.bus="SFX"
		add_child(player); effect_pool.append(player)
		player.finished.connect(finish_effect_voice.bind(player))
	for index in SPATIAL_VOICES:
		var player=AudioStreamPlayer3D.new(); player.name="SpatialVoice"+str(index); player.bus="SFX"
		player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		player.unit_size=3.0; player.max_distance=22
		add_child(player); spatial_pool.append(player)
		player.finished.connect(finish_effect_voice.bind(player))

func finish_effect_voice(player):
	if player==own_breath: own_breath=null
	enemies.attached.erase(player)
	voices.erase(player)
	if is_instance_valid(player):
		player.stream=null
		player.set_meta("sfx_key",""); player.set_meta("sfx_priority",-1)

static func effect_priority(key: String) -> int:
	if key.begins_with("safe07_"): return 2
	if key in ["cheek_slap","patio_impact","wing_drop"]: return 2
	if key.begins_with("strike_") or key in ["lung_throat","lung_teeth","lung_squall"]: return 2
	if key.begins_with("enemy_"): return 2 if EnemyVoices.urgent(key) else 1
	if key.begins_with("step") or key.begins_with("breath_") or key in ["work","cloth","click"]: return 0
	if key.begins_with("porter_") or key.begins_with("skill_check_") or key.begins_with("attack_") or key.begins_with("five_") or key in ["bell","threat","handset","b3_tap","b3_burr","lift_chime","door_pound","metro_arrival","metro_chime","metro_depart"]: return 2
	return 1

func take_effect_voice(pool: Array,key: String,priority: int):
	# Reuse idle voices; a busy pool may only replace an equal/lower priority
	# noncritical voice. Short warning/attack/train cues cannot be cut by steps.
	var idle=null; var oldest=null; var same=0
	for player in pool:
		if not is_instance_valid(player): continue
		if not player.playing:
			if player.stream!=null: finish_effect_voice(player)
			if idle==null: idle=player
			continue
		if player.get_meta("sfx_key","")==key: same+=1
		var existing=int(player.get_meta("sfx_priority",0))
		if existing>=2 or existing>priority: continue
		if oldest==null or existing<int(oldest.get_meta("sfx_priority",0)) or (existing==int(oldest.get_meta("sfx_priority",0)) and int(player.get_meta("sfx_serial",0))<int(oldest.get_meta("sfx_serial",0))): oldest=player
	if same>=(4 if priority!=1 else 3): return null
	var selected=idle if idle!=null else oldest
	if selected==null: return null
	if selected.playing: selected.stop()
	finish_effect_voice(selected)
	voice_serial+=1; selected.set_meta("sfx_key",key); selected.set_meta("sfx_priority",priority); selected.set_meta("sfx_serial",voice_serial)
	voices.append(selected)
	return selected

func effect(key: String,volume: float=-15,pitch: float=1.0,cut_on: Signal=Signal()):
	var priority=effect_priority(key)
	if key=="threat" and not sfx_ids.is_empty():
		key="alien_%03d" % sfx_ids.pick_random()
		volume-=4
	if not samples.has(key): return
	var p=take_effect_voice(effect_pool,key,priority)
	if p==null: return
	if key.begins_with("breath_"): own_breath=p
	duck_for_cue(key,samples[key].get_length())
	p.stream=samples[key]
	p.volume_db=volume
	p.pitch_scale=pitch
	p.play()
	if not cut_on.is_null():
		# A sighting can end after this slot has already been lent to a
		# footstep or a warning. Cut only this particular play, not the slot.
		var serial=p.get_meta("sfx_serial")
		var cut=func():
			if is_instance_valid(p) and p.playing and p.get_meta("sfx_serial")==serial:
				p.stop()
				finish_effect_voice(p)
		cut_on.connect(cut,CONNECT_ONE_SHOT)

func handset_ring(cut_on: Signal=Signal()):
	effect("handset",-14,1.,cut_on)

func skill_check_sound(kind: String):
	skill_check_cue.emit(kind)
	if kind in ["warning","good","great","miss"]:
		effect("skill_check_"+kind,-13 if kind=="warning" else -18)

func spatial(key: String,pos: Vector3,volume: float=-10,source: Node3D=null):
	var priority=effect_priority(key)
	if key=="threat":
		key="alien_%03d" % sfx_ids.pick_random()
		volume-=7
	elif key.begins_with("enemy_") and EnemyVoices.Voice.active_players>0:
		volume-=4. if priority==2 else 6.
	if not samples.has(key): return
	play_point(key,pos,volume,samples[key],.65 if key.begins_with("locker_") else 1.,source,false,priority)

func play_point(key: String,pos: Vector3,volume: float,stream: AudioStream,pitch: float,source: Node3D,screened: bool,priority: int=-1):
	# Inaudible sources do not consume a voice or displace nearby feedback.
	var distance=INF
	if is_instance_valid(game.local_player):
		distance=Listener.spatial_origin(game.local_player).distance_to(pos)
		if distance>22.: return
	var p=take_effect_voice(spatial_pool,key,effect_priority(key) if priority<0 else priority)
	if p==null: return
	if distance<14.:
		duck_for_cue(key,stream.get_length())
	p.stream=stream
	p.bus=Treads.SCREEN if screened else &"SFX"
	p.pitch_scale=pitch
	# Even directly beneath a siren, leave headroom for the lift motor.
	p.max_db=-8. if key.begins_with("safe07_") else 3.
	p.volume_db=volume
	p.global_position=pos
	if key.begins_with("enemy_"):
		p.pitch_scale=1.+.017*float(voice_serial%5-2)
		enemies.attach(self,p,source)
	p.play()
	if p.playing: mark_spatial_cue(key,pos,volume)

# A prop with its own moving/pitched source (the hand bell, for example)
# should put the same one-shot bearing on the optional hearing ring.
func mark_spatial_cue(key: String,pos: Vector3,volume: float):
	if not game.get("noise_cues") or game.phase!="playing": return
	var glyph=Hearing.kind(key)
	if glyph<0: return
	var layer=game.campaign.ui if is_instance_valid(game.campaign) and game.campaign.active else game.hud
	if not is_instance_valid(layer): return
	if is_instance_valid(bearings) and bearings.get_parent()!=layer:
		bearings.queue_free()
		bearings=null
	if not is_instance_valid(bearings):
		bearings=Hearing.new()
		bearings.mount(game,layer)
	bearings.sounded(glyph,pos,volume)

# Perception only: thin out the two continuous beds, never the SFX bus,
# voices or warnings. A scene asks again each frame; deletion, UI and
# interruptions release the mix without needing a matching "restore".
func hold_breath(weight: float):
	requested_hush=maxf(requested_hush,clampf(weight,0.,1.))

func conceal_breath(delta: float):
	# The footsteps outside a hiding place must be unmistakable. Duck
	# only the local runner; never hush a spatial or reused enemy voice.
	var p=game.local_player
	if is_instance_valid(p) and game.phase=="playing" and not game.ui_block and not p.hidden and not p.captured and not p.downed and hush<.09: return
	own_breath.volume_db=move_toward(own_breath.volume_db,-55.,delta*316.)
	if own_breath.volume_db<=-54.:
		own_breath.stop()
		finish_effect_voice(own_breath)

# The ambient bed and heartbeat follow the watched colleague. A public
# patrol at the same coordinates as a repeated room is not in that room.
func ambient_threat(player) -> Vector3:
	if not game.monsters.on_patrol_floor(player): return Vector3.INF
	var nearest=game.state.mimic if game.state.get("mimic_active",false) else Vector3.INF
	var distance=player.position.distance_squared_to(nearest)
	for m in game.state.get("monsters",[]):
		var gap=player.position.distance_squared_to(m.pos)
		if gap<distance:
			distance=gap
			nearest=m.pos
	return nearest

func _process(delta):
	clock+=delta
	if is_instance_valid(own_breath) and game: conceal_breath(delta)
	if game: enemies.update(self)
	if game and game.phase=="playing" and is_instance_valid(game.campaign) and game.campaign.active:
		hush=move_toward(hush,requested_hush,delta*(1.65 if requested_hush>hush else .42))
	else: hush=0.
	requested_hush=0.
	music_clock+=delta
	if is_instance_valid(music_a): update_music(delta)
	if is_instance_valid(drone):
		if game.phase=="playing" and not drone.playing: drone.play()
		elif game.phase!="playing" and drone.playing: drone.stop()
	if not game or game.phase!="playing" or not is_instance_valid(game.local_player):
		treads.patrol.clear()
		return
	if is_instance_valid(game.campaign) and game.campaign.active:
		treads.patrol.clear()
		var bed=-39. if game.campaign.public.stage in ["intake","safe_night"] else -30.
		if EastSignal.running(game.campaign.public.get("five_day",{})): bed=-62.
		drone.volume_db=lerpf(drone.volume_db,bed-12.*hush,minf(delta,1.))
		return
	var player=Passage.viewer(game)
	movement_audio()
	var zone=game.world.layout.at(player.position).id
	var pitch=.68 if zone=="pump" else .8 if zone=="power" else .9 if zone in ["medical","ward"] else .73 if zone in ["dense","holding"] else 1.0
	drone.pitch_scale=lerpf(drone.pitch_scale,pitch,minf(1,delta*.8))
	var w=ambient_threat(player)
	var distance=player.position.distance_to(w)
	drone.volume_db=lerpf(drone.volume_db,-26+clampf((12-distance)*.32,0,3),delta)
	ambient_clock-=delta
	if ambient_clock<=0:
		ambient_clock=randf_range(12,23) if player.monitor else randf_range(18,30)
		if distance<14 and not game.clear_line(player.position+Vector3(0,1.4,0),w+Vector3(0,1.4,0)):
			spatial("alien_%03d" % sfx_ids.pick_random(),w,-28)
	pulse+=delta
	if pulse>lerpf(1.6,.66,maxf(player.exposure/100.0,player.hide_pressure/120.0 if player.hidden else 0)):
		pulse=0
		if player.exposure>30 or distance<5 or (player.hidden and player.hide_pressure>=20):
			effect("heart",-24+minf(player.exposure*.08,7))
	var period=int(game.state.get("elapsed",0))
	if period!=last_bell:
		last_bell=period
		if period%48 in [36,40] and game.state.get("rules",[]).has("bell"):
			effect("bell",-10,.78 if period%48==40 else 1.0)

# Distance accumulator follows actual locomotion on every peer. Stationary
# entities, blocked routes and teleports cannot create phantom footsteps.
func moved(id: String,pos: Vector3,stride: float) -> bool:
	if not movement_tracks.has(id): movement_tracks[id]={"pos":pos,"distance":0.0}; return false
	var track=movement_tracks[id]
	var d=Vector2(pos.x-track.pos.x,pos.z-track.pos.z).length()
	track.pos=pos
	if d>1.5: track.distance=0.0; return false
	if d<.001: return false
	track.distance+=d
	if track.distance<stride: return false
	track.distance=fmod(track.distance,stride)
	return true

func movement_audio():
	treads.facility(self)
	var live=[]
	for p in game.players.values():
		if p.local: continue
		if p.death_until>game.state.elapsed:
			var token=str(p.peer_id)+":"+str(p.death_started)
			var t=game.state.elapsed-p.death_started
			var previous=execution_tracks.get(token,t-.05)
			for pair in [[.78,"attack_hit"],[1.43,"attack_fall"]]:
				if previous<pair[0] and t>=pair[0] and t-pair[0]<.2: spatial(pair[1],p.position,-16)
			execution_tracks[token]=t
		var id="peer_"+str(p.peer_id); live.append(id)
		if moved(id,p.position,.64 if not p.crouching else .72) and not p.captured and not p.hidden and p.death_until<=game.state.elapsed:
			spatial("step",p.position,-33 if p.crouching else -23)
	for id in movement_tracks.keys():
		if id not in live: movement_tracks.erase(id)
	if execution_tracks.size()>24: execution_tracks.clear()

func duck_for_cue(key: String,duration: float):
	# Only accepted effects and spatial cues within the listening radius
	# reach this hook; a distant peer cannot score a private apparition.
	echo.hear(key)
	if key=="cheek_slap" or key.begins_with("strike_") or key.begins_with("safe07_"): music_duck_left=maxf(music_duck_left,duration+.25)
	if key in ["patio_impact","wing_drop","door","door_knock","door_pound","handset","skill_check_warning","lift_chime","locker_tap","rain_tap","locker_rattle","lift_seal","radio","record","bell","threat","metro_arrival","metro_chime","metro_depart"] or key.begins_with("alien_") or key.begins_with("porter_") or (key.begins_with("enemy_") and not key.ends_with("_breath")):
		music_duck_left=maxf(music_duck_left,clampf(duration+.5,1.5,8.0))

static func chapter_music(view: Dictionary) -> Dictionary:
	var story=Experience.pacing(view)
	if not story.is_empty():
		return {"track":story.track,"db":story.db,"event":view.five_day.event,"danger":story.cue=="story_danger"}
	var stage=str(view.get("stage","home"))
	if stage=="home":
		var day=int(view.get("day",1))
		if Household.evening(view): return {"track":"dark","db":-32.0}
		if day<=2: return {"track":"shadows","db":-35.0}
		if day<=4: return {"track":"dark","db":-32.0}
		return {"track":"shadows","db":-29.0}
	match stage:
		"intake","safe_night","morning": return {"track":"exploration","db":-35.0}
		"complete": return {"track":"victory","db":-28.0}
		"failed","failure": return {"track":"dark","db":-32.0}
		_: return {"track":"dark","db":-30.0}

static func facility_music(area: String,tense: bool,remaining: float,metro: bool=false,ambush: bool=false) -> String:
	if remaining<75: return "lockdown"
	if tense or ambush: return "tense"
	if metro: return "platform"
	if area in ["pump","power","medical"]: return "shadows"
	if area in ["archive","holding","dense","ward"]: return "dark"
	return "exploration"

func music_selection() -> Dictionary:
	if is_inside_tree() and get_tree().has_group("last_shift_film"): return {"track":"menu","db":-80.,"context":"last_shift_film"}
	var selection={"track":"menu","db":-28.0,"context":game.phase}
	if game.phase in ["menu","lobby","connecting"]: selection.db=-20.0
	var c=game.campaign
	var chapter=is_instance_valid(c) and c.active and game.phase=="playing"
	if game.phase=="result": selection.track="victory" if game.state.get("result","")=="success" else "dark"
	elif chapter:
		if c.failure: return {"track":"dark","db":-34.0,"context":"chapter:failure"}
		selection.merge(chapter_music(c.public),true)
		selection.context="chapter:"+str(c.public.get("stage","home"))
	elif game.phase=="playing" and is_instance_valid(game.local_player):
		var p=Passage.viewer(game)
		var tense=p.exposure>=55 or p.captured
		if not tense and game.monsters.on_patrol_floor(p):
			tense=game.monsters.nearest_distance(p.position)<7 or (game.state.get("mimic_active",false) and p.position.distance_to(game.state.mimic)<8)
		var area=game.world.layout.at(p.position).id
		var metro=is_instance_valid(game.subway) and game.subway.enabled and p.position.z>28
		selection.metro=metro
		selection.area=area
		selection.track=facility_music(area,tense,float(game.state.get("remaining",999)),metro,metro and game.state.get("metro",{}).get("stage","")=="ambush")
		selection.db=-26.0 if selection.track in ["tense","lockdown"] else -32.0 if metro else -30.0
	return selection

# Only accent a witnessed change in a public story beat. Loading mid-chase,
# repeated snapshots and a second wave of the same intrusion stay silent.
func update_sting(selection: Dictionary,paused: bool,target: float,delta: float):
	var event=str(selection.get("event",""))
	var danger=selection.get("danger",false)
	if event!=sting_event:
		sting_event=event
		sting_armed=not event.is_empty() and not danger
		music_sting.stop()
	if not danger or paused:
		if danger: sting_armed=false
		if music_sting.playing: music_sting.stop()
		return
	# Share the score's voice, clue and listening attenuation, not an SFX slot.
	if sting_armed:
		sting_armed=false
		music_sting.volume_db=target+7.
		music_sting.play()
	elif music_sting.playing:
		music_sting.volume_db=move_toward(music_sting.volume_db,target+7.,delta*96.)

func update_music(delta: float):
	music_duck_left=maxf(0.0,music_duck_left-delta)
	var selection=music_selection()
	var mode=str(selection.track)
	var previous=echo.cue
	echo.advance(game,selection,delta)
	var incident=selection.has("recording")
	var desired=selection.recording if incident else Wall.recording(selection)
	if not music_streams.has(desired): return
	if desired!=pending_music: pending_music=desired; pending_time=0.0
	else: pending_time+=delta
	var ambient_only=Echo.ambient(previous) and Echo.ambient(echo.cue)
	var urgent=selection.context!=music_context or mode in ["tense","lockdown"] or not ambient_only
	# Immediate danger/lifecycle cues; require stable location for ambient changes.
	if music_a.stream!=music_streams[desired] and (urgent or pending_time>=2.5 or music_mode==""):
		music_clock=0
		var old=music_a
		music_a=music_b
		music_b=old
		# Reverse an in-flight fade without restarting the previous track.
		if music_a.stream!=music_streams[desired] or not music_a.playing:
			music_a.stop()
			music_a.stream=music_streams[desired]
			music_a.volume_db=-70
			music_a.play()
		room_fade=0.
		var was_section=previous in ["sounding","duplicate","queue"]
		if selection.has("hy07") or (was_section and not incident and mode not in ["tense","lockdown"] and game.phase=="playing"):
			room_fade=1.
			room_in=db_to_linear(music_a.volume_db)
			room_out=db_to_linear(music_b.volume_db)
	if music_a.stream==music_streams[desired]: music_mode=mode
	music_context=selection.context
	var c=game.campaign
	var chapter=is_instance_valid(c) and c.active and game.phase=="playing"
	var target=float(selection.db)
	# Raise the new underscores out of the room tone without raising the
	# bow accent, dialogue or monitor bed. Keep the post-escape valley.
	var gain=0.
	if not incident and selection.has("event") and not c.public.five_day.get("failed",false):
		match mode:
			"shadows": gain=9.
			"dark","tense": gain=6.
			"at_the_door","dead_circuit": gain=3.
	if game.phase=="menu" and is_instance_valid(game.hud) and game.hud.modal=="cg": target=-55.0
	if game.phase=="playing" and game.ui_block: target-=7.0
	if game.phase=="playing" and is_inside_tree() and get_tree().has_group("phone_soundtrack"): target=-80.
	if chapter:
		target-=14.*hush
		if not game.ui_block and not c.actions.talking.is_empty(): target-=7.0
		if c.paused: target=-55.0
	if is_instance_valid(game.reception) and game.reception.talking: target-=7.0
	var clue=music_duck_left>0 or preload("res://scripts/dialogue/qwen_voice.gd").active_players>0
	if selection.has("event") and c.five_day is RefCounted:
		clue=clue or c.five_day.media.voice_active()
	if clue: target-=9.0
	# Let actual nearby movement cut through while the operator looks at a screen.
	var monitor=game.phase=="playing" and is_instance_valid(game.local_player) and game.local_player.monitor
	if monitor: target-=5
	# Duck only the gameplay decks, never the Music bus or its saved fader.
	# The non-looping east score seeks with the spoken order and picture.
	if chapter and EastSignal.running(c.public.get("five_day",{})): target=-78.
	update_sting(selection,chapter and c.paused,target,delta)
	var quiet=chapter and not clue and not monitor and not game.ui_block and hush<.05 and c.actions.talking.is_empty()
	wall.advance(self,selection,quiet and not incident,delta)
	var attenuation=target-float(selection.db)
	echo.accent(self,selection,attenuation,delta)
	if incident and not (chapter and c.paused): target=float(selection.level)+attenuation
	if quiet and not c.paused: target+=gain
	# Ordinary events and danger keep their rapid attack. Only the three
	# sustained tapes use a power crossfade, starting at the actual mix
	# when the listener turns back halfway across a threshold.
	if room_fade>0. and mode not in ["tense","lockdown"] and (not incident or selection.has("hy07")):
		room_fade=maxf(.0,room_fade-delta/1.92)
		var blend=smoothstep(.0,1.,1.-room_fade)
		var level=db_to_linear(target)
		music_a.volume_db=linear_to_db(maxf(.000317,sqrt(lerpf(room_in*room_in,level*level,blend))))
		music_b.volume_db=linear_to_db(maxf(.000317,room_out*sqrt(1.-blend)))
		if room_fade<=0.: music_b.stop()
		return
	room_fade=0.
	# Short apparitions can end before a normal room fade has opened.
	var attack=184. if incident else 120. if mode=="tense" else 48.
	music_a.volume_db=move_toward(music_a.volume_db,target,delta*attack)
	music_b.volume_db=move_toward(music_b.volume_db,-70,delta*(54. if incident else 30.))
	if music_b.volume_db<=-69 and music_b.playing: music_b.stop()
