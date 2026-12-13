extends RefCounted
## Saved host cues; clients only play baked speech at the real sound source.
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Identity=preload("res://scripts/campaign/five_day_care_identity.gd")
const SOURCE_WAIT_SECONDS=5.0
const LINES={
	"nurse_solo":{"speaker":"林护士","text":"听得见。你慢点说，伤在哪儿？","role":"radio"},
	"nurse_group":{"speaker":"林护士","text":"我听见了。你们一个人说，别一起说。","role":"radio"},
	"patient_reply":{"speaker":"伤者","text":"手臂被咬了。疼，手还能动。","role":"patient"},
	"nurse_kit":{"speaker":"林护士","text":"之前那个包还在不在？拿过来，先打开。","role":"radio"},
	"nurse_material":{"speaker":"林护士","text":"污染的布放开，用密封敷料。把灯照在手臂上。","role":"radio"},
	"patient_tender":{"speaker":"伤者","text":"轻点，轻点。","role":"patient"},
	"helper_hold":{"speaker":"照料者","text":"我拿着，你松手。","role":"helper"},
	"nurse_record":{"speaker":"林护士","text":"处理完，把时间和用过的东西记下来。天亮交给医护。","role":"radio"},
	"aunt_outside":{"speaker":"张阿姨","text":"伤哪儿了？开门，阿姨给你看看。","role":"outside"}
}
var _care: WeakRef
var care:
	get: return _care.get_ref() if _care else null
var seen={}
var pending=[]
var voice
func setup(owner):
	_care=weakref(owner); seen={}; pending=[]
	# A restored checkpoint does not replay its earlier bedside conversation.
	var restored=owner.state() if owner.c.game.authority else owner.c.public.get("five_day",{}).get("world",{}).get("medical_care",{})
	for cue in restored.get("speech_cues",[]): seen[str(cue.key)]=true
func queue(key: String,token=""):
	if not LINES.has(key) or care.state().is_empty(): return
	var s=care.state()
	if not s.has("speech_cues"): s["speech_cues"]=[]
	if s.speech_cues.any(func(row): return row.key==key): return
	s.speech_cues.append({"key":key,"token":token,"at":float(care.c.model.data.five_day.get("event_seconds",0))})
func tick():
	var s=care.state(); var f=care.c.model.data.five_day
	if f.event!="D5-07" or s.is_empty(): return
	var opened=s.get("speech_cues",[]).any(func(row): return row.key in ["nurse_solo","nurse_group"])
	if not opened and float(f.event_seconds)>2 and care.injured_id()!=0 and s.guidance=="nurse":
		queue("nurse_solo" if care.c.game.players.size()==1 else "nurse_group")
		queue("patient_reply",str(f.injury.token)); queue("nurse_kit")
	var hold=f.holds.get("dress",{})
	if float(hold.get("progress",0))>0 and care.c.game.players.has(int(hold.get("actor",0))) and care.guard("dress",int(hold.get("actor",0))).is_empty():
		queue("patient_tender",str(f.injury.token))
		if int(hold.actor)!=care.injured_id(): queue("helper_hold",str(care.c.member_tokens.get(int(hold.actor),"")))
func source(cue: Dictionary) -> Dictionary:
	var role=LINES[cue.key].role; var c=care.c
	if role=="radio": return {"at":care.w.station_target("pipe").global_position,"label":"护士站 · 原联系频道"}
	if role=="outside": return {"at":c.targets.bath_door.global_position+Vector3(0,0,.55),"label":"卫生间门外 · 未核验的声音"}
	var id=0
	for peer in c.game.players:
		if Identity.token(c,int(peer))==str(cue.token): id=int(peer); break
	var p=c.game.players.get(id)
	if not is_instance_valid(p): return {}
	return {"at":p.global_position+Vector3.UP*1.2,"player":p,"label":"伤者" if role=="patient" else "照料者"}
