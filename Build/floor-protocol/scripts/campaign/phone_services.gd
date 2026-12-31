extends Node
## Phone traffic is separate from audible world speech. Only the host routes it.
const EMOJI={"smile":["微笑","Grinning face"],"joy":["开心","Face with tears of joy"],"love":["喜欢","Smiling face with heart-eyes"],"worry":["担心","Worried face"],"shock":["惊讶","Face screaming in fear"],"sleep":["困了","Sleeping face"]}
const QUICK=["我在这里，过来集合。","收到，马上到。","发现线索了。","附近有危险，小心。"]
var c
var messages=[]
var unread={}
var cooldowns={}
var revision=0
var error=""
var album=""
var known={}
var photos={}

# One writer per album. The worker only sees the shutter image, paths and
# a private index. Never pass it the scene tree, live ledger or camera roll.
class Negative extends RefCounted:
	var picture: Image
	var keys: Array
	var sensor
	var entry: Dictionary
	var printout
	var taken=Time.get_datetime_string_from_system()
	var task=-1
	var png=PackedByteArray()

	var recorded=false
	var encode_us=0
	var write_us=0
	var queued_us=Time.get_ticks_usec()
	var additions={}

	func develop(copy: Image,folder: String,index: Dictionary):
		var start=Time.get_ticks_usec()
		png=copy.save_png_to_buffer()
		var encoded=Time.get_ticks_usec()
		encode_us=encoded-start
		recorded=archive(folder,index)
		write_us=Time.get_ticks_usec()-encoded

	func archive(folder: String,index: Dictionary) -> bool:
		if png.is_empty(): return false
		index.merge(additions,true)
		var file=FileAccess.open(folder+"/index.tmp",FileAccess.WRITE)
		if not file: return false
		file.store_string(JSON.stringify(index)); file.flush()
		var status=file.get_error(); file.close()
		if status!=OK: return false
		for item in additions.values():
			var path: String=item.path
			var pending=FileAccess.open(path+".tmp",FileAccess.WRITE)
			if not pending: return false
			pending.store_buffer(png)
			pending.flush()
			status=pending.get_error()
			pending.close()
			if status!=OK or DirAccess.rename_absolute(path+".tmp",path)!=OK: return false
		return DirAccess.rename_absolute(folder+"/index.tmp",folder+"/index.json")==OK

var negatives: Array[Negative]=[]
const Exposure=preload("res://scripts/campaign/repair_exposure.gd")
var initialized=false
var session=-1
var next_nonce=0
var notification_clock=0.0
var notifications=preload("res://scripts/campaign/phone_notifications.gd").new()

func _init():
	notifications.services=self

func send(to: int,body: String,emoji: String="") -> int:
	error=""
	next_nonce+=1
	if multiplayer.is_server(): route(multiplayer.get_unique_id(),to,body,emoji,next_nonce)
	else: submit.rpc_id(1,to,body,emoji,next_nonce)
	return next_nonce

@rpc("any_peer","call_remote","reliable")
func submit(to: int,body: String,emoji: String,nonce: int):
	if multiplayer.is_server(): route(multiplayer.get_remote_sender_id(),to,body,emoji,nonce)

