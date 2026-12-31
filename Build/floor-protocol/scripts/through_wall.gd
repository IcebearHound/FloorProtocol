extends AudioStreamPlayer3D
## Local hauntings, never network events or an enemy locator. One physical
## source stays where it sounded, even if the listener turns or walks away.
var Layout: Script:
	get:
		if Layout==null: Layout=load("res://scripts/campaign/neighborhood_layout.gd")
		return Layout
const ROOT="res://assets/audio/through_wall/"
const THEMES=["register","plaster","hollow","tendon","triage","downline"]
const LEVELS={
	"ceiling":-15., "plumbing":-16., "porcelain":-22., "sill":-19., "pane":-18.,
	"insulator":-22., "wire":-23., "enamel":-20., "stretcher":-20., "tunnel":-14.
}
const HOME=["ceiling","plumbing","porcelain","pane","sill"]
const STREET=["insulator","wire"]
const WARD=["stretcher","enamel","plumbing"]
const BELOW=["tunnel","wire","plumbing","insulator"]
const ANCHORS={"plumbing":"pipe","porcelain":"five_parcel_shelf","pane":"five_side_window",
	"enamel":"five_medical_table","stretcher":"five_medical_isolation"}
var rng=RandomNumberGenerator.new()
var delay=8.
var previous=""
var episode=""

static func effects() -> Dictionary:
	var files={}
	for key in LEVELS: files["wall_"+key]=ROOT+key+".ogg"
	return files

# Keep the logical mood for gameplay and the original recordings for the
# lobby and facility. Both sides of a door share the same listening theme.
static func recording(selection: Dictionary) -> String:
	if selection.context=="menu": return "register"
	if not selection.has("event"): return selection.track
	match selection.track:
		"shadows":
			match selection.event:
				"D3-02": return "triage"
				"E-01","E-02": return "downline"
				_: return "plaster"
		"dark": return "hollow"
		"tense": return "tendon"
	return selection.track

func _ready():
	name="ThroughWall"
	bus="SFX"
	unit_size=3.8
	max_distance=18.
	max_db=-12.

func palette(c,at: Vector3) -> Array:
	if at.y-c.ORIGIN.y< -1.5: return BELOW
	var desk=c.targets.get("five_medical_table")
	if is_instance_valid(desk) and at.distance_squared_to(desk.global_position)<144.: return WARD
	if Layout.contains_home(c,at+Vector3.UP*.08): return HOME
	return STREET

func emit_at(c,at: Vector3,bank: Dictionary):
	var options=palette(c,at).duplicate()
	options.erase(previous)
	previous=options[rng.randi_range(0,options.size()-1)]
	var anchor=c.targets.get(ANCHORS.get(previous,""))
	if is_instance_valid(anchor) and anchor.global_position.distance_squared_to(at)<100.:
		global_position=anchor.global_position
	else:
		var height=4.2 if previous=="ceiling" else rng.randf_range(.4,2.8)
		var radius=2.4 if previous in ["ceiling","sill","pane"] else 4.6
		global_position=at+Vector3(radius,height,0).rotated(Vector3.UP,rng.randf_range(0,TAU))
	stream=bank["wall_"+previous]
	pitch_scale=rng.randf_range(.86,1.02)
	volume_db=LEVELS[previous]
	play()

func advance(sound,selection: Dictionary,quiet: bool,delta: float):
	var event=str(selection.get("event",""))
	var c=sound.game.campaign
	var p=sound.game.local_player
	if event!=episode:
		episode=event
		delay=rng.randf_range(8.,14.)
		stop()
	if event.is_empty(): return
	# Leave the whole clue window free, including the decay of a sound
	# already started. Never catch up on missed cues after a pause.
	var blocked=not quiet or not is_instance_valid(p) or c.paused or c.public.five_day.get("failed",false) \
			or selection.track in ["tense","at_the_door","exploration"] or event=="D5-01"
	if not blocked:
		blocked=sound.game.campaign_loading.busy or not Layout.active(c) or c.life_view.sleeping \
				or p.hidden or p.downed or p.captured or not c.five_day.local_hold.is_empty() \
				or not is_instance_valid(c.five_day.exchange.c) or not c.five_day.exchange.line().is_empty()
	if blocked:
		delay=maxf(delay,3.)
		if playing:
			volume_db=move_toward(volume_db,-65.,delta*280.)
			if volume_db<=-64.: stop()
		return
	delay-=delta
	if delay>0. or playing: return
	if load("res://scripts/campaign/five_day_experience.gd").foreground_scene(c.public):
		delay=3.
		return
	emit_at(c,p.global_position,sound.samples)
	delay=rng.randf_range(24.,43.)
