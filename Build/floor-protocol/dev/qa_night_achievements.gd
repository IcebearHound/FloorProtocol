extends SceneTree
## Isolated, headless. Exercise the same public projection a guest receives.
const Book=preload("res://scripts/night_achievements.gd")
const Seal=preload("res://scripts/night_seal.gd")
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
	check(total==book.ids.size() and total==41 and book.ids[22]=="home" and book.ids[34]=="passage","old numbers preserved; all seven pages covered")
	for i in total:
		var id=book.ids[i]
		var page=book.page_for(i)
		check(i>=book.first(page) and i<book.first(page+1),"indexed: "+id)
		if book.sealed(id):
			check(Seal.picture(book,id)==null and book.title(id)!=Book.ENTRIES[id][0] and book.description(id)==Book.ENTRIES[id][3],"no story spoilers: "+id)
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
	meals()
	proof()
	street()
	after_hours()
	sales()
	chase()
	outcomes()
	for id in book.ids:
		check(heard.count(id)==1,"single receipt: "+id)
		var picture=Seal.picture(book,id)
		check(picture!=null and picture.get_width()==picture.get_height() and picture.resource_path=="res://assets/achievements/"+id+".webp","unlocked print: "+id)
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

func meals():
	var run=Model.new()
	run.begin(774)
	var adopter="a".repeat(64)
	var helper="b".repeat(64)
	run.connected_members={1:adopter,2:helper}
	Model.Companions.grant(run.data,"dog")
	Model.Companions.act(run,"feed:dog",{})
	Model.Companions.grant(run.data,"hound",adopter)
	Model.Companions.act(run,"pet:hound",{"token":adopter})
	book.story(run.public_view(),false,1)
	check(not book.unlocked.has("dog"),"petting and a legacy shared dog's meal do not prove personal care")
	Model.Companions.act(run,"feed:hound",{"token":helper})
	Model.Companions.act(run,"feed:hound",{"token":adopter})
	for peer in [1,2]: book.story(run.public_view(),false,peer)
	check(run.data.companions.hound.fed_day==1 and not book.unlocked.has("dog"),"a teammate can feed the dog; an already-fed refusal is not the owner's meal")
	run.data.day=2
	Model.Companions.act(run,"feed:hound",{"token":adopter})
	run.connected_members={1:helper}
	book.story(run.public_view(),false,1)
	check(not book.unlocked.has("dog"),"an offline adopter never hands credit to a new occupant")
	run.connected_members[21]=adopter
	book.story(run.public_view(),false,21)
	check(book.unlocked.has("dog"),"committed personal meal follows the adopter")

func sales():
	var car={"sku":"elva","terms":24,"completed":0}
	var bike={"sku":"motorcycle","terms":12,"completed":0,"after_sale":19999}
	var wallet={"garage":[],"auto_orders":{"elva":car}}
	book.motors(wallet)
	check(book.tally(6)==0,"a quote without a registration gives no key")
	wallet.garage.append("elva")
	book.motors(wallet)
	check(book.tally(6)==1 and book.unlocked.has("just_looking"),"old contract does not invent a low balance")
	wallet.garage.append("motorcycle"); wallet.auto_orders.motorcycle=bike
	book.motors(wallet)
	check(book.unlocked.has_all(["six_wheels","twice_due","fuel_money"]),"two live bills and a small balance")
	car.completed=24
	book.motors(wallet)
	check(not book.unlocked.has("outpace"),"ordinary last period is not early settlement")
	bike.completed=12; bike.early=true
	wallet.garage.append("elva_2"); wallet.auto_orders.elva_2={"sku":"elva","terms":0,"completed":0}
	book.motors(wallet); book.motors(wallet)
	check(book.tally(6)==6,"paid in full and settled early")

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

func street():
	var run=Model.new()
	run.begin(800)
	var who={"id":1,"job_room_valid":true}
	for key in ["park","security","water"]:
		Model.Civic.act(run,"civic_visit",key,who)
		for i in 2: Model.Civic.act(run,"civic_work",Model.Civic.target(key,i),who)
		book.story(run.public_view())
		check(not book.unlocked.has("rounds") and (key!="park" or not book.unlocked.has("leaves")),"must collect the fee: "+key)
		Model.Civic.act(run,"civic_visit",key,who)
		book.story(run.public_view())
		if key=="security": check(book.progress("rounds")=="1 / 2","one completed inspection")
	var other=Model.new()
	other.begin(801)
	for key in Model.Civic.Ticket.SITES:
		Model.Civic.Ticket.file(other if key=="gas_service" else run,key)
	book.story(run.public_view()); book.story(other.public_view())
	check(not book.unlocked.has("slips") and book.progress("slips")=="3 / 4","ticket backs cannot be pooled across files")
	var partial=Book.new()
	partial.open(true)
	check(partial.best.slips==3 and partial.unlocked.has_all(["leaves","rounds"]),"partial count persists")
	Model.Civic.Ticket.file(run,"gas_service")
	run.fact("civic_abandoned","qa","qa")
	for key in [Book.Meter.SLIP,Book.Meter.COPY,Book.Meter.KNOCK]: run.fact(key,"qa","qa")
	book.story(run.public_view())
	check(not book.unlocked.has("negative") and not book.unlocked.has("meter"),"box delivery and listening are not final proof")
	run.fact(Book.Meter.PARTS,"qa","qa")
	run.fact(Model.Civic.Archive.PROOF,"qa","qa")
	run.fact("east_winch","qa","qa")
	book.story(run.public_view())
	check(book.tally(4)==6,"all six street stamps")
	var restored=Book.new()
	restored.path="user://qa-night-street.json"
	restored.earned.connect(heard.append)
	var view=run.public_view()
	view.evidence.erase(Book.Meter.PARTS)
	restored.story(view,true)
	view.evidence[Book.Meter.SEAL]={}
	restored.story(view,true)
	check(restored.tally(4)==6,"alternative copper ending and quiet backfill")

