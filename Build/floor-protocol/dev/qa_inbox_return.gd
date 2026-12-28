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
	label.free()
	print("INBOX %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)
