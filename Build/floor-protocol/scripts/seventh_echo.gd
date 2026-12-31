extends RefCounted
## Local score for witnessed incidents. Nothing here rolls a story event,
## reads a puzzle answer or writes to a snapshot. The chapter still owns
## its logical mood, including the shared tune for real and false callers.
const Section=preload("res://scripts/campaign/safe07_score.gd")
const ROOT="res://assets/audio/seventh_echo/"
# Only the catalogue is needed at the desk. The lens loads the actual
# station clocks and hazard logic with the passenger view, not at boot.
const RAIL_THEMES=["rail_ward","rail_kiln","rail_claim","rail_switch","rail_print","rail_hooks","rail_veil","rail_flood"]
const RAIL_TEXTURES=["rail_nurse","rail_castor","rail_foundry","rail_heat","rail_pawl","rail_press",
	"rail_horn","rail_train","rail_reel","rail_shutter","rail_chain","rail_drag",
	"rail_chime","rail_silk","rail_suck","rail_jaw",
	"rail_ironlung","rail_furnace","rail_luggage","rail_points","rail_flash","rail_inversion","rail_bow","rail_reflux"]
const THEMES=["procession","undertow","negative","carrier","peristalsis","rail","suture","hollow_roost"]+Section.THEMES+RAIL_THEMES
const TEXTURES=["lintel","siphon","crease","splice","rend","cable","patio_impact","wing_drop","plank_seat",
	"talon_0","talon_1","talon_2","talon_3","talon_4"]+RAIL_TEXTURES
# Recording, mix level, optional cut-in foley. Empty cuts leave the first
# beat to a physical knock, the handbell, a voice or a contact animation.
const CUES={
	"banquet":["procession",-19.,"lintel"],
	"seventh":["procession",-16.,""],
	"shadow":["negative",-19.,"crease"],
	"clock":["negative",-36.,""],
	"eaves":["suture",-22.,""],
	"locked":["rail",-23.,""],
	"bedside":["suture",-17.,"lintel"],
	"glass":["suture",-19.,""],
	"picture":["negative",-17.,"splice"],
	"poster":["negative",-21.,""],
	"receiver":["carrier",-19.,"splice"],
	"listen":["carrier",-23.,""],
	"current":["undertow",-17.,"siphon"],
	"rain":["undertow",-18.,""],
	"four":["undertow",-20.,""],
	"march":["procession",-19.,""],
	"silk":["suture",-18.,"rend"],
	"hunted":["peristalsis",-16.,""],
	"grasp":["peristalsis",-14.,""],
	"tether":["tendon",-17.,""],
	"quarry":["rail",-19.,"cable"],
	"iron":["rail",-17.,""],
	"roost":["hollow_roost",-21.,""],
	"circuit":["dead_circuit",-23.,"splice"],
	"inspection":["suture",-21.,""],
	"outage":["carrier",-16.,""],
	"veil":["rail_veil",-12.5,""],
	"hooks":["rail_hooks",-15.,""],
	"flood":["rail_flood",-13.,""],
	"ward":["rail_ward",-15.5,""],
	"kiln":["rail_kiln",-16.,""],
	"claim":["rail_claim",-14.,""],
	"switch":["rail_switch",-14.,""],
	"print":["rail_print",-15.5,""],
	"film":["suture",-19.,""],
	"stop":["rail",-21.,""],
	"queue":["countertone",-20.,""],
	"sounding":["halfpitch",-14.5,""],
	"duplicate":["undercopy",-15.5,""],
}
const DETOURS=["shadow","quarry","current"]
const RAIN={"dial":"receiver","climb":"glass","sill":"glass","wick":"silk",
	"soles":"rain","borrow":"shadow","crossing":"rain"}
