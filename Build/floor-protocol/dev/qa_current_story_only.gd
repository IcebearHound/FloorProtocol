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
func run():
	DirAccess.make_dir_recursive_absolute(output)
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
	model.transition("intake")
	check(model.act("sleep").contains("先完成"),"SAFE-07 keeps admission prerequisites")
	for item in ["register","medical","meal"]: model.act("intake",item)
	model.act("sleep")
	check(model.data.stage=="safe_night","SAFE-07 still reaches safe sleep")
	model.act("wake")
	check(model.data.stage=="morning","SAFE-07 still reaches next morning")
	check(model.valid(model.data),"next-morning current save remains valid")
	check(model.save_game(path) and loaded.load_game(path) and loaded.data.stage=="morning","next morning round-trips through actual save file")
	check(loaded.has_fact("morning_knock") and loaded.data.dialogue_log.back().station=="safe_wake","door claim reaches the transcript before the morning checkpoint")
	for choice in ["list","withdraw"]:
		var day=State.new()
		if not day.load_game(path): check(false,"restore morning"); continue
		var left=choice=="list"
		day.act("morning",choice)
		day.act("morning","withdraw" if left else "list")
		check(day.has_fact("morning_list") and day.has_fact("morning_bowl")==left and day.has_fact("morning_stub")!=left,"one shared meal decision: "+choice)
		day.act("morning","alarm")
		check(day.data.stage=="morning","meal alone cannot authorize transfer")
		day.act("morning","log"); day.act("morning","alarm")
		check(day.data.stage=="facility" and day.has_fact("morning_return") and day.valid(day.data),"both observations reach the facility: "+choice)
		var receipt=preload("res://scripts/campaign/facility_closeout.gd").present(day.public_view())
		check(receipt.get("postscript","").contains("圈" if left else "餐票"),"the meal choice survives in the ending")
	for retired in ["door_encounter","watch_rules","watch_view","convoy_rules","convoy_view","convoy_driver","neighborhood_story_view"]:
		check(not FileAccess.file_exists("res://scripts/campaign/"+retired+".gd"),"retired script removed: "+retired)
	check(not FileAccess.file_exists("res://scenes/rescue_convoy.tscn"),"retired rescue convoy scene removed")
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var report={"checks":checks.size(),"failures":failures,"details":checks,"scope":"Default story selection, removal of legacy actions/stages/assets, save rejection and round-trip, SAFE-07 state fixtures. No full story replay or live multiplayer."}
	FileAccess.open(output.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("CURRENT_STORY_ONLY_RESULT ",JSON.stringify({"checks":checks.size(),"failures":failures}))
	quit(0 if failures.is_empty() else 1)
