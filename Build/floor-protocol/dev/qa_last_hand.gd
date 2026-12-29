extends "res://dev/qa_hallway_hud.gd"
## Let the ordinary quit coordinator save just after a real key edge. This
## test deliberately does not give the chapter a tick to finish the worker.
const Campaign=preload("res://scripts/campaign/campaign_state.gd")
var owner_key=""
var serial=0
var receipts=0
var state:Campaign

func drill():
	await create_timer(.25).timeout
	state=c.model
	owner_key=c.member_tokens[p.peer_id]
	if not check(c.active and p.inventory.equipped!="phone" and not c.panel.visible,"fresh play with the handset stowed"): return
	state.deposit_changed.connect(record)
	game.tree_exiting.connect(read_last,CONNECT_ONE_SHOT)
	for down in [true,false]:
		var event=InputEventKey.new()
		event.physical_keycode=KEY_TAB; event.keycode=KEY_TAB; event.pressed=down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	serial=p.inventory.serial
	check(c.handbook.phone.device.raised and p.inventory.equipped=="phone","Tab actually equips a phone")
	check(state.hand_writer!=null and state.pending_leaf!=null and receipts==0,"quit requested before any receipt")

func record():
	if state.deposit.ok: receipts+=1

func read_last():
	var reader=Campaign.new()
	var ok=reader.load_game(state.save_path) and not reader.loaded_backup
	var pocket=reader.data.get("members",{}).get(owner_key,{}).get("personal_inventory",{})
	ok=ok and pocket.get("equipped","")=="phone" and int(pocket.get("serial",-1))==serial
	ok=ok and state.hand_writer==null and state.pending_leaf==null and receipts==2
	state.deposit_changed.disconnect(record)
	if not ok: push_error("Last hand did not survive closing the game.")
	print("HAND_AT_EXIT ok=",ok," stamps=",receipts," equipped=",pocket.get("equipped",""))
