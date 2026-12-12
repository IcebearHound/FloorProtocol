extends RefCounted
## Existing incoming/callback actions start these calls; only
## the completed conversation invokes the existing Rules task and evidence.
const EVENT="D1-04"
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
var _world: WeakRef
var w:
	get: return _world.get_ref() if _world else null

func setup(world): _world=weakref(world)
func restore(): _world=null
func state() -> Dictionary:
	var f=w.c.model.data.five_day
	if not f.world.has("community_call"):
		f.world.community_call={"phase":"idle","owner":0,"token":"","line":0,"remaining":0.0,"lines":[],"incident":"HY-D1-%04d"%randi_range(1000,9999),"hits":{},"first_token":"","hung_up":false}
		if f.event==EVENT and f.done.has("incoming"): f.world.community_call.phase="await_callback"
		if f.event==EVENT and f.done.has("callback"): f.world.community_call.phase="complete"; f.world.community_call.hung_up=true
	return f.world.community_call

func note_attack_hit(id: int):
	# Called inside Vitals.damage after protection checks, before saving.
	# A near miss, blocked damage and the invitation hand grip are not wounds.
	if w==null or not w.c.game.authority: return
	var c=w.c; var f=c.model.data.five_day
	if f.event not in ["D1-02","D1-03"]: return
	var token=str(c.member_tokens.get(id,""))
	if token.length()==64: state().hits[token]=true

func connected(id: int) -> bool:
	var c=w.c; var p=c.game.players.get(id)
	if not is_instance_valid(p) or p.downed or p.hidden or p.traversing: return false
	return not c.phone_power.docked(id) and c.phone_power.voice_online(id)

func busy(view: Dictionary) -> bool:
	return view.get("five_day",{}).get("world",{}).get("community_call",{}).get("phase","") in ["incoming","callback"]

func request(id: int,task: String,who: Dictionary):
	var c=w.c
	if task not in ["incoming","callback"] or c.model.data.five_day.event!=EVENT or not connected(id): return
	if int(who.get("id",0))!=id or who.get("station","")!="phone" or str(who.get("token",""))!=str(c.member_tokens.get(id,"!")) or str(who.get("token","")).length()!=64: return
	var check=w.Rules.guard(c.model,EVENT,task,who)
	if not check.ok: c.send_message(id,check.text); return
	var s=state()
	if s.phase in ["incoming","callback"]:
		# Repeat clicks cannot duplicate dialogue, evidence or a second call.
		# A real disconnection permits a teammate to use the same existing action.
		if connected(int(s.owner)) and s.token==c.member_tokens.get(int(s.owner),"!"): return
		if task!=s.phase: return
	elif (task=="incoming" and s.phase!="idle") or (task=="callback" and s.phase!="await_callback"): return
	s.phase=task; s.owner=id; s.token=str(c.member_tokens.get(id,"")); s.line=0; s.remaining=0.0
	if task=="incoming": s.first_token=s.token
	# The existing action is explicitly titled "挂断后独立回拨登记号码".
	# Only that human request disconnects the first call and dials the known
	# contact; reaching the end of incoming speech never makes this choice.
	s.hung_up=task=="callback"
	s.lines=incoming_lines(id,s) if task=="incoming" else callback_lines(id,s)
	advance_line(s); w.commit()

func npc(text: String) -> Array: return ["社区值班员",text,"phone"]
func reply(text: String) -> Array: return ["你",text,"player"]

func door_report() -> String:
	var f=w.c.model.data.five_day; var pane=f.world.get("window",{})
	var plural=w.c.game.players.size()>1
	if f.branches.get("door","")=="open":
		return "开了。她进来就扑过来。我们从另一边绕出去，再关门把她隔在外面。" if plural else "开了。她进来就扑过来。我从另一边绕出去，再关门把她隔在外面。"
	if pane.get("broken",false): return "没开。她砸了侧窗。"+("我已经用板封住了。" if pane.get("boarded",false) else "窗户还没封好。")
	return "没开，一直关着。"

func people_report(id: int,s: Dictionary) -> String:
	var c=w.c; var token=str(c.member_tokens.get(id,"")); var p=c.game.players.get(id)
	var all_home=c.game.players.values().all(func(member): return is_instance_valid(member) and c.residential_space.inside_home(c,member.global_position))
	var answer="我在家。" if c.game.players.size()==1 else "人都回屋了。" if all_home else "还有人在外面，我先跟他确认。"
	if s.hits.get(token,false): answer+="我被她打中了，现在还能应答。"
	elif not s.hits.is_empty(): answer+="刚才有人被她打中了，我这边还在确认他的情况。"
	elif is_instance_valid(p) and p.health<p.max_health(): answer+="我有点不舒服，还能应答。"
	else: answer+="我这里没发现受伤。"
	return answer

