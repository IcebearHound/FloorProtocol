extends RefCounted
## The library is a projection of the current investigation, not another
## save or a directory of bundled assets. Locked slots have no payload.
const Clip=preload("res://scripts/campaign/phone_clip.gd")
const Index=preload("res://scripts/campaign/record_index.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const Film=preload("res://scripts/campaign/five_day_broadcast_media.gd")
const Reels=preload("res://scripts/menu_cg_panel.gd")
const Music=preload("res://scripts/listening_room.gd")
const Originals=preload("res://scripts/shift_tapes.gd")
const Exchange=preload("res://scripts/campaign/night_recordings.gd")
const Line=preload("res://scripts/campaign/night_line.gd")
const Trace=preload("res://scripts/campaign/return_signal.gd")
const Visit=preload("res://scripts/campaign/visit_recording.gd")
const BROADCASTS={"main":"five_tv_baseline","night":"five_wire_notice","correction":"five_correction","morning":"five_dawn_broadcast"}
const TABS=["相机照片","录像","游戏 CG","音频","对白","现场照片"]

static func slot(rows: Array,available: bool,kind: String,title: String,note: String,value=null):
	if available:
		rows.append({"kind":kind,"title":title,"note":note,"value":value})
	else:
		rows.append({})

static func broadcasts(rows: Array,view: Dictionary,audio: bool):
	var f=view.get("five_day",{})
	var facts=view.get("evidence",{})
	var approved=Film.matches(f.get("codes",{}))
	for reel in Reels.CLIPS:
		var key=reel.kind
		if key=="cctv":
			slot(rows,f.get("branches",{}).get("network_repaired",false),"soundtrack" if audio else "film",reel.title,reel.tag,key)
			continue
		var received=facts.has(BROADCASTS[key])
		if not approved:
			# Never substitute v19 codes for an old session. Its television
			# already labels the original master as an example.
			if key=="main":
				slot(rows,received,"legacy_audio" if audio else "legacy","旧版电视通告","旧版示例编号")
			elif audio:
				slot(rows,received,"legacy_line",reel.title,reel.tag,key)
			else:
				rows.append({})
			continue
		slot(rows,received,"broadcast" if audio else "film",reel.title,reel.tag,key)
	var arrived="E-02" in f.get("history",[]) and view.get("stage","") in ["intake","safe_night","morning","facility","complete"]
	slot(rows,arrived,"soundtrack" if audio else "arrival","抵达 SAFE-07","车厢原声" if audio else "车厢放映","arrival")

static func recordings(rows: Array,c,album: String):
	for clip in Clip.library(album):
		var stamp="第 %d 天  %s"%[clip.day,clip.time]
		slot(rows,true,"clip",stamp+"   ·   "+clip.lens,"手机录像   /   %.1f 秒"%clip.duration,clip)
	var view=c.public
	var world=view.get("five_day",{}).get("world",{})
	for pair in [["group_visit","门前录像 · 运动物体识别"],["intrusion","车库入口"]]:
		var frames=world.get(pair[0],{}).get("frames",[])
		# Snapshot only. An explicit click needs the source, not a translated title.
		slot(rows,not frames.is_empty(),"frames",pair[1],"留存录像",frames.duplicate())
		if not frames.is_empty(): rows.back()["reel"]=pair[0]
	slot(rows,FileAccess.file_exists(album.path_join("door101.seen")),"door","101 门外","住户留存录像")
	slot(rows,view.get("evidence",{}).has("morning_return"),"counter","值守台 · 08:20","配餐口录像")
	if not c.active or not view.get("flags",{}).get("terminal_unlocked",false) or not is_instance_valid(c.optical_archive): return
	for channel in c.optical_archive.frames:
		var frames=c.optical_archive.frames[channel]
		if frames.is_empty() or not view.get("cameras",{}).has(channel): continue
		var lens=c.Layout.camera_label(channel) if c.Layout.active(c) else {"entry":"玄关","elevator":"楼道","living":"客厅"}.get(channel,channel)
		slot(rows,true,"frames",lens+"   ·   "+str(frames.back().get("story_clock","")),"家庭监控   /   最近 %d 帧"%frames.size(),frames.duplicate())
		rows.back()["lens"]=channel

static func audio_rows(rows: Array,view: Dictionary,held: Array):
	var f=view.get("five_day",{})
	var facts=view.get("evidence",{})
	broadcasts(rows,view,true)
	var trace=facts.get(Trace.KEY,{})
	slot(rows,Trace.valid_offsets(trace.get("offsets")),"echo","断线回声","电话录音",trace)
	var letter=f.get("messages",[]).any(func(m): return m.get("message_id","")==Visit.KEY)
	slot(rows,letter and Visit.available(f),"visit","06 床 · 窗边","巨信录音")
	for key in ["exchange_carbon","exchange_101","switchboard_leak"]:
		slot(rows,facts.has(key),"exchange",Index.LABELS[key],"总机串音",key)
	var available=Line.available(view)
	for key in Line.ROLLS:
		var saved=f.get("night_line",{}).get(key,"")
		var open=key in available and (saved in ["A","B"] or Line.live(f))
		var title=Line.ROLLS[key][1]
		if not open:
			rows.append({})
		elif saved.is_empty():
			for track in ["A","B"]:
				slot(rows,true,"line",title+"  ·  "+track+" 轨","07 回线",[key,track])
		else:
			slot(rows,true,"line",title+"  ·  "+saved+" 轨","07 回线 · 已封存",[key,saved])
			slot(rows,facts.has("line_"+key),"exchange",title+"  ·  回话","07 回线 · 已封存","line_"+key)
	# A team transcript is not possession of the playable original.
	for i in Originals.KEYS.size():
		slot(rows,Originals.KEYS[i] in held,"original",Originals.LABELS[i],"原始录音 %02d"%(i+1),i)
	# These six tracks are public on the title-screen listening deck.
	for key in Music.SONGS:
		var song=Music.SONGS[key]
		slot(rows,true,"music",song[0],"值班室原声   /   "+song[1],key)

static func inventory(c) -> Array:
	return c.game.local_player.inventory.tape_ids if not c.active and is_instance_valid(c.game.local_player) else []

static func collect(tab: String,c,album: String) -> Array:
	var rows=[]
	match tab:
		"录像": recordings(rows,c,album)
		"游戏 CG": broadcasts(rows,c.public,false)
		"音频": audio_rows(rows,c.public,inventory(c))
		"现场照片":
			var facts=c.services.facts()
			for key in c.services.photos:
				if not facts.has(key) or c.services.session!=c.boot_generation: continue
				var fact=facts[key]
				slot(rows,true,"still",str(fact.source),"第 %d 天   /   %s"%[int(fact.day),c.services.photos[key].get("view","现场")],key)
			rows.reverse()
			if not c.active and facts.has("morning_return") and is_instance_valid(c.facility_story):
				var still=c.facility_story.manifest_frame()
				if still: slot(rows,true,"print","值守台 · 录像定格","转运原始名单",still)
		"对白":
			var peer=c.game.multiplayer.get_unique_id()
			var log=c.public.get("dialogue_log",[])
			for i in range(log.size()-1,-1,-1):
				var entry=log[i]
				if int(entry.get("actor",0)) not in [0,peer] or Index.Rules.procedural_history(entry): continue
				if not Voice.playable(Voice.lookup(str(entry.speaker),str(entry.text))): continue
				var note="第 %d 天  /  %s"%[int(entry.get("day",1)),Index.Textbox.display_name(str(entry.speaker))]
				slot(rows,true,"voice",str(entry.text),note,entry)
	return rows