static func current(key: String,s: Dictionary,f: Dictionary) -> bool:
	if LINES[key].role=="radio" and s.get("guidance","")!="nurse": return false
	var treated=f.get("injury",{}).get("treated",false)
	if key in ["nurse_solo","nurse_group","patient_reply"]: return not treated and not s.get("opened",false)
	if key=="nurse_kit": return not s.get("opened",false) and not treated
	if key=="nurse_material": return s.get("opened",false) and not s.get("consumed",false) and not treated
	if key=="nurse_record": return s.get("consumed",false) and s.get("record",{}).is_empty()
	if key in ["patient_tender","helper_hold"]: return not treated
	return true
static func epoch(f: Dictionary) -> String:
	var injury=f.get("injury",{})
	return str(f.get("event",""))+":"+str(injury.get("token",""))+":"+str(injury.get("time",0))
func next_cue(s: Dictionary,f: Dictionary) -> Dictionary:
	while not pending.is_empty():
		var cue=pending[0]
		if cue.get("_epoch",epoch(f))!=epoch(f) or not current(str(cue.key),s,f) or LINES[cue.key].role=="helper" and str(f.get("holds",{}).get("dress",{}).get("token",""))!=str(cue.token):
			pending.pop_front(); continue
		var origin=source(cue)
		if origin.is_empty():
			var age=maxf(0,float(f.get("event_seconds",0))-float(cue.get("at",cue.get("_source_seconds",0))))
			var waited=(Time.get_ticks_msec()-int(cue.get("_received",Time.get_ticks_msec())))/1000.0
			if maxf(age,waited)>=SOURCE_WAIT_SECONDS: pending.pop_front(); continue
			return {}
		pending.pop_front()
		return {"cue":cue,"origin":origin}
	return {}
func visuals():
	var c=care.c; var f=c.public.five_day
	if f.event!="D5-07":
		pending=[]
		if is_instance_valid(voice): voice.stop()
		return
	if is_instance_valid(voice): voice.player.stream_paused=c.paused or c.failure
	if c.paused or c.failure: return
	var s=f.world.get("medical_care",{})
	for cue in s.get("speech_cues",[]):
		if seen.has(str(cue.key)): continue
		seen[str(cue.key)]=true
		var row=cue.duplicate(true); row["_epoch"]=epoch(f); row["_received"]=Time.get_ticks_msec(); row["_source_seconds"]=float(f.get("event_seconds",0)); pending.append(row)
	if is_instance_valid(voice) and voice.active: return
	while not pending.is_empty():
		var ready=next_cue(s,f)
		if ready.is_empty(): return
		var cue=ready.cue; var line=LINES[cue.key]; var origin=ready.origin
		if not is_instance_valid(voice):
			voice=Voice.new(); voice.positional=true; voice.voice_position=origin.at; care.w.root.add_child(voice)
		voice.player.global_position=origin.at
		voice.emitter=weakref(origin.player) if origin.has("player") else null
		if line.role=="outside": care.fittings.at_door(float(f.event_seconds))
		if voice.play_line(str(line.speaker),str(line.text)):
			c.message(str(origin.label)+"："+str(line.text),7); return
		c.message(str(origin.label)+"："+str(line.text),7)
		push_warning("Missing baked bedside voice: "+str(cue.key))
func restore():
	if is_instance_valid(voice): voice.stop(); voice.queue_free()
	voice=null; seen={}; pending=[]
static func valid(cues: Variant) -> bool:
	if not cues is Array or cues.size()>LINES.size(): return false
	var keys={}
	for cue in cues:
		if not cue is Dictionary or not cue.get("key") is String or not LINES.has(cue.key) or keys.has(cue.key): return false
		if not cue.get("token") is String or cue.token.length() not in [0,64]: return false
		if cue.has("at") and (not (cue.at is int or cue.at is float) or not is_finite(float(cue.at)) or float(cue.at)<0): return false
		if LINES[cue.key].role in ["patient","helper"] and cue.token.length()!=64: return false
		keys[cue.key]=true
	return true
