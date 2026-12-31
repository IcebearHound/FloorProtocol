extends SceneTree
## Test with a local, disposable notifications album. The shared task may
## have been read by somebody else; only a private read receipt counts.
const Notice=preload("res://scripts/campaign/phone_notifications.gd")
const State=preload("res://scripts/campaign/campaign_state.gd")
const Glass=preload("res://scripts/campaign/lock_slip.gd")
var checks=0
var failures=0

func verify(ok:bool,title:String):
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",title)

func observe(tray,item):
	tray.push(tray.sms_key(item),"新短信 · "+item.from,item.text,"messages",item.from,false)

class ChargedPhone:
	func preference(_key): return false
	func level(): return 100

func check_story_previews(tray):
	tray.reset()
	tray.services.c.phone_power=ChargedPhone.new()
	tray.primed=true
	var host=State.new(); host.begin(261025)
	var f=host.data.five_day
	f.history=["D2-02"]
	State.FiveDay.enter(host,"D2-03")
	var forecast=f.messages.filter(func(m):return m.get("message_id")=="D2-03/community_power_forecast").front()
	tray.observe_sms(f.messages)
	verify(tray.pending.size()==1 and tray.pending[0][1]==forecast.text and Notice.sms_previews(f.messages)[forecast.from]==forecast,"the voluntary ride never displaces the power desk")
	verify("加油站" in Notice.sms_glance(forecast.text) and "\n" in forecast.text,"the first line stands alone")
	var arrival=tray.pending[0]
	verify(Notice.relevant(arrival,f),"the first visit needs directions")
	f.done.register=true
	verify(not Notice.relevant(arrival,f) and tray.unread()==2,"checking in retires directions, not the SMS")
	tray.push("peer:qa","队友","到了\n我在门口","messages","队友",true,"peer:2")
	State.FiveDay.publish_story_sms(host,"D2-03/check_crew","社区值守","先问司机。")
	f.done.manager=true
	tray.observe_sms(f.messages)
	var question=tray.pending.back()
	verify(Notice.relevant(question,f),"clerk's request is still current")
	f.done.rollcall=true
	State.FiveDay.publish_story_sms(host,"D2-03/crew_return","社区值守","两个人都到了。\n可以关闸了。")
	tray.observe_sms(f.messages)
	verify(not Notice.relevant(question,f) and tray.pending.size()==2 and Notice.teammate(tray.pending.front()) and Notice.request_id(tray.pending.back())=="D2-03/crew_return","newer request replaces only that contact, never the teammate")
	verify(tray.unread()==5 and tray.entries.front().body.ends_with("可以关闸了。"),"all five originals stay unread and intact")
	var transfer=["","","messages","林护士","npc:林护士","D3-01/transfer"]
	verify(Notice.relevant(transfer,{"event":"D3-02","done":{}}) and not Notice.relevant(transfer,{"event":"D3-02","done":{"cargo":true}}),"the nurse's errand crosses the chapter boundary, then expires")
	tray.reset()
	tray.primed=true
	State.FiveDay.enter(host,"D1-02")
	var letters=f.messages.filter(func(m):return m.from=="张阿姨 · 通讯录")
	tray.observe_sms(letters)
	verify(tray.pending.size()==1 and tray.pending[0][1]==letters.front().text and tray.unread()==3,"the original three texts still open on the first request")

func _initialize():
	var context={"c":{"public":{"day":1}},"album":"user://","revision":0}
	var tray=Notice.new()
	tray.services=context
	context.notifications=tray
	var label=Glass.new()
	var note={"from":"张阿姨 · 通讯录","day":1,"time":"11:01","text":"取件码 1214"}
	var loaded=State.new().normalize_json(JSON.parse_string(JSON.stringify(note)))
	var literal="npc-sms:"+str(hash(note))
	var restored="npc-sms:"+str(hash(loaded))
	observe(tray,note)
	verify(label.unread(context)==1,"one real-time notice")
	tray.mark_npc_sms_read([note])
	verify(label.unread(context)==0,"display clears the badge")
	observe(tray,loaded)
	verify(tray.entries.size()==1 and label.unread(context)==0,"campaign round trip leaves one read receipt")
	tray.reset()
	# A local album from before this change can already hold both rows.
	tray.push(literal,"新短信",note.text,"messages",note.from,false)
	tray.entries.front().read=true
	tray.push(restored,"新短信",note.text,"messages",note.from,false)
	observe(tray,loaded)
	verify(tray.entries.size()==1 and label.unread(context)==0 and tray.seen.size()==1,"merge both historic keys without making the chat unread")
	observe(tray,{"from":note.from,"day":1,"time":note.time,"text":"取件码 7542"})
	observe(tray,{"from":"周师傅","day":1,"time":note.time,"text":note.text})
	verify(tray.entries.size()==3 and label.unread(context)==2,"same minute: new code and distinct sender remain unread")
	tray.mark_npc_sms_read([loaded])
	verify(label.unread(context)==2,"reading the old code cannot erase new messages")
	tray.reset()
	tray.push(literal,"新短信",note.text,"messages",note.from,false)
	observe(tray,loaded)
	verify(label.unread(context)==1 and tray.entries.size()==1,"a returning teammate may still have an unread chat")
	tray.mark_npc_sms_read([loaded])
	var disk=JSON.parse_string(FileAccess.get_file_as_string("user://notifications.json"))
	verify(disk.entries.size()==1 and disk.entries[0].read and disk.seen.has(restored),"write back a single stable key")
	check_story_previews(tray)
	label.free()
	print("INBOX %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)