# Use the actual sound edge, not the spawning of an invisible set. Several
# of these actors spend most of their lives waiting for the player to look.
const FOLEY={
	"other_extension":"receiver","other_jamb":"receiver","other_coil":"listen",
	"other_listen":"listen","other_axle":"quarry","other_convoy":"quarry",
	"other_collar":"silk","other_fall":"silk","other_glass":"glass","other_thread":"glass",
	"other_bed":"bedside","other_sheet":"bedside","other_wake":"bedside",
	"other_wire":"circuit","other_molt":"circuit","other_bellows":"quarry","other_ratchet":"quarry",
	"other_commute":"current","other_station":"current","other_release":"current",
	"other_rescue":"rain","other_shed":"rain","other_freight":"quarry","other_stub":"quarry",
	"feast_porcelain":"banquet","feast_reply":"banquet","supper_answer":"banquet",
	"cinder_roll":"bedside","cinder_scrabble":"bedside","cinder_signal":"bedside",
	"bed_drip":"rain","bed_ring":"receiver","step_wet":"rain","five_reverse_breath":"glass",
	"lung_shutter":"glass","lung_draw":"glass","lung_chest":"outage","lung_joists":"outage",
	"lung_filament":"outage","five_glass":"glass","paper_throat":"shadow"
}
var cue=""
var heard=""
var decay=0.
var scope=""
var cooldown=0.
var cut: AudioStreamPlayer

static func ambient(key: String) -> bool:
	return key in ["","eaves","locked"]

static func paths(keys: Array) -> Dictionary:
	var files={}
	for key in keys: files[key]=ROOT+key+".ogg"
	return files

func mount(sound):
	cut=AudioStreamPlayer.new()
	cut.name="IncidentCut"
	cut.bus="SFX"
	sound.add_child(cut)

func hear(key: String):
	var signature=FOLEY.get(key,"")
	if signature=="" and key.begins_with("other_"): signature="shadow"
	if signature=="": return
	# Do not alternate tracks on each step, or play a deferred scare after
	# a higher-priority incident ends.
	if decay<=0.: heard=signature
	decay=6.5

# Only project public milestones here. The door's answer, the safe drum,
# the correct train and the hidden outcome of a footprint are never inputs.
static func beat(f: Dictionary,peer: int) -> String:
	var done=f.get("done",{})
	var world=f.get("world",{})
	var event=str(f.event)
	match event:
		"D1-02":
			var invite=world.get("invitation",{})
			if int(invite.get("grabbed",0))==peer or int(invite.get("pending",0))==peer: return "grasp"
			if done.has("threshold") and not done.has("retreat") and not done.has("escape"): return "inspection"
		"D1-03":
			var pane=world.get("window",{})
			if pane.get("face",false) and not done.has("board"): return "glass"
			if pane.get("hits",0)>0 and not done.has("window"): return "listen"
		"D1-04":
			if done.has("incoming") and not done.has("callback"): return "listen"
		"D2-02":
			if done.has("load") and not done.has("latch"): return "listen"
		"D2-03":
			if world.get("fuel",{}).has("road") and not world.fuel.road.called: return "quarry"
		"D3-02":
			var clinic=world.get("clinic",{})
			if clinic.get("bed_crossing",false) and not clinic.get("bed_clear",false): return "silk"
		"D3-03":
			if done.has("pack") and not done.has("window"): return "glass"
		"D3-06":
			if world.get("night",{}).get("face_started",false) and not done.has("face"): return "bedside"
			var night=world.get("night",{})
			if night.get("started",false) and not night.get("fallen",false): return "roost"
			if done.has("breach") and not night.get("started",false): return "iron"
		"D4-02","D4-03","D4-04":
			var link=world.get("watch_link",{})
			if link.get("event","")==event and link.get("posts",{}).has(str(peer)): return "receiver"
			if event=="D4-03" and not done.has("live"): return "glass" if done.has("wake") else "bedside"
			if event=="D4-04" and done.has("bot") and not done.has("close"): return "hunted"
			if event=="D4-04" and done.has("close") and not done.has("repair"): return "inspection"
		"D5-01":
			return "march" if world.get("siege",{}).get("deployed",false) else "listen"
		"D5-03":
			if done.has("breaker") and not done.has("return"): return "quarry"
		"D5-04":
			if not done.has("delay") and not world.get("refuge_pressure",{}).get("doors",{}).is_empty(): return "hunted"
		"D5-05":
			if done.has("descend") and not done.has("back"): return "iron"
			if not done.has("back") and not done.has("correction"): return "listen"
		"D5-06":
			var hatch=world.get("hatch_struggle",{})
			if hatch.get("grabbed",false) and not hatch.get("released",false): return "grasp"
			if not hatch.is_empty() and not hatch.get("latched",false): return "iron"
		"D5-07":
			if world.get("medical_care",{}).get("rotation",{}).get("active",false): return "inspection"
		"E-01":
			if world.get("evacuation",{}).get("route",{}).get("gate_secured",false) and not done.has("steps"): return "shadow"
		"E-02":
			if done.has("batch") and not done.has("answer"): return "receiver"
			if done.has("terminal") and not done.has("train"): return "stop"
	return ""

