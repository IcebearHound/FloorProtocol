extends SceneTree
## Isolated, headless. Exercise the same public projection a guest receives.
const Book=preload("res://scripts/night_achievements.gd")
const Model=preload("res://scripts/campaign/campaign_state.gd")
const Tape=preload("res://scripts/campaign/night_line.gd")
const Rain=preload("res://scripts/campaign/rain_rules.gd")
var book=Book.new()
var model=Model.new()
var checks=0
var errors=[]
var heard=[]

func check(ok: bool,tag: String):
	checks+=1
	if not ok:
		errors.append(tag)
		push_error(tag)

func _initialize():
	if OS.get_environment("FLOOR_PROTOCOL_TEST_LOCAL_ONLY")!="1" or OS.get_environment("FLOOR_PROTOCOL_QA_DIR").is_empty() or FileAccess.file_exists("user://night-stamps-dev.json") or FileAccess.file_exists("user://night-stamps.json"):
		quit(2); return
	book.open(true)
	book.earned.connect(heard.append)
	var total=0
	for page in Book.SECTIONS.size():
		check(book.first(page)==total and book.count(page) in range(1,Book.PER_PAGE+1),"valid page "+str(page))
		total+=book.count(page)
	check(total==book.ids.size() and total==23,"all stamps paged")
	check(book.unlocked.is_empty(),"blank profile")
	book.desk("cup",true); book.desk("cup",true)
	book.desk("glass",true); book.desk("glass",true); book.desk("pen",true)
	check(book.unlocked.is_empty(),"partial counts, same window, lamp on")
	var reload=Book.new()
	reload.open(true)
	check(reload.cups==2 and reload.replies==2,"partial progress survives a restart")
	book.desk("cup",false); book.desk("door",true); book.desk("pen",false)
	check(heard==["cup","echo","signature"],"one event per stamp")
	model.begin(771)
	book.story(model.public_view())
	Model.Companions.grant(model.data,"dog")
	Model.Companions.act(model,"pet:dog",{})
	book.story(model.public_view())
	check(not book.unlocked.has("dog"),"petting alone is not a meal")
	Model.Companions.act(model,"feed:dog",{})
	book.story(model.public_view())
	check(book.unlocked.has("dog"),"committed pet meal")
	proof()
	chase()
	outcomes()
	for id in book.ids:
		check(heard.count(id)==1,"single receipt: "+id)
	var next=Book.new()
	next.open(true)
	check(next.unlocked==book.unlocked and next.unlocked.size()==book.ids.size(),"all local timestamps survive a restart")
	var release=Book.new()
	release.open(false)
	check(release.unlocked.is_empty() and release.path!=book.path,"preview is not release")
	var f=FileAccess.open(book.path,FileAccess.WRITE)
	f.store_string("{"); f.close()
	var recovered=Book.new()
	recovered.open(true)
	check(recovered.unlocked.size()==book.ids.size()-1,"torn write falls back to previous complete ledger")
	recovered.result({"result":"success","campaign_closeout":{}})
	check(recovered.unlocked.size()==book.ids.size() and recovered.unlocked.has("home"),"can add the lost entry again")
	var old=JSON.parse_string(FileAccess.get_file_as_string(book.path))
	old.stamps["retired"]=old.stamps.home
	f=FileAccess.open(book.path,FileAccess.WRITE)
	f.store_string(JSON.stringify(old)); f.close()
	var migrated=Book.new()
	migrated.open(true)
	check(migrated.unlocked==recovered.unlocked and migrated.best==recovered.best,"ignore retired stamps without losing the rest of an existing book")
	print("NIGHT_ACHIEVEMENTS ",checks," checks; failures=",errors)
	quit(0 if errors.is_empty() else 1)