func route(sender: int,to: int,body: String,emoji: String,nonce: int):
	if not c.enabled or c.game.phase!="playing" or not c.game.players.has(sender): return
	# Only sending requires the handset in hand. A powered device left
	# behind can still receive messages for its owner.
	var custody=c.phone_power.custody_hint(sender)
	if not custody.is_empty(): reject(sender,custody); return
	if not c.phone_power.online(sender): reject(sender,"手机网络不可用，请在设置中检查 Wi-Fi、蜂窝与低电量模式。"); return
	if to!=0 and (not c.game.players.has(to) or to==sender): reject(sender,"该联系人已离线。"); return
	if to!=0 and not c.phone_power.online(to): reject(sender,"对方手机当前离线。"); return
	if not emoji.is_empty() and not EMOJI.has(emoji): reject(sender,"表情不存在。"); return
	var clean=""
	for ch in body.left(480):
		if ch.unicode_at(0)>=32 and ch.unicode_at(0)!=127: clean+=ch
	clean=clean.strip_edges().left(160)
	if clean.is_empty() and emoji.is_empty(): return
	var now=Time.get_ticks_msec()
	if now<int(cooldowns.get(sender,0)): reject(sender,"发送太快，请稍后重试。"); return
	cooldowns[sender]=now+600
	var entry={"from":sender,"to":to,"nonce":nonce,"name":str(c.game.roster.get(sender,{}).get("name",c.game.players[sender].name_tag)).left(24),"body":clean,"emoji":emoji,"time":c.handbook.phone.time_text()}
	for id in c.game.players:
		if to!=0 and id not in [sender,to]: continue
		if not c.phone_power.online(id): continue
		if id==multiplayer.get_unique_id(): delivered(entry)
		elif id in multiplayer.get_peers(): delivered.rpc_id(id,entry)

func reject(peer: int,reason: String):
	if peer==multiplayer.get_unique_id(): rejected(reason)
	else: rejected.rpc_id(peer,reason)

@rpc("authority","call_remote","reliable")
func rejected(reason: String):
	error=reason; revision+=1

@rpc("authority","call_remote","reliable")
func delivered(entry: Dictionary):
	notifications.services=self
	messages.append(entry)
	var own=int(entry.from)==multiplayer.get_unique_id()
	var thread="team" if int(entry.to)==0 else "peer:"+str(entry.to if own else entry.from)
	var phone=c.handbook.phone
	if own:
		# Local host delivery is synchronous; wait until send() has returned
		# its nonce. A new draft, quick reply or another thread is unrelated.
		phone.apps.acknowledge.call_deferred(thread,int(entry.get("nonce",0)))
		error=""
	else:
		var reading=c.panel.visible and c.handbook.page=="juxin" and phone.juxin.tab=="chat" and is_instance_valid(phone.apps.chat_body) and phone.apps.contact==thread
		var preview=str(entry.body)
		if preview.is_empty() and EMOJI.has(str(entry.emoji)): preview="["+str(EMOJI[str(entry.emoji)][0])+"]"
		notifications.post_chat(entry,thread,preview,not reading)
		if not reading: unread[thread]=int(unread.get(thread,0))+1
	if messages.size()>300: messages.pop_front()
	revision+=1

func facts() -> Dictionary:
	var result=c.public.get("evidence",{}).duplicate(true)
	if not c.active:
		result.merge(preload("res://scripts/campaign/safe07_underprint.gd").transcript(c.game.state,int(c.public.get("day",1)),multiplayer.get_unique_id()))
		var sheet=preload("res://scripts/campaign/backline_sheet.gd")
		if sheet.route(c.game.state): result["measure:pulse"]=sheet.report(c.game.state,int(c.public.get("day",1)))
		for key in c.game.state.get("rules",[]): result["rule:"+str(key)]={"source":c.game.RULES[key][0],"text":c.game.RULES[key][1],"day":c.public.get("day",1)}
		for key in c.game.state.get("tapes",[]): result["tape:"+str(key)]={"source":"录音线索","text":c.game.expedition.RECORDS[int(str(key).trim_prefix("tape_"))],"day":c.public.get("day",1)}
		for i in range(c.game.state.get("orders",[]).size()):
			var job=c.game.state.orders[i]
			if not job.active or not job.seen: continue
			if c.game.state.has("double_entry") and i==preload("res://scripts/campaign/double_entry.gd").LOCK:
				var serial=c.game.state.double_entry.stamp
				var subject=preload("res://scripts/campaign/replacement.gd").label(c.game.state)
				var detail="左边是刚才的交档人。右边印着 "+subject+"。" if job.done else "档案室的冲印机还亮着。把三段红线接起来。"
				result["order:"+str(i)]={"source":"06 号底片 · "+serial,"text":detail,"day":c.public.get("day",1),"registration":serial,"exposed":job.done}
			else: result["order:"+str(i)]={"source":c.game.orders.NAMES[i],"text":c.game.orders.clue(i)+"\n操作地点："+c.game.orders.ROOMS[i],"day":c.public.get("day",1)}
	return result

