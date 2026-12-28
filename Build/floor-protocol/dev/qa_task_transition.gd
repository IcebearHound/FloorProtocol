extends "./qa_v6_door_network.gd"
## Launch two isolated profiles with --audio-qa, --task-host on one only.
## Share FLOOR_PROTOCOL_QA_PORT and FLOOR_PROTOCOL_QA_DIR, not user://.
func run():
	var room=Room.new()
	room.name="TaskRoom"
	root.add_child(room)

class Room extends Probe:
	const Rules=preload("res://scripts/campaign/five_day_rules.gd")
	var output=""
	var receipts=[]
	var layer

	func _ready():
		output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
		var port=int(OS.get_environment("FLOOR_PROTOCOL_QA_PORT"))
		if output.is_empty() or port<=1024 or port>=65536: get_tree().quit(2); return
		host="--task-host" in OS.get_cmdline_user_args()
		game=preload("res://dev/qa_isolated_game.gd").new()
		game.name="FloorProtocol"
		get_tree().root.add_child(game)
		await get_tree().process_frame
		await get_tree().process_frame
		c=game.campaign
		game.display_name="房主" if host else "小林"
		if host:
			game.listen_port=port
			game.boot_args.append("--host-test")
			game.host_game()
			game.boot_args.resize(game.boot_args.size()-1)
			if game.phase!="lobby": check(false,"loopback lobby"); finish(); return
			FileAccess.open(output.path_join("listening"),FileAccess.WRITE).store_string("ready")
		else:
			game.join_game("127.0.0.1:"+str(port))
		if not await wait_for(func(): return game.roster.size()==2,90):
			check(false,"pair joined"); finish(); return
		# Use real games, room transport, HUD and audio players. No world tick
		# or map bake is required to exercise a phone task.
		game.process_mode=Node.PROCESS_MODE_DISABLED
		game.phase="playing"
		game.ui_block=true
		game.hud.canvas.hide()
		layer=game.hud.tasks
		layer.process_mode=Node.PROCESS_MODE_ALWAYS
		game.sound.ui_audio.cue_accepted.connect(on_cue)
		game.hud.notify("保留现场警告",20.)
		if host:
			if not await wait_for(func(): return other>1,30):
				check(false,"guest ready"); finish(); return
			exercise()
		else:
			game.horror_fx=false
			game.task_complete("客户端不得自行宣布完成")
			check(layer.pending.is_empty(),"client may not self-announce")
			ready_peer.rpc_id(1)
		check(await wait_for(func(): return receipts.size()>=3 and layer.pending.is_empty(),30),"receipt queue drains")
		check(receipts==["检查住宅网络","开通报修流量","联系周师傅报修"],"one synchronized chime per receipt, in order")
		check(game.ui_block and not game.hud.canvas.visible and game.hud.notice=="保留现场警告","modal and warning preserved")
		check(not layer.card.visible and not layer.is_processing(),"idle layer hidden")
		if host:
			check(await wait_for(func(): return acknowledgments.has("guest"),10) and acknowledgments.get("guest",false),"guest received same sequence")
		else:
			ack.rpc_id(1,"guest",failures.is_empty())
			await get_tree().create_timer(.2).timeout
		finish()

	func exercise():
		c.model.begin(1229)
		var who={"id":other,"station":"phone"}
		check(layer.pending.is_empty(),"no announcement on initialization")
		check(not Rules.act(c.model,"D1-01","repair_sms",who).ok,"blocked request")
		for key in ["wifi_check","data_pack","repair_sms"]:
			check(Rules.act(c.model,"D1-01",key,who).ok,key)
			check(not Rules.act(c.model,"D1-01",key,who).ok,"duplicate "+key)
		check(layer.pending.size()==3,"only accepted commits enqueue")

	func on_cue(key: String,group: StringName):
		if group!=&"task": return
		var ui=game.sound.ui_audio
		var player=ui.pool[ui.cursor-1]
		check(key=="success" and player.playing and player.stream==ui.samples.success and player.bus==&"UI","playing nonspatial confirmation")
		check(layer.card.visible and layer.card.mouse_filter==Control.MOUSE_FILTER_IGNORE,"visible without input capture")
		var receipt=layer.card.accessibility_name
		check(receipt.get_slice("\n",2)=="小林","credited the completing player")
		receipts.append(receipt.get_slice("\n",1))
		if receipts.size()==1 and DisplayServer.get_name()!="headless":
			await get_tree().create_timer(.22).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_webp(output.path_join("receipt.webp"),true)

	func finish():
		if done: return
		done=true
		print("TASK_ENET ",("host" if host else "guest")," ",checks.size()," checks; ",failures.size()," failures")
		game.phase="lobby"
		game.request_quit()
