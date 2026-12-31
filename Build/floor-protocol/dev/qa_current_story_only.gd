extends SceneTree
## State/save regression; later-stage documents are explicit fixtures, not a playthrough.
const State=preload("res://scripts/campaign/campaign_state.gd")
const Chapter=preload("res://scripts/campaign/chapter_director.gd")
var checks=[]
var failures=[]
var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR") if OS.has_environment("FLOOR_PROTOCOL_QA_DIR") else "user://qa-current-story"
func _initialize(): call_deferred("run")
func check(ok: bool,label: String):
	checks.append({"pass":ok,"detail":label})
	if not ok: failures.append(label); push_error(label)

class ArchiveShift extends Node:
	var state={}

func archive(model,shift: Dictionary={}):
	var chapter=Chapter.new()
	chapter.active=shift.is_empty()
	if not chapter.active:
		chapter.game=ArchiveShift.new()
		chapter.game.state=shift
		chapter.add_child(chapter.game)
	chapter.public=model.public_view()
	chapter.services=preload("res://scripts/campaign/phone_services.gd").new()
	chapter.services.c=chapter
	chapter.add_child(chapter.services)
	var index=preload("res://scripts/campaign/record_index.gd").new()
	index.collect(chapter)
	chapter.free()
	return index

func darkroom(model):
	var lock=preload("res://scripts/campaign/double_entry.gd").LOCK
	var id="fact:order:"+str(lock)
	var shift={"double_entry":{"stamp":"S-"+str(model.data.code)},"orders":[]}
	for i in lock: shift.orders.append({"active":false})
	var film={"active":true,"seen":false,"done":false}
	shift.orders.append(film)
	check(not archive(model,shift).rows.has(id),"the archive is not in the phone before the visit")
	film.seen=true
	check(archive(model,shift).counterpart(id).is_empty(),"no suggested duplicate before exposure")
	film.done=true
	var developed=archive(model,shift)
	check(developed.counterpart(id)=="fact:morning_list" and developed.rows[id].reel.day==0,"the two portraits bear the number on the breakfast list")
	check(developed.counterpart("fact:morning_list")=="fact:meal","the earlier comparison remains available")
	shift.double_entry.stamp="S-different"
	check(archive(model,shift).counterpart(id).is_empty(),"a different registration cannot complete the pair")

func street_pairs():
	var model=State.new(); model.begin(261016)
	var f=model.data.five_day
	model.fact("five_dead_line","断线回声","前门响了。")
	model.data.evidence.five_dead_line.offsets=[0,240]
	var note={"from":"周师傅 · 通讯录","message_id":"D1-01/repair_reply","day":1,"time":"09:01","text":"我还在路口。　维修单尾号 0192，物业已登记。"}
	f.messages=[note]
	var echo="fact:five_dead_line"
	check(archive(model).counterpart(echo).is_empty(),"ordinary booking did not ask about a knock")
	f.branches.asked_about_knock=true
	var desk=archive(model)
	var letter=desk.rows.get(desk.counterpart(echo),{})
	check(letter.get("work_order")=="0192" and desk.reels.facts==[echo],"use the delivered number, with no extra reel")
	note.text="我还在路口。"
	check(archive(model).counterpart(echo).is_empty(),"a missing slip cannot be reissued from the session code")
	for pair in [["five_laundry_escape","five_drum_echo"],["five_crew_return","five_highway"],["five_find_guilan","five_hospital_callback"],["five_factory_window","five_visit_line"],["five_train_terminal","five_train_observed"]]:
		var first="fact:"+pair[0]; var second="fact:"+pair[1]
		model.fact(pair[0],"现场","先看到的")
		check(archive(model).counterpart(first)!=second,"no pre-filled comparison: "+second)
		model.fact(pair[1],"比对","后看到的")
		desk=archive(model)
		check(desk.counterpart(first)==second and desk.counterpart(second)==first,"pair the two acquired sources: "+first)