func _process(_delta):
	notifications.services=self
	var playing=is_instance_valid(c) and c.enabled and not c.public.is_empty() and c.game.phase=="playing"
	# Finish the outgoing album before loading another index, even on
	# an immediate return to the menu or a reload of the very same save.
	if not negatives.is_empty(): collect_photos(not playing or not initialized or session!=c.boot_generation)
	if not playing: initialized=false; return
	if session!=c.boot_generation:
		session=c.boot_generation; notifications.reset(); messages.clear(); unread.clear(); cooldowns.clear(); revision+=1; initialized=false
		var apps=c.handbook.phone.apps
		apps.record_state.clear(); apps.record_target=""
		apps.contact=""; apps.drafts.clear(); apps.pending_drafts.clear(); apps.error_contact=""; error=""
		apps.quotes.clear(); apps.chat_targets.clear(); apps.phone.juxin.new_session()
		apps.market_saved.clear(); apps.market_recent.clear()
	if not initialized:
		album="user://evidence/"+str(c.public.get("evidence_album",c.public.get("seed",0)))
		DirAccess.make_dir_recursive_absolute(album)
		photos={}
		if FileAccess.file_exists(album+"/index.json"):
			var saved=JSON.parse_string(FileAccess.get_file_as_string(album+"/index.json"))
			if saved is Dictionary: photos=saved
		known=facts(); initialized=true; notifications.init(); return
	notification_clock+=_delta
	if notification_clock>=.1: notification_clock=0; notifications.observe()
	observe_discoveries()

func observe_discoveries():
	# During a chapter facts() is just a deep copy of the evidence ledger.
	# Capture depends on membership, not the contents of existing rows. Keep
	# our own key set even when a clue is removed and replaced in one frame.
	var current=c.public.get("evidence",{}) if c.active else facts()
	if current.size()==known.size() and current.has_all(known.keys()): return
	var fresh=[]
	for key in current:
		# Originals in the archive already own their image. Do not take
		# an extra photo of the player's feet or a half-turned printout.
		if known.has(key) or current[key].has("registration") or current[key].has("cutting") or key.begins_with("carbon:") or key in preload("res://scripts/campaign/record_index.gd").ORIGINALS: continue
		if key.begins_with("line_") and c.public.get("five_day",{}).get("night_line",{}).has(key.trim_prefix("line_")): continue
		if key in Exposure.LABELS: capture([key],key)
		else: fresh.append(key)
	known=current.duplicate() if c.active else current
	if not fresh.is_empty(): capture(fresh)

func capture(keys: Array,detail: String=""):
	if DisplayServer.get_name()=="headless": return
	var source=c.game.get_viewport().get_camera_3d()
	if not is_instance_valid(source): return
	# A dedicated world-only viewport preserves the discovery view without UI.
	var target_album=album; var target_session=session
	var view=SubViewport.new()
	view.size=Vector2i(960,540)
	# Match the street camera's occluders. A still shouldn't have to
	# submit the inside of every house behind the discovery.
	view.use_occlusion_culling=source.get_viewport().use_occlusion_culling
	view.world_3d=source.get_world_3d()
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(view)
	var camera=Camera3D.new(); view.add_child(camera); camera.global_transform=source.global_transform; camera.fov=source.fov; camera.near=source.near; camera.far=source.far; camera.cull_mask=source.cull_mask; camera.environment=source.environment; camera.current=true
	if not detail.is_empty(): Exposure.frame(c,camera,detail)
	await RenderingServer.frame_post_draw
	var trace=preload("res://scripts/campaign/loading_trace.gd").new("evidence")
	var shot=view.get_texture().get_image()
	trace.mark("readback")
	if trace.enabled:
		var calls=Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME
		print("EVIDENCE_FRAME frame=",Engine.get_frames_drawn()," count=",keys.size()," closeup=",not detail.is_empty(),
			" occlusion=",view.use_occlusion_culling," visible=",view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,calls),
			" shadow=",view.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW,calls))
	view.queue_free()
	if session!=target_session or c.boot_generation!=target_session or album!=target_album: return
	if not shot or shot.is_empty():
		if not detail.is_empty(): Exposure.new().develop(c,detail,shot,"没有拍到画面")
		return
	queue_photo(shot,keys,detail)
	trace.mark("queue")