const INCOMING_OPEN="喂，张阿姨让你帮忙拿快递，是吧？我是社区值班的。"
const CALLBACK_OPEN="社区值守台，你好。"

func incoming_lines(id: int,s: Dictionary) -> Array:
	return [
		npc(INCOMING_OPEN),
		reply("刚才有人来过，跟她长得一样。"),
		npc("开门没有？"),reply(door_report()),
		npc("家里人都在吧？有没有伤着？"),reply(people_report(id,s)),
		npc("张阿姨还在城西。那边有她的登记，我刚跟她通完电话，人没回来。你先把门锁好。"),
		reply("再有人来怎么办？"),
		npc("先别开。打社区电话，我们替你问问。维修的、送东西的，都能查查有没有这回事。"),
		reply("就是这个号？"),
		npc("用你原来存的那个吧。你挂了打过来，今天我值班。"),
		npc("我把这件事记下了，受理号 "+s.incident+"。")
	]

func callback_lines(id: int,s: Dictionary) -> Array:
	var c=w.c; var f=c.model.data.five_day; var pane=f.world.get("window",{})
	var same=s.first_token==str(c.member_tokens.get(id,""))
	var lines=[
		npc(CALLBACK_OPEN),
		reply("刚才你打过电话，让我用原来存的号码回拨。" if same else "刚才家里接到来电，让我们用原来存的号码回拨。"),
		npc("对，受理号 "+s.incident+"。代取一〇一的包裹，门外有人冒充张阿姨，是这件事吧？"),
		reply("是这件事。"),
		npc("我刚跟张阿姨通完电话。她还在城西，那边有她的登记，人没回来。"),
		reply("好，我记下了。"),npc("侧院有没有摄像头？")
	]
	var entry=c.model.data.get("cameras",{}).has("entry"); var side=c.model.data.get("cameras",{}).has("backyard")
	if entry and side:
		lines.append(reply("门口和侧院都装了。")); lines.append(npc("那先看一眼外头还有没有人。"))
	elif entry or side:
		lines.append(reply("只装了门口那台。" if entry else "只装了侧院那台。"))
		lines.append(npc("另一边也补一台吧。门口和侧边窗户都照着，人还在不在外面，总能看一眼。"))
	else:
		lines.append(reply("没有。")); lines.append(npc("没有的话装两个吧。一个照门口，一个照侧边窗户。人还在不在外面，总能看一眼。"))
	if pane.get("broken",false):
		lines.append(npc("窗户现在能封住吗？"))
		if pane.get("boarded",false):
			lines.append(reply("已经用储物柜里的应急板封住了，还有些缝。"))
			lines.append(npc("今晚先挡住风。玻璃明天换，量好的尺寸别弄丢了。"))
		else:
			lines.append(reply("还没封好。")); lines.append(npc("储物柜里有应急板吧？先用那个挡住，今晚别敞着。"))
	lines.append(npc("你先把人照顾好。有事就打这个登记号码。"))
	return lines

static func line_duration(characters: int,voice_seconds: float=0.0) -> float:
	# The baked voice already plays at the shared tempo. Short replies should
	# not reserve 6.6 seconds of silence; missing clips still allow reading.
	if voice_seconds>0.0: return maxf(2.0,voice_seconds/Voice.Pace.SPEECH_RATE+.4)
	return maxf(2.0,characters*.18+.4)

func skip_line(id: int,value: String) -> bool:
	if w==null or not w.c.game.authority or w.c.paused or w.c.failure: return false
	var c=w.c; var f=c.model.data.five_day
	if f.event!=EVENT or f.get("failed",false) or value.length()>18 or not value.is_valid_int(): return false
	var serial=int(value)
	if serial<=0 or str(serial)!=value: return false
	var s=f.get("world",{}).get("community_call",{})
	if s.is_empty(): return false
	var token=str(c.member_tokens.get(id,""))
	if id<=0 or s.phase not in ["incoming","callback"] or int(s.owner)!=id or token.length()!=64 or s.token!=token or not connected(id): return false
	var player=c.game.players.get(id)
	if player.get("captured")==true or int(s.get("dialogue",0))!=serial or int(s.line)<=0 or int(s.line)>s.lines.size(): return false
	var recorded=false; var line=s.lines[int(s.line)-1]
	for entry in c.model.data.get("dialogue_log",[]):
		if int(entry.get("id",0))==serial and entry.get("community_call","")==s.incident and entry.get("call_token","")==token and int(entry.get("actor",0))==id and entry.get("speaker","")==line[0] and entry.get("text","")==line[1]:
			recorded=true; break
	if not recorded: return false
	# One explicit skip consumes exactly the currently recorded line. The new
	# serial/phase rejects repeats; callback remains a separate human action.
	advance_or_finish(s)
	return true