func after_hours():
	var run=Model.new()
	run.begin(802)
	var f=run.data.five_day
	f.visit_line={"beats":[0,310]}
	Model.FiveDay.apply_effects(run,"D3-02","visit_line",{"circuit":1-Book.Visit.original(f)})
	run.fact("five_fourth_drum","qa","qa")
	f.world.backwash="wet"
	run.fact(Book.Fare.FARE,"qa","qa")
	f.world.evacuation={"line":{"invited":true}}
	for stage in ["D2-04","D3-06"]: Model.FiveDay.apply_effects(run,stage,"seventh",{})
	book.story(run.public_view())
	check(book.tally(5)==1 and book.unlocked.has("ferry") and book.progress("rites")=="2 / 3","wrong line, wet return, invitation and two nights do not qualify")
	var other=Model.new()
	other.begin(803)
	other.data.five_day.visit_line={"beats":[0,420]}
	Model.FiveDay.apply_effects(other,"D3-02","visit_line",{"circuit":Book.Visit.original(other.data.five_day)})
	Model.FiveDay.apply_effects(other,"D4-04","seventh",{})
	other.data.five_day.world.backwash="dry"
	book.story(other.public_view())
	check(book.unlocked.has("guilan") and not book.unlocked.has("rites") and not book.unlocked.has("dry"),"right line, wrong book, no laundry receipt")
	other.fact("five_fourth_drum","qa","qa")
	book.story(other.public_view())
	Model.FiveDay.apply_effects(run,"D4-04","seventh",{})
	f.world.evacuation.line={"invited":false,"returned":true}
	run.fact("switchboard_leak","qa","qa")
	var view=run.public_view()
	book.story(view); book.story(view)
	check(book.tally(5)==6 and view==run.public_view(),"all six late stamps, read-only observer")

func chase():
	var run=Model.new()
	run.begin(773)
	var f=run.data.five_day
	var runner="r".repeat(64)
	var friend="f".repeat(64)
	var other="o".repeat(64)
	run.connected_members={2:runner,3:friend,4:other}
	var rain=Rain.route(Rain.INK,22); rain.peer=2; rain.mode="closing"
	rain.token=runner; f.event=rain.event; f.world.rain=rain
	Rain.step(rain,.4,3.,true,true,false,-1.,[other])
	Rain.step(rain,.4,3.,true,true,false,-1.,[friend])
	for peer in [2,3,4]: book.encounter(run.public_view().five_day,peer)
	check(rain.stare==1. and not book.unlocked.has("umbrella"),"two fleeting glances stop the coat but cannot be pooled for credit")
	Rain.step(rain,.3,3.,true,true,false,-1.,[friend])
	Rain.step(rain,.15,3.,true,false,false)
	run.connected_members={2:runner,3:other,9:friend}
	for peer in [2,3]: book.encounter(run.public_view().five_day,peer)
	check(not book.unlocked.has("umbrella"),"neither the target nor the reused seat watched long enough")
	book.encounter(run.public_view().five_day,9)
	check(book.unlocked.has("umbrella"),"witness retained after looking away and reconnecting")
	for i in [1,2]:
		rain.attempt=i; Rain.miss(rain); Rain.step(rain,1.5,3.,true,false,false)
		run.connected_members={2:other,7:runner}
		book.encounter(run.public_view().five_day,2)
		check(not book.unlocked.has("dodge"),"reused chase seat is not the returning runner")
		book.encounter(run.public_view().five_day,7)
		check(book.unlocked.has("dodge")==(i==2),"two misses")
	rain=Rain.route(Rain.ASH,22); rain.peer=2
	f.event=rain.event; f.world.rain=rain
	var legacy=run.public_view().five_day
	legacy.world.rain.outcome="silence"
	book.encounter(legacy,2)
	check(not book.unlocked.has("silence"),"legacy peer number alone is not personal proof")
	rain.token=runner
	for i in [1,2]:
		Rain.change(rain,"listen")
		Rain.step(rain,1.9,4.,true,false,false)
		book.encounter(run.public_view().five_day,7)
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