static func reception(view: Dictionary,peer: int) -> String:
	var safe=view.get("safe07",{})
	if view.get("stage")=="intake" and safe.get("activities",{}).get(str(peer),{}).get("action","")=="eat": return "shadow"
	if view.get("stage")=="morning":
		var facts=view.get("evidence",{})
		if view.has("safe07_dispatch"): return "stop"
		if facts.has("morning_log") and facts.has("morning_list"): return "listen"
		if facts.has("morning_knock") and not facts.has("morning_list"): return "inspection"
	return ""

static func rain(w,p,f: Dictionary) -> String:
	if not is_instance_valid(w.rain): return ""
	var scene=w.rain.scene
	if is_instance_valid(scene) and is_instance_valid(scene.coat):
		var row=f.world.get("rain",{})
		if row.get("peer")==p.peer_id or scene.coat.global_position.distance_squared_to(p.global_position)<144.:
			match scene.mode:
				"rush","snatch","hit": return "hunted"
				"held","listen","call": return "inspection"
				"track","gone","lost","miss","retreat": return ""
				_: return "rain"
	var weather=w.rain.weather
	if not is_instance_valid(weather): return ""
	if is_instance_valid(weather.upstairs) and weather.upstairs.shot!=weather.upstairs.QUIET: return "bedside"
	if is_instance_valid(weather.clock) and weather.clock.stop_at>=0: return "clock"
	if is_instance_valid(weather.across) and weather.across.phase!=weather.across.IDLE: return "listen"
	return RAIN.get(weather.scene,"")

static func witnessed(c,p) -> String:
	var w=c.five_day
	var f=c.public.five_day
	if f.event=="E-02":
		# Follow the lens through contact and spectating. Never replace
		# the passenger's tape with a hit back on the B10 platform.
		var lens=w.evacuation.journey.lens
		if is_instance_valid(lens) and lens.visible and is_instance_valid(lens.stage):
			if is_instance_valid(lens.film): return "film"
			return lens.stage.kind if lens.stage.kind in CUES else ""
	if p.impact.left>0.: return "grasp"
	var air=w.air
	# A held passenger, not every peer in the same street.
	var detour=air.lost.mine
	if detour and is_instance_valid(detour.stage) and detour.traveller==p: return DETOURS[detour.row.kind]
	if air.occupant==p: return "four"
	if is_instance_valid(c.life_view.dream): return "bedside"
	if c.dialogue_audio.replay.active: return "picture"
	if f.event=="D3-06" and beat(f,p.peer_id)=="roost": return "roost"
	if p.advert.active: return "poster"
	if w.seventh.night and is_instance_valid(w.seventh.house):
		if w.seventh.inside(p.global_position): return "seventh"
		if p.global_position.distance_squared_to(w.seventh.landing())<13.: return "banquet"
	var landing=c.elevator.landing_door
	if is_instance_valid(landing) and landing.awake and landing.linger>0.: return "eaves"
	if f.event=="D3-01" and w.hospital.echo.peeked and is_instance_valid(w.hospital.echo.visitor): return "shadow"
	if f.event=="D2-03" and w.laundry.stride.seen_at>=0.: return "shadow"
	if f.event=="E-02":
		var passenger=w.evacuation.route.phantom
		if f.done.has("board") and is_instance_valid(passenger) and passenger.is_visible_in_tree(): return "glass"
	if is_instance_valid(air.storm.sheet) and air.storm.sheet.shelter>.05: return "current"
	var wave=air.procession(c)
	for walker in wave.get("line",[]):
		if walker[2]<0. and walker[0].distance_squared_to(p.global_position)<256.: return "march"
	var trail=air.trail(c)
	if not trail.is_empty() and trail.peer==p.peer_id and trail.phase!="dry":
		return "hunted" if trail.phase=="draw" else "rain"
	if is_instance_valid(air.circuit) and is_instance_valid(air.circuit.panel) and air.circuit.panel.visible: return "outage"
	if f.event=="D4-04" and w.lure.loss.witness: return "picture"
	var customer=f.world.get("actors",{}).get("shop_customer",{})
	if f.event=="D1-05" and float(c.public.total_time)-float(customer.get("flicker_at",-100.))<4.:
		var shop=w.actors.get("shop_customer")
		if is_instance_valid(shop) and p.global_position.distance_squared_to(shop.global_position)<196.: return "picture"
	return rain(w,p,f)