func proof():
	var f=model.data.five_day
	var who={"id":1}
	for pair in [["D1-01","callback"],["D1-02","sms"],["D1-02","private_call"],["D1-03","refuse"],["D4-01","camera"],["D5-03","rubbing"]]:
		Model.FiveDay.apply_effects(model,pair[0],pair[1],who)
	book.story(model.public_view())
	check(not book.unlocked.has("pane") and not book.unlocked.has("shoes"),"one side is insufficient")
	var other=Model.new()
	other.begin(772)
	for task in ["terminal","train"]: Model.FiveDay.apply_effects(other,"E-02",task,who)
	book.story(other.public_view())
	check(book.best.proof==2 and not book.unlocked.has("proof"),"no union across two campaigns")
	for pair in [["D2-01","glass"],["D2-01","station"],["D3-01","hospital"],["D3-06","dispose"],["D4-01","callback"],["D5-01","broadcast"],["D5-05","radio"],["E-02","terminal"],["E-02","train"]]:
		Model.FiveDay.apply_effects(model,pair[0],pair[1],who)
	f.history.append("D3-03")
	var battery={"level":100.}
	for key in Tape.ROLLS:
		var message=Tape.restore(model,battery,key,Tape.channel(f,key))
		check(message.is_empty(),"real track: "+key)
	for key in ["five_dead_line","lift_reflection","duty_fourth","morning_echo"]: model.fact(key,"qa","qa")
	var orig=model.public_view()
	book.story(orig)
	check(orig==model.public_view(),"reading achievements leaves public state alone")
	check(book.unlocked.has_all(["brake","tracks","proof","pizza"]),"same-book sets and retained meal")
	var n=heard.size()
	book.story(other.public_view()); book.story(orig)
	check(heard.size()==n,"no duplicate toast after rollback or load")
	var restored=Book.new()
	restored.path="user://qa-night-backfill.json"
	restored.earned.connect(heard.append)
	restored.story(orig,true)
	check(heard.size()==n and restored.unlocked.has("tracks"),"existing proof backfilled without toast storm")

func chase():
	var rain=Rain.route(Rain.INK,22); rain.peer=2; rain.mode="closing"
	var f={"event":rain.event,"world":{"rain":rain}}
	Rain.step(rain,.15,3.,true,true,false)
	book.encounter(f,1)
	book.encounter(f,2)
	check(not book.unlocked.has("umbrella"),"no credit for a fleeting glance")
	Rain.step(rain,.6,3.,true,true,false)
	book.encounter(f,1)
	check(not book.unlocked.has("umbrella"),"rain target only")
	book.encounter(f,2)
	check(book.unlocked.has("umbrella"),"target held the gaze")
	for i in [1,2]:
		rain.attempt=i; Rain.miss(rain); Rain.step(rain,1.5,3.,true,false,false)
		book.encounter(f,2)
		check(book.unlocked.has("dodge")==(i==2),"two misses")
	rain=Rain.route(Rain.ASH,22); rain.peer=2
	f={"event":rain.event,"world":{"rain":rain}}
	for i in [1,2]:
		Rain.change(rain,"listen")
		Rain.step(rain,1.9,4.,true,false,false)
		book.encounter(f,2)
		check(book.unlocked.has("silence")==(i==2),"two quiet bells")

func outcomes():
	book.encounter({"event":"D5-05","world":{"false_platform":{"danger":{"target":{"phase":"caught","peer":2}}}}},1)
	check(not book.unlocked.has("early"),"another passenger lost")
	book.encounter({"failed":true,"failure":"false_platform"},1)
	var state={"archive_done":true,"result":"failed","captures":0,"violations":0}
	book.result(state)
	state.result="success"; state.captures=1; book.result(state)
	state.captures=0; state.violations=1; book.result(state)
	state.violations=0; state.archive_done=false; book.result(state)
	check(not book.unlocked.has("clean") and not book.unlocked.has("home"),"not a clean facility or a campaign victory")
	state.archive_done=true; book.result(state)
	check(book.unlocked.has("clean") and not book.unlocked.has("home"),"standalone")
	book.result({"result":"success","campaign_closeout":{}})