func advance_or_finish(s: Dictionary):
	if int(s.line)<s.lines.size(): advance_line(s); w.commit(); return
	var task=str(s.phase)
	s.phase="await_callback" if task=="incoming" else "complete"
	w.finish_task(EVENT,task,{"id":int(s.owner),"online":w.c.game.players.keys(),"station":"phone","token":s.token})
	w.commit()

func advance_line(s: Dictionary):
	if int(s.line)>=s.lines.size(): return
	var line=s.lines[int(s.line)]; var actor=int(s.owner)
	w.c.model.record_dialogue(str(line[0]),str(line[1]),actor,"phone",str(line[2]),"phone" if line[2]=="phone" else str(actor))
	# An explicit call marker permits the existing caption box on the open
	# phone Records page; no extra prompt, information card or choice is added.
	w.c.model.data.dialogue_log.back()["community_call"]=s.incident
	w.c.model.data.dialogue_log.back()["call_token"]=s.token
	w.c.model.data.dialogue_log.back()["call_leg"]=s.phase
	s["dialogue"]=int(w.c.model.data.dialogue_log.back().id)
	var clip=Voice.lookup(str(line[0]),str(line[1]))
	s.remaining=line_duration(str(line[1]).length(),float(clip.get("seconds",0)))
	s.line=int(s.line)+1

func tick(delta: float):
	if w==null or not w.c.game.authority or w.c.model.data.five_day.event!=EVENT: return
	if w.c.paused or w.c.failure: return
	var s=state()
	if s.phase not in ["incoming","callback"]: return
	var c=w.c; var id=int(s.owner)
	if s.token!=c.member_tokens.get(id,"!") or not connected(id): return
	var audio=c.dialogue_audio; var record=int(s.get("dialogue",0))
	if id==c.game.multiplayer.get_unique_id() and record>0:
		if audio.seen<record or audio.pending.any(func(entry): return int(entry.get("id",0))==record): return
	s.remaining=maxf(0.0,float(s.remaining)-clampf(delta,0,.25))
	if s.remaining>0.0: return
	if id==c.game.multiplayer.get_unique_id() and int(audio.current.get("id",0))==record:
		if (is_instance_valid(audio.current_voice) and audio.current_voice.active) or Time.get_ticks_msec()<audio.caption_until: return
	# Incoming speech is finished; the human can now use the original combined
	# hang-up-and-callback action. No callback, hang-up or new choice is emitted.
	advance_or_finish(s)

func guard(task: String) -> String:
	var s=state()
	if task=="incoming" and s.phase!="await_callback": return "社区来电尚未结束。"
	if task=="callback" and s.phase!="complete": return "请先结束来电，再用原登记号码独立回拨。"
	return ""

static func caption_allowed(c,entry: Dictionary) -> bool:
	# Both entries use the same marked, caller-only dialogue queue.
	var id=c.game.multiplayer.get_unique_id(); var s=c.public.get("five_day",{}).get("world",{}).get("community_call",{})
	if c.modal_key!="handbook" or c.handbook.page not in ["records","call"] or c.public.get("five_day",{}).get("event","")!=EVENT: return false
	if entry.get("community_call","")!=s.get("incident","!") or entry.get("call_token","")!=s.get("token","!") or int(entry.get("actor",0))!=id: return false
	return (entry.get("voice_source","")=="phone" and entry.get("source_key","")=="phone" and entry.get("speaker","")=="社区值班员") or (entry.get("voice_source","")=="player" and entry.get("speaker","")=="你")

static func valid(s: Variant) -> bool:
	if not s is Dictionary or s.get("phase","") not in ["idle","incoming","await_callback","callback","complete"]: return false
	for key in ["owner","line","remaining"]:
		var n=s.get(key)
		if not (n is int or n is float) or not is_finite(float(n)) or n<0: return false
	if s.owner!=floor(float(s.owner)) or s.line!=floor(float(s.line)) or s.remaining>120.0: return false
	for key in ["token","first_token"]:
		if not s.get(key) is String or s[key].length() not in [0,64]: return false
	if not s.get("incident") is String or not s.incident.begins_with("HY-D1-") or s.incident.length()!=10: return false
	if not s.get("hung_up") is bool: return false
	if s.phase in ["callback","complete"] and not s.hung_up: return false
	if not s.get("hits") is Dictionary or s.hits.size()>32: return false
	for token in s.hits:
		if not token is String or token.length()!=64 or s.hits[token]!=true: return false
	if not s.get("lines") is Array or s.lines.size()>20 or s.line>s.lines.size(): return false
	for line in s.lines:
		if not line is Array or line.size()!=3 or not line[0] is String or not line[1] is String or line[2] not in ["phone","player"]: return false
	return s.phase not in ["incoming","callback"] or (s.owner>0 and s.token.length()==64 and not s.lines.is_empty())