static func facility(g,p,selection: Dictionary) -> String:
	var s=g.state
	if p.impact.left>0. or s.get("grip",{}).has(p.peer_id) or p.captured: return "grasp"
	if p.hidden and p.hide_pressure>0.: return "inspection"
	if s.has("rules") and preload("res://scripts/night_bell.gd").active(s): return "listen"
	if selection.get("metro",false):
		var train=s.get("metro",{})
		if train.get("stage")=="ambush": return "grasp"
		if train.get("stage")=="docked" and train.get("facts",{}).get("window_shadow",false): return "glass"
	if selection.track=="lockdown": return ""
	if selection.track=="tense": return "hunted"
	var arrival=s.get("intake_arrival",{})
	if arrival.has("trip_at") and float(s.elapsed)-float(arrival.trip_at)<10.: return "outage"
	if is_instance_valid(g.reception) and g.reception.talking: return "listen"
	if not selection.get("metro",false) and s.has("terraced"):
		var spatial=Section.cue(s,p.position,Section.Walk.lane(s,p))
		if spatial!="": return spatial
	match selection.get("area",""):
		"ward","medical": return "eaves"
		"holding","dense": return "locked"
	return ""

func select_scene(g,selection: Dictionary) -> String:
	var p=g.local_player
	if not is_instance_valid(p): return ""
	var c=g.campaign
	if not is_instance_valid(c) or not c.active: return facility(g,p,selection)
	if not selection.has("event"):
		if decay>0.: return heard
		return reception(c.public,p.peer_id)
	var f=c.public.five_day
	# Previews and audio fixtures can provide the public script without
	# installing the real street, actors or player presentation.
	if c.five_day is RefCounted and is_instance_valid(c.five_day.root):
		var seen=witnessed(c,p)
		if seen!="": return seen
	if selection.danger:
		if f.event=="D5-05": return "iron"
		if f.event=="D2-04": return "tether"
		return "hunted"
	if decay>0.: return heard
	return beat(f,int(p.peer_id))

func advance(g,selection: Dictionary,delta: float):
	var c=g.campaign
	var chapter=is_instance_valid(c) and c.active
	var live=g.phase=="playing" and not (chapter and (c.failure or c.public.get("five_day",{}).get("failed",false)))
	var loading=g.get("campaign_loading")
	var next_scope=str(selection.context)+":"+str(selection.get("event",""))
	var fresh=live and not scope.is_empty() and scope==next_scope
	if not fresh or (loading and loading.busy):
		cue=""; heard=""; decay=0.
		if cut.playing: cut.stop()
	if not live or (loading and loading.busy):
		scope=""
		return
	scope=next_scope
	cooldown=maxf(0.,cooldown-delta)
	var paused=chapter and c.paused
	var previous=cue
	if paused:
		if cut.playing: cut.stop()
	else:
		decay=maxf(0.,decay-delta)
		cue=select_scene(g,selection)
		if cue!=heard:
			heard=""
			decay=0.
	if cue=="": return
	var spec=CUES[cue]
	selection.recording=spec[0]
	selection.level=spec[1]
	if not paused and spec[0] in RAIL_THEMES:
		selection.level+=c.five_day.evacuation.journey.lens.score.level
	if spec[0] in Section.THEMES:
		selection["hy07"]=true
		selection.level+=Section.adjustment(g.state,cue,g.local_player.position,Section.Walk.lane(g.state,g.local_player),g.local_player.peer_id)
	if fresh and cue!=previous and cooldown<=0. and spec[2]!="" and not g.ui_block:
		selection.cut=spec[2]
		cooldown=7.

func accent(sound,selection: Dictionary,attenuation: float,delta: float):
	if selection.has("cut") and not sound.music_sting.playing and attenuation> -12.:
		cut.stream=sound.samples[selection.cut]
		cut.volume_db=-16.+attenuation
		cut.play()
	elif cut.playing:
		cut.volume_db=move_toward(cut.volume_db,-16.+attenuation,delta*120.)