func run():
	DirAccess.make_dir_recursive_absolute(output)
	street_pairs()
	for source in ["game","player","sound","held_item_state","campaign/chapter_director","campaign/loading_screen","campaign/life_presentation","campaign/scene_actions","campaign/household_tasks","campaign/household_view","campaign/handbook","campaign/phone_clock","campaign/horror_presentation","campaign/home_lighting","campaign/neighborhood_environment","campaign/huaiyin_access","campaign/nutrition_rules","campaign/thermal_preparation"]:
		var script=load("res://scripts/"+source+".gd")
		check(script!=null and script.can_instantiate(),"current runtime script compiles: "+source)
	var model=State.new(); model.begin(261016)
	check(model.data.five_day.event=="D1-01","default begin enters current story without command-line flags")
	check(model.valid(model.data),"default new campaign is a valid save")
	check(model.save_path=="user://campaign-five-day-v2.json","default save namespace is current story")
	var chapter=Chapter.new()
	check(chapter.model.save_path==State.SAVE,"plain source chapter uses current default save")
	chapter.free()
	var alias=State.new(); alias.begin_five_day(261016)
	check(alias.data.five_day.codes==model.data.five_day.codes,"existing five-day entry preserves session codes")
	for stage in State.STAGES:
		var saved=model.data.duplicate(true); saved.stage=stage
		check(model.valid(saved),"current stage remains supported: "+stage)
		var legacy=saved.duplicate(true); legacy.erase("five_day")
		check(not model.valid(legacy),"legacy save rejected even at shared stage: "+stage)
	for stage in ["breach","bathroom","false_rescue","true_rescue","transfer","convoy"]:
		var saved=model.data.duplicate(true); saved.stage=stage
		check(not model.valid(saved),"retired stage rejected: "+stage)
		model.transition(stage)
		check(model.data.stage=="home","retired stage cannot be entered: "+stage)
	for action in ["judge","rest","retreat","route","maintain","wait","rescue","depart","convoy","observe","watch","home_manifest","home_parcel","home_delivery"]:
		var before=model.data.duplicate(true)
		model.act(action,"open")
		check(model.data==before,"removed action cannot advance or alter campaign: "+action)
	var current_checkpoint=model.data.checkpoint.duplicate(true)
	model.data.checkpoint.erase("five_day"); model.restore_checkpoint()
	check(model.data.five_day.event=="D1-01","checkpoint recovery rejects legacy story snapshot")
	model.data.checkpoint=current_checkpoint
	var path="user://qa-current-story-only.json"
	var writer=FileAccess.open(path,FileAccess.WRITE)
	var old=model.data.duplicate(true); old.erase("five_day")
	writer.store_string(JSON.stringify(old)); writer.close()
	var loaded=State.new()
	check(not loaded.load_game(path),"actual legacy JSON cannot resume")
	check(loaded.data.is_empty(),"failed legacy load leaves state untouched")
	check(model.save_game(path),"current campaign saves atomically")
	check(loaded.load_game(path) and loaded.data.five_day.event=="D1-01","current save resumes through disk loader")
	model.data.day=6
	model.fact("five_evac_terminal","站内终端","07")
	check(archive(model).counterpart("fact:five_evac_terminal").is_empty(),"no comparison with an unseen train")
	model.fact("five_evac_train","车身铭牌","07")
	model.transition("intake")
	check(model.act("sleep").contains("先完成"),"SAFE-07 keeps admission prerequisites")
	for item in ["register","medical","meal"]: model.act("intake",item)
	model.act("sleep")
	check(model.data.stage=="safe_night","SAFE-07 still reaches safe sleep")
	model.data.clock=210.0 # The first knock belongs to the outgoing clock.
	model.act("wake")
	check(model.data.stage=="morning","SAFE-07 still reaches next morning")
	check(model.valid(model.data),"next-morning current save remains valid")
	check(model.save_game(path) and loaded.load_game(path) and loaded.data.stage=="morning","next morning round-trips through actual save file")
	check(loaded.has_fact("morning_knock") and loaded.data.dialogue_log.back().station=="safe_wake","door claim reaches the transcript before the morning checkpoint")
	var wake=archive(loaded)
	check(wake.reels.facts.slice(0,5)==["fact:morning_knock","fact:meal","fact:medic","fact:receipt","fact:five_evac_train"],"newest first even after JSON sorts the evidence keys")
	check(wake.rows["fact:morning_knock"].reel.day==0 and wake.rows[wake.reels.speech.front()].reel.day==0,"both the note and the actual door line have a SAFE-07 heading")
	check(wake.rows["fact:five_evac_train"].reel.day==6 and wake.counterpart("fact:five_evac_train")=="fact:five_evac_terminal","the train still belongs to day six")
	check(not wake.rows.has("fact:morning_list") and wake.counterpart("fact:meal").is_empty() and wake.counterpart("fact:morning_knock")=="fact:medic","only the doctor’s earlier note is visible at wakeup")
	for choice in ["list","withdraw"]:
		var day=State.new()
		if not day.load_game(path): check(false,"restore morning"); continue
		var left=choice=="list"
		if not left:
			day.act("morning","log")
			check(archive(day).reels.facts.front()=="fact:morning_log","medical door can be read before breakfast")
			day.act("morning","alarm")
			check(day.data.stage=="morning","medical log alone cannot authorize transfer")
		day.data.clock=18.0
		day.act("morning",choice)
		day.act("morning","withdraw" if left else "list")
		check(day.has_fact("morning_list") and day.has_fact("morning_bowl")==left and day.has_fact("morning_stub")!=left,"one shared meal decision: "+choice)
		var breakfast=archive(day)
		check(breakfast.reels.facts.front()=="fact:morning_list" and breakfast.counterpart("fact:morning_list")=="fact:meal","pair the list with the actual dinner ticket: "+choice)
		if left:
			day.act("morning","alarm")
			check(day.data.stage=="morning" and not day.data.has("safe07_dispatch"),"meal alone cannot authorize transfer")
			day.data.clock=42.0
			day.act("morning","log")
		var desk=archive(day)
		check(desk.reels.facts.front()==("fact:morning_log" if left else "fact:morning_list") and desk.counterpart("fact:morning_log")=="fact:morning_knock","two inquiry orders lead to the same pair of 08:20 accounts: "+choice)
		var report=day.act("morning","alarm")
		verify_dispatch(day,choice,path)
		check(report.contains("碗底" if left else "那张票") and report.contains("七号梯") and "锁失效" not in report and day.data.dialogue_log.back().text==report,"the duty officer answers the reported discrepancy and calls the lift before the failure: "+choice)
		darkroom(day)
		var tape=archive(day)
		check(tape.reels.facts.front()=="fact:morning_return" and tape.counterpart("fact:morning_return")==("fact:morning_bowl" if left else "fact:morning_stub"),"counter video points to the object actually kept: "+choice)
		check(tape.reels.facts.size()==day.data.evidence.size(),"all original documents stay accessible: "+choice)
		var receipt=preload("res://scripts/campaign/facility_closeout.gd").present(day.public_view())
		check(receipt.get("postscript","").contains("圈" if left else "餐票"),"the meal choice survives in the ending")
		# The optional phone line has its own ending. Test it after the
		# ordinary one, without putting it into either morning save.
		day.fact("line_receipt","上一位值班员","交班")
		var extra=archive(day)
		check(extra.rows["fact:line_receipt"].reel.kind=="记录" and extra.reels.facts.find("fact:receipt") < extra.reels.facts.find("fact:line_receipt"),"the shift ledger precedes registration and is not an audio tape")
		check(preload("res://scripts/campaign/facility_closeout.gd").present(day.public_view()).keepsake=="voicemail","unanswered line keeps its own ending")
	for retired in ["door_encounter","watch_rules","watch_view","convoy_rules","convoy_view","convoy_driver","neighborhood_story_view"]:
		check(not FileAccess.file_exists("res://scripts/campaign/"+retired+".gd"),"retired script removed: "+retired)
	check(not FileAccess.file_exists("res://scenes/rescue_convoy.tscn"),"retired rescue convoy scene removed")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var report={"checks":checks.size(),"failures":failures,"details":checks,"scope":"Default story selection, removal of legacy actions/stages/assets, save rejection and round-trip, SAFE-07 state fixtures. No full story replay or live multiplayer."}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("CURRENT_STORY_ONLY_RESULT ",JSON.stringify({"checks":checks.size(),"failures":failures}))
	quit(0 if failures.is_empty() else 1)


func verify_dispatch(day,choice: String,path: String):
	check(day.data.stage=="morning" and day.has_fact("morning_return") and day.data.has("safe07_dispatch") and day.valid(day.data),"both observations call the car but cannot teleport the party: "+choice)
	var serial=day.data.dialogue_serial
	var call=day.data.safe07_dispatch.duplicate()
	day.data.total_time+=1.
	day.act("morning","alarm")
	check(day.data.safe07_dispatch==call and day.data.dialogue_serial==serial,"a repeated report neither restarts the lift nor prints a blank line")
	var recalled=State.new()
	var pending=path+".dispatch"
	check(day.save_game(pending) and recalled.load_game(pending) and recalled.data.stage=="morning" and recalled.data.has("safe07_dispatch"),"pending lift and report survive restart")
	for ext in ["",".tmp",".bak"]:
		if FileAccess.file_exists(pending+ext): DirAccess.remove_absolute(ProjectSettings.globalize_path(pending+ext))
	day.transition("facility") # Actual walk and threshold are exercised by qa_safe07_transit.