func queue_photo(shot: Image,keys: Array,detail: String=""):
	var job=Negative.new()
	job.keys=keys.duplicate()
	var caption="现场近照" if not detail.is_empty() else "本机发现时视角"
	for key in keys:
		var path=album+"/"+str(key).sha256_text()+".png"
		job.additions[key]={"path":path,"time":job.taken,"view":caption}
	job.picture=shot
	if not detail.is_empty():
		job.sensor=c.handbook.phone.prepare_camera(c)
		job.entry=job.sensor.begin_print(Exposure.LABELS[detail],collect_photos.bind(true))
		job.printout=Exposure.new()
		job.printout.develop(c,detail,shot,"")
	negatives.append(job)
	if negatives.size()==1: start_writer(job)

func start_writer(job: Negative):
	# Only the head has a task. The next snapshot must include every prior
	# success, but never a failed shot, even for two exposures of one clue.
	var develop=job.develop.bind(job.picture.duplicate(),album,photos.duplicate(true))
	job.task=WorkerThreadPool.add_task(develop,false,"Archive discovery photo")
	if job.task<0: develop.call()

func collect_photos(wait: bool):
	while not negatives.is_empty():
		var job: Negative=negatives.front()
		if job.task>=0 and not wait and not WorkerThreadPool.is_task_completed(job.task): return
		var trace=preload("res://scripts/campaign/loading_trace.gd").new("evidence")
		if job.task>=0: WorkerThreadPool.wait_for_task_completion(job.task)
		var closeup=not job.entry.is_empty()
		var recorded=job.recorded
		if recorded:
			# Keep the identity of unrelated entries used by open record views.
			photos=photos.duplicate()
			photos.merge(job.additions,true)
			revision+=1
		negatives.pop_front()
		if not negatives.is_empty(): start_writer(negatives.front())
		trace.mark("flush" if wait else "commit")
		if closeup:
			# One lossless encode, two independent files. Deleting or filling
			# the camera roll must never take away the inspector's original.
			var error=job.sensor.store_print(job.entry,job.png)
			trace.mark("roll")
			if is_instance_valid(job.printout):
				var problem="" if recorded else "仅存入相册，核验照片写入失败"
				if not error.is_empty():
					problem="仅存入记录与核验" if recorded else "保存失败，请检查磁盘空间"
					if recorded and error==job.sensor.ROLL_FULL: problem="相册已满，已存入记录与核验"
				job.printout.finish(problem)

		if trace.enabled:
			print("EVIDENCE_WRITE frame=",Engine.get_frames_drawn()," saved=",recorded,
				" encode_ms=",job.encode_us/1000.," archive_ms=",job.write_us/1000.,
				" total_ms=",(Time.get_ticks_usec()-job.queued_us)/1000.," flush=",wait)

func _exit_tree():
	collect_photos(true)

func photo(key: String) -> Texture2D:
	# The record desk can open on the very first frame after discovery.
	for i in range(negatives.size()-1,-1,-1):
		if key in negatives[i].keys: return ImageTexture.create_from_image(negatives[i].picture)
	var path=str(photos.get(key,{}).get("path",""))
	if path.is_empty() or not FileAccess.file_exists(path): return null
	var image=Image.load_from_file(path)
	return ImageTexture.create_from_image(image) if image!=null and not image.is_empty() else null
